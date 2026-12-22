/// <summary>Ein Lauf der Prüfung der Änderungen vor dem Commit (#2585): Dateiliste einmal, dann Datei für Datei in
/// Scheiben.</summary>
/// <remarks>
/// Host-Rolle Core: der Ablauf hinter atlas.server.checkChanges. Ein Lauf meldet für die gespeicherte Arbeitskopie
/// dieselben Befunde wie --check &lt;Wurzel&gt; --diff HEAD --include-uncommitted [--changed-lines], denn er benutzt
/// dieselben Teile: Einstellungen samt profile.cli und Baseline (Core.Linter.Settings, Core.Linter.Baseline),
/// Änderungen (Core.VersionControlChanges), Auswahl (TChangedFiles), Prüfung je Datei (Core.Linter.FileCheck) mit
/// denselben Regeln, Zeilenfilter (Core.Linter.Changes) und Begleitänderungen (TCoChange). Anders als dort wählt eine
/// geänderte Projekt- oder Konfigurationsdatei nicht alle Units (Widened nennt sie), und Texte des Editors gelten vor
/// der Platte (Core.ChangesCheck.Buffers).
///
/// Load bestimmt Änderungen, Dateiliste und Texte; Slice prüft daraus. Was sich danach ändert, sieht erst der nächste
/// Lauf, sonst passten geänderte Zeilen und Text nicht zusammen. Geprüft wird die ganze Arbeitskopie; Einstellungen,
/// Baseline und Pfade der Regeln gelten nach der atlas.json zum angegebenen Ordner, ohne eine nach der Wurzel. Nicht
/// threadsicher.</remarks>
unit Core.ChangesCheck.Run;

interface

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.Contract,
  Core.ChangesCheck.Buffers,
  Core.ChangesCheck.Files,
  Core.Linter.FileCheck,
  Core.Linter.Host,
  Core.VersionControlChanges;

type
  /// <summary>Was ein Lauf von außen braucht; die Shell setzt es zusammen.</summary>
  TChangesCheckServices = record
    /// <summary>Neuer Zugriff auf git und svn.</summary>
    Vcs: TFunc<TCoreVcsAccess>;
    /// <summary>Prüfung mit allen Regeln wie --check (TCoreLinterRules.CheckAll).</summary>
    Rules: TCoreLinterCheckText;
    /// <summary>Installierte Delphi-Versionen (BDS-Nummern).</summary>
    InstalledVersions: TFunc<TArray<string>>;
    /// <summary>Index und Projekt je Datei aus den Arbeitsbereichen; nil = ohne Index.</summary>
    Projects: TCheckProjectFunc;
    /// <summary>Offene Dokumente mit vollem Pfad.</summary>
    OpenTexts: TFunc<TArray<TChangesCheckText>>;
    /// <summary>Laden Projekte oder Index noch? Bis dahin schweigen Regeln.</summary>
    IndexPending: TFunc<Boolean>;
  end;

  /// <summary>Ein Lauf mit seiner Dateiliste.</summary>
  TChangesCheckRun = class
  private
    FServices: TChangesCheckServices;
    FId: string;
    FChangedLines: Boolean;
    FCheck: TLinterFileCheck;
    FSources: TPascalSourceFunc;
    FBuffers: TChangesBuffers;
    FVcs: THotspotVcsKind;
    FRoot: string;
    FWidened: TArray<string>;
    FFiles: TArray<TChangesRunFile>;
    /// <summary>Richtet die Prüfung für den Ordner AStart in der Arbeitskopie ARepoRoot ein.</summary>
    procedure PrepareCheck(const AStart, ARepoRoot: string);
    /// <summary>Bestimmt die Dateien des Laufs aus den geladenen Änderungen AVcs.</summary>
    procedure TakeFiles(AVcs: TVcsChanges; const ACancellation: IJsonRpcCancellationToken);
    /// <summary>Nimmt ausgeschlossene Dateien (exclude) aus der Prüfung.</summary>
    procedure DropExcluded;
    /// <summary>Fehlende Begleitänderungen (coChange) zu den geänderten Dateien AChanged.</summary>
    procedure TakeRelated(const AChanged: TArray<string>);
    /// <summary>Prüft AFile.</summary>
    function CheckOne(const AFile: TChangesRunFile): TChangesCheckFile;
  public
    /// <summary>Leerer Lauf mit neuer Kennung; Load füllt ihn.</summary>
    constructor Create(const AServices: TChangesCheckServices);
    destructor Destroy; override;
    /// <summary>Ermittelt Änderungen, Dateien und Texte zu ARequest. Ausnahme EVcsChanges ohne Arbeitskopie oder wenn
    /// git bzw. svn scheitert; ein Abbruch über ACancellation (nil = nie) kommt ebenfalls als Ausnahme.</summary>
    procedure Load(const ARequest: TChangesCheckRequest; const ACancellation: IJsonRpcCancellationToken);
    /// <summary>Prüft ab Datei AFrom, bis ABudgetMs um sind, mindestens eine Datei. Ein Abbruch über ACancellation
    /// (nil = nie) kommt zwischen den Dateien als Ausnahme; der Lauf bleibt benutzbar.</summary>
    function Slice(AFrom, ABudgetMs: Integer; const ACancellation: IJsonRpcCancellationToken): TChangesCheckAnswer;
    /// <summary>Kennung des Laufs.</summary>
    property Id: string read FId;
  end;

