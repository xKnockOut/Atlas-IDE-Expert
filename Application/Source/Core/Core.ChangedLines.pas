/// <summary>Geänderte Zeilen der Quelltexte eines Arbeitsbereichs gegenüber einer Basis für
/// atlas/changedLines.</summary>
/// <remarks>
/// Host-Rolle Core: geänderte Zeilen der Quelltexte eines Arbeitsbereichs gegenüber einer Basis für den Serverbefehl
/// atlas/changedLines (#2405; dieselbe Basiswahl braucht „Nur neuer Code“, #2374). Wählt, wie TVcsChanges.Load
/// aufgerufen wird:
///   uncommitted   Arbeitsverzeichnis gegen den letzten Stand (Git: HEAD, SVN: BASE), neue Dateien eingeschlossen
///   branch        Abzweig vom Zweig Ref der Anfrage, sonst vom Hauptzweig (Git: Merge-Base): vcs.mainBranch der
///                 Teamdatei .atlas, sonst der aus vcs.projects, sonst main bzw. master, jeweils der von origin vor dem
///                 lokalen; die Antwort nennt ihn. SVN kennt keinen, dort gilt uncommitted und die Antwort sagt es
///                 (Substituted). Ist der Abzweig der letzte übertragene Stand selbst (Hauptzweig ausgecheckt, Zweig
///                 gemergt), sagt sie AtHead
///   days          Stand vor N Tagen (TVcsChanges.RefBefore), N von 1 bis 365
/// Bei branch und days zählt Nicht-Übertragenes mit, solange die Anfrage es nicht ausschließt.
/// Verglichen wird die Arbeitskopie der Datei der Anfrage: Eine Unit aus einem Submodul oder einem eigenen Repository
/// liegt oft unter dem Projektordner einer anderen. Nur eine Datei ohne Versionsverwaltung nimmt die des
/// Arbeitsbereichs. Die Pfade der Antwort beginnen mit der gefundenen Wurzel, damit sie zu denen des Aufrufers
/// passen.
/// Texte des Editors (RunWithEditor, für „Nur neuer Code“): git und svn vergleichen die Datei auf der Platte, die
/// Befunde stehen im Text des Editors. Für offene Dokumente mit ungespeichertem Text rechnet TCoreChangedState deshalb
/// die geänderten Zeilen selbst aus dem Text im verglichenen Stand. TCoreChangedMemory behält den geladenen Stand: Hat
/// sich seit der letzten Anfrage nur Text geändert (OnlyTexts), läuft git nur noch einmal für den Basistext einer neu
/// geänderten Datei.</remarks>
unit Core.ChangedLines;

interface

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.Configuration.Contract,
  Core.ChangedLines.Report,
  Core.ChangesCheck.Buffers,
  Core.VersionControlChanges;

