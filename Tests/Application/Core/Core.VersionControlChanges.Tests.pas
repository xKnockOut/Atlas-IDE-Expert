unit Core.VersionControlChanges.Tests;

// Tests für geänderte Dateien und Zeilen aus Git (#157) und SVN (#276) nach
// vcs.provider (#571) (#415): Detect mit Ordnern, die .git bzw. .svn enthalten,
// und Load mit nachgestelltem Prozess, der feste git- bzw. svn-Ausgaben liefert.
// Es läuft nie ein echtes git oder svn.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools;

type
  [TestFixture]
  TCoreVcsChangesTests = class
  private
    FFolder: string;
    /// <summary>Echter Fund von git und svn vor dem Test; TearDown stellt ihn nach Preset wieder her.</summary>
    FFound: array[TAtlasVcsKind] of TAtlasVcsToolLocation;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DetectOffRaises;
    [Test]
    procedure DetectFindsGitInParentFolder;
    [Test]
    procedure DetectAcceptsGitFile;
    [Test]
    procedure DetectPrefersGitInSameFolder;
    [Test]
    procedure DetectNearestWorkingCopyWins;
    [Test]
    procedure DetectProviderRestrictsKind;
    [Test]
    procedure DetectWithoutWorkingCopyRaises;
    [Test]
    procedure DetectSvnWithoutSvnRaises;
    [Test]
    procedure GitComparesWithHead;
    [Test]
    procedure GitUsesMergeBase;
    /// <summary>Der Abzweig ist der letzte Commit selbst, wenn der Zweig nichts Eigenes hat (#2053).</summary>
    [Test]
    procedure GitKnowsWhenTheBaseIsHead;
    [Test]
    procedure GitWithUncommittedAndLines;
    /// <summary>Ist der Unterschied für einen Aufruf zu groß, kommt er je Datei: umbenannte mit beiden Namen, gelöschte
    /// nicht, und eine Datei, die allein zu groß ist, gilt als vollständig geändert.</summary>
    [Test]
    procedure GitReadsHugeDiffsFileByFile;
    [Test]
    procedure GitWithoutRepositoryRaises;
    [Test]
    procedure GitFailingCommandRaises;
    /// <summary>Lässt sich git nicht starten (nicht installiert), kommt der Grund als EVcsChanges, wie bei jedem
    /// anderen Fehlschlag.</summary>
    [Test]
    procedure GitThatCannotStartRaises;
    /// <summary>Läuft git länger als das Zeitlimit, wird es beendet und Load scheitert mit dem Namen der Einstellung.
    /// </summary>
    [Test]
    procedure GitBeyondTheTimeLimitIsStopped;
    /// <summary>Beendet der Server den Lauf, bleibt es beim Abbruch.</summary>
    [Test]
    procedure CancelledGitStaysCancelled;
    /// <summary>Will niemand mehr die Antwort, startet git nicht mehr.</summary>
    [Test]
    procedure UnwantedChangesStartNothingMore;
    /// <summary>Je Name zuerst der Zweig von origin, dann der lokale; nur vorhandene.</summary>
    [Test]
    procedure GitFindsTheFirstExistingBranch;
    [Test]
    procedure GitWithoutMergeBaseRaises;
    [Test]
    procedure SvnComparesWithRevision;
    [Test]
    procedure SvnUsesDetectedPath;
    /// <summary>svn, das nicht startet oder länger läuft als das Zeitlimit, kommt mit dem Grund als EVcsChanges;
    /// beendet der Server den Lauf, bleibt es beim Abbruch.</summary>
    [Test]
    procedure SvnWithoutResultNamesTheReason;
    [Test]
    procedure FindProgramKeepsUnknownName;
    /// <summary>#2405: Basis „letzte N Tage“.</summary>
    [Test]
    procedure GitRefBeforeNamesTheCommitOfThatDay;
    [Test]
    procedure GitRefBeforeFallsBackToTheEmptyTree;
    /// <summary>In einem Repository mit SHA-256 kennt git den leeren Baum nur unter seinem SHA-256-Hash.</summary>
    [Test]
    procedure EmptyTreeFollowsTheHashFormat;
    [Test]
    procedure SvnRefBeforeIsADateRevision;
    /// <summary>Alle Änderungen mit vollem Pfad und Art, auch gelöschte, umbenannte mit altem Pfad (#2585).</summary>
    [Test]
    procedure GitNamesEveryChange;
    /// <summary>Wie bei Git aus "svn status": nicht versionierte Dateien sind neu, fehlende gelöscht (#2585).</summary>
    [Test]
    procedure SvnNamesEveryChange;
    /// <summary>Warum es keine Änderungen gibt, ohne die Meldung zu zerlegen (#2585).</summary>
    [Test]
    procedure FailuresNameTheirReason;
    /// <summary>Der Basistext kommt als UTF-8 und ohne BOM, sonst wären Zeilen mit Umlauten und die erste Zeile immer
    /// geändert (#2585).</summary>
    [Test]
    procedure BaseTextIsUtf8WithoutBom;
    [Test]
    procedure MissingBaseTextIsNoError;
    /// <summary>Die Vorversion bleibt lesbar, wenn die Anfrage, die die Änderungen geladen hat, beendet ist; nur neue
    /// Aufrufe von Load enden mit dem Abbruch.</summary>
    [Test]
    procedure BaseTextOutlivesTheRequest;
    /// <summary>Über eine Verknüpfung geöffnet: git nennt den Ort dahinter, der Editor kennt die Dateien unter dem
    /// angegebenen Pfad (#2585).</summary>
    [Test]
    procedure GitRootKeepsTheGivenPath;
    /// <summary>Liegt die Wurzel wirklich woanders (core.worktree, Verknüpfung in ein anderes Repository), gilt die von
    /// git.</summary>
    [Test]
    procedure GitRootElsewhereStays;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Common.Process.Contract,
  Atlas.Common.History.ChangedFiles,
  Atlas.VersionControl.Repository.TestSupport,
  Core.GitCall,
  Core.VersionControlChanges,
  Shell.Composition.Platform;