implementation

uses
  System.Math,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Common.Checks.Memory,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.History.CoChange,
  Core.CommandLine,
  Core.Linter.Baseline,
  Core.Linter.Changes,
  Core.Linter.Files,
  Core.Linter.Settings;

/// <summary>Ordner zu AFolder, das auch eine Datei sein darf.</summary>
function StartFolderOf(const AFolder: string): string;
begin
  Result := TPath.GetFullPath(AFolder);
  if not TDirectory.Exists(Result) then
  begin
    Result := ExtractFileDir(Result);
  end;
end;

{ TChangesCheckRun }

constructor TChangesCheckRun.Create(const AServices: TChangesCheckServices);
begin
  inherited Create;
  FServices := AServices;
  FId := TGUID.NewGuid.ToString.Substring(1, 36).ToLower;
end;

destructor TChangesCheckRun.Destroy;
begin
  FBuffers.Free;
  inherited Destroy;
end;

procedure TChangesCheckRun.Load(const ARequest: TChangesCheckRequest;
  const ACancellation: IJsonRpcCancellationToken);
var
  mStart: string;
  mAccess: TCoreVcsAccess;
  mVcs: TVcsChanges;
begin
  FChangedLines := ARequest.ChangedLines;
  mStart := StartFolderOf(ARequest.Folder);
  FCheck.Settings := TLinterSettings.Read(mStart);
  mAccess := FServices.Vcs();
  mVcs := TVcsChanges.Detect(mAccess, mStart, FCheck.Settings.VcsProvider, FCheck.Settings.VcsGitPath,
    FCheck.Settings.VcsSvnPath, FCheck.Settings.VcsTimeoutSeconds);
  try
    // SVN liest die Änderungen aus svn status (Vorgabebasis), Git vergleicht mit HEAD samt Index und neuen Dateien.
    mVcs.Load(mVcs.HeadRef, False, not mVcs.HasMergeBase, True, FChangedLines);
    FRoot := mVcs.RepoRoot;
    FVcs := THotspotVcsKind.Svn;
    if mVcs.HasMergeBase then
    begin
      FVcs := THotspotVcsKind.Git;
    end;
    PrepareCheck(mStart, FRoot);
    FreeAndNil(FBuffers);
    FBuffers := TChangesBuffers.Create(ARequest.Texts, FServices.OpenTexts());
    FCheck.ReadForm := FBuffers.Reader;
    FSources := TLinterFiles.SourcesOf(nil, nil, FBuffers.Reader);
    TakeFiles(mVcs, ACancellation);
  finally
    mVcs.Free;
  end;
end;

procedure TChangesCheckRun.PrepareCheck(const AStart, ARepoRoot: string);
var
  mOptions: TCommandLineOptions;
begin
  mOptions := Default(TCommandLineOptions);
  FCheck.RulesRoot := ARepoRoot;
  if TFile.Exists(TLinterSettings.ConfigFileOf(AStart)) then
  begin
    FCheck.RulesRoot := TLinterSettings.ConfigFolderOf(AStart);
  end;
  FCheck.Root := FCheck.RulesRoot;
  TFileEncodingDefaults.SetFolder(FCheck.Root, FCheck.Settings.DefaultEncoding);
  TLinterSettings.ApplyProfile(mOptions, FCheck.Settings);
  TLinterBaseline.Load(mOptions, TLinterBaseline.PathOf(mOptions, FCheck.Root), FCheck.Baseline);
  FCheck.Projects := FServices.Projects;
  FCheck.Memory := TCheckRunMemory.Create;