type
  TCoreChangedQuery = record
    /// <summary>Datei der Anfrage: Ihre Arbeitskopie zählt; '' = die von WorkingDir.</summary>
    FileName: string;
    /// <summary>Ordner in der Arbeitskopie; dort laufen git bzw. svn.</summary>
    WorkingDir: string;
    Base: TChangedBase;
    /// <summary>Zweig, von dem bei Base = Branch abgezweigt wurde (#2053); '' = der Hauptzweig.</summary>
    Ref: string;
    /// <summary>Eingestellter Hauptzweig (vcs.projects); '' = main bzw. master.</summary>
    MainBranch: string;
    /// <summary>Tage bei Base = Days; außerhalb von 1 bis 365 wird begrenzt.</summary>
    Days: Integer;
    /// <summary>Nicht Übertragenes mitzählen (bei uncommitted immer).</summary>
    IncludeUncommitted: Boolean;
    /// <summary>vcs.provider; setzt der Lauf.</summary>
    Provider: string;
    /// <summary>Offene Dokumente mit dem Text des Editors statt dem der Platte vergleichen.</summary>
    OpenDocuments: Boolean;
    /// <summary>Seit der letzten Anfrage hat sich nur Text im Editor geändert: Der geladene Stand gilt noch.</summary>
    OnlyTexts: Boolean;
  end;

  /// <summary>Datei mit ungespeichertem Text und was die Versionsverwaltung im verglichenen Stand dazu hat.</summary>
  TCoreChangedBase = record
    FileName: string;
    /// <summary>Pfad unter der Wurzel der Arbeitskopie mit "/".</summary>
    Relative: string;
    /// <summary>Gibt es Text?</summary>
    Known: Boolean;
    /// <summary>Text im verglichenen Stand; '' ohne.</summary>
    Text: string;
    /// <summary>Ohne Text und als neu bekannt: Alle Zeilen sind neu.</summary>
    Added: Boolean;
  end;

  /// <summary>Geladene Änderungen einer Anfrage und die Basistexte der Dateien mit ungespeichertem Text. Nicht
  /// threadsicher; wer ihn aus TCoreChangedMemory nimmt, hat ihn für sich.</summary>
  TCoreChangedState = class
  private
    FChanges: TVcsChanges;
    FQuery: TCoreChangedQuery;
    /// <summary>Antwort für die gespeicherten Dateien.</summary>
    FSaved: TChangedLinesAnswer;
    /// <summary>Dateien, die einmal ungespeichert waren, in der Reihenfolge ihres Auftretens.</summary>
    FBases: TArray<TCoreChangedBase>;
    /// <summary>Gehört AFileName als Quelltext zu dieser Arbeitskopie, nicht zu einer darunter? ARelative: Pfad unter
    /// der Wurzel.</summary>
    function Covers(const AFileName: string; out ARelative: string): Boolean;
    /// <summary>Was die Versionsverwaltung zu AFileName (ARelative unter der Wurzel) im verglichenen Stand hat.
    /// </summary>
    function BaseOf(const AFileName, ARelative: string): TCoreChangedBase;
    /// <summary>Merkt sich AFileName mit Basistext, wenn die Datei zur Arbeitskopie gehört und noch fehlt.</summary>
    procedure Remember(const AFileName: string);
  public
    /// <summary>Lädt AChanges nach AQuery (ANow: Bezugspunkt für days) und übernimmt das Objekt.</summary>
    constructor Create(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery; ANow: TDateTime);
    destructor Destroy; override;
    /// <summary>Antwort, in der die Dateien mit ungespeichertem Text aus ABuffers nach diesem Text gerechnet sind. Eine
    /// Datei, die es einmal war, bleibt dabei: Inzwischen gespeichert, kennt der geladene Stand sie noch nicht so.
    /// </summary>
    function Answer(ABuffers: TChangesBuffers): TChangedLinesAnswer;
  end;

  /// <summary>Behält den zuletzt geladenen Stand zwischen zwei Anfragen; threadsicher.</summary>
  ICoreChangedMemory = interface
    ['{5D0F7C36-6E1B-4C83-9A57-C21E84B0D9F4}']
    /// <summary>Beginn einer Anfrage; die Nummer steigt mit jeder.</summary>
    function Start: Integer;
    /// <summary>Stand zum Schlüssel AKey herausnehmen, er gehört dann dem Aufrufer; nil ohne.</summary>
    function Take(const AKey: string): TCoreChangedState;
    /// <summary>AState zum Schlüssel AKey aus der Anfrage ANumber ablegen; er gehört dann dem Speicher. Liegt dort
    /// schon der einer späteren Anfrage, bleibt dieser.</summary>
    procedure Keep(ANumber: Integer; const AKey: string; AState: TCoreChangedState);
  end;

  /// <summary>Hält genau einen Stand.</summary>
  TCoreChangedMemory = class(TInterfacedObject, ICoreChangedMemory)
  private
    /// <summary>Schützt alle Felder darunter.</summary>
    FLock: TObject;
    FState: TCoreChangedState;
    FKey: string;
    /// <summary>Anfrage, aus der der abgelegte Stand kommt.</summary>
    FNumber: Integer;
    FLast: Integer;
  public
    /// <summary>Ohne Stand.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Start: Integer;
    /// <inheritdoc/>
    function Take(const AKey: string): TCoreChangedState;
    /// <inheritdoc/>
    procedure Keep(ANumber: Integer; const AKey: string; AState: TCoreChangedState);
  end;

  TCoreChangedLines = class
  public const
    /// <summary>Hauptzweig bei branch, wie die Vorgabe der betroffenen Tests, und sein älterer Name.</summary>
    cMainBranch = 'main';
    cOldMainBranch = 'master';
    cMinDays = 1;
    cMaxDays = 365;
  public
    /// <summary>Lädt die Änderungen aus AChanges (Load nach AQuery; ANow ist der Bezugspunkt für days) und fasst sie
    /// als Antwort zusammen.</summary>
    class function Determine(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery;
      ANow: TDateTime): TChangedLinesAnswer; static;
    /// <summary>Wurzel der Arbeitskopie von AFileName nach vcs.provider (AProvider); AWorkspaceDir ohne.</summary>
    class function WorkingDirOf(const AFileName, AWorkspaceDir, AProvider: string): string; static;
    /// <summary>Hauptzweig für AFileName aus der Teamdatei .atlas bzw. vcs.projects (AProjects), sonst der für
    /// AWorkingDir; '' ohne.</summary>
    class function MainBranchOf(const AProjects, AFileName, AWorkingDir: string): string; static;
    /// <summary>Wählt Git oder SVN für die Datei der Anfrage nach vcs.provider und ermittelt; EVcsChanges ohne
    /// Arbeitskopie oder bei Fehlern von git bzw. svn.</summary>
    class function Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AQuery: TCoreChangedQuery; ANow: TDateTime): TChangedLinesAnswer; static;
    /// <summary>Wie Run, nur gelten für offene Dokumente die Texte AOpen. AMemory behält den geladenen Stand für die
    /// nächste Anfrage mit OnlyTexts; darf nil sein.</summary>
    class function RunWithEditor(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AQuery: TCoreChangedQuery; const AOpen: TArray<TChangesCheckText>; const AMemory: ICoreChangedMemory;
      ANow: TDateTime): TChangedLinesAnswer; static;
  end;

