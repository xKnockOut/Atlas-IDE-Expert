/// <summary>Ein Lauf der Prüfung der Änderungen vor dem Commit (#2585) in Scheiben: Dateiliste, dann Datei für
/// Datei.</summary>
/// <remarks>
/// Host-Rolle Core: der Ablauf hinter atlas.server.checkChanges. Ein Lauf meldet für die gespeicherte Arbeitskopie
/// dieselben Befunde wie --check &lt;Wurzel&gt; --diff HEAD --include-uncommitted [--changed-lines], denn er benutzt
/// dieselben Teile: Einstellungen samt profile.cli und Baseline (Core.Linter.Settings, Core.Linter.Baseline),
/// Änderungen (Core.VersionControlChanges), Auswahl (TChangedFiles), Prüfung je Datei (Core.Linter.FileCheck) mit
/// denselben Regeln, Zeilenfilter (Core.Linter.Changes) und Begleitänderungen (TCoChange). Anders als dort wählt eine
/// geänderte Projekt- oder Konfigurationsdatei nicht alle Units (Widened nennt sie), und Texte des Editors gelten vor
/// der Platte (Core.ChangesCheck.Buffers).
///
/// Ein Lauf ermittelt zuerst Änderungen, Dateiliste und Texte und prüft dann daraus, beides in Schritten: Slice führt
/// ihn fort, bis die Zeitgrenze erreicht ist. In einer großen Arbeitskopie dauert schon das Ermitteln länger als eine
/// Anfrage darf (Dateien auflisten, nach einer geänderten Include-Datei alle Units lesen); was eine Scheibe geschafft
/// hat, bleibt, auch wenn ein einzelner Schritt länger braucht als die Zeitgrenze. git und svn laufen dabei in einem
/// eigenen Thread (Core.ChangesCheck.Load), damit auch sie die Zeitgrenze einhalten. Was sich nach dem Ermitteln
/// ändert, sieht erst der nächste Lauf, sonst passten geänderte Zeilen und Text nicht zusammen. Geprüft wird die ganze
/// Arbeitskopie; Einstellungen, Baseline und Pfade der Regeln gelten nach der atlas.json zum angegebenen Ordner, ohne
/// eine nach der Wurzel. Nicht threadsicher.</remarks>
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
  Core.ChangesCheck.Load,
  Core.Linter.FileCheck,
  Core.Linter.Host,
  Core.VersionControlChanges,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Was ein Lauf von außen braucht; die Shell setzt es zusammen.</summary>
  TChangesCheckServices = record
    /// <summary>Neuer Zugriff auf git und svn, der mit dem Lauf endet.</summary>
    Vcs: TChangesCheckVcs;
    /// <summary>Prüfung mit allen Regeln wie --check (TCoreLinterRules.CheckAll).</summary>
    Rules: TCoreLinterCheckText;
    /// <summary>Installierte Delphi-Versionen (BDS-Nummern).</summary>
    InstalledVersions: TFunc<TArray<string>>;
    /// <summary>Index und Projekt je Datei aus den Arbeitsbereichen; nil = ohne Index.</summary>
    Projects: TCheckProjectFunc;
    /// <summary>Vorgabe-Kodierungen je Ordner; der Lauf trägt die des geprüften Ordners ein. Pflicht.</summary>
    Encodings: IFolderEncodings;
    /// <summary>Offene Dokumente mit vollem Pfad.</summary>
    OpenTexts: TFunc<TArray<TChangesCheckText>>;
    /// <summary>Laden Projekte oder Index noch? Bis dahin schweigen Regeln.</summary>
    IndexPending: TFunc<Boolean>;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was ein Lauf als Nächstes tut: Changes = Änderungen der Versionsverwaltung ermitteln, Sources =
  /// Quelltexte der Arbeitskopie auflisten, Packages = Packages und Programme lesen, Files = betroffene Dateien suchen
  /// und lesen, Check = prüfen.</summary>
  TChangesRunStage = (Changes, Sources, Packages, Files, Check);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Lauf mit seiner Dateiliste.</summary>
  TChangesCheckRun = class
  private
    FServices: TChangesCheckServices;
    FId: string;
    /// <summary>Anfrage, die den Lauf begonnen hat; Texts nur bis zu FBuffers.</summary>
    FRequest: TChangesCheckRequest;
    FStage: TChangesRunStage;
    /// <summary>Ermittelt die Änderungen im Hintergrund; nil davor und danach.</summary>
    FLoad: TChangesCheckLoad;
    /// <summary>Änderungen, Quelltexte und entstehende Dateiliste, nur bis FFiles feststeht.</summary>
    FChanges: TVcsChanges;
    FCandidates: TArray<string>;
    FSelection: TChangesFiles;
    FCheck: TLinterFileCheck;
    FSources: TPascalSourceFunc;
    FBuffers: TChangesBuffers;
    FVcs: THotspotVcsKind;
    FRoot: string;
    FWidened: TArray<string>;
    FFiles: TArray<TChangesRunFile>;
    /// <summary>Stelle der ersten Datei: Davor liegen die Scheiben, die nur ermittelt haben.</summary>
    FFirst: Integer;
    /// <summary>Tut den nächsten Schritt vor der Prüfung; auf git und svn wartet er höchstens AWaitMs, nie länger als
    /// cLoadWaitMs.</summary>
    procedure Prepare(AWaitMs: Int64; const ACancellation: IJsonRpcCancellationToken);
    /// <summary>Hält die Texte des Editors fest und beginnt, die Änderungen zu ermitteln.</summary>
    procedure StartLoading;
    /// <summary>Wartet höchstens AWaitMs und nie länger als cLoadWaitMs auf die Änderungen und übernimmt sie; False,
    /// solange sie fehlen.</summary>
    function LoadChanges(AWaitMs: Int64; const ACancellation: IJsonRpcCancellationToken): Boolean;
    /// <summary>Quelltexte der Arbeitskopie wie bei --check mit der Wurzel als Ziel.</summary>
    function Sources: TArray<string>;
    /// <summary>Richtet die Prüfung für den Ordner AStart in der Arbeitskopie ARepoRoot ein.</summary>
    procedure PrepareCheck(const AStart, ARepoRoot: string);
    /// <summary>Übernimmt die fertige Dateiliste.</summary>
    procedure TakeFiles;
    /// <summary>Nimmt ausgeschlossene Dateien (exclude) aus der Prüfung.</summary>
    procedure DropExcluded;
    /// <summary>Fehlende Begleitänderungen (coChange) zu den geänderten Dateien AChanged.</summary>
    procedure TakeRelated(const AChanged: TArray<string>);
    /// <summary>Prüft AFile.</summary>
    function CheckOne(const AFile: TChangesRunFile): TChangesCheckFile;
  public
    /// <summary>Lauf mit neuer Kennung für ARequest; alles Weitere tut Slice.</summary>
    constructor Create(const AServices: TChangesCheckServices; const ARequest: TChangesCheckRequest);
    destructor Destroy; override;
    /// <summary>Führt den Lauf ab der Stelle AFrom (0 oder Next der letzten Antwort) fort, bis ABudgetMs um sind,
    /// mindestens einen Schritt. Arbeiten git oder svn noch, endet die Scheibe früher und ohne Dateien.
    /// Ein Abbruch über ACancellation (nil = nie) kommt zwischen den Schritten als Ausnahme;
    /// der Lauf bleibt benutzbar. Nach jeder anderen Ausnahme nicht: EVcsChanges ohne Arbeitskopie oder wenn git bzw.
    /// svn scheitert.</summary>
    function Slice(AFrom, ABudgetMs: Integer; const ACancellation: IJsonRpcCancellationToken): TChangesCheckAnswer;
    /// <summary>Kennung des Laufs.</summary>
    property Id: string read FId;
  end;

