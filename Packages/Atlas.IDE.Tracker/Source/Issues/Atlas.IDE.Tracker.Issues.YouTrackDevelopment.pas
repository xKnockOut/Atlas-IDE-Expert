/// <summary>Entwicklung eines YouTrack-Issues: verknüpfte Änderungen und Pull Requests.</summary>
/// <remarks>
/// Abruf für den Reiter „Entwicklung“ (#1269, #2456): GET &lt;url&gt;/api/issues/&lt;Kennung&gt;/vcsChanges mit den
/// Änderungen und Pull Requests, die die VCS-Anbindung von YouTrack dem Issue zugeordnet hat; $type trennt sie.
/// - Ohne Anbindung (404) ist die Liste leer, kein Fehler.
/// - Lehnt der Server ein Feld ab (400), folgt genau ein Versuch ohne die Felder, die nur ein Pull Request hat.
/// - Derselbe Pull Request aus zwei Anbindungen erscheint einmal; gleich ist er bei gleicher Adresse, sonst bei
///   gleicher interner Kennung. Die sichtbare Kennung („PR-12“) reicht nicht, zwei Repositorys können sie teilen.
/// - Zustand nur, wenn YouTrack ihn liefert, sonst Unknown. Eine CI-Ampel und Entwürfe kennt YouTrack nicht.
/// - Adressen stammen aus der Antwort und sind hier ungeprüft (TAtlasTrackerPullLinks).</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackDevelopment;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Entwicklung eines YouTrack-Issues: verknüpfte Änderungen und Pull Requests.</summary>
  TAtlasYouTrackDevelopment = class
  public const
    /// <summary>Felder für Änderungen und Pull Requests in einer Liste.</summary>
    cFields = '$type,id,version,text,date,author(login,fullName),title,url,idReadable,branch,state(id)';
    /// <summary>Rückfall bei Status 400: ohne die Felder, die nur ein Pull Request hat.</summary>
    cSafeFields = '$type,id,version,text,date,author(login,fullName)';
  public
    /// <summary>Adresse von …/vcsChanges mit AFields; '' bei ungültiger Kennung oder ohne Server.</summary>
    class function ChangesUrl(const ATarget: TAtlasTrackerTarget; const AKey, AFields: string): string; static;
    /// <summary>Siehe IAtlasTrackerProvider.Development; PullSource setzt der Anbieter.</summary>
    class function Load(const ACall: TAtlasTrackerCall; const AKey: string;
      out ADevelopment: TAtlasTrackerDevelopment; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.YouTrackApi,
  Atlas.IDE.Tracker.Issues.PullLinks;

type
  /// <summary>Pull Request mit der internen Kennung von YouTrack, zum Zusammenführen.</summary>
  TPullEntry = record
    /// <summary>Interne Kennung („127-28“); '' ohne.</summary>
    Id: string;
    /// <summary>Der Pull Request; Page noch ungeprüft.</summary>
    Pull: TAtlasTrackerPull;
  end;

const
  /// <summary>$type eines Pull Requests in der gemischten Liste.</summary>
  cPullType = 'PullRequest';

/// <summary>Erste Zeile eines Texts ohne Wagenrücklauf.</summary>
function FirstLine(const AText: string): string;
var
  mBreak: Integer;
begin
  Result := StringReplace(AText, #13, '', [rfReplaceAll]);
  mBreak := Pos(#10, Result);
  if mBreak > 0 then
  begin
    Result := Copy(Result, 1, mBreak - 1);
  end;
end;

/// <summary>Autor eines Eintrags: Anzeigename, sonst Anmeldename; '' bei unbekanntem Benutzer.</summary>
function PersonOf(AItem: TJSONObject): string;
begin
  Result := TAtlasYouTrackJson.FirstText(TJsonRead.Obj(AItem, 'author'), 'fullName', 'login');
end;

/// <summary>Eine VCS-Änderung; False ohne Version und Text.</summary>
function VcsChangeOf(AItem: TJSONObject; out AChange: TAtlasTrackerVcsChange): Boolean;
begin
  AChange := Default(TAtlasTrackerVcsChange);
  AChange.Version := TJsonRead.TrimmedText(AItem, 'version');
  AChange.Text := TAtlasYouTrackJson.Shorten(FirstLine(TJsonRead.Text(AItem, 'text')),
    TAtlasTrackerIssue.cMaxTitle);
  AChange.Date := TAtlasYouTrackJson.TimeOf(AItem, 'date');
  AChange.Author := PersonOf(AItem);
  Result := (AChange.Version <> '') or (AChange.Text <> '');
end;

/// <summary>Zustand aus {"id": …}; Unknown bei nil, fehlender und unbekannter Kennung.</summary>
function StateOf(AState: TJSONObject): TAtlasTrackerPullState;
begin
  case IndexText(TJsonRead.TrimmedText(AState, 'id'), ['OPEN', 'MERGED', 'DECLINED']) of
    0:
      Result := TAtlasTrackerPullState.Open;
    1:
      Result := TAtlasTrackerPullState.Merged;
    2:
      Result := TAtlasTrackerPullState.Closed;
  else
    Result := TAtlasTrackerPullState.Unknown;
  end;
end;

/// <summary>Ein Pull Request; False ohne Titel, Kennung und Adresse.</summary>
function PullOf(AItem: TJSONObject; out AEntry: TPullEntry): Boolean;
var
  mTitle: string;
begin
  AEntry := Default(TPullEntry);
  AEntry.Id := TJsonRead.TrimmedText(AItem, 'id');
  mTitle := TJsonRead.TrimmedText(AItem, 'title');
  if mTitle = '' then
  begin
    mTitle := FirstLine(TJsonRead.Text(AItem, 'text'));
  end;
  AEntry.Pull.Title := TAtlasYouTrackJson.Shorten(mTitle, TAtlasTrackerIssue.cMaxTitle);
  AEntry.Pull.Key := TAtlasYouTrackJson.Shorten(TJsonRead.Text(AItem, 'idReadable'), TAtlasTrackerTextLimits.cName);
  AEntry.Pull.Author := PersonOf(AItem);
  AEntry.Pull.Branch := TAtlasYouTrackJson.Shorten(TJsonRead.Text(AItem, 'branch'), TAtlasTrackerTextLimits.cTitle);
  AEntry.Pull.Page := TJsonRead.TrimmedText(AItem, 'url');
  AEntry.Pull.Number := TAtlasTrackerPullLinks.NumberOf(AEntry.Pull.Page);
  AEntry.Pull.Updated := TAtlasYouTrackJson.TimeOf(AItem, 'date');
  AEntry.Pull.State := StateOf(TJsonRead.Obj(AItem, 'state'));
  AEntry.Pull.Checks := TAtlasTrackerChecks.Unknown;
  Result := (AEntry.Pull.Title <> '') or (AEntry.Pull.Key <> '') or (AEntry.Pull.Page <> '');
end;

/// <summary>Vergleich „neueste zuerst“; bei gleicher Zeit nach Schlüssel, damit die Reihenfolge feststeht.</summary>
function ByTime(ALeft, ARight: TDateTime; const ALeftKey, ARightKey: string): Integer;
begin
  if ALeft > ARight then
  begin
    Result := -1;
  end
  else if ALeft < ARight then
  begin
    Result := 1;
  end
  else
  begin
    Result := CompareStr(ALeftKey, ARightKey);
  end;
end;

/// <summary>Reihenfolge der Änderungen.</summary>
function ChangeOrder: IComparer<TAtlasTrackerVcsChange>;
begin
  Result := TComparer<TAtlasTrackerVcsChange>.Construct(
    function(const ALeft, ARight: TAtlasTrackerVcsChange): Integer
    begin
      Result := ByTime(ALeft.Date, ARight.Date, ALeft.Version, ARight.Version);
    end);
end;

/// <summary>Reihenfolge der Pull Requests.</summary>
function PullOrder: IComparer<TAtlasTrackerPull>;
begin
  Result := TComparer<TAtlasTrackerPull>.Construct(
    function(const ALeft, ARight: TAtlasTrackerPull): Integer
    begin
      Result := ByTime(ALeft.Updated, ARight.Updated, TAtlasTrackerPullLinks.MergeKey(ALeft.Page) + ALeft.Key,
        TAtlasTrackerPullLinks.MergeKey(ARight.Page) + ARight.Key);
    end);
end;

/// <summary>Einträge aus …/vcsChanges, nach $type getrennt; False bei ungültigem JSON.</summary>
function ParseChanges(const AJson: string; out AChanges: TArray<TAtlasTrackerVcsChange>;
  AEntries: TList<TPullEntry>): Boolean;
var
  mArray: TJSONArray;
  mValue: TJSONValue;
  mItem: TJSONObject;
  mChange: TAtlasTrackerVcsChange;
  mEntry: TPullEntry;
  mChanges: TList<TAtlasTrackerVcsChange>;
begin
  AChanges := nil;
  mArray := TJsonRead.ParseArray(AJson);
  Result := mArray <> nil;
  if not Result then
  begin
    Exit;
  end;
  mChanges := TList<TAtlasTrackerVcsChange>.Create;
  try
    for mValue in mArray do
    begin
      mItem := TJsonRead.AsObject(mValue);
      if SameText(TJsonRead.Text(mItem, '$type'), cPullType) then
      begin
        if PullOf(mItem, mEntry) then
        begin
          AEntries.Add(mEntry);
        end;
      end
      else if VcsChangeOf(mItem, mChange) then
      begin
        mChanges.Add(mChange);
      end;
    end;
    mChanges.Sort(ChangeOrder());
    mChanges.Count := Min(mChanges.Count, TAtlasTrackerDevelopment.cMaxChanges);
    AChanges := mChanges.ToArray;
  finally
    mChanges.Free;
    mArray.Free;
  end;
end;

/// <summary>Sind ALeft und ARight derselbe Pull Request? Gleiche Adresse, sonst gleiche interne Kennung.</summary>
function SamePull(const ALeft, ARight: TPullEntry): Boolean;
var
  mKey: string;
begin
  mKey := TAtlasTrackerPullLinks.MergeKey(ALeft.Pull.Page);
  Result := ((mKey <> '') and (mKey = TAtlasTrackerPullLinks.MergeKey(ARight.Pull.Page))) or
    ((ALeft.Id <> '') and (ALeft.Id = ARight.Id));
end;

/// <summary>Stelle von AEntry in AEntries ab AFrom; -1 ohne.</summary>
function IndexOfPull(AEntries: TList<TPullEntry>; const AEntry: TPullEntry; AFrom: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := AFrom to AEntries.Count - 1 do
  begin
    if SamePull(AEntries[mIndex], AEntry) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

/// <summary>AText, wenn nicht leer, sonst AMore.</summary>
function Filled(const AText, AMore: string): string;
begin
  Result := AText;
  if Result = '' then
  begin
    Result := AMore;
  end;
end;

/// <summary>Leere Felder von ABase aus AMore füllen; die spätere Zeit gilt.</summary>
procedure Fill(var ABase: TAtlasTrackerPull; const AMore: TAtlasTrackerPull);
begin
  ABase.Title := Filled(ABase.Title, AMore.Title);
  ABase.Key := Filled(ABase.Key, AMore.Key);
  ABase.Author := Filled(ABase.Author, AMore.Author);
  ABase.Branch := Filled(ABase.Branch, AMore.Branch);
  ABase.Page := Filled(ABase.Page, AMore.Page);
  if ABase.Number = 0 then
  begin
    ABase.Number := AMore.Number;
  end;
  if ABase.State = TAtlasTrackerPullState.Unknown then
  begin
    ABase.State := AMore.State;
  end;
  if ABase.Updated < AMore.Updated then
  begin
    ABase.Updated := AMore.Updated;
  end;
end;

/// <summary>Pull Requests aus AEntries ohne Doppelte, neueste zuerst; der frühere Eintrag geht vor.</summary>
function Merged(AEntries: TList<TPullEntry>): TArray<TAtlasTrackerPull>;
var
  mEntry, mKnown: TPullEntry;
  mIndex: Integer;
  mUnique: TList<TPullEntry>;
  mPulls: TList<TAtlasTrackerPull>;
begin
  mUnique := TList<TPullEntry>.Create;
  mPulls := TList<TAtlasTrackerPull>.Create;
  try
    for mEntry in AEntries do
    begin
      mIndex := IndexOfPull(mUnique, mEntry, 0);
      if mIndex < 0 then
      begin
        mUnique.Add(mEntry);
      end
      else
      begin
        mKnown := mUnique[mIndex];
        Fill(mKnown.Pull, mEntry.Pull);
        mUnique[mIndex] := mKnown;
      end;
    end;
    for mEntry in mUnique do
    begin
      mPulls.Add(mEntry.Pull);
    end;
    mPulls.Sort(PullOrder());
    mPulls.Count := Min(mPulls.Count, TAtlasTrackerDevelopment.cMaxPulls);
    Result := mPulls.ToArray;
  finally
    mPulls.Free;
    mUnique.Free;
  end;
end;

/// <summary>Antwort von …/vcsChanges mit Status 200 oder 404; sonst False mit AError.</summary>
function GetChanges(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const AKey: string;
  out AStatus: Integer; out AText: string; out AError: TAtlasCiFetchError): Boolean;
var
  mUrl: string;
  mRest: Integer;
begin
  AStatus := 0;
  AText := '';
  AError := TAtlasCiFetchError.NotConfigured;
  Result := False;
  mUrl := TAtlasYouTrackDevelopment.ChangesUrl(ACall.Target, AKey, TAtlasYouTrackDevelopment.cFields);
  if (mUrl = '') or (ACall.Transport = nil) or
    not ACall.Transport.Get(mUrl, ACall.TimeoutMs, AStatus, AText, AError) then
  begin
    Exit;
  end;
  mRest := TAtlasYouTrackApi.Rest(AWatch, ACall.TimeoutMs);
  // „state“ ist beim Pull Request ein Objekt, bei der Änderung eine Zahl: Ob jeder Server beide in einer Liste
  // annimmt, sagt die Dokumentation nicht.
  if (AStatus = TAtlasHttpStatus.cBadRequest) and (mRest > 0) and
    not ACall.Transport.Get(TAtlasYouTrackDevelopment.ChangesUrl(ACall.Target, AKey,
    TAtlasYouTrackDevelopment.cSafeFields), mRest, AStatus, AText, AError) then
  begin
    Exit;
  end;
  Result := (AStatus = TAtlasHttpStatus.cOk) or (AStatus = TAtlasHttpStatus.cNotFound);
  AError := TAtlasCiFetchError.None;
  if not Result then
  begin
    AError := TAtlasYouTrackApi.ErrorOfStatus(AStatus);
  end;
end;

{ TAtlasYouTrackDevelopment }

class function TAtlasYouTrackDevelopment.ChangesUrl(const ATarget: TAtlasTrackerTarget;
  const AKey, AFields: string): string;
begin
  Result := '';
  if (ATarget.Server <> '') and TAtlasYouTrackJson.ValidKey(Trim(AKey)) then
  begin
    Result := ATarget.Url + '/api/issues/' + Trim(AKey) + '/vcsChanges?fields=' + TTextUris.PercentEncode(AFields) +
      '&$top=' + IntToStr(TAtlasTrackerDevelopment.cMaxChanges);
  end;
end;

class function TAtlasYouTrackDevelopment.Load(const ACall: TAtlasTrackerCall; const AKey: string;
  out ADevelopment: TAtlasTrackerDevelopment; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mStatus: Integer;
  mText: string;
  mEntries: TList<TPullEntry>;
begin
  ADevelopment := TAtlasTrackerDevelopment.Empty;
  mWatch := TStopwatch.StartNew;
  Result := GetChanges(ACall, mWatch, AKey, mStatus, mText, AError);
  // 404: Ohne VCS-Anbindung gibt es die Liste nicht, das ist kein Fehler.
  if not Result or (mStatus = TAtlasHttpStatus.cNotFound) then
  begin
    Exit;
  end;
  mEntries := TList<TPullEntry>.Create;
  try
    Result := ParseChanges(mText, ADevelopment.Changes, mEntries);
    if Result then
    begin
      ADevelopment.Pulls := Merged(mEntries);
    end
    else
    begin
      AError := TAtlasCiFetchError.Invalid;
    end;
  finally
    mEntries.Free;
  end;
end;

end.
