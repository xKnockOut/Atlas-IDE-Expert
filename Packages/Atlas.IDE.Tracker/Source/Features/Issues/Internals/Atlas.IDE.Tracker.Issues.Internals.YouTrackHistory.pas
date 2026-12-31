/// <summary>Verlauf eines Issues bei YouTrack: Seite laden und lesen.</summary>
/// <remarks>
/// Verlauf eines Issues (#2451) über GET &lt;url&gt;/api/issues/&lt;Kennung&gt;/activitiesPage, neueste zuerst und
/// seitenweise über afterCursor/hasAfter; ohne VCL, Adresse und Lesen ohne Netz testbar.
/// - Kategorien: Felder, Verknüpfungen, Anhänge, Kommentare, Sprints, Titel und Beschreibung. Einträge ohne neuen und
///   ohne entfernten Wert fallen weg.
/// - added und removed sind je Kategorie ein Text, eine Zahl, ein Objekt oder eine Liste davon. Zahlen eines Datums-,
///   Zeitpunkt- oder Zeitraumfelds macht der Feldtyp lesbar: der Tag in UTC (YouTrack speichert den Mittag), der
///   Zeitpunkt in Ortszeit, der Zeitraum aus Minuten.
/// Rechte: Leserecht auf das Issue; Änderungen verborgener Felder fehlen ohne Meldung.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackHistory;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