implementation

uses
  System.Math,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Common.Configuration.Exclusions,
  Atlas.Common.Checks.Memory,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.History.CoChange,
  Core.CommandLine,
  Core.Linter.Baseline,
  Core.Linter.Changes,
  Core.Linter.Files,
  Core.Linter.Settings;

const
  /// <summary>So oft fragt eine Scheibe, die auf git oder svn wartet, nach dem Abbruch; so lange wartet sie auch ohne
  /// Zeit, damit ein ungeduldiger Aufrufer keinen Kern belegt.</summary>
  cPollMs = 25;
  /// <summary>So lange wartet eine Scheibe höchstens auf git oder svn, auch wenn sie mehr Zeit hat: Solange sie wartet,
  /// kommt keine andere Anfrage des Editors an die Reihe.</summary>
  cLoadWaitMs = 100;

/// <summary>Ordner zu AFolder, das auch eine Datei sein darf.</summary>
function StartFolderOf(const AFolder: string): string;
begin
  Result := TPath.GetFullPath(AFolder);
  if not TDirectory.Exists(Result) then
  begin
    Result := ExtractFileDir(Result);
  end;
end;

/// <summary>Ausnahme, wenn die Anfrage zu ACancellation (nil = nie) nicht mehr gilt.</summary>
procedure StopIfCancelled(const ACancellation: IJsonRpcCancellationToken);
begin
  if ACancellation <> nil then
  begin
    ACancellation.ThrowIfCancellationRequested;
  end;
