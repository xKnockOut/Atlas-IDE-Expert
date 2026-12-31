/// <summary>Zwischenspeicher der Pull Requests je Commit, im Speicher und im Atlas-Datenordner (#2588).</summary>
/// <remarks>
/// Je Commit eine Datei &lt;Ordner&gt;\&lt;TrackerId&gt;\commits\&lt;sha&gt;.json neben den Issues der Vorschau.
/// - Fertig ist ein Commit, wenn er in einem Pull Request steckt, keiner davon
///   mehr offen ist und die verknüpften Issues bekannt sind. Fertige fragt
///   Atlas nie wieder.
/// - Ohne Pull Request ist er nie fertig, denn auch ein alter Commit kann noch
///   in einen kommen (spät übertragener Branch). Nur die Abstände wachsen mit
///   seinem Alter: ein Tag, eine Woche, ein Monat.
/// - Kennt GitHub den Commit nicht (noch nicht übertragen), ruht nur er
///   cPauseMinutes lang, bei jedem anderen Fehler (Netz, Token, Grenze der
///   API) das ganze Repository. Beides steht nur im Speicher.
/// Nur im Hauptthread; Prune fasst nur Dateien an und darf im Hintergrund
/// laufen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CommitPullCache;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Pull Requests je Commit mit der Entscheidung, wann erneut gefragt wird.</summary>
  TAtlasCommitPullCache = class
  public const
    /// <summary>Fassung der Dateien; andere gelten nicht.</summary>
    cVersion = 1;
    /// <summary>Höchstens so viele Commits im Speicher.</summary>
    cMaxMemory = 300;
    /// <summary>So viele Minuten ruht die Abfrage nach einem Fehler.</summary>
    cPauseMinutes = 10;
    /// <summary>So viele Tage gilt ein offener Pull Request oder einer mit unbekannten verknüpften Issues, und
    /// „keiner“ zu einem jungen Commit.</summary>
    cRecheckDays = 1;
    /// <summary>So viele Tage gilt „keiner“ zu einem Commit, der bei der Abfrage älter war als diese Zahl.</summary>
    cRecheckWeek = 7;
    /// <summary>So viele Tage gilt „keiner“ zu einem Commit, der bei der Abfrage älter war als diese Zahl.</summary>
    cRecheckMonth = 30;
    /// <summary>So viele Tage bleiben die Dateien liegen.</summary>
    cMaxAgeDays = 180;
  private type
    /// <summary>Stand eines Commits.</summary>
    TEntry = record
      /// <summary>Pull Requests zum Commit.</summary>
      Pulls: TArray<TAtlasCommitPull>;
      /// <summary>Zeit der Abfrage (UTC).</summary>
      Asked: TDateTime;
      /// <summary>Nach so vielen Tagen wieder fragen; 0 = nie, der Stand ändert sich nicht mehr.</summary>
      WaitDays: Integer;
    end;
  private
    FFolder: string;
    /// <summary>Dateizugriff.</summary>
    FFiles: IAtlasTrackerFiles;
    FEntries: TDictionary<string, TEntry>;
    FPauses: TDictionary<string, TDateTime>;
    /// <summary>Stand zu ACommit aus dem Speicher, sonst von der Platte; False ohne.</summary>
    function Find(const ATarget: TAtlasTrackerTarget; const ACommit: string; out AEntry: TEntry): Boolean;
    /// <summary>Ruht AKey (Repository oder Commit) noch?</summary>
    function Paused(const AKey: string; ANow: TDateTime): Boolean;
  public
    /// <summary>AFolder: Ordner auf der Platte; '' = nur im Speicher. AFiles: Dateizugriff.</summary>
    constructor Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
    destructor Destroy; override;
    /// <summary>Bekannte Pull Requests zu ACommit; True auch bei „keine“.</summary>
    function Get(const ATarget: TAtlasTrackerTarget; const ACommit: string;
      out APulls: TArray<TAtlasCommitPull>): Boolean;
    /// <summary>Soll ACommit jetzt (ANow in UTC) abgefragt werden?</summary>
    function Due(const ATarget: TAtlasTrackerTarget; const ACommit: string; ANow: TDateTime): Boolean;
    /// <summary>Antwort zu ACommit merken, im Speicher und auf der Platte; ADate: Zeit des Commits (UTC), 0 =
    /// unbekannt.</summary>
    procedure Put(const ATarget: TAtlasTrackerTarget; const ACommit: string; ADate, ANow: TDateTime;
      const APulls: TArray<TAtlasCommitPull>);
    /// <summary>Abfrage zu ACommit gescheitert: Commit bzw. Repository ruhen lassen.</summary>
    procedure Failed(const ATarget: TAtlasTrackerTarget; const ACommit: string; AError: TAtlasCiFetchError;
      ANow: TDateTime);
    /// <summary>Dateien unter AFolder löschen, die älter als cMaxAgeDays sind.</summary>
    class procedure Prune(const AFiles: IAtlasTrackerFiles; const AFolder: string; ANow: TDateTime); static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.Text.Json;