implementation

uses
  System.Math,
  Atlas.Common.History.ChangedFiles,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Detection,
  Atlas.Text.Locked,
  Atlas.Text.PathKeys,
  Core.VcsProjects;

/// <summary>Zweig, mit dem AQuery bei branch vergleicht: der verlangte, sonst der erste vorhandene Hauptzweig. Gibt es
/// keinen, der erste Name; git nennt dann den Grund.</summary>
function BranchOf(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery): string;
var
  mNames: TArray<string>;
begin
  Result := AQuery.Ref;
  if Result <> '' then
  begin
    Exit;
  end;
  mNames := [TCoreChangedLines.cMainBranch, TCoreChangedLines.cOldMainBranch];
  if AQuery.MainBranch <> '' then
  begin
    mNames := TArray<string>.Create(AQuery.MainBranch) + mNames;
  end;
  Result := AChanges.ExistingBranch(mNames);
  if Result = '' then
  begin
    Result := mNames[0];
  end;
end;

/// <summary>AQuery mit Arbeitskopie, Hauptzweig und Anbieter nach ASettings.</summary>
function Located(const AQuery: TCoreChangedQuery; const ASettings: TServerSettings): TCoreChangedQuery;
begin
  Result := AQuery;
  Result.Provider := ASettings.VcsProvider;
  Result.WorkingDir := TCoreChangedLines.WorkingDirOf(AQuery.FileName, AQuery.WorkingDir, ASettings.VcsProvider);
  Result.MainBranch := TCoreChangedLines.MainBranchOf(ASettings.VcsProjects, AQuery.FileName, Result.WorkingDir);
end;

/// <summary>Zugang zur Arbeitskopie von AQuery (Located) nach ASettings; gehört dem Aufrufer.</summary>
function ChangesFor(const AAccess: TCoreVcsAccess; const AQuery: TCoreChangedQuery;
  const ASettings: TServerSettings): TVcsChanges;
