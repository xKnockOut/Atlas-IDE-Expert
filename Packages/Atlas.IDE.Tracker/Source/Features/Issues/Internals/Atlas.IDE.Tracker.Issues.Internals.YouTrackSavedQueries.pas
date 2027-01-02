/// <summary>Gespeicherte Suchen von YouTrack lesen (#2439).</summary>
/// <remarks>
/// GET &lt;url&gt;/api/savedQueries?fields=id,name,query,owner(login)&amp;$top=100
/// liefert alle Suchen, die der angemeldete Benutzer sieht, eigene und mit ihm
/// geteilte, in seiner Reihenfolge und nicht mehr als cMaxQueries auf einmal.
/// Deshalb liest Load weiter ($skip=n), bis eine Seite nicht voll ist: Eigene
/// Suchen können auf einer späteren stehen. Ob eine Suche dem Benutzer gehört,
/// sagt YouTrack nicht; das klärt GET &lt;url&gt;/api/users/me?fields=login.
/// Fehlt der Besitzer in der Antwort (gelöschter Benutzer), gilt die Suche als
/// geteilt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackSavedQueries;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries;

type
  /// <summary>Liest die gespeicherten Suchen eines YouTrack-Servers.</summary>
  TAtlasYouTrackSavedQueries = class
  public const
    /// <summary>So viele Suchen liefert der Server auf einmal.</summary>
    cMaxQueries = 100;
    /// <summary>Höchstens so viele Seiten je Verbindung.</summary>
    cMaxPages = 5;
  public
    /// <summary>Adresse der ersten Suchen; '' ohne Server.</summary>
    class function ListUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Liest die Antwort AText; AMe ist der Anmeldename. Einträge ohne Kennung oder Suchtext entfallen, die
    /// eigenen stehen vorn, je nach Name geordnet. False, wenn AText keine Liste ist.</summary>
    class function Parse(const AText, AMe: string; out AQueries: TArray<TAtlasSavedQuery>): Boolean; static;
    /// <summary>Siehe IAtlasTrackerSavedQueries.SavedQueries.</summary>
    class function Load(const ACall: TAtlasTrackerCall; out AQueries: TArray<TAtlasSavedQuery>;
      out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson;

const
  /// <summary>Felder je Suche.</summary>
  cFields = 'id,name,query,owner(login)';

/// <summary>Hat AQueries eine Suche mit der Kennung AId?</summary>
function HasQuery(const AQueries: TArray<TAtlasSavedQuery>; const AId: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := High(AQueries);
  while (mIndex >= 0) and (AQueries[mIndex].Id <> AId) do
  begin
    Dec(mIndex);
  end;
  Result := mIndex >= 0;
end;

/// <summary>Hängt die brauchbaren Suchen aus AText an AQueries, ohne schon vorhandene; ACount zählt alle Einträge.
/// AMe ist der Anmeldename. False, wenn AText keine Liste ist.</summary>
function AddPage(const AText, AMe: string; var AQueries: TArray<TAtlasSavedQuery>; out ACount: Integer): Boolean;
var
  mItems: TJSONArray;
  mValue: TJSONValue;
  mItem: TJSONObject;
  mQuery: TAtlasSavedQuery;
  mOwner: string;
begin
  ACount := 0;
  mItems := TJsonRead.ParseArray(AText);
  try
    Result := mItems <> nil;
    if not Result then
    begin
      Exit;
    end;
    ACount := mItems.Count;
    for mValue in mItems do
    begin
      mItem := TJsonRead.AsObject(mValue);
      if mItem = nil then
      begin
        Continue;
      end;
      mOwner := TJsonRead.TrimmedText(TJsonRead.Obj(mItem, 'owner'), 'login');
      mQuery := TAtlasSavedQuery.Create(TJsonRead.TrimmedText(mItem, 'id'),
        TAtlasYouTrackJson.Shorten(TJsonRead.Text(mItem, 'name'), TAtlasTrackerTextLimits.cName),
        TJsonRead.Text(mItem, 'query'), mOwner, (AMe <> '') and SameText(mOwner, AMe));
      if TAtlasYouTrackJson.ValidId(mQuery.Id) and (mQuery.Name <> '') and (mQuery.Query <> '') and
        not HasQuery(AQueries, mQuery.Id) then
      begin
        AQueries := AQueries + [mQuery];
      end;
    end;
  finally
    mItems.Free;
  end;
end;

/// <summary>Eigene zuerst, dann nach Name, bei gleichem Namen nach Kennung (Sort ist nicht stabil).</summary>
function CompareQueries(const ALeft, ARight: TAtlasSavedQuery): Integer;
begin
  Result := Ord(ARight.Mine) - Ord(ALeft.Mine);
  if Result = 0 then
  begin
    Result := AnsiCompareText(ALeft.Name, ARight.Name);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Id, ARight.Id);
  end;
end;

/// <summary>Ordnet AQueries nach CompareQueries.</summary>
procedure SortQueries(var AQueries: TArray<TAtlasSavedQuery>);
begin
  TArray.Sort<TAtlasSavedQuery>(AQueries, TComparer<TAtlasSavedQuery>.Construct(CompareQueries));
end;

{ TAtlasYouTrackSavedQueries }

class function TAtlasYouTrackSavedQueries.ListUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/savedQueries?fields=' + TTextUris.PercentEncode(cFields) + '&$top=' +
      IntToStr(cMaxQueries);
  end;
end;

class function TAtlasYouTrackSavedQueries.Parse(const AText, AMe: string;
  out AQueries: TArray<TAtlasSavedQuery>): Boolean;
var
  mCount: Integer;
begin
  AQueries := nil;
  Result := AddPage(AText, AMe, AQueries, mCount);
  SortQueries(AQueries);
end;

class function TAtlasYouTrackSavedQueries.Load(const ACall: TAtlasTrackerCall;
  out AQueries: TArray<TAtlasSavedQuery>; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mFound: TArray<TAtlasSavedQuery>;
  mUrl, mMe, mText: string;
  mPages, mCount: Integer;
  mAnswer: TAtlasTrackerWriteResult;
begin
  AQueries := nil;
  if (ACall.Transport = nil) or (ACall.Target.Server = '') then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  mWatch := TStopwatch.StartNew;
  mFound := nil;
  mMe := '';
  mPages := 0;
  mUrl := ListUrl(ACall.Target);
  repeat
    mAnswer := TAtlasYouTrackApi.Load(TAtlasYouTrackApi.Later(ACall, mWatch), mUrl, mText);
    AError := mAnswer.Error;
    if not mAnswer.Succeeded then
    begin
      Exit(False);
    end;
    if mPages = 0 then
    begin
      // Vor den Folgeseiten: Reicht die Zeit für sie nicht, ist das ein Fehler, ein fehlender Name wäre keiner.
      mMe := TAtlasYouTrackApi.OwnLogin(TAtlasYouTrackApi.Later(ACall, mWatch));
    end;
    if not AddPage(mText, mMe, mFound, mCount) then
    begin
      AError := TAtlasCiFetchError.Invalid;
      Exit(False);
    end;
    Inc(mPages);
    mUrl := ListUrl(ACall.Target) + '&$skip=' + IntToStr(mPages * cMaxQueries);
  until (mCount < cMaxQueries) or (mPages = cMaxPages);
  if mMe = '' then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
  SortQueries(mFound);
  AQueries := mFound;
  Result := True;
end;

end.