end;

procedure TChangesCheckRun.TakeFiles(AVcs: TVcsChanges; const ACancellation: IJsonRpcCancellationToken);
var
  mCandidates: TArray<string>;
  mTargetRoot: string;
  mTargetSources: TPascalSourceFunc;
  mFiles: TChangesFiles;
begin
  TChangesFiles.StopIfCancelled(ACancellation);
  // Wie --check mit der Wurzel als Ziel; die Quellen kommen hier auch aus dem Editor (FSources).
  mCandidates := TLinterFiles.Collect(FRoot, FCheck.Settings, FServices.InstalledVersions, mTargetRoot,
    mTargetSources);
  FCheck.TakeFiles(mCandidates);
  mFiles := TChangesFiles.Create(AVcs, FBuffers, FChangedLines);
  try
    FFiles := mFiles.Take(mCandidates, ACancellation);
    FWidened := mFiles.Widened;
    DropExcluded;
    TakeRelated(mFiles.Changed);
  finally
    mFiles.Free;
  end;
end;

procedure TChangesCheckRun.DropExcluded;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FFiles) do
  begin
    if FCheck.Settings.IsExcluded(FCheck.RulePathOf(FFiles[mIndex].FileName)) then
    begin
      FFiles[mIndex].Checked := False;
      FFiles[mIndex].Text := '';
    end;
  end;
end;

procedure TChangesCheckRun.TakeRelated(const AChanged: TArray<string>);
var
  mFile: TCheckedFile;
  mIndex: Integer;
begin
  for mFile in TCoChange.CheckedFiles(FCheck.Settings, FCheck.RulesRoot, AChanged) do
  begin
    for mIndex := 0 to High(FFiles) do
    begin
      if TChangesBuffers.KeyOf(FFiles[mIndex].FileName) = TChangesBuffers.KeyOf(mFile.FullPath) then
      begin
        FFiles[mIndex].Related := mFile.Findings;
      end;
    end;
  end;
end;

function TChangesCheckRun.CheckOne(const AFile: TChangesRunFile): TChangesCheckFile;
var
  mScopes: TFindingScopes;
  mMarks: TArray<TBaselineMark>;
begin
  Result := Default(TChangesCheckFile);
  Result.FileName := AFile.FileName;
  Result.Kind := AFile.Kind;
  Result.Checked := AFile.Checked or (AFile.Related <> nil);
  if AFile.Checked then
  begin
    Result.Findings := FCheck.Findings(FServices.Rules, AFile.FileName, AFile.Text, FSources(AFile.FileName), mScopes);
    Result.Findings := FCheck.NewFindings(FCheck.PathOf(AFile.FileName), AFile.Text, mScopes, Result.Findings, mMarks);
    if FChangedLines then
    begin
      Result.Findings := TLinterChanges.InLines(Result.Findings, AFile.Lines);
    end;
  end;
  // Wie bei --check ohne Baseline und Zeilenfilter: Der Befund gilt der Änderung, nicht einer Zeile.
  Result.Findings := Result.Findings + AFile.Related;
end;

function TChangesCheckRun.Slice(AFrom, ABudgetMs: Integer; const ACancellation: IJsonRpcCancellationToken):
  TChangesCheckAnswer;
var
  mWatch: TStopwatch;
begin
  Result := Default(TChangesCheckAnswer);
  Result.Run := FId;
  Result.Vcs := FVcs;
  Result.Root := FRoot;
  Result.Widened := FWidened;
  Result.Total := Length(FFiles);
  Result.From := Min(AFrom, Result.Total);
  Result.Next := Result.From;
  mWatch := TStopwatch.StartNew;
  while Result.Next < Result.Total do
  begin
    TChangesFiles.StopIfCancelled(ACancellation);
    Result.Files := Result.Files + [CheckOne(FFiles[Result.Next])];
    Inc(Result.Next);
    if mWatch.ElapsedMilliseconds >= ABudgetMs then
    begin
      Break;
    end;
  end;
end;

end.