const
  cCommitsFolder = 'commits';
  cJsonSuffix = '.json';
  cMinutesPerDay = 24 * 60;
  cStateNames: array[TAtlasTrackerPullState] of string = ('unknown', 'open', 'draft', 'merged', 'closed');

/// <summary>Schlüssel von ACommit im Speicher; ohne ACommit der des Repositorys.</summary>
function KeyOf(const ATarget: TAtlasTrackerTarget; const ACommit: string): string;
begin
  Result := TAtlasTrackerIssueCache.TrackerId(ATarget) + '|' + LowerCase(ACommit);
end;

/// <summary>Datei zu ACommit unter AFolder; '' ohne Ordner oder ohne gültigen Hash.</summary>
function FileOf(const AFolder: string; const ATarget: TAtlasTrackerTarget; const ACommit: string): string;
begin
  Result := '';
  if (AFolder = '') or not TAtlasGitHubApi.SafeSha(ACommit) then
  begin
    Exit;
  end;
  Result := TAtlasTrackerFiles.Join(AFolder, TAtlasTrackerIssueCache.TrackerId(ATarget));
  Result := TAtlasTrackerFiles.Join(TAtlasTrackerFiles.Join(Result, cCommitsFolder), LowerCase(ACommit) + cJsonSuffix);
end;

/// <summary>Tage, die „kein Pull Request“ zu einem Commit von ADate gilt (Abfrage zu ANow).</summary>
function WaitWithoutPull(ADate, ANow: TDateTime): Integer;
begin
  Result := TAtlasCommitPullCache.cRecheckDays;
  if ADate <= 0 then
  begin
    Exit;
  end;
  if ANow - ADate > TAtlasCommitPullCache.cRecheckMonth then
  begin
    Result := TAtlasCommitPullCache.cRecheckMonth;
  end
  else if ANow - ADate > TAtlasCommitPullCache.cRecheckWeek then
  begin
    Result := TAtlasCommitPullCache.cRecheckWeek;
  end;
end;

/// <summary>Tage, die der Stand APulls zu einem Commit von ADate gilt (Abfrage zu ANow); 0 = für immer.</summary>
function WaitFor(const APulls: TArray<TAtlasCommitPull>; ADate, ANow: TDateTime): Integer;
var
  mPull: TAtlasCommitPull;
begin
  if Length(APulls) = 0 then
  begin
    Exit(WaitWithoutPull(ADate, ANow));
  end;
  Result := 0;
  for mPull in APulls do
  begin
    if mPull.LinkedUnknown or
      (mPull.State in [TAtlasTrackerPullState.Unknown, TAtlasTrackerPullState.Open, TAtlasTrackerPullState.Draft]) then
    begin
      Result := TAtlasCommitPullCache.cRecheckDays;
    end;
  end;
end;

/// <summary>Pull Requests APulls als JSON-Liste; der Aufrufer besitzt sie.</summary>
function PullsJson(const APulls: TArray<TAtlasCommitPull>): TJSONArray;
var
  mPull: TAtlasCommitPull;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mPull in APulls do
  begin
    mItem := TJSONObject.Create;
    TJsonBuild.AddNumber(mItem, 'number', mPull.Number);
    TJsonBuild.AddText(mItem, 'title', mPull.Title);
    TJsonBuild.AddText(mItem, 'state', cStateNames[mPull.State]);
    TJsonBuild.AddText(mItem, 'body', mPull.Body);
    mItem.AddPair('linked', TJsonBuild.Strings(mPull.Linked));
    Result.AddElement(mItem);
  end;
end;

/// <summary>Pull Requests aus dem Feld "pulls" von ARoot; False bei unlesbarem Zustand oder ohne Nummer.</summary>
function ReadPulls(ARoot: TJSONObject; out APulls: TArray<TAtlasCommitPull>): Boolean;
var
  mItems: TArray<TJSONObject>;
  mIndex, mState: Integer;