type
  /// <summary>Liest den Verlauf eines Issues.</summary>
  TAtlasYouTrackHistory = class
  public const
    /// <summary>Einträge je Seite.</summary>
    cPageSize = 50;
    /// <summary>Felder eines Werts in added bzw. removed.</summary>
    cValueFields = 'id,idReadable,name,login,fullName,presentation,minutes,text';
    /// <summary>Felder einer Seite.</summary>
    cPageFields = 'afterCursor,hasAfter,activities(timestamp,author(' + TAtlasYouTrackApi.cUserFields +
      '),category(id),' +
      'field(name,presentation,customField(fieldType(id))),added(' + cValueFields + '),removed(' + cValueFields + '))';
  public
    /// <summary>Adresse der Seite ab ACursor ('' = neueste); '' bei ungültiger Kennung oder ohne Server.</summary>
    class function PageUrl(const ATarget: TAtlasTrackerTarget; const AKey, ACursor: string): string; static;
    /// <summary>Eine Seite des Servers AServer (TAtlasTrackerTarget.Server) lesen; False bei ungültigem JSON.
    /// </summary>
    class function ParsePage(const AJson, AServer: string; out APage: TAtlasIssueActivityPage): Boolean; static;
    /// <summary>Siehe IAtlasTrackerHistory.ReadHistory.</summary>
    class function Read(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
      out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult; static;
  end;

  /// <summary>Verlauf als Teil des Anbieters, der auch die Referenzen zählt.</summary>
  TAtlasYouTrackHistoryPart = class(TAggregatedObject, IAtlasTrackerHistory)
  public
    /// <inheritdoc/>
    function ReadHistory(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
      out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
  end;

implementation

uses
  System.DateUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  System.Math,
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackFieldsParse,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackPeople;

type
  /// <summary>Kategorie von YouTrack und die Art ihrer Einträge.</summary>
  TCategoryKind = record
    /// <summary>Kennung der Kategorie.</summary>
    Id: string;
    /// <summary>Art der Einträge.</summary>
    Kind: TAtlasIssueActivityKind;
  end;

const
  /// <summary>Gefragte Kategorien.</summary>
  cCategories: array[0..6] of TCategoryKind = (
    (Id: 'CustomFieldCategory'; Kind: TAtlasIssueActivityKind.Field),
    (Id: 'LinksCategory'; Kind: TAtlasIssueActivityKind.Link),
    (Id: 'AttachmentsCategory'; Kind: TAtlasIssueActivityKind.Attachment),
    (Id: 'CommentsCategory'; Kind: TAtlasIssueActivityKind.Comment),
    (Id: 'SprintCategory'; Kind: TAtlasIssueActivityKind.Sprint),
    (Id: 'SummaryCategory'; Kind: TAtlasIssueActivityKind.Summary),
    (Id: 'DescriptionCategory'; Kind: TAtlasIssueActivityKind.Description));

{ Adresse }

/// <summary>Kennungen der gefragten Kategorien mit Komma.</summary>
function CategoryList: string;
var
  mCategory: TCategoryKind;
begin
  Result := '';
  for mCategory in cCategories do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mCategory.Id;
  end;
end;

class function TAtlasYouTrackHistory.PageUrl(const ATarget: TAtlasTrackerTarget; const AKey,
  ACursor: string): string;
begin
  Result := '';
  if (ATarget.Server = '') or not TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Exit;
  end;
  Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '/activitiesPage?categories=' + CategoryList +
    '&reverse=true&$top=' + IntToStr(cPageSize) + '&fields=' + TTextUris.PercentEncode(cPageFields);
  if ACursor <> '' then
  begin
    Result := Result + '&cursor=' + TTextUris.PercentEncode(ACursor);
  end;
end;

{ Werte }

/// <summary>Zahl ANumber eines Felds der Art AFieldKind als lesbarer Text.</summary>
function NumberText(ANumber: TJSONNumber; AFieldKind: TAtlasIssueFieldType): string;
const
  cTimeFormat = 'hh:nn';
var
  mNumber: Int64;
  mTime: TDateTime;
begin
  mNumber := Round(ANumber.AsDouble);
  case AFieldKind of
    TAtlasIssueFieldType.Date:
      Result := DateToStr(UnixToDateTime(mNumber div MSecsPerSec, True), FormatSettings);
    TAtlasIssueFieldType.DateTime:
      begin
        mTime := TTimeZone.Local.ToLocalTime(UnixToDateTime(mNumber div MSecsPerSec, True));
        Result := DateToStr(mTime, FormatSettings) + ' ' + FormatDateTime(cTimeFormat, mTime, FormatSettings);
      end;
    TAtlasIssueFieldType.Period:
      Result := TAtlasTimeRounding.Presentation(Integer(EnsureRange(mNumber, 0, MaxInt)));
  else
    Result := ANumber.Value;
  end;
end;

/// <summary>Kennung bzw. Name von AValue, sonst sein Text (Kommentar, mehrzeiliges Feld).</summary>
function ObjectText(AValue: TJSONObject): string;
begin
  Result := TJsonRead.TrimmedText(AValue, 'idReadable');
  if Result = '' then
  begin
    Result := TAtlasYouTrackJson.ValueText(AValue);
  end;
  if Result = '' then
  begin
    Result := TJsonRead.Text(AValue, 'text');
  end;
end;

/// <summary>Ein Wert als gekürzter Text in einer Zeile; '' ohne lesbaren Inhalt.</summary>
function ItemText(AValue: TJSONValue; AFieldKind: TAtlasIssueFieldType): string;
begin
  Result := '';
  // TJSONNumber zuerst: Es erbt bis Delphi 12 von TJSONString.
  if AValue is TJSONNumber then
  begin
    Result := NumberText(TJSONNumber(AValue), AFieldKind);
  end
  else if AValue is TJSONString then
  begin
    Result := AValue.Value;
  end
  else if AValue is TJSONObject then
  begin
    Result := ObjectText(TJSONObject(AValue));
  end;
  Result := TAtlasYouTrackJson.Shorten(Result, TAtlasTrackerTextLimits.cMessage);
end;

/// <summary>Werte aus added bzw. removed. Ein Eintrag ohne lesbaren Text zählt nur mit AKeepEmpty (gelöschter
/// Kommentar).</summary>
function TextsOf(AValue: TJSONValue; AFieldKind: TAtlasIssueFieldType; AKeepEmpty: Boolean): TArray<string>;
var
  mItem: TJSONValue;
  mText: string;
begin
  Result := nil;
  if AValue is TJSONArray then
  begin
    for mItem in TJSONArray(AValue) do
    begin
      mText := ItemText(mItem, AFieldKind);
      if AKeepEmpty or (mText <> '') then
      begin
        Result := Result + [mText];
      end;
    end;
  end
  else
  begin
    mText := ItemText(AValue, AFieldKind);
    if mText <> '' then
    begin
      Result := [mText];
    end;
  end;
end;

{ Einträge }

/// <summary>Art der Kategorie AId; False für nicht gefragte.</summary>
function KindOfCategory(const AId: string; out AKind: TAtlasIssueActivityKind): Boolean;
var
  mCategory: TCategoryKind;
begin
  Result := False;
  AKind := TAtlasIssueActivityKind.Field;
  for mCategory in cCategories do
  begin
    if mCategory.Id = AId then
    begin
      AKind := mCategory.Kind;
      Result := True;
    end;
  end;
end;

/// <summary>Name des Felds, bei Verknüpfungen die Beziehung wie in der Oberfläche; '' bei anderen Arten.</summary>
function FieldName(AField: TJSONObject; AKind: TAtlasIssueActivityKind): string;
begin
  Result := '';
  if AKind = TAtlasIssueActivityKind.Field then
  begin
    Result := TAtlasYouTrackJson.FirstText(AField, 'name', 'presentation');
  end
  else if AKind = TAtlasIssueActivityKind.Link then
  begin
    Result := TAtlasYouTrackJson.FirstText(AField, 'presentation', 'name');
  end;
  Result := TAtlasYouTrackJson.Shorten(Result, TAtlasTrackerTextLimits.cName);
end;

/// <summary>Eintrag aus AItem des Servers AServer; False für andere Kategorien und ohne Werte.</summary>
function ActivityOf(AItem: TJSONObject; const AServer: string; out AActivity: TAtlasIssueActivity): Boolean;
var
  mField: TJSONObject;
  mFieldKind: TAtlasIssueFieldType;
  mMulti: Boolean;
begin
  AActivity := Default(TAtlasIssueActivity);
  Result := KindOfCategory(TJsonRead.Text(TJsonRead.Obj(AItem, 'category'), 'id'), AActivity.Kind);
  if not Result then
  begin
    Exit;
  end;
  mField := TJsonRead.Obj(AItem, 'field');
  mFieldKind := TAtlasYouTrackFieldsParse.KindOf(TJsonRead.Text(TJsonRead.Obj(TJsonRead.Obj(mField, 'customField'),
    'fieldType'), 'id'), '', mMulti);
  AActivity.Field := FieldName(mField, AActivity.Kind);
  AActivity.Time := TAtlasYouTrackJson.TimeOf(AItem, 'timestamp');
  AActivity.Author := TAtlasYouTrackPeople.UserOf(TJsonRead.Obj(AItem, 'author'), AServer);
  AActivity.Added := TextsOf(TJsonRead.Value(AItem, 'added'), mFieldKind, False);
  AActivity.Removed := TextsOf(TJsonRead.Value(AItem, 'removed'), mFieldKind,
    AActivity.Kind = TAtlasIssueActivityKind.Comment);
  Result := (Length(AActivity.Added) > 0) or (Length(AActivity.Removed) > 0);
end;

class function TAtlasYouTrackHistory.ParsePage(const AJson, AServer: string;
  out APage: TAtlasIssueActivityPage): Boolean;
var
  mRoot, mItem: TJSONObject;
  mActivity: TAtlasIssueActivity;
begin
  APage := Default(TAtlasIssueActivityPage);
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := TJsonRead.Items(mRoot, 'activities') <> nil;
    if TJsonRead.Flag(mRoot, 'hasAfter') then
    begin
      APage.Cursor := TJsonRead.Text(mRoot, 'afterCursor');
    end;
    for mItem in TJsonRead.Objects(mRoot, 'activities') do
    begin
      if ActivityOf(mItem, AServer, mActivity) then
      begin
        APage.Items := APage.Items + [mActivity];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasYouTrackHistory.Read(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
  out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
var
  mText: string;
begin
  APage := Default(TAtlasIssueActivityPage);
  Result := TAtlasYouTrackApi.Load(ACall, PageUrl(ACall.Target, AKey, ACursor), mText);
  if Result.Succeeded and not ParsePage(mText, ACall.Target.Server, APage) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, '');
  end;
end;

{ TAtlasYouTrackHistoryPart }

function TAtlasYouTrackHistoryPart.ReadHistory(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
  out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
begin
  Result := TAtlasYouTrackHistory.Read(ACall, AKey, ACursor, APage);
end;

end.