end;

{ TChangesCheckRun }

constructor TChangesCheckRun.Create(const AServices: TChangesCheckServices; const ARequest: TChangesCheckRequest);
begin
  inherited Create;
  FServices := AServices;
  FRequest := ARequest;
  FId := TGUID.NewGuid.ToString.Substring(1, 36).ToLower;
end;

destructor TChangesCheckRun.Destroy;
begin
  FLoad.Free;
  FSelection.Free;
  FChanges.Free;
  FBuffers.Free;
  inherited Destroy;
end;

procedure TChangesCheckRun.Prepare(AWaitMs: Int64; const ACancellation: IJsonRpcCancellationToken);
begin
  case FStage of
    TChangesRunStage.Changes:
      begin
        if not LoadChanges(AWaitMs, ACancellation) then
        begin
          Exit;
        end;
      end;
    TChangesRunStage.Sources:
      FCandidates := Sources;
    TChangesRunStage.Packages:
      begin
        FCheck.TakeFiles(FCandidates, FServices.Encodings);
        FreeAndNil(FSelection);
        FSelection := TChangesFiles.Create(FChanges, FBuffers, FRequest.ChangedLines);
        FSelection.Start(FCandidates);
        FCandidates := nil;
      end;
    TChangesRunStage.Files:
      begin
        if FSelection.Step then
        begin
          Exit;
        end;
        TakeFiles;
      end;
    TChangesRunStage.Check:
      Exit;
  end;
  Inc(FStage);
end;

procedure TChangesCheckRun.StartLoading;
begin
  FCheck.Settings := TLinterSettings.Read(StartFolderOf(FRequest.Folder));
  // Jetzt, nicht erst nach git: Während es läuft, nimmt der Server schon die nächsten Änderungen am Text an.
  FreeAndNil(FBuffers);
  FBuffers := TChangesBuffers.Create(FRequest.Texts, FServices.OpenTexts(), FServices.Encodings);
  FLoad := TChangesCheckLoad.Create(FServices.Vcs, FCheck.Settings, StartFolderOf(FRequest.Folder),
    FRequest.ChangedLines);
  FRequest.Texts := nil;
end;

function TChangesCheckRun.LoadChanges(AWaitMs: Int64; const ACancellation: IJsonRpcCancellationToken): Boolean;
var
  mWatch: TStopwatch;