begin
  mItems := TJsonRead.Objects(ARoot, 'pulls');
  SetLength(APulls, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    APulls[mIndex].Number := TJsonRead.Int(mItems[mIndex], 'number');
    APulls[mIndex].Title := TJsonRead.Text(mItems[mIndex], 'title');
    APulls[mIndex].Body := TJsonRead.Text(mItems[mIndex], 'body');
    APulls[mIndex].Linked := TJsonRead.Strings(mItems[mIndex], 'linked');
    mState := IndexStr(TJsonRead.Text(mItems[mIndex], 'state'), cStateNames);
    if (APulls[mIndex].Number <= 0) or (mState < 0) then
    begin
      APulls := nil;
      Exit(False);
    end;
    APulls[mIndex].State := TAtlasTrackerPullState(mState);
  end;
  Result := True;
end;

{ TAtlasCommitPullCache }

constructor TAtlasCommitPullCache.Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FFiles := AFiles;
  FFolder := AFolder;
  FEntries := TDictionary<string, TEntry>.Create;
  FPauses := TDictionary<string, TDateTime>.Create;
end;

destructor TAtlasCommitPullCache.Destroy;
begin
  FPauses.Free;
  FEntries.Free;
  inherited;
end;

function TAtlasCommitPullCache.Find(const ATarget: TAtlasTrackerTarget; const ACommit: string;
  out AEntry: TEntry): Boolean;
var
  mFile, mText: string;
  mRoot: TJSONObject;
begin
  if FEntries.TryGetValue(KeyOf(ATarget, ACommit), AEntry) then
  begin
    Exit(True);
  end;
  AEntry := Default(TEntry);
  mFile := FileOf(FFolder, ATarget, ACommit);
  if (mFile = '') or not FFiles.ReadText(mFile, mText) then
  begin
    Exit(False);
  end;
  mRoot := TJsonRead.ParseObjectOrEmpty(mText);
  try
    AEntry.Asked := TJsonRead.IsoTime(mRoot, 'asked', True);
    AEntry.WaitDays := TJsonRead.Int(mRoot, 'waitDays');
    Result := (TJsonRead.Int(mRoot, 'version') = cVersion) and (AEntry.Asked > 0) and ReadPulls(mRoot, AEntry.Pulls);
  finally
    mRoot.Free;
  end;
  if Result then
  begin
    FEntries.AddOrSetValue(KeyOf(ATarget, ACommit), AEntry);
  end;
end;

function TAtlasCommitPullCache.Paused(const AKey: string; ANow: TDateTime): Boolean;
var
  mSince: TDateTime;
begin
  Result := FPauses.TryGetValue(AKey, mSince);
  if Result and (Abs(ANow - mSince) * cMinutesPerDay >= cPauseMinutes) then
  begin
    FPauses.Remove(AKey);
    Result := False;
  end;
end;

function TAtlasCommitPullCache.Get(const ATarget: TAtlasTrackerTarget; const ACommit: string;
  out APulls: TArray<TAtlasCommitPull>): Boolean;
var
  mEntry: TEntry;
begin
  Result := Find(ATarget, ACommit, mEntry);
  APulls := mEntry.Pulls;
end;

function TAtlasCommitPullCache.Due(const ATarget: TAtlasTrackerTarget; const ACommit: string;
  ANow: TDateTime): Boolean;
var
  mEntry: TEntry;
begin
  if Paused(KeyOf(ATarget, ''), ANow) or Paused(KeyOf(ATarget, ACommit), ANow) then
  begin
    Exit(False);
  end;
  Result := not Find(ATarget, ACommit, mEntry) or
    (mEntry.WaitDays > 0) and (Abs(ANow - mEntry.Asked) >= mEntry.WaitDays);
end;

procedure TAtlasCommitPullCache.Put(const ATarget: TAtlasTrackerTarget; const ACommit: string; ADate,
  ANow: TDateTime; const APulls: TArray<TAtlasCommitPull>);
var
  mEntry: TEntry;
  mFile: string;
  mRoot: TJSONObject;
begin
  mEntry.Pulls := APulls;
  mEntry.Asked := ANow;
  mEntry.WaitDays := WaitFor(APulls, ADate, ANow);
  // Voll: von vorn anfangen, die Dateien haben alles.
  if FEntries.Count >= cMaxMemory then
  begin
    FEntries.Clear;
  end;
  FEntries.AddOrSetValue(KeyOf(ATarget, ACommit), mEntry);
  mFile := FileOf(FFolder, ATarget, ACommit);
  if mFile = '' then
  begin
    Exit;
  end;
  mRoot := TJSONObject.Create;
  TJsonBuild.AddNumber(mRoot, 'version', cVersion);
  TJsonBuild.AddText(mRoot, 'asked', TJsonBuild.IsoTime(ANow));
  TJsonBuild.AddNumber(mRoot, 'waitDays', mEntry.WaitDays);
  mRoot.AddPair('pulls', PullsJson(APulls));
  // Nicht schreibbar: Der Stand gilt dann nur bis zum Ende der IDE.
  FFiles.WriteText(mFile, TJsonBuild.TextAndFree(mRoot));
end;

procedure TAtlasCommitPullCache.Failed(const ATarget: TAtlasTrackerTarget; const ACommit: string;
  AError: TAtlasCiFetchError; ANow: TDateTime);
begin
  if AError = TAtlasCiFetchError.Invalid then
  begin
    FPauses.AddOrSetValue(KeyOf(ATarget, ACommit), ANow);
  end
  else
  begin
    FPauses.AddOrSetValue(KeyOf(ATarget, ''), ANow);
  end;
end;

class procedure TAtlasCommitPullCache.Prune(const AFiles: IAtlasTrackerFiles; const AFolder: string; ANow: TDateTime);
var
  mFiles: IAtlasTrackerFiles;
  mTracker, mFile: string;
begin
  mFiles := AFiles;
  if (AFolder = '') or not mFiles.FolderExists(AFolder) then
  begin
    Exit;
  end;
  for mTracker in mFiles.Folders(AFolder) do
  begin
    for mFile in mFiles.Files(TAtlasTrackerFiles.Join(mTracker, cCommitsFolder), '*' + cJsonSuffix) do
    begin
      if ANow - mFiles.WriteTime(mFile) > cMaxAgeDays then
      begin
        mFiles.DeleteFile(mFile);
      end;
    end;
  end;
end;

end.