begin
  Result := TVcsChanges.Detect(AAccess, AQuery.WorkingDir, ASettings.VcsProvider, ASettings.VcsGitPath,
    ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
end;

/// <summary>Alles, wovon der geladene Stand zu AQuery (Located) und ASettings abhängt.</summary>
function KeyOf(const AQuery: TCoreChangedQuery; const ASettings: TServerSettings): string;
begin
  Result := string.Join('|', TArray<string>.Create(AQuery.WorkingDir, TChangedLinesReport.BaseName(AQuery.Base),
    AQuery.Ref, AQuery.MainBranch, IntToStr(AQuery.Days), BoolToStr(AQuery.IncludeUncommitted, True), AQuery.Provider,
    ASettings.VcsGitPath, ASettings.VcsSvnPath));
end;

/// <summary>Platz des Pfads ARelative in AFiles; -1 ohne.</summary>
function IndexOfPath(const AFiles: TArray<TChangedLines>; const ARelative: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AFiles) do
  begin
    if TPathKeys.Same(AFiles[mIndex].Path, ARelative) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

{ TCoreChangedState }

constructor TCoreChangedState.Create(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery; ANow: TDateTime);
begin
  inherited Create;
  FChanges := AChanges;
  FQuery := AQuery;
  FSaved := TCoreChangedLines.Determine(FChanges, FQuery, ANow);
end;

destructor TCoreChangedState.Destroy;
begin
  FChanges.Free;
  inherited Destroy;
end;

function TCoreChangedState.Covers(const AFileName: string; out ARelative: string): Boolean;
begin
  Result := TChangedLinesReport.IsSource(AFileName) and
    TAtlasVcsDetection.RelativePath(FChanges.RepoRoot, AFileName, ARelative) and
    TPathKeys.Same(TCoreChangedLines.WorkingDirOf(AFileName, FQuery.WorkingDir, FQuery.Provider), FQuery.WorkingDir);
end;

function TCoreChangedState.BaseOf(const AFileName, ARelative: string): TCoreChangedBase;
var
  mItem, mFound: TChangedFile;
begin
  mFound := Default(TChangedFile);
  for mItem in FChanges.Items do
  begin
    if TPathKeys.Same(mItem.Path, AFileName) then
    begin
      mFound := mItem;
    end;
  end;
  Result := Default(TCoreChangedBase);
  Result.FileName := AFileName;
  Result.Relative := ARelative;
  // Umbenannt: der alte Name. Auch neue fragen: Zu einer Kopie (svn copy) kennt SVN den Text unter dem neuen.
  Result.Known := ((mFound.OldPath <> '') and FChanges.BaseText(mFound.OldPath, Result.Text)) or
    FChanges.BaseText(AFileName, Result.Text);
  Result.Added := not Result.Known and (mFound.Path <> '') and (mFound.Kind = TChangedFileKind.Added);
end;

procedure TCoreChangedState.Remember(const AFileName: string);
var
  mBase: TCoreChangedBase;
  mRelative: string;
begin
  if not Covers(AFileName, mRelative) then
  begin
    Exit;
  end;
  for mBase in FBases do
  begin
    if TPathKeys.Same(mBase.Relative, mRelative) then
    begin
      Exit;
    end;
  end;
  FBases := FBases + [BaseOf(AFileName, mRelative)];
end;

function TCoreChangedState.Answer(ABuffers: TChangesBuffers): TChangedLinesAnswer;
var
  mFileName, mText: string;
  mBase: TCoreChangedBase;
  mLines: TChangedLines;
  mIndex: Integer;
begin
  Result := FSaved;
  // Ohne nicht Übertragenes zählt auch nicht Gespeichertes nicht.
  if not (FQuery.IncludeUncommitted or (FSaved.Base = TChangedBase.Uncommitted)) then
  begin
    Exit;
  end;
  // Eigene Kopie der Liste: Der geladene Stand bleibt unverändert.
  Result.Files := Copy(FSaved.Files);
  for mFileName in ABuffers.Unsaved do
  begin
    Remember(mFileName);
  end;
  for mBase in FBases do
  begin
    // Kennt die Versionsverwaltung die Datei nicht (ignoriert), bleibt es bei ihrer Auskunft.
    if not (mBase.Known or mBase.Added) or not ABuffers.Read(mBase.FileName, mText) then
    begin
      Continue;
    end;
    mLines := TChangedFiles.WholeFile(mBase.Relative);
    if mBase.Known then
    begin
      mLines := TChangedFiles.LinesBetween(mBase.Relative, mBase.Text, mText);
    end;
    mIndex := IndexOfPath(Result.Files, mBase.Relative);
    if mIndex >= 0 then
    begin
      Result.Files[mIndex] := mLines;
    end
    else if mLines.Spans <> nil then
    begin
      Result.Files := Result.Files + [mLines];
    end;
  end;
end;

{ TCoreChangedMemory }

constructor TCoreChangedMemory.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
end;

destructor TCoreChangedMemory.Destroy;
begin
  FState.Free;
  FLock.Free;
  inherited Destroy;
end;

function TCoreChangedMemory.Start: Integer;
begin
  System.TMonitor.Enter(FLock);
  try
    Inc(FLast);
    Result := FLast;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCoreChangedMemory.Take(const AKey: string): TCoreChangedState;
begin
  Result := nil;
  System.TMonitor.Enter(FLock);
  try
    if FKey = AKey then
    begin
      Result := FState;
      FState := nil;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreChangedMemory.Keep(ANumber: Integer; const AKey: string; AState: TCoreChangedState);
var
  mDropped: TCoreChangedState;
begin
  mDropped := AState;
  System.TMonitor.Enter(FLock);
  try
    // Eine überholte Anfrage kann nach der neueren fertig werden.
    if ANumber > FNumber then
    begin
      mDropped := FState;
      FState := AState;
      FKey := AKey;
      FNumber := ANumber;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  mDropped.Free;
end;

{ TCoreChangedLines }

class function TCoreChangedLines.Determine(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery;
  ANow: TDateTime): TChangedLinesAnswer;
var
  mBase: TChangedBase;
begin
  Result := Default(TChangedLinesAnswer);
  Result.Vcs := AChanges.Name;
  mBase := AQuery.Base;
  if (mBase = TChangedBase.Branch) and not AChanges.HasMergeBase then
  begin
    mBase := TChangedBase.Uncommitted;
    Result.Substituted := True;
  end;
  Result.Base := mBase;
  case mBase of
    TChangedBase.Uncommitted:
      begin
        // SVN liest die geänderten Dateien aus svn status (Vorgabebasis), Git vergleicht mit HEAD.
        Result.Ref := AChanges.HeadRef;
        AChanges.Load(AChanges.WorkingRef, False, not AChanges.HasMergeBase, True, True);
      end;
    TChangedBase.Branch:
      begin
        Result.Ref := BranchOf(AChanges, AQuery);
        AChanges.Load(Result.Ref, True, False, AQuery.IncludeUncommitted, True);
        Result.AtHead := AChanges.BaseIsHead;
      end;
    TChangedBase.Days:
      begin
        Result.Days := EnsureRange(AQuery.Days, cMinDays, cMaxDays);
        Result.Ref := AChanges.RefBefore(Result.Days, ANow);
        AChanges.Load(Result.Ref, False, False, AQuery.IncludeUncommitted, True);
      end;
  end;
  Result.RepoRoot := AChanges.RepoRoot;
  Result.Files := TChangedLinesReport.Sources(AChanges.Lines);
end;

class function TCoreChangedLines.WorkingDirOf(const AFileName, AWorkspaceDir, AProvider: string): string;
var
  mFolder: string;
  mCopy: TAtlasVcsWorkingCopy;
begin
  Result := AWorkspaceDir;
  mFolder := ExtractFileDir(AFileName);
  if (mFolder = '') or not DirectoryExists(mFolder) then
  begin
    Exit;
  end;
  mCopy := TAtlasVcsDetection.Find(mFolder, AtlasVcsProviderOf(AProvider));
  if mCopy.Kind <> TAtlasVcsKind.None then
  begin
    Result := mCopy.Root;
  end;
end;

class function TCoreChangedLines.MainBranchOf(const AProjects, AFileName, AWorkingDir: string): string;
begin
  Result := TCoreVcsProjects.MainBranchFor(AProjects, ExtractFileDir(AFileName));
  if Result = '' then
  begin
    Result := TCoreVcsProjects.MainBranchFor(AProjects, AWorkingDir);
  end;
end;

class function TCoreChangedLines.Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AQuery: TCoreChangedQuery; ANow: TDateTime): TChangedLinesAnswer;
var
  mQuery: TCoreChangedQuery;
  mChanges: TVcsChanges;