begin
  if FLoad = nil then
  begin
    StartLoading;
  end;
  mWatch := TStopwatch.StartNew;
  repeat
    Result := FLoad.WaitFor(cPollMs);
    if not Result then
    begin
      StopIfCancelled(ACancellation);
    end;
  until Result or (mWatch.ElapsedMilliseconds >= Min(AWaitMs, cLoadWaitMs));
  if not Result then
  begin
    Exit;
  end;
  FChanges := FLoad.Take;
  FreeAndNil(FLoad);
  FRoot := FChanges.RepoRoot;
  FVcs := THotspotVcsKind.Svn;
  if FChanges.HasMergeBase then
  begin
    FVcs := THotspotVcsKind.Git;
  end;
  PrepareCheck(StartFolderOf(FRequest.Folder), FRoot);
  FCheck.ReadForm := FBuffers.Reader();
  FSources := TLinterFiles.SourcesOf(nil, nil, FBuffers.Reader());
end;

function TChangesCheckRun.Sources: TArray<string>;
var
  mTargetRoot: string;
  mTargetSources: TPascalSourceFunc;
begin
  // Die Quellen kommen hier auch aus dem Editor (FSources), nicht nur von der Platte.
  Result := TLinterFiles.Collect(FRoot, FCheck.Settings, FServices.InstalledVersions, FServices.Encodings,
    mTargetRoot, mTargetSources);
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
  FServices.Encodings.SetFolder(FCheck.Root, FCheck.Settings.DefaultEncoding);
  TLinterSettings.ApplyProfile(mOptions, FCheck.Settings);
  TLinterBaseline.Load(mOptions, TLinterBaseline.PathOf(mOptions, FCheck.Root), FCheck.Baseline);
  FCheck.Projects := FServices.Projects;
  FCheck.Memory := TCheckRunMemory.Create;
end;

procedure TChangesCheckRun.TakeFiles;
begin
  FFiles := FSelection.Files;
  FWidened := FSelection.Widened;
  DropExcluded;
  TakeRelated(FSelection.Changed);
  FreeAndNil(FSelection);
  FreeAndNil(FChanges);
end;

procedure TChangesCheckRun.DropExcluded;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FFiles) do
  begin
    if TExclusions.Contains(FCheck.Settings.Exclude, FCheck.RulePathOf(FFiles[mIndex].FileName)) then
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
    if FRequest.ChangedLines then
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
  mIndex: Integer;
begin
  mWatch := TStopwatch.StartNew;
  while FStage <> TChangesRunStage.Check do
  begin
    StopIfCancelled(ACancellation);
    Prepare(ABudgetMs - mWatch.ElapsedMilliseconds, ACancellation);
    FFirst := AFrom;
    if (FLoad <> nil) or (mWatch.ElapsedMilliseconds >= ABudgetMs) then
    begin
      // git arbeitet noch, oder es ist keine Zeit mehr für eine Datei: Die Scheibe selbst zählt eins, damit der
      // Aufrufer sieht, dass es vorangeht.
      FFirst := AFrom + 1;
      Break;
    end;
  end;
  Result := Default(TChangesCheckAnswer);
  Result.Run := FId;
  Result.Vcs := FVcs;
  Result.Root := FRoot;
  Result.Widened := FWidened;
  Result.Total := Length(FFiles);
  Result.From := AFrom;
  Result.Next := AFrom + 1;
  if AFrom >= FFirst then
  begin
    mIndex := Min(AFrom - FFirst, Result.Total);
    Result.From := FFirst + mIndex;
    while mIndex < Result.Total do
    begin
      StopIfCancelled(ACancellation);
      Result.Files := Result.Files + [CheckOne(FFiles[mIndex])];
      Inc(mIndex);
      if mWatch.ElapsedMilliseconds >= ABudgetMs then
      begin
        Break;
      end;
    end;
    Result.Next := FFirst + mIndex;
  end;
  Result.Done := (FStage = TChangesRunStage.Check) and (Result.Next >= FFirst + Result.Total);
end;

end.