type
  /// <summary>git (IAtlasVcsRunner) und svn (IProcessRunner) mit festen Antworten je Argumentliste (ohne Programm
  /// und ohne die festen Optionen von git, durch Leerzeichen getrennt); unbekannte Aufrufe enden mit 0 ohne
  /// Ausgabe.</summary>
  TFakeProcess = class(TInterfacedObject, IProcessRunner, IAtlasVcsRunner)
  private
    FOutputs: TDictionary<string, TArray<string>>;
    FExitCodes: TDictionary<string, Integer>;
    FCalls: TList<string>;
    FWorkingDirs: TList<string>;
    FExecutables: TList<string>;
    /// <summary>Ende jedes Laufs von git; Ok = nach den Antworten.</summary>
    FOutcome: TAtlasVcsOutcome;
    /// <summary>Argumente, bei denen git zu viel ausgibt.</summary>
    FTooLarge: TArray<string>;
    /// <summary>Merkt sich den Aufruf.</summary>
    procedure Note(const AExecutable, AArguments, AWorkingDir: string);
    /// <summary>Exit-Code und Ausgabezeilen zu AArguments.</summary>
    function AnswerTo(const AArguments: string; out AOutput: TArray<string>): Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Answer(const AArguments: string; const AOutput: TArray<string>);
    procedure Fail(const AArguments: string; AExitCode: Integer);
    /// <summary>Jeder Lauf von git endet mit AOutcome.</summary>
    procedure EndWith(AOutcome: TAtlasVcsOutcome);
    /// <summary>git gibt bei den Argumenten AArguments mehr aus, als der Prozessläufer annimmt.</summary>
    procedure TooLargeAt(const AArguments: string);
    /// <summary>svn.</summary>
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer; overload;
    /// <summary>git; prüft, dass die festen Optionen davorstehen.</summary>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult; overload;
    procedure Cancel;
    /// <summary>"git rev-parse --show-toplevel" usw.; Programm ohne Pfad und .exe, git ohne feste Optionen.</summary>
    property Calls: TList<string> read FCalls;
    property WorkingDirs: TList<string> read FWorkingDirs;
    /// <summary>Programm genau wie übergeben, mit Pfad.</summary>
    property Executables: TList<string> read FExecutables;
  end;

  /// <summary>Art der Ausnahme, mit der ein Lauf scheitert.</summary>
  EProcessErrorClass = class of EProcessError;

  /// <summary>svn, das kein Ergebnis liefert: Der Lauf scheitert sofort oder endet erst mit Cancel.</summary>
  TStuckProcess = class(TInterfacedObject, IProcessRunner)
  private
    /// <summary>Ausnahme jedes Laufs; nil = der Lauf wartet auf Cancel.</summary>
    FError: EProcessErrorClass;
    /// <summary>Gesetzt durch Cancel.</summary>
    FCancelled: TEvent;
  public
    /// <summary>Scheitert mit AError; nil = wartet auf Cancel.</summary>
    constructor Create(AError: EProcessErrorClass);
    /// <summary>Gibt das Ereignis frei.</summary>
    destructor Destroy; override;
    /// <summary>Löst die Ausnahme aus, ohne sie nach Cancel (höchstens 30 s) EProcessCancelled.</summary>
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    /// <summary>Beendet Run.</summary>
    procedure Cancel;
  end;

{ TStuckProcess }

constructor TStuckProcess.Create(AError: EProcessErrorClass);
begin
  inherited Create;
  FError := AError;
  FCancelled := TEvent.Create(nil, True, False, '');
end;

destructor TStuckProcess.Destroy;
begin
  FCancelled.Free;
  inherited Destroy;
end;

function TStuckProcess.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
const
  cPatienceMs = 30000;
begin
  Result := 0;
  if FError <> nil then
  begin
    raise FError.Create('svn startet nicht');
  end;
  if FCancelled.WaitFor(cPatienceMs) = wrSignaled then
  begin
    raise EProcessCancelled.Create('abgebrochen');
  end;
end;

procedure TStuckProcess.Cancel;
begin
  FCancelled.SetEvent;
end;

{ TFakeProcess }

constructor TFakeProcess.Create;
begin
  inherited Create;
  FOutputs := TDictionary<string, TArray<string>>.Create;
  FExitCodes := TDictionary<string, Integer>.Create;
  FCalls := TList<string>.Create;
  FWorkingDirs := TList<string>.Create;
  FExecutables := TList<string>.Create;
  FOutcome := TAtlasVcsOutcome.Ok;
end;

destructor TFakeProcess.Destroy;
begin
  FExecutables.Free;
  FWorkingDirs.Free;
  FCalls.Free;
  FExitCodes.Free;
  FOutputs.Free;
  inherited;
end;

procedure TFakeProcess.Answer(const AArguments: string; const AOutput: TArray<string>);
begin
  FOutputs.AddOrSetValue(AArguments, AOutput);
end;

procedure TFakeProcess.Fail(const AArguments: string; AExitCode: Integer);
begin
  FExitCodes.AddOrSetValue(AArguments, AExitCode);
end;

procedure TFakeProcess.EndWith(AOutcome: TAtlasVcsOutcome);
begin
  FOutcome := AOutcome;
end;

procedure TFakeProcess.TooLargeAt(const AArguments: string);
begin
  FTooLarge := FTooLarge + [AArguments];
end;

procedure TFakeProcess.Note(const AExecutable, AArguments, AWorkingDir: string);
begin
  FCalls.Add(ChangeFileExt(ExtractFileName(AExecutable), '') + ' ' + AArguments);
  FWorkingDirs.Add(AWorkingDir);
  FExecutables.Add(AExecutable);
end;

function TFakeProcess.AnswerTo(const AArguments: string; out AOutput: TArray<string>): Integer;
begin
  Result := 0;
  if FExitCodes.ContainsKey(AArguments) then
  begin
    Result := FExitCodes[AArguments];
  end;
  AOutput := nil;
  if FOutputs.ContainsKey(AArguments) then
  begin
    AOutput := FOutputs[AArguments];
  end;
end;

function TFakeProcess.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
var
  mArguments, mLine: string;
  mOutput: TArray<string>;
begin
  mArguments := string.Join(' ', ARequest.Arguments);
  Note(ARequest.Executable, mArguments, ARequest.WorkingDir);
  Result := AnswerTo(mArguments, mOutput);
  for mLine in mOutput do
  begin
    AOnLine(mLine);
  end;
end;

function TFakeProcess.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mArguments, mFixed: string;
  mOutput: TArray<string>;
  mExitCode: Integer;