begin
  mQuery := Located(AQuery, ASettings);
  mChanges := ChangesFor(AAccess, mQuery, ASettings);
  try
    Result := Determine(mChanges, mQuery, ANow);
  finally
    mChanges.Free;
  end;
end;

class function TCoreChangedLines.RunWithEditor(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AQuery: TCoreChangedQuery; const AOpen: TArray<TChangesCheckText>; const AMemory: ICoreChangedMemory;
  ANow: TDateTime): TChangedLinesAnswer;
var
  mQuery: TCoreChangedQuery;
  mKey: string;
  mNumber: Integer;
  mState: TCoreChangedState;
  mBuffers: TChangesBuffers;
begin
  mQuery := Located(AQuery, ASettings);
  mKey := KeyOf(mQuery, ASettings);
  mNumber := 0;
  mState := nil;
  if AMemory <> nil then
  begin
    mNumber := AMemory.Start;
    if mQuery.OnlyTexts then
    begin
      mState := AMemory.Take(mKey);
    end;
  end;
  if mState = nil then
  begin
    mState := TCoreChangedState.Create(ChangesFor(AAccess, mQuery, ASettings), mQuery, ANow);
  end;
  try
    mBuffers := TChangesBuffers.Create(nil, AOpen, AAccess.Encodings);
    try
      Result := mState.Answer(mBuffers);
    finally
      mBuffers.Free;
    end;
    if AMemory <> nil then
    begin
      AMemory.Keep(mNumber, mKey, mState);
      mState := nil;
    end;
  finally
    mState.Free;
  end;
end;

end.