begin
  mFixed := string.Join(' ', TGitCalls.FixedOptions) + ' ';
  mArguments := string.Join(' ', AArguments);
  Assert.IsTrue(mArguments.StartsWith(mFixed), mArguments);
  mArguments := mArguments.Substring(Length(mFixed));
  Note(AExecutable, mArguments, AWorkingDir);
  if FOutcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit(TAtlasVcsRunResult.Make(FOutcome, -1, nil));
  end;
  if IndexStr(mArguments, FTooLarge) >= 0 then
  begin
    Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Failed, -1, nil);
    Result.OutputTooLarge := True;
    Exit;
  end;
  mExitCode := AnswerTo(mArguments, mOutput);
  Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, mExitCode, nil);
  if mExitCode <> 0 then
  begin
    Result.ErrorText := string.Join(#10, mOutput);
  end
  else if mOutput <> nil then
  begin
    Result.Output := TEncoding.UTF8.GetBytes(string.Join(#10, mOutput) + #10);
  end;
end;

procedure TFakeProcess.Cancel;
begin
end;

const
  /// <summary>„git diff“, dessen Ausgabe TDiffReader liest, bis zum Bereich.</summary>
  cPatch = 'diff --no-ext-diff --no-color --src-prefix=a/ --dst-prefix=b/ -U0 -M ';

/// <summary>Als Funktionsergebnis: nie ein frisches Objekt an einen const-Interface-Parameter.</summary>
function NoProcess: IProcessRunner;
begin
  Result := TFakeProcess.Create;
end;

/// <summary>Zugriff wie im Server, aber mit AProcess für git und svn.</summary>
function AccessOf(const AProcess: IProcessRunner): TCoreVcsAccess;
begin
  Result := TShellPlatformAdapters.VcsAccess(nil);
  Result.Process := AProcess;
  Result.Runner := AProcess as IAtlasVcsRunner;
end;

/// <summary>Git mit AProcess in AWorkingDir für die Arbeitskopie ARoot, git aus PATH.</summary>
function GitChanges(const AProcess: IProcessRunner; const AWorkingDir, ARoot: string): TGitChanges;
var
  mWorkingCopy: TAtlasVcsWorkingCopy;
begin
  mWorkingCopy.Kind := TAtlasVcsKind.Git;
  mWorkingCopy.Root := ARoot;
  Result := TGitChanges.Create(AccessOf(AProcess), AWorkingDir, mWorkingCopy, '', 60000);
end;

/// <summary>Meldung von EVcsChanges aus Detect; '' ohne Ausnahme.</summary>
function DetectError(const AFolder, AProvider: string): string;
var
  mChanges: TVcsChanges;
begin
  Result := '';
  try
    mChanges := TVcsChanges.Detect(AccessOf(NoProcess), AFolder, AProvider);
    mChanges.Free;
  except
    on E: EVcsChanges do
      Result := E.Message;
  end;
end;

/// <summary>Name der erkannten Versionsverwaltung ("Git", "SVN") und ihre Klasse; '' bei Ausnahme.</summary>
function DetectedName(const AFolder, AProvider: string): string;
var
  mChanges: TVcsChanges;
begin
  Result := '';
  try
    mChanges := TVcsChanges.Detect(AccessOf(NoProcess), AFolder, AProvider);
    try
      Result := mChanges.Name + ':' + mChanges.ClassName;
    finally
      mChanges.Free;
    end;
  except
    on E: EVcsChanges do
      Result := '';
  end;
end;

/// <summary>Meldung von EVcsChanges aus Load; '' ohne Ausnahme.</summary>
function LoadError(const AChanges: TVcsChanges; const ARef: string; AMergeBase: Boolean): string;
begin
  Result := '';
  try
    AChanges.Load(ARef, AMergeBase, False, False, False);
  except
    on E: EVcsChanges do
      Result := E.Message;
  end;
end;

function InFolder(const ARoot, ARelative: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ARoot) + StringReplace(ARelative, '/', PathDelim, [rfReplaceAll]);
end;

{ TCoreVcsChangesTests }

procedure TCoreVcsChangesTests.Setup;
var
  mKind: TAtlasVcsKind;
begin
  for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
  begin
    FFound[mKind] := TAtlasVcsTools.Where(mKind);
  end;
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-ShellVcs-' + IntToStr(Random(MaxInt)));
  ForceDirectories(TPath.Combine(FFolder, 'Sub'));
end;

procedure TCoreVcsChangesTests.TearDown;
var
  mKind: TAtlasVcsKind;
begin
  // Den echten Fund zurück statt Forget: Sonst legte ihn der nächste Test, der git oder svn sucht, neu an.
  for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
  begin
    TAtlasVcsTools.Remember(mKind, FFound[mKind]);
    FFound[mKind] := TAtlasVcsToolLocation.Empty;
  end;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  // Der Leckmonitor misst den Saldo von Setup und TearDown.
  FFolder := '';
end;

procedure TCoreVcsChangesTests.DetectOffRaises;
begin
  ForceDirectories(TPath.Combine(FFolder, '.git'));
  Assert.AreEqual('Versionsverwaltung abgeschaltet (vcs.provider = off)', DetectError(FFolder, 'off'));
end;

procedure TCoreVcsChangesTests.DetectFindsGitInParentFolder;
var
  mChanges: TVcsChanges;
begin
  ForceDirectories(TPath.Combine(FFolder, '.git'));
  Assert.AreEqual('Git:TGitChanges', DetectedName(TPath.Combine(FFolder, 'Sub'), 'auto'));
  Assert.AreEqual('Git:TGitChanges', DetectedName(TPath.Combine(FFolder, 'Sub'), 'git'));
  // Ohne vcs.provider wie auto.
  mChanges := TVcsChanges.Detect(AccessOf(NoProcess), TPath.Combine(FFolder, 'Sub'));
  try
    Assert.IsTrue(mChanges is TGitChanges);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.DetectAcceptsGitFile;
begin
  // In Worktrees und Submodulen ist .git eine Datei.
  TFile.WriteAllText(TPath.Combine(FFolder, '.git'), 'gitdir: ../haupt/.git/worktrees/x');
  Assert.AreEqual('Git:TGitChanges', DetectedName(TPath.Combine(FFolder, 'Sub'), 'auto'));
end;

procedure TCoreVcsChangesTests.DetectPrefersGitInSameFolder;
begin
  TAtlasVcsTools.Preset(TAtlasVcsKind.Svn, TPath.Combine(FFolder, 'svn.exe'));
  ForceDirectories(TPath.Combine(FFolder, '.git'));
  ForceDirectories(TPath.Combine(FFolder, '.svn'));
  Assert.AreEqual('Git:TGitChanges', DetectedName(FFolder, 'auto'));
end;

procedure TCoreVcsChangesTests.DetectNearestWorkingCopyWins;
begin
  TAtlasVcsTools.Preset(TAtlasVcsKind.Svn, TPath.Combine(FFolder, 'svn.exe'));
  ForceDirectories(TPath.Combine(FFolder, '.git'));
  ForceDirectories(TPath.Combine(FFolder, TPath.Combine('Sub', '.svn')));
  Assert.AreEqual('SVN:TSvnChanges', DetectedName(TPath.Combine(FFolder, 'Sub'), 'auto'));
  Assert.AreEqual('Git:TGitChanges', DetectedName(FFolder, 'auto'));
end;

procedure TCoreVcsChangesTests.DetectProviderRestrictsKind;
begin
  TAtlasVcsTools.Preset(TAtlasVcsKind.Svn, TPath.Combine(FFolder, 'svn.exe'));
  ForceDirectories(TPath.Combine(FFolder, '.svn'));
  ForceDirectories(TPath.Combine(FFolder, TPath.Combine('Sub', '.git')));
  // Mit vcs.provider = svn zählt die nähere Git-Arbeitskopie nicht.
  Assert.AreEqual('SVN:TSvnChanges', DetectedName(TPath.Combine(FFolder, 'Sub'), 'svn'));
  Assert.AreEqual('Git:TGitChanges', DetectedName(TPath.Combine(FFolder, 'Sub'), 'git'));
  // .svn als Datei zählt nicht.
  TDirectory.Delete(TPath.Combine(FFolder, '.svn'), True);
  TFile.WriteAllText(TPath.Combine(FFolder, '.svn'), 'keine Arbeitskopie');
  Assert.Contains(DetectError(TPath.Combine(FFolder, 'Sub'), 'svn'), 'vcs.provider = svn');
end;

procedure TCoreVcsChangesTests.DetectWithoutWorkingCopyRaises;
begin
  // Setzt voraus, dass der Temp-Ordner selbst in keiner Arbeitskopie liegt.
  Assert.Contains(DetectError(FFolder, 'auto'), 'weder in einem Git-Repository noch in einer SVN-Arbeitskopie');
  Assert.Contains(DetectError(FFolder, 'git'), 'in keiner Arbeitskopie für vcs.provider = git');
  Assert.Contains(DetectError(FFolder, 'svn'), 'in keiner Arbeitskopie für vcs.provider = svn');
end;

procedure TCoreVcsChangesTests.DetectSvnWithoutSvnRaises;
begin
  TAtlasVcsTools.Preset(TAtlasVcsKind.Svn, '');
  ForceDirectories(TPath.Combine(FFolder, '.svn'));
  Assert.Contains(DetectError(FFolder, 'auto'), 'svn ist nicht installiert');
  Assert.Contains(DetectError(FFolder, 'auto'), FFolder);
end;

procedure TCoreVcsChangesTests.GitComparesWithHead;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', [StringReplace(FFolder, '\', '/', [rfReplaceAll]) + '/']);
  mProcess.Answer('diff --name-status -M main HEAD',
    ['M'#9'Src/A.pas', 'D'#9'Src/Alt.pas', 'R087'#9'Src/B.pas'#9'Src/C.pas', 'A'#9'Neu.pas', 'T'#9'Typ.pas']);
  mChanges := GitChanges(mKeep, TPath.Combine(FFolder, 'Sub'), FFolder);
  try
    mChanges.Load('main', False, False, False, False);
    Assert.AreEqual('Git', mChanges.Name);
    Assert.AreEqual(FFolder, mChanges.RepoRoot);
    Assert.AreEqual(4, Integer(Length(mChanges.Files)));
    Assert.AreEqual(InFolder(FFolder, 'Src/A.pas'), mChanges.Files[0]);
    // Umbenannt: der neue Name; gelöscht: nicht dabei.
    Assert.AreEqual(InFolder(FFolder, 'Src/C.pas'), mChanges.Files[1]);
    Assert.AreEqual(InFolder(FFolder, 'Neu.pas'), mChanges.Files[2]);
    Assert.AreEqual(InFolder(FFolder, 'Typ.pas'), mChanges.Files[3]);
    // Je Datei mit Art und altem Namen, die gelöschte eingeschlossen.
    Assert.AreEqual(5, Integer(Length(mChanges.Items)));
    Assert.IsTrue(mChanges.Items[1].Kind = TChangedFileKind.Removed);
    Assert.AreEqual(InFolder(FFolder, 'Src/Alt.pas'), mChanges.Items[1].Path);
    Assert.IsTrue(mChanges.Items[2].Kind = TChangedFileKind.Moved);
    Assert.AreEqual(InFolder(FFolder, 'Src/B.pas'), mChanges.Items[2].OldPath);
    Assert.AreEqual(0, Integer(Length(mChanges.Lines)));
    Assert.AreEqual(2, Integer(mProcess.Calls.Count));
    Assert.AreEqual('git rev-parse --show-toplevel', mProcess.Calls[0]);
    Assert.AreEqual('git diff --name-status -M main HEAD', mProcess.Calls[1]);
    // git läuft im übergebenen Ordner, nicht in der Wurzel.
    Assert.AreEqual(TPath.Combine(FFolder, 'Sub'), mProcess.WorkingDirs[1]);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitUsesMergeBase;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', [FFolder]);
  mProcess.Answer('merge-base main HEAD', ['  abc123  ']);
  mProcess.Answer('diff --name-status -M abc123 HEAD', ['M'#9'A.pas']);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    mChanges.Load('main', True, True, False, False);
    Assert.AreEqual(3, Integer(mProcess.Calls.Count));
    Assert.AreEqual('git merge-base main HEAD', mProcess.Calls[1]);
    Assert.AreEqual('git diff --name-status -M abc123 HEAD', mProcess.Calls[2]);
    Assert.AreEqual(1, Integer(Length(mChanges.Files)));
    Assert.AreEqual(InFolder(FFolder, 'A.pas'), mChanges.Files[0]);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitKnowsWhenTheBaseIsHead;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', [FFolder]);
  mProcess.Answer('merge-base main HEAD', ['abc123']);
  mProcess.Answer('merge-base develop HEAD', ['def456']);
  mProcess.Answer('rev-parse HEAD', ['abc123 ']);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    mChanges.Load('main', True, False, False, False);
    Assert.IsTrue(mChanges.BaseIsHead);
    mChanges.Load('develop', True, False, False, False);
    Assert.IsFalse(mChanges.BaseIsHead);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitWithUncommittedAndLines;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
  mLines: TChangedLines;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', [FFolder]);
  mProcess.Answer('diff --name-status -M HEAD', ['M'#9'Src/A.pas', 'D'#9'Weg.pas']);
  mProcess.Answer(cPatch + 'HEAD',
    ['diff --git a/Src/A.pas b/Src/A.pas', '--- a/Src/A.pas', '+++ b/Src/A.pas', '@@ -3,0 +4,2 @@', '+x', '+y',
    '@@ -10 +12 @@', '-alt', '+neu', '@@ -20,2 +21,0 @@', '-weg', '-weg',
    'diff --git a/Weg.pas b/Weg.pas', '--- a/Weg.pas', '+++ /dev/null', '@@ -1 +0,0 @@', '-weg']);
  mProcess.Answer('ls-files --others --exclude-standard --full-name :/', ['Neu/X.pas', '', '  ']);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    mChanges.Load('HEAD', False, False, True, True);
    Assert.AreEqual(4, Integer(mProcess.Calls.Count));
    // Ohne HEAD am Ende: Index und Arbeitsverzeichnis gehören dazu.
    Assert.AreEqual('git diff --name-status -M HEAD', mProcess.Calls[1]);
    Assert.AreEqual(2, Integer(Length(mChanges.Files)));
    Assert.AreEqual(InFolder(FFolder, 'Src/A.pas'), mChanges.Files[0]);
    Assert.AreEqual(InFolder(FFolder, 'Neu/X.pas'), mChanges.Files[1]);
    Assert.AreEqual(2, Integer(Length(mChanges.Lines)));
    mLines := mChanges.Lines[0];
    Assert.AreEqual('Src/A.pas', mLines.Path);
    // Nullbasiert; reine Löschungen ergeben keinen Bereich.
    Assert.AreEqual(2, Integer(Length(mLines.Spans)));
    Assert.AreEqual(3, mLines.Spans[0].First);
    Assert.AreEqual(4, mLines.Spans[0].Last);
    Assert.AreEqual(11, mLines.Spans[1].First);
    Assert.AreEqual(11, mLines.Spans[1].Last);
    // Neue Dateien gelten als vollständig geändert.
    mLines := mChanges.Lines[1];
    Assert.AreEqual('Neu/X.pas', mLines.Path);
    Assert.AreEqual(1, Integer(Length(mLines.Spans)));
    Assert.AreEqual(0, mLines.Spans[0].First);
    Assert.AreEqual(MaxInt, mLines.Spans[0].Last);
  finally
    mChanges.Free;
  end;
  mLines := Default(TChangedLines);
end;

procedure TCoreVcsChangesTests.GitReadsHugeDiffsFileByFile;
const
  cTop = ':(top,literal)';
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', [FFolder]);
  mProcess.Answer('diff --name-status -M HEAD', ['M'#9'Daten.json', 'D'#9'Weg.pas',
    'R090'#9'Src/Alt.pas'#9'Src/Neu.pas']);
  mProcess.TooLargeAt(cPatch + 'HEAD');
  mProcess.TooLargeAt(cPatch + 'HEAD -- ' + cTop + 'Daten.json');
  mProcess.Answer(cPatch + 'HEAD -- ' + cTop + 'Src/Neu.pas ' + cTop + 'Src/Alt.pas',
    ['--- a/Src/Alt.pas', '+++ b/Src/Neu.pas', '@@ -3,0 +4,2 @@', '+x', '+y']);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    mChanges.Load('HEAD', False, False, True, True);
    Assert.AreEqual(2, Integer(Length(mChanges.Lines)));
    Assert.AreEqual('Daten.json', mChanges.Lines[0].Path);
    Assert.AreEqual(MaxInt, mChanges.Lines[0].Spans[0].Last);
    Assert.AreEqual('Src/Neu.pas', mChanges.Lines[1].Path);
    Assert.AreEqual(3, mChanges.Lines[1].Spans[0].First);
    Assert.AreEqual(4, mChanges.Lines[1].Spans[0].Last);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitWithoutRepositoryRaises;
var
  mChanges: TGitChanges;
begin
  mChanges := GitChanges(NoProcess, FFolder, FFolder);
  try
    Assert.AreEqual('Kein Git-Repository', LoadError(mChanges, 'main', False));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitFailingCommandRaises;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
  mMessage: string;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', ['fatal: not a git repository']);
  mProcess.Fail('rev-parse --show-toplevel', 128);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    mMessage := LoadError(mChanges, 'main', False);
    Assert.Contains(mMessage, 'Exit-Code 128');
    Assert.Contains(mMessage, 'fatal: not a git repository');
    Assert.AreEqual(1, Integer(mProcess.Calls.Count));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitThatCannotStartRaises;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.EndWith(TAtlasVcsOutcome.ToolMissing);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    Assert.EndsWith('git nicht gefunden', LoadError(mChanges, 'main', False).Replace('.exe', ''));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitBeyondTheTimeLimitIsStopped;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.EndWith(TAtlasVcsOutcome.TimedOut);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    Assert.AreEqual('git rev-parse --show-toplevel lief länger als 60 Sekunden und wurde beendet (vcs.timeoutSeconds)',
      LoadError(mChanges, 'main', False));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.CancelledGitStaysCancelled;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.EndWith(TAtlasVcsOutcome.Cancelled);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    Assert.WillRaise(
      procedure
      begin
        mChanges.Load('main', False, False, False, False);
      end, EProcessCancelled);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.UnwantedChangesStartNothingMore;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mAccess: TCoreVcsAccess;
  mCopy: TAtlasVcsWorkingCopy;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mAccess := AccessOf(mKeep);
  mProcess.Answer('rev-parse --show-toplevel', [FFolder]);
  mAccess.Cancelled :=
    function: Boolean
    begin
      // Abgebrochen, während der erste Aufruf läuft.
      Result := mProcess.Calls.Count > 0;
    end;
  mCopy.Kind := TAtlasVcsKind.Git;
  mCopy.Root := FFolder;
  mChanges := TGitChanges.Create(mAccess, FFolder, mCopy, '', 60000);
  try
    Assert.WillRaise(
      procedure
      begin
        mChanges.Load('main', True, False, True, True);
      end, EProcessCancelled);
    Assert.AreEqual(1, Integer(mProcess.Calls.Count));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitFindsTheFirstExistingBranch;
const
  cAsk = 'for-each-ref --format=%(refname) refs/remotes/origin/main refs/heads/main ' +
    'refs/remotes/origin/master refs/heads/master';
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    Assert.AreEqual('', mChanges.ExistingBranch(['main', 'master']));
    Assert.AreEqual('git ' + cAsk, mProcess.Calls[0]);
    mProcess.Answer(cAsk, ['refs/heads/master']);
    Assert.AreEqual('master', mChanges.ExistingBranch(['main', 'master']));
    mProcess.Answer(cAsk, ['refs/heads/main', 'refs/heads/master', 'refs/remotes/origin/main']);
    Assert.AreEqual('origin/main', mChanges.ExistingBranch(['main', 'master']));
    mProcess.Answer('for-each-ref --format=%(refname) refs/remotes/origin/develop refs/heads/develop',
      ['refs/remotes/origin/develop']);
    Assert.AreEqual('origin/develop', mChanges.ExistingBranch(['origin/develop']), 'mit origin/ eingetragen');
    // git nennt auch Refs unter dem Namen; sie sind ein anderer Zweig.
    mProcess.Answer(cAsk, ['refs/heads/main/alt']);
    Assert.AreEqual('', mChanges.ExistingBranch(['main', 'master']));
    Assert.AreEqual('', mChanges.ExistingBranch(nil));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitWithoutMergeBaseRaises;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', [FFolder]);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    Assert.AreEqual('Keine Merge-Base mit fremd', LoadError(mChanges, 'fremd', True));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.SvnComparesWithRevision;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TSvnChanges;
  mWorkingCopy: TAtlasVcsWorkingCopy;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('--non-interactive diff --summarize -r 123',
    ['M       Src/A.pas', 'D       Src/Alt.pas', 'A       Neu.pas', ' M      Eigenschaft.pas']);
  mProcess.Answer('--non-interactive diff --internal-diff -r 123',
    ['Index: Src/A.pas', '===================================================================',
    '--- Src/A.pas'#9'(revision 123)', '+++ Src/A.pas'#9'(working copy)', '@@ -1,3 +1,4 @@', ' a', '+b', '+c', ' d']);
  mWorkingCopy.Kind := TAtlasVcsKind.Svn;
  mWorkingCopy.Root := FFolder;
  mChanges := TSvnChanges.Create(AccessOf(mKeep), TPath.Combine(FFolder, 'Sub'), mWorkingCopy, 'svn', 60000);
  try
    mChanges.Load('123', False, False, False, True);
    Assert.AreEqual('SVN', mChanges.Name);
    Assert.AreEqual(FFolder, mChanges.RepoRoot);
    Assert.AreEqual(2, Integer(mProcess.Calls.Count));
    Assert.AreEqual('svn --non-interactive diff --summarize -r 123', mProcess.Calls[0]);
    Assert.AreEqual('svn --non-interactive diff --internal-diff -r 123', mProcess.Calls[1]);
    // svn läuft in der Wurzel der Arbeitskopie: Pfade sind relativ dazu.
    Assert.AreEqual(FFolder, mProcess.WorkingDirs[0]);
    Assert.IsTrue(mChanges.Items[1].Kind = TChangedFileKind.Removed);
    Assert.AreEqual(InFolder(FFolder, 'Src/Alt.pas'), mChanges.Items[1].Path);
    Assert.AreEqual(2, Integer(Length(mChanges.Files)));
    Assert.AreEqual(InFolder(FFolder, 'Src/A.pas'), mChanges.Files[0]);
    Assert.AreEqual(InFolder(FFolder, 'Neu.pas'), mChanges.Files[1]);
    Assert.AreEqual(1, Integer(Length(mChanges.Lines)));
    Assert.AreEqual('Src/A.pas', mChanges.Lines[0].Path);
    Assert.AreEqual(1, Integer(Length(mChanges.Lines[0].Spans)));
    Assert.AreEqual(1, mChanges.Lines[0].Spans[0].First);
    Assert.AreEqual(2, mChanges.Lines[0].Spans[0].Last);
  finally
    mChanges.Free;
  end;
  mWorkingCopy := Default(TAtlasVcsWorkingCopy);
end;

procedure TCoreVcsChangesTests.SvnUsesDetectedPath;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TSvnChanges;
  mWorkingCopy: TAtlasVcsWorkingCopy;
  mSvn: string;
begin
  // svn liegt nicht in PATH, Detect hat es z. B. bei TortoiseSVN gefunden.
  mSvn := TPath.Combine(FFolder, 'atlas-svn-4711.exe');
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('--non-interactive diff --summarize -r 7', ['M       A.pas']);
  mWorkingCopy.Kind := TAtlasVcsKind.Svn;
  mWorkingCopy.Root := FFolder;
  mChanges := TSvnChanges.Create(AccessOf(mKeep), FFolder, mWorkingCopy, mSvn, 60000);
  try
    mChanges.Load('7', False, False, False, False);
    Assert.AreEqual(1, Integer(mProcess.Calls.Count));
    Assert.AreEqual(mSvn, mProcess.Executables[0]);
    Assert.AreEqual('atlas-svn-4711 --non-interactive diff --summarize -r 7', mProcess.Calls[0]);
  finally
    mChanges.Free;
  end;
  mWorkingCopy := Default(TAtlasVcsWorkingCopy);
end;

/// <summary>Meldung von Load, wenn svn mit AError scheitert (nil = hängt) und das Zeitlimit ATimeoutMs gilt.</summary>
function SvnLoadError(const AFolder: string; AError: EProcessErrorClass; ATimeoutMs: Cardinal): string;
var
  mAccess: TCoreVcsAccess;
  mWorkingCopy: TAtlasVcsWorkingCopy;
  mChanges: TSvnChanges;
begin
  mAccess := TShellPlatformAdapters.VcsAccess(nil);
  mAccess.Process := TStuckProcess.Create(AError);
  mWorkingCopy.Kind := TAtlasVcsKind.Svn;
  mWorkingCopy.Root := AFolder;
  mChanges := TSvnChanges.Create(mAccess, AFolder, mWorkingCopy, 'svn', ATimeoutMs);
  try
    Result := LoadError(mChanges, '7', False);
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.SvnWithoutResultNamesTheReason;
begin
  Assert.AreEqual('svn startet nicht', SvnLoadError(FFolder, EProcessError, 60000));
  Assert.Contains(SvnLoadError(FFolder, nil, 200), 'vcs.timeoutSeconds');
  Assert.WillRaise(
    procedure
    begin
      SvnLoadError(FFolder, EProcessCancelled, 60000);
    end, EProcessCancelled);
end;

procedure TCoreVcsChangesTests.FindProgramKeepsUnknownName;
begin
  Assert.AreEqual('atlas-gibt-es-nicht-4711', TVcsChanges.FindProgram('atlas-gibt-es-nicht-4711'));
end;

procedure TCoreVcsChangesTests.GitRefBeforeNamesTheCommitOfThatDay;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-list -1 --before=2026-11-08T21:30:00 HEAD', ['  abc123  ']);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    // 30 Tage vor dem 8.12.2026, 21:30 Uhr.
    Assert.AreEqual('abc123', mChanges.RefBefore(30, EncodeDate(2026, 12, 8) + EncodeTime(21, 30, 0, 0)));
    Assert.AreEqual(1, Integer(mProcess.Calls.Count));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitRefBeforeFallsBackToTheEmptyTree;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  // Kein Commit ist so alt: Die ganze Geschichte liegt im Zeitraum, alles gilt als geändert.
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    Assert.AreEqual(TGitChanges.cEmptyTree, mChanges.RefBefore(7, EncodeDate(2026, 12, 8)));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.EmptyTreeFollowsTheHashFormat;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
  mRef: string;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-object-format', ['sha256']);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    mRef := mChanges.RefBefore(7, EncodeDate(2026, 12, 8));
    Assert.AreEqual(TGitChanges.cEmptyTreeSha256, mRef);
    Assert.IsTrue(TGitChanges.IsEmptyTree(mRef), 'SHA-256');
    Assert.IsTrue(TGitChanges.IsEmptyTree(TGitChanges.cEmptyTree), 'SHA-1');
    Assert.IsFalse(TGitChanges.IsEmptyTree('HEAD'), 'HEAD');
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.SvnRefBeforeIsADateRevision;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TSvnChanges;
  mWorkingCopy: TAtlasVcsWorkingCopy;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mWorkingCopy.Kind := TAtlasVcsKind.Svn;
  mWorkingCopy.Root := FFolder;
  mChanges := TSvnChanges.Create(AccessOf(mKeep), FFolder, mWorkingCopy, 'svn', 60000);
  try
    // svn nimmt Datumsrevisionen selbst; es läuft nichts.
    Assert.AreEqual('{20261108T2130}', mChanges.RefBefore(30, EncodeDate(2026, 12, 8) + EncodeTime(21, 30, 0, 0)));
    Assert.AreEqual(0, Integer(mProcess.Calls.Count));
  finally
    mChanges.Free;
  end;
  mWorkingCopy := Default(TAtlasVcsWorkingCopy);
end;

/// <summary>Änderung als "Art Pfad" bzw. "Art Pfad &lt;- alter Pfad", Pfade relativ zu ARoot mit "/".</summary>
function ChangeText(const ARoot: string; const AChange: TChangedFile): string;
const
  cKinds: array[TChangedFileKind] of string = ('geändert', 'neu', 'gelöscht', 'umbenannt');
begin
  Result := cKinds[AChange.Kind] + ' ' + AChange.Path;
  if AChange.OldPath <> '' then
  begin
    Result := Result + ' <- ' + AChange.OldPath;
  end;
  Result := Result.Replace(IncludeTrailingPathDelimiter(ARoot), '').Replace(PathDelim, '/');
end;

/// <summary>Alle Änderungen aus AChanges, je Zeile eine.</summary>
function ChangesText(AChanges: TVcsChanges): string;
var
  mChange: TChangedFile;
begin
  Result := '';
  for mChange in AChanges.Items do
  begin
    Result := Result + ChangeText(AChanges.RepoRoot, mChange) + #10;
  end;
end;

procedure TCoreVcsChangesTests.GitNamesEveryChange;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', [FFolder]);
  mProcess.Answer('diff --name-status -M HEAD', ['M'#9'Src/A.pas', 'D'#9'Weg.pas',
    'R090'#9'Src/Alt.pas'#9'Src/Neu.pas']);
  mProcess.Answer('ls-files --others --exclude-standard --full-name :/', ['Neu/X.pas']);
  mChanges := GitChanges(mKeep, FFolder, FFolder);
  try
    mChanges.Load('HEAD', False, False, True, False);
    Assert.AreEqual('geändert Src/A.pas'#10'gelöscht Weg.pas'#10'umbenannt Src/Neu.pas <- Src/Alt.pas'#10 +
      'neu Neu/X.pas'#10, ChangesText(mChanges));
    // Zu prüfen gibt es die gelöschte nicht.
    Assert.AreEqual(3, Integer(Length(mChanges.Files)));
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.SvnNamesEveryChange;
const
  cEntry = '<entry path="%s"><wc-status item="%s" props="none"/></entry>';
var
  mSvn: TVcsPartRunner;
  mAccess: TCoreVcsAccess;
  mChanges: TSvnChanges;
  mWorkingCopy: TAtlasVcsWorkingCopy;
begin
  mSvn := TVcsPartRunner.Create;
  mAccess := AccessOf(NoProcess);
  mAccess.Runner := mSvn;
  mSvn.Answer('status', '<?xml version="1.0" encoding="UTF-8"?><status><target path=".">' +
    Format(cEntry, ['Src/A.pas', 'modified']) + Format(cEntry, ['Src/Neu.pas', 'added']) +
    Format(cEntry, ['Weg.pas', 'deleted']) + Format(cEntry, ['Fehlt.pas', 'missing']) +
    Format(cEntry, ['Streit.pas', 'conflicted']) + Format(cEntry, ['Entwurf.pas', 'unversioned']) +
    '</target></status>');
  mWorkingCopy.Kind := TAtlasVcsKind.Svn;
  mWorkingCopy.Root := FFolder;
  mChanges := TSvnChanges.Create(mAccess, FFolder, mWorkingCopy, 'svn', 60000);
  try
    mChanges.Load('BASE', False, True, True, False);
    Assert.AreEqual('geändert Src/A.pas'#10'neu Src/Neu.pas'#10'gelöscht Weg.pas'#10'gelöscht Fehlt.pas'#10 +
      'neu Entwurf.pas'#10, ChangesText(mChanges));
    // Zu prüfen wie bisher: ohne gelöschte, fehlende und Dateien im Konflikt.
    Assert.AreEqual(3, Integer(Length(mChanges.Files)));
  finally
    mChanges.Free;
  end;
  mAccess := Default(TCoreVcsAccess);
  mWorkingCopy := Default(TAtlasVcsWorkingCopy);
end;

/// <summary>Grund von EVcsChanges aus Detect.</summary>
function DetectReason(const AFolder, AProvider, AGitPath: string): TVcsFailure;
var
  mChanges: TVcsChanges;
begin
  Result := TVcsFailure.Failed;
  try
    mChanges := TVcsChanges.Detect(AccessOf(NoProcess), AFolder, AProvider, AGitPath, '', 5);
    mChanges.Free;
    Assert.Fail('Ausnahme erwartet');
  except
    on E: EVcsChanges do
      Result := E.Reason;
  end;
end;

/// <summary>Grund von EVcsChanges aus Load mit AProcess.</summary>
function LoadReason(const AProcess: IProcessRunner; const AFolder: string): TVcsFailure;
var
  mChanges: TGitChanges;
begin
  Result := TVcsFailure.NoWorkingCopy;
  mChanges := GitChanges(AProcess, AFolder, AFolder);
  try
    try
      mChanges.Load('HEAD', False, False, True, False);
    except
      on E: EVcsChanges do
        Result := E.Reason;
    end;
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.FailuresNameTheirReason;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
begin
  Assert.AreEqual(Ord(TVcsFailure.NoWorkingCopy), Ord(DetectReason(TPath.GetTempPath, 'git', '')));
  ForceDirectories(TPath.Combine(FFolder, '.git'));
  Assert.AreEqual(Ord(TVcsFailure.NoWorkingCopy), Ord(DetectReason(FFolder, 'off', '')));
  Assert.AreEqual(Ord(TVcsFailure.NoWorkingCopy), Ord(DetectReason(FFolder, 'svn', '')));
  Assert.AreEqual(Ord(TVcsFailure.ToolMissing), Ord(DetectReason(FFolder, 'git',
    TPath.Combine(FFolder, 'atlas-git-4711.exe'))));
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.EndWith(TAtlasVcsOutcome.ToolMissing);
  Assert.AreEqual(Ord(TVcsFailure.ToolMissing), Ord(LoadReason(mKeep, FFolder)));
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Fail('rev-parse --show-toplevel', 128);
  Assert.AreEqual(Ord(TVcsFailure.Failed), Ord(LoadReason(mKeep, FFolder)));
end;

/// <summary>Basistext der Datei AName (mit "/") in ARoot, wenn git show ihn ABytes liefert; '-' ohne.</summary>
function BaseTextOf(const ARoot, AName: string; const ABytes: TBytes): string;
var
  mRunner: TVcsPartRunner;
  mAccess: TCoreVcsAccess;
  mGit: TGitChanges;
  mWorkingCopy: TAtlasVcsWorkingCopy;
begin
  mAccess := AccessOf(NoProcess);
  mRunner := TVcsPartRunner.Create;
  mAccess.Runner := mRunner;
  mRunner.Answer('rev-parse --show-toplevel', ARoot);
  mRunner.Answer('HEAD:Src/A.pas', ABytes);
  mRunner.Fail('HEAD:');
  mWorkingCopy.Kind := TAtlasVcsKind.Git;
  mWorkingCopy.Root := ARoot;
  mGit := TGitChanges.Create(mAccess, ARoot, mWorkingCopy, 'git', 60000);
  try
    mGit.Load('HEAD', False, False, True, False);
    if not mGit.BaseText(InFolder(ARoot, AName), Result) then
    begin
      Assert.AreEqual('', Result);
      Result := '-';
    end;
  finally
    mGit.Free;
  end;
  mAccess := Default(TCoreVcsAccess);
  mWorkingCopy := Default(TAtlasVcsWorkingCopy);
end;

procedure TCoreVcsChangesTests.BaseTextIsUtf8WithoutBom;
begin
  Assert.AreEqual('unit A;'#10'// Größe', BaseTextOf(FFolder, 'Src/A.pas',
    TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('unit A;'#10'// Größe')));
end;

procedure TCoreVcsChangesTests.MissingBaseTextIsNoError;
begin
  Assert.AreEqual('-', BaseTextOf(FFolder, 'Neu.pas', nil));
end;

procedure TCoreVcsChangesTests.BaseTextOutlivesTheRequest;
var
  mRunner: TVcsPartRunner;
  mAccess: TCoreVcsAccess;
  mCopy: TAtlasVcsWorkingCopy;
  mGit: TGitChanges;
  mEnded: Boolean;
  mText: string;
begin
  mAccess := AccessOf(NoProcess);
  mRunner := TVcsPartRunner.Create;
  mAccess.Runner := mRunner;
  mRunner.Answer('rev-parse --show-toplevel', FFolder);
  mRunner.Answer('HEAD:Src/A.pas', 'unit A;');
  mEnded := False;
  mAccess.Cancelled :=
    function: Boolean
    begin
      Result := mEnded;
    end;
  mCopy.Kind := TAtlasVcsKind.Git;
  mCopy.Root := FFolder;
  mGit := TGitChanges.Create(mAccess, FFolder, mCopy, 'git', 60000);
  try
    mGit.Load('HEAD', False, False, True, False);
    mEnded := True;
    Assert.IsTrue(mGit.BaseText(InFolder(FFolder, 'Src/A.pas'), mText), 'nach dem Ende der Anfrage');
    Assert.AreEqual('unit A;', mText);
    Assert.WillRaise(
      procedure
      begin
        mGit.Load('HEAD', False, False, True, False);
      end, EProcessCancelled);
  finally
    mGit.Free;
  end;
  mAccess := Default(TCoreVcsAccess);
  mCopy := Default(TAtlasVcsWorkingCopy);
end;

/// <summary>Wurzel und erste Datei nach Load in ARoot, wenn git dort AAnswers zu Wurzel und Weg dorthin nennt und im
/// Startordner den Ort ATopLevel.</summary>
function LoadedRoot(const ARoot, ATopLevel: string; const AAnswers: TArray<string>): string;
var
  mProcess: TFakeProcess;
  mKeep: IProcessRunner;
  mChanges: TGitChanges;
begin
  mProcess := TFakeProcess.Create;
  mKeep := mProcess;
  mProcess.Answer('rev-parse --show-toplevel', [ATopLevel]);
  mProcess.Answer('-C ' + ARoot + ' rev-parse --show-toplevel --show-cdup', AAnswers);
  mProcess.Answer('diff --name-status -M HEAD', ['M'#9'Src/A.pas']);
  mChanges := GitChanges(mKeep, TPath.Combine(ARoot, 'Sub'), ARoot);
  try
    mChanges.Load('HEAD', False, False, True, False);
    Result := mChanges.RepoRoot + '|' + mChanges.Files[0];
  finally
    mChanges.Free;
  end;
end;

procedure TCoreVcsChangesTests.GitRootKeepsTheGivenPath;
begin
  // Von der Wurzel führt kein Weg nach oben: die zweite Zeile ist leer.
  Assert.AreEqual(FFolder + '|' + InFolder(FFolder, 'Src/A.pas'),
    LoadedRoot(FFolder, '/hinter/der/Verknüpfung', ['/hinter/der/Verknüpfung', '']));
end;

procedure TCoreVcsChangesTests.GitRootElsewhereStays;
var
  mElsewhere, mGit: string;
begin
  mElsewhere := TPath.Combine(FFolder, 'Anderswo');
  mGit := StringReplace(mElsewhere, '\', '/', [rfReplaceAll]);
  // core.worktree zeigt aus dem gefundenen Ordner hinaus.
  Assert.AreEqual(mElsewhere + '|' + InFolder(mElsewhere, 'Src/A.pas'), LoadedRoot(FFolder, mGit, [mGit, mGit]));
  // Der Startordner liegt hinter einer Verknüpfung in ein anderes Repository.
  Assert.AreEqual(mElsewhere + '|' + InFolder(mElsewhere, 'Src/A.pas'), LoadedRoot(FFolder, mGit, ['/erstes', '']));
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreVcsChangesTests);

end.
