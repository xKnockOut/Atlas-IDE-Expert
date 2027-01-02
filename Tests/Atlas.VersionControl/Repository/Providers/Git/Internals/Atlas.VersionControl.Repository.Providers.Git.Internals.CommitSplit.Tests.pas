unit Atlas.VersionControl.Repository.Providers.Git.Internals.CommitSplit.Tests;

// Commits aufteilen und zurücknehmen mit echtem git (#2589): Inhalt jedes Commits, Rest im Arbeitsverzeichnis,
// ausgewählter Teil zuerst, gescheiterter und ändernder Hook, veraltete Blöcke, Bedingungen des Zurücknehmens. Der
// Stand davor und danach wird mit HEAD, git status und dem Inhalt der Dateien verglichen. Fehlt git, enden die Tests
// ohne Prüfung.

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasGitCommitSplitTests = class
  private
    FFolder: string;
    FGit: string;
    FRunner: IAtlasVcsRunner;
    FSplit: IAtlasVcsCommitSplit;
    FPlan: TAtlasVcsSplitPlan;
    procedure Write(const AName, AText: string);
    /// <summary>Ausgabe von git im Testordner.</summary>
    function Git(const AArguments: TArray<string>): string;
    /// <summary>Nimmt AName mit den Blöcken ABlocks (je Block OldStart, OldCount, NewStart, NewCount, Commit) in den
    /// Plan auf.</summary>
    procedure Plan(const AName: string; const ABlocks: TArray<TArray<Integer>>);
    /// <summary>Kasse.pas mit zwei Änderungen, neue Neu.pas und gelöschte Alt.pas, auf zwei Commits verteilt.</summary>
    procedure ChangeThreeFiles;
    /// <summary>Hook AName mit dem Shell-Skript AScript.</summary>
    procedure WriteHook(const AName, AScript: string);
    /// <summary>HEAD, Index und Arbeitsverzeichnis als Text.</summary>
    function State: string;
    /// <summary>Legt die Commits des Plans an und prüft das Ergebnis AProblem.</summary>
    function Apply(AProblem: TAtlasVcsSplitProblem): TAtlasVcsSplitResult;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CreatesPlannedCommits;
    [Test]
    procedure RestStaysInWorkingTree;
    [Test]
    procedure StagedPartIsFirstCommit;
    [Test]
    procedure UndoRestoresIndexAndHead;
    [Test]
    procedure RejectedByHookRestoresEverything;
    [Test]
    procedure HookThatChangesFilesIsRefused;
    [Test]
    procedure OutdatedBlocksAreRefused;
    [Test]
    procedure RunningMergeIsRefused;
    [Test]
    procedure RepositoryWithoutCommitIsRefused;
    [Test]
    procedure UndoOnlyWhileLatest;
    [Test]
    procedure UndoNotAfterPush;
    [Test]
    procedure UndoNotWithNewSelection;
    [Test]
    procedure RenamedBinaryAndCrlfFiles;
    [Test]
    procedure SecondSplitReplacesUndo;
    [Test]
    procedure EditedBlockIsRefused;
    [Test]
    procedure HookThatLosesFilesKeepsBackup;
    [Test]
    procedure CancelledRunIsTakenBack;
    [Test]
    procedure InterruptedRunCanBeUndone;
    [Test]
    procedure FailedUndoContinues;
    [Test]
    procedure UndoNamesFilesChangedSince;
    [Test]
    procedure BackupOfLinkedWorktreeSurvivesGc;
    /// <summary>Ein Commit, der während des Anlegens von anderswo kommt, bleibt mit allem, was darin steht.</summary>
    [Test]
    procedure ForeignCommitDuringRunSurvives;
    /// <summary>Wechselt der Branch währenddessen, bleiben beide stehen, wo sie sind.</summary>
    [Test]
    procedure SwitchedBranchIsNotMoved;
    /// <summary>Was seit dem Vorschlag ausgewählt wurde, gerät in keinen Commit.</summary>
    [Test]
    procedure LaterSelectionIsRefused;
    /// <summary>Die Sicherung, auf die eine Meldung verwies, steht auch nach dem nächsten Lauf noch bereit.</summary>
    [Test]
    procedure NamedBackupSurvivesNextRun;
    /// <summary>Scheitert der nächste Lauf sauber, bleibt keine zweite Sicherung zurück.</summary>
    [Test]
    procedure RejectedRunLeavesOneBackup;
    /// <summary>Ein Ordner mit eigenem Repository ohne Commit hält das Aufteilen nicht auf; fehlt er in einer
    /// Sicherung, die gebraucht wird, nennt das Ergebnis ihn.</summary>
    [Test]
    procedure ForeignRepositoryDoesNotBlock;
    /// <summary>Auch beim Zurücknehmen nennt das Ergebnis, was in der Sicherung fehlt, wenn sie stehen bleibt
    /// (#4352).</summary>
    [Test]
    procedure UndoNamesWhatTheBackupMisses;
    /// <summary>core.safecrlf lehnt nur Dateien ab, die in einen Commit sollen.</summary>
    [Test]
    procedure UnrelatedMixedLineEndingsDoNotBlock;
    /// <summary>Eine Datei, deren Blob ein Filter erzeugt (LFS), kommt als Ganzes in ihren Commit.</summary>
    [Test]
    procedure FilteredFileIsCommittedAsWhole;
    /// <summary>Ein Ordner an der Stelle einer Datei: Der Commit mit ihrer Löschung entfällt.</summary>
    [Test]
    procedure FolderInPlaceOfFile;
    /// <summary>Scheitert ein zweites Aufteilen, lässt sich das erste weiter zurücknehmen.</summary>
    [Test]
    procedure RejectedSecondSplitKeepsUndo;
    /// <summary>Eine verfolgte Datei, die .gitignore nennt, wird mit aufgeteilt.</summary>
    [Test]
    procedure TrackedButIgnoredFileIsCommitted;
    /// <summary>Dateien außerhalb von sparse-checkout gelten nicht als gelöscht.</summary>
    [Test]
    procedure SparseCheckoutKeepsOtherFolders;
    /// <summary>Ein geteilter Index (core.splitIndex) lässt sich sichern und lesen.</summary>
    [Test]
    procedure SplitIndexIsRead;
    /// <summary>Ein Arbeitsverzeichnis mit Umlaut und Leerzeichen im Pfad geht ebenso.</summary>
    [Test]
    procedure FolderWithUmlautAndSpace;
    /// <summary>Die Sperre eines am Zeitlimit beendeten git hält das Zurücknehmen nicht auf.</summary>
    [Test]
    procedure TimedOutCommitIsTakenBack;
  end;

  /// <summary>Ohne echtes git: fehlendes Programm und Zeitlimit.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasGitCommitSplitToolTests = class
  public
    [Test]
    procedure MissingToolIsReported;
    [Test]
    procedure TimeoutIsReported;
    /// <summary>Scheitert das Schreiben der Merkdatei, bleibt die vorige vollständig.</summary>
    [Test]
    procedure RunFileIsReplacedInOneStep;
    /// <summary>Zwei Arbeitsverzeichnisse mit ähnlichem Namen teilen sich keine Sicherung.</summary>
    [Test]
    procedure LinkedWorktreesKeepTheirOwnBackup;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.VersionControl.Repository.TestSupport,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Providers.Git.Internals.SplitCalls,
  Atlas.VersionControl.Repository.Contract.Staging,
  Atlas.VersionControl.Repository.Providers.Git,
  Core.VersionControl.TestSupport,
  Shell.Composition.Platform;

const
  cKasse = 'unit Kasse;'#10'// eins'#10'// zwei'#10'// drei'#10'end.'#10;
  cKasseNeu = 'unit Kasse;'#10'// EINS'#10'// zwei'#10'// drei'#10'// vier'#10'end.'#10;
  cAlt = 'unit Alt;'#10'end.'#10;
  cNeu = 'unit Neu;'#10'end.'#10;
  /// <summary>Blöcke von Kasse.pas: Zeile 1 im ersten, neue Zeile 4 im zweiten Commit.</summary>
  cFirstCommit = 0;
  cSecondCommit = 1;

type
  /// <summary>Reicht Aufrufe an echtes git weiter; der ANumber-te mit APart in der Befehlszeile lässt stattdessen eine
  /// Sperre liegen und endet am Zeitlimit.</summary>
  TTimeoutRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    /// <summary>Echtes git.</summary>
    FInner: IAtlasVcsRunner;
    /// <summary>Bestandteil der Befehlszeile, die scheitert.</summary>
    FPart: string;
    /// <summary>Sperrdatei, die liegen bleibt.</summary>
    FLock: string;
    /// <summary>So viele passende Aufrufe noch, bis einer scheitert.</summary>
    FLeft: Integer;
  public
    /// <summary>Reicht an AInner weiter; der ANumber-te Aufruf mit APart scheitert und hinterlässt ALock.</summary>
    constructor Create(const AInner: IAtlasVcsRunner; const APart, ALock: string; ANumber: Integer);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

{ TTimeoutRunner }

constructor TTimeoutRunner.Create(const AInner: IAtlasVcsRunner; const APart, ALock: string; ANumber: Integer);
begin
  inherited Create;
  FInner := AInner;
  FPart := APart;
  FLock := ALock;
  FLeft := ANumber;
end;

function TTimeoutRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  if Pos(FPart, string.Join(' ', AArguments)) > 0 then
  begin
    Dec(FLeft);
    if FLeft = 0 then
    begin
      TFile.WriteAllBytes(FLock, nil);
      Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.TimedOut, 1, nil);
      Exit;
    end;
  end;
  Result := FInner.Run(AExecutable, AArguments, AWorkingDir, ATimeoutMs);
end;

{ TAtlasGitCommitSplitTests }

procedure TAtlasGitCommitSplitTests.Write(const AName, AText: string);
begin
  TFile.WriteAllBytes(TPath.Combine(FFolder, AName), TEncoding.UTF8.GetBytes(AText));
end;

function TAtlasGitCommitSplitTests.Git(const AArguments: TArray<string>): string;
begin
  Result := Exec(FRunner, FGit, AArguments, FFolder);
end;

procedure TAtlasGitCommitSplitTests.Setup;
begin
  FPlan := Default(TAtlasVcsSplitPlan);
  FGit := TNeededVcsTools.Git('Atlas.VersionControl.Repository.Providers.Git.Internals.CommitSplit.Tests');
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Split-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  if FGit = '' then
  begin
    Exit;
  end;
  FRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  InitGit(FRunner, FGit, FFolder, 'Atlas Test');
  FSplit := TAtlasGitVersionControl.Create(FFolder, FRunner, FGit) as IAtlasVcsCommitSplit;
end;

procedure TAtlasGitCommitSplitTests.TearDown;
begin
  FSplit := nil;
  FRunner := nil;
  RemoveFolder(FFolder);
  FFolder := '';
  FGit := '';
  FPlan := Default(TAtlasVcsSplitPlan);
end;

procedure TAtlasGitCommitSplitTests.Plan(const AName: string; const ABlocks: TArray<TArray<Integer>>);
var
  mFile: TAtlasVcsSplitFile;
  mIndex: Integer;
begin
  mFile := Default(TAtlasVcsSplitFile);
  mFile.Path := TPath.Combine(FFolder, AName);
  SetLength(mFile.Blocks, Length(ABlocks));
  for mIndex := 0 to High(ABlocks) do
  begin
    mFile.Blocks[mIndex].OldStart := ABlocks[mIndex][0];
    mFile.Blocks[mIndex].OldCount := ABlocks[mIndex][1];
    mFile.Blocks[mIndex].NewStart := ABlocks[mIndex][2];
    mFile.Blocks[mIndex].NewCount := ABlocks[mIndex][3];
    mFile.Blocks[mIndex].Commit := ABlocks[mIndex][4];
  end;
  FPlan.Files := FPlan.Files + [mFile];
end;

procedure TAtlasGitCommitSplitTests.ChangeThreeFiles;
begin
  Write('Kasse.pas', cKasse);
  Write('Alt.pas', cAlt);
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Start']);
  Write('Kasse.pas', cKasseNeu);
  Write('Neu.pas', cNeu);
  TFile.Delete(TPath.Combine(FFolder, 'Alt.pas'));
  FPlan.Messages := ['Erste Änderung'#10#10'# bleibt stehen', 'Zweite'];
  Plan('Kasse.pas', [[1, 1, 1, 1, cFirstCommit], [4, 0, 4, 1, cSecondCommit]]);
  Plan('Neu.pas', [[0, 0, 0, 2, cSecondCommit]]);
  Plan('Alt.pas', [[0, 2, 0, 0, cFirstCommit]]);
end;

procedure TAtlasGitCommitSplitTests.WriteHook(const AName, AScript: string);
var
  mFileName: string;
begin
  ForceDirectories(TPath.Combine(FFolder, '.git/hooks'));
  mFileName := TPath.Combine(FFolder, '.git/hooks/' + AName);
  TFile.WriteAllText(mFileName, '#!/bin/sh'#10 + AScript + #10, TEncoding.ASCII);
  {$IFNDEF MSWINDOWS}
  Exec(FRunner, '/bin/chmod', ['+x', mFileName], FFolder);
  {$ENDIF}
end;

function TAtlasGitCommitSplitTests.State: string;
begin
  Result := Git(['rev-parse', 'HEAD']) + #10 + Git(['status', '--porcelain=v2', '--untracked-files=all']) + #10 +
    Git(['diff']) + #10 + Git(['for-each-ref']);
end;

function TAtlasGitCommitSplitTests.Apply(AProblem: TAtlasVcsSplitProblem): TAtlasVcsSplitResult;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FSplit.Apply(FPlan, Result));
  Assert.AreEqual<TAtlasVcsSplitProblem>(AProblem, Result.Problem, Result.Details);
end;

procedure TAtlasGitCommitSplitTests.CreatesPlannedCommits;
var
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  mResult := Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual(2, Integer(Length(mResult.Commits)));
  Assert.AreEqual(mResult.Commits[1], Git(['rev-parse', 'HEAD']));
  Assert.AreEqual(mResult.Commits[0], Git(['rev-parse', 'HEAD~1']));
  Assert.AreEqual('M'#9'Kasse.pas', Git(['diff-tree', '-r', '--no-commit-id', '--name-status', '--diff-filter=M',
    'HEAD~1']));
  Assert.AreEqual('Alt.pas', Git(['diff-tree', '-r', '--no-commit-id', '--name-only', '--diff-filter=D', 'HEAD~1']));
  Assert.AreEqual(Trim(cKasse.Replace('eins', 'EINS')), Git(['show', 'HEAD~1:Kasse.pas']));
  Assert.AreEqual(Trim(cKasseNeu), Git(['show', 'HEAD:Kasse.pas']));
  Assert.AreEqual(Trim(cNeu), Git(['show', 'HEAD:Neu.pas']));
  Assert.AreEqual('Erste Änderung'#10#10'# bleibt stehen', Git(['log', '-1', '--format=%B', 'HEAD~1']));
  Assert.AreEqual('', Git(['status', '--porcelain']));
end;

procedure TAtlasGitCommitSplitTests.RestStaysInWorkingTree;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  FPlan.Messages := ['Nur eine'];
  FPlan.Files[0].Blocks[1].Commit := TAtlasVcsSplitBlock.cNoCommit;
  FPlan.Files[1].Blocks[0].Commit := TAtlasVcsSplitBlock.cNoCommit;
  Apply(TAtlasVcsSplitProblem.None);
  // Exec schneidet Leerraum am Rand ab: " M" beginnt daher mit "M".
  Assert.AreEqual('M Kasse.pas'#10'?? Neu.pas', Git(['status', '--porcelain']));
  Assert.AreEqual('1'#9'0'#9'Kasse.pas', Git(['diff', '--numstat']));
  Assert.AreEqual(cKasseNeu, TFile.ReadAllText(TPath.Combine(FFolder, 'Kasse.pas'), TEncoding.UTF8));
end;

procedure TAtlasGitCommitSplitTests.StagedPartIsFirstCommit;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Write('Kasse.pas', cKasse.Replace('eins', 'EINS'));
  Git(['add', 'Kasse.pas']);
  Write('Kasse.pas', cKasseNeu);
  FPlan.Files := nil;
  FPlan.StagedFirst := True;
  FPlan.Messages := ['Ausgewählt', 'Rest'];
  Plan('Kasse.pas', [[4, 0, 4, 1, cSecondCommit]]);
  Plan('Neu.pas', [[0, 0, 0, 2, cSecondCommit]]);
  Plan('Alt.pas', [[0, 2, 0, 0, cSecondCommit]]);
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('Kasse.pas', Git(['diff-tree', '-r', '--no-commit-id', '--name-only', 'HEAD~1']));
  Assert.AreEqual('Alt.pas'#10'Kasse.pas'#10'Neu.pas', Git(['diff-tree', '-r', '--no-commit-id', '--name-only',
    'HEAD']));
  Assert.AreEqual('', Git(['status', '--porcelain']));
  // Ohne ausgewählten Teil passt derselbe Plan nicht mehr.
  Apply(TAtlasVcsSplitProblem.Changed);
end;

procedure TAtlasGitCommitSplitTests.UndoRestoresIndexAndHead;
var
  mBefore: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Write('Vorgemerkt.pas', cNeu);
  Git(['add', '--intent-to-add', 'Vorgemerkt.pas']);
  Plan('Vorgemerkt.pas', [[0, 0, 0, 2, cFirstCommit]]);
  mBefore := State;
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('', Git(['status', '--porcelain']));
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual(mBefore, State);
  Assert.AreEqual(cNeu, TFile.ReadAllText(TPath.Combine(FFolder, 'Neu.pas'), TEncoding.UTF8));
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Nothing);
end;

procedure TAtlasGitCommitSplitTests.RejectedByHookRestoresEverything;
var
  mBefore: string;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  WriteHook('commit-msg', 'if grep -q Zweite "$1"; then echo "Nachricht abgelehnt" >&2; exit 1; fi');
  mBefore := State;
  mResult := Apply(TAtlasVcsSplitProblem.Rejected);
  Assert.AreEqual(1, mResult.FailedCommit);
  Assert.AreEqual('Nachricht abgelehnt', mResult.Details);
  Assert.AreEqual(0, Integer(Length(mResult.Commits)));
  Assert.AreEqual(mBefore, State);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Nothing);
end;

procedure TAtlasGitCommitSplitTests.HookThatChangesFilesIsRefused;
var
  mBefore: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  WriteHook('pre-commit', 'echo "unit Vom.Hook;" > Hook.pas; git add Hook.pas; rm Hook.pas');
  mBefore := State;
  Apply(TAtlasVcsSplitProblem.HookChanged);
  Assert.AreEqual(mBefore, State);
end;

procedure TAtlasGitCommitSplitTests.OutdatedBlocksAreRefused;
var
  mBefore: string;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Write('Kasse.pas', cKasseNeu.Replace('zwei', 'ZWEI'));
  mBefore := State;
  mResult := Apply(TAtlasVcsSplitProblem.Changed);
  Assert.AreEqual(-1, mResult.FailedCommit);
  Assert.AreEqual(mBefore, State);
  // Inzwischen zurückgesetzte Datei: Es gibt keinen Unterschied mehr.
  Write('Kasse.pas', cKasse);
  Apply(TAtlasVcsSplitProblem.Changed);
end;

procedure TAtlasGitCommitSplitTests.RunningMergeIsRefused;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Write('.git/MERGE_HEAD', Git(['rev-parse', 'HEAD']) + #10);
  Apply(TAtlasVcsSplitProblem.Busy);
end;

procedure TAtlasGitCommitSplitTests.RepositoryWithoutCommitIsRefused;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Write('Neu.pas', cNeu);
  FPlan.Messages := ['Erster'];
  Plan('Neu.pas', [[0, 0, 0, 2, cFirstCommit]]);
  Apply(TAtlasVcsSplitProblem.NoCommit);
  Assert.AreEqual('?? Neu.pas', Git(['status', '--porcelain']));
end;

procedure TAtlasGitCommitSplitTests.UndoOnlyWhileLatest;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Nothing);
  ChangeThreeFiles;
  Apply(TAtlasVcsSplitProblem.None);
  Git(['commit', '-q', '--allow-empty', '-m', 'Danach']);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.NotLatest);
  Assert.AreEqual('Danach', Git(['log', '-1', '--format=%s']));
end;

procedure TAtlasGitCommitSplitTests.UndoNotAfterPush;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Apply(TAtlasVcsSplitProblem.None);
  // Nur der erste neue Commit ist übertragen.
  Git(['update-ref', 'refs/remotes/origin/main', 'HEAD~1']);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Published);
  Git(['update-ref', 'refs/remotes/origin/main', 'HEAD~2']);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
end;

procedure TAtlasGitCommitSplitTests.UndoNotWithNewSelection;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Apply(TAtlasVcsSplitProblem.None);
  Write('Neu.pas', cNeu + #10);
  Git(['add', 'Neu.pas']);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.IndexChanged);
  // Nur geändert, nicht ausgewählt: Die Änderung bleibt beim Zurücknehmen stehen.
  Git(['reset', '-q', 'Neu.pas']);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual(cNeu + #10, TFile.ReadAllText(TPath.Combine(FFolder, 'Neu.pas'), TEncoding.UTF8));
end;

procedure TAtlasGitCommitSplitTests.RenamedBinaryAndCrlfFiles;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Git(['config', 'core.autocrlf', 'true']);
  Write('Bild.bin', 'a'#0'b'#10);
  Write('Kasse.pas', cKasse.Replace(#10, #13#10));
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Start']);
  Write('Bild.bin', 'a'#0'c'#10);
  TFile.Delete(TPath.Combine(FFolder, 'Kasse.pas'));
  Write('Laden.pas', cKasseNeu.Replace(#10, #13#10));
  FPlan.Messages := ['Laden', 'Bild und Rest'];
  Plan('Laden.pas', [[1, 1, 1, 1, cFirstCommit], [4, 0, 4, 1, cSecondCommit]]);
  FPlan.Files[0].OldPath := TPath.Combine(FFolder, 'Kasse.pas');
  Plan('Bild.bin', [[0, 0, 0, 0, cSecondCommit]]);
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('Kasse.pas'#10'Laden.pas', Git(['diff-tree', '-r', '--no-commit-id', '--name-only', '--no-renames',
    'HEAD~1']));
  // Im Repository stehen LF, wie sie git add ablegt.
  Assert.AreEqual(Trim(cKasse.Replace('eins', 'EINS')), Git(['show', 'HEAD~1:Laden.pas']));
  Assert.AreEqual('Bild.bin'#10'Laden.pas', Git(['diff-tree', '-r', '--no-commit-id', '--name-only', 'HEAD']));
  Assert.AreEqual('', Git(['status', '--porcelain']));
end;

procedure TAtlasGitCommitSplitTests.SecondSplitReplacesUndo;
var
  mBefore, mHead: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Apply(TAtlasVcsSplitProblem.None);
  mHead := Git(['rev-parse', 'HEAD']);
  Write('Neu.pas', cNeu + #10);
  FPlan := Default(TAtlasVcsSplitPlan);
  FPlan.Messages := ['Leerzeile'];
  Plan('Neu.pas', [[2, 0, 2, 1, cFirstCommit]]);
  mBefore := Git(['status', '--porcelain']);
  Apply(TAtlasVcsSplitProblem.None);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual(mHead, Git(['rev-parse', 'HEAD']));
  Assert.AreEqual(mBefore, Git(['status', '--porcelain']));
end;

procedure TAtlasGitCommitSplitTests.EditedBlockIsRefused;
var
  mBefore: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  FPlan.Files[0].Stamp := TAtlasVcsSplitContent.Stamp(TEncoding.UTF8.GetBytes(cKasseNeu));
  // Dieselbe Zeile, anderer Text: Die Blöcke passen weiter, gezeigt war etwas anderes.
  Write('Kasse.pas', cKasseNeu.Replace('EINS', 'Eins'));
  mBefore := State;
  Assert.AreEqual(TPath.Combine(FFolder, 'Kasse.pas'), Apply(TAtlasVcsSplitProblem.Changed).Details);
  Assert.AreEqual(mBefore, State);
  Write('Kasse.pas', cKasseNeu);
  Apply(TAtlasVcsSplitProblem.None);
end;

procedure TAtlasGitCommitSplitTests.HookThatLosesFilesKeepsBackup;
var
  mHead: string;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  WriteHook('pre-commit', 'echo weg > Neu.pas; echo "Hook gescheitert" >&2; exit 1');
  mHead := Git(['rev-parse', 'HEAD']);
  mResult := Apply(TAtlasVcsSplitProblem.Rejected);
  Assert.AreEqual(1, Integer(Length(mResult.ChangedFiles)));
  Assert.AreEqual(TPath.Combine(FFolder, 'Neu.pas'), mResult.ChangedFiles[0]);
  Assert.AreEqual(Trim(cNeu), Git(['show', mResult.Backup + ':Neu.pas']), 'der Stand davor steht in der Sicherung');
  Assert.AreEqual(mHead, Git(['rev-parse', 'HEAD']));
  Assert.AreEqual('', Git(['diff', '--cached']));
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Nothing);
end;

procedure TAtlasGitCommitSplitTests.CancelledRunIsTakenBack;
var
  mBefore, mStop: string;
  mRunner: IAtlasVcsRunner;
  mSplit: IAtlasVcsCommitSplit;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  // Ab dem zweiten Commit ist alles abgebrochen, wie beim Entladen der IDE.
  mStop := TPath.Combine(FFolder, '.git/stop');
  WriteHook('commit-msg', 'if grep -q Zweite "$1"; then touch .git/stop; sleep 5; fi');
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True,
    function: Boolean
    begin
      Result := FileExists(mStop);
    end);
  mSplit := TAtlasGitVersionControl.Create(FFolder, mRunner, FGit) as IAtlasVcsCommitSplit;
  mBefore := State;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Cancelled, mSplit.Apply(FPlan, mResult));
  Assert.IsTrue(FileExists(mStop), 'der zweite Commit lief an');
  Assert.AreEqual(mBefore, State);
end;

procedure TAtlasGitCommitSplitTests.InterruptedRunCanBeUndone;
var
  mBefore, mCopy: string;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  mBefore := State;
  // Die Kopie des git-Ordners mitten im zweiten Commit ist der Stand nach einem Absturz.
  mCopy := FFolder + '-kopie';
  WriteHook('commit-msg', 'if grep -q Zweite "$1"; then cp -r .git "' + mCopy + '"; fi');
  Apply(TAtlasVcsSplitProblem.None);
  RemoveFolder(TPath.Combine(FFolder, '.git'));
  Assert.IsTrue(RenameFile(mCopy, TPath.Combine(FFolder, '.git')));
  if FileExists(TPath.Combine(FFolder, '.git/index.lock')) then
  begin
    TFile.Delete(TPath.Combine(FFolder, '.git/index.lock'));
  end;
  TFile.Delete(TPath.Combine(FFolder, '.git/hooks/commit-msg'));
  Assert.AreEqual('Erste Änderung', Git(['log', '-1', '--format=%s']), 'ein Commit ist schon da');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FSplit.Apply(FPlan, mResult));
  Assert.AreEqual<TAtlasVcsSplitProblem>(TAtlasVcsSplitProblem.Interrupted, mResult.Problem, 'erst zurücknehmen');
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Interrupted);
  Assert.AreEqual(mBefore, State);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Nothing);
end;

procedure TAtlasGitCommitSplitTests.FailedUndoContinues;
var
  mBefore, mLock: string;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  mBefore := State;
  Apply(TAtlasVcsSplitProblem.None);
  // Der Index geht zurück, der Branch ist gesperrt.
  mLock := TPath.Combine(FFolder, '.git/' + Git(['symbolic-ref', 'HEAD']) + '.lock');
  TFile.WriteAllBytes(mLock, nil);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FSplit.Undo(mResult));
  Assert.AreEqual<TAtlasVcsSplitProblem>(TAtlasVcsSplitProblem.NotRestored, mResult.Problem);
  Assert.AreNotEqual('', mResult.Backup);
  TFile.Delete(mLock);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Interrupted);
  Assert.AreEqual(mBefore, State);
end;

procedure TAtlasGitCommitSplitTests.UndoNamesFilesChangedSince;
var
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Apply(TAtlasVcsSplitProblem.None);
  Write('Neu.pas', cNeu + '// danach'#10);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FSplit.Undo(mResult));
  Assert.AreEqual<TAtlasVcsSplitProblem>(TAtlasVcsSplitProblem.None, mResult.Problem);
  Assert.AreEqual(1, Integer(Length(mResult.ChangedFiles)));
  Assert.AreEqual(TPath.Combine(FFolder, 'Neu.pas'), mResult.ChangedFiles[0]);
  Assert.AreEqual(Trim(cNeu), Git(['show', mResult.Backup + ':Neu.pas']));
  Assert.AreEqual('Start', Git(['log', '-1', '--format=%s']));
end;

procedure TAtlasGitCommitSplitTests.BackupOfLinkedWorktreeSurvivesGc;
var
  mMain, mBefore: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Git(['commit', '-q', '--allow-empty', '-m', 'Anfang']);
  mMain := FFolder;
  Git(['worktree', 'add', '-q', '-b', 'zweiter', mMain + '-baum']);
  FFolder := mMain + '-baum';
  try
    FSplit := TAtlasGitVersionControl.Create(FFolder, FRunner, FGit) as IAtlasVcsCommitSplit;
    ChangeThreeFiles;
    mBefore := State;
    Apply(TAtlasVcsSplitProblem.None);
    Exec(FRunner, FGit, ['gc', '-q', '--prune=now'], mMain);
    ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
    Assert.AreEqual(mBefore, State);
  finally
    RemoveFolder(FFolder);
    FFolder := mMain;
  end;
end;

procedure TAtlasGitCommitSplitTests.ForeignCommitDuringRunSurvives;
var
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  WriteHook('post-commit', 'if [ ! -e .git/einmal ]; then touch .git/einmal; echo fremd > Fremd.txt;' +
    ' git add Fremd.txt; git commit -q -m Fremd; fi');
  mResult := Apply(TAtlasVcsSplitProblem.HeadMoved);
  Assert.AreEqual('Fremd', Git(['log', '-1', '--format=%s']));
  Assert.AreEqual('fremd', Git(['show', 'HEAD:Fremd.txt']));
  Assert.AreEqual(Trim(cNeu), Git(['show', mResult.Backup + ':Neu.pas']));
  Assert.AreEqual(cKasseNeu, TFile.ReadAllText(TPath.Combine(FFolder, 'Kasse.pas'), TEncoding.UTF8));
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.Nothing);
end;

procedure TAtlasGitCommitSplitTests.SwitchedBranchIsNotMoved;
var
  mOld, mFirst: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  mOld := Git(['symbolic-ref', 'HEAD']);
  WriteHook('post-commit', 'git branch andere; git symbolic-ref HEAD refs/heads/andere');
  Apply(TAtlasVcsSplitProblem.HeadMoved);
  Assert.AreEqual('refs/heads/andere', Git(['symbolic-ref', 'HEAD']));
  mFirst := Git(['rev-parse', 'HEAD']);
  Assert.AreEqual(mFirst, Git(['rev-parse', mOld]));
  Assert.AreEqual('Erste Änderung', Git(['log', '-1', '--format=%s']));
end;

procedure TAtlasGitCommitSplitTests.LaterSelectionIsRefused;
var
  mBefore: string;
  mStaging: IAtlasVcsStaging;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Git(['add', 'Kasse.pas']);
  FPlan := Default(TAtlasVcsSplitPlan);
  FPlan.StagedFirst := True;
  Assert.IsTrue(Supports(FSplit, IAtlasVcsStaging, mStaging));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mStaging.StagedStamp(FPlan.StagedStamp));
  FPlan.Messages := ['Ausgewählt', 'Rest'];
  Plan('Alt.pas', [[0, 2, 0, 0, cSecondCommit]]);
  Git(['add', 'Neu.pas']);
  mBefore := State;
  Apply(TAtlasVcsSplitProblem.Changed);
  Assert.AreEqual(mBefore, State);
  Git(['reset', '-q', 'Neu.pas']);
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('?? Neu.pas', Git(['status', '--porcelain']));
  // War beim Vorschlag nichts ausgewählt, gerät eine spätere Auswahl auch in keinen Commit.
  FPlan := Default(TAtlasVcsSplitPlan);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mStaging.StagedStamp(FPlan.StagedStamp));
  FPlan.Messages := ['Neu'];
  Plan('Neu.pas', [[0, 0, 0, 2, cFirstCommit]]);
  Write('Extra.pas', cNeu);
  Git(['add', 'Extra.pas']);
  mBefore := State;
  Apply(TAtlasVcsSplitProblem.Changed);
  Assert.AreEqual(mBefore, State);
end;

procedure TAtlasGitCommitSplitTests.NamedBackupSurvivesNextRun;
var
  mBackup: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  WriteHook('pre-commit', 'echo weg > Neu.pas; exit 1');
  mBackup := Git(['rev-parse', Apply(TAtlasVcsSplitProblem.Rejected).Backup]);
  TFile.Delete(TPath.Combine(FFolder, '.git/hooks/pre-commit'));
  FPlan.Files[1].Blocks[0].NewCount := 1;
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual(2, Integer(Length(Git(['for-each-ref', '--format=%(objectname)', 'refs/atlas/split-backup'])
    .Split([#10]))));
  Assert.Contains(Git(['for-each-ref', '--format=%(objectname)', 'refs/atlas/split-backup']), mBackup);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual(mBackup, Git(['for-each-ref', '--format=%(objectname)', 'refs/atlas/split-backup']));
  Assert.AreEqual(Trim(cNeu), Git(['show', mBackup + ':Neu.pas']));
end;

procedure TAtlasGitCommitSplitTests.RejectedRunLeavesOneBackup;
var
  mBefore: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  WriteHook('pre-commit', 'echo weg > Neu.pas; exit 1');
  Apply(TAtlasVcsSplitProblem.Rejected);
  WriteHook('pre-commit', 'exit 1');
  FPlan.Files[1].Blocks[0].NewCount := 1;
  mBefore := State;
  Apply(TAtlasVcsSplitProblem.Rejected);
  Assert.AreEqual(mBefore, State);
end;

procedure TAtlasGitCommitSplitTests.ForeignRepositoryDoesNotBlock;
var
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  ForceDirectories(TPath.Combine(FFolder, 'Fremd'));
  InitGit(FRunner, FGit, TPath.Combine(FFolder, 'Fremd'), 'Andere');
  Write('Fremd/Text.txt', 'x'#10);
  WriteHook('pre-commit', 'echo weg > Neu.pas; exit 1');
  mResult := Apply(TAtlasVcsSplitProblem.Rejected);
  Assert.AreEqual(1, Integer(Length(mResult.NotInBackup)));
  Assert.AreEqual(IncludeTrailingPathDelimiter(TPath.Combine(FFolder, 'Fremd')), mResult.NotInBackup[0]);
  TFile.Delete(TPath.Combine(FFolder, '.git/hooks/pre-commit'));
  Write('Neu.pas', cNeu);
  mResult := Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual(0, Integer(Length(mResult.NotInBackup)));
  Assert.AreEqual('?? Fremd/', Git(['status', '--porcelain']));
end;

procedure TAtlasGitCommitSplitTests.UndoNamesWhatTheBackupMisses;
var
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  ForceDirectories(TPath.Combine(FFolder, 'Fremdes Gerät'));
  InitGit(FRunner, FGit, TPath.Combine(FFolder, 'Fremdes Gerät'), 'Andere');
  Write('Fremdes Gerät/Text.txt', 'x'#10);
  Apply(TAtlasVcsSplitProblem.None);
  Write('Neu.pas', cNeu + '// danach'#10);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, FSplit.Undo(mResult));
  Assert.AreEqual(1, Integer(Length(mResult.ChangedFiles)));
  Assert.AreNotEqual('', mResult.Backup);
  Assert.AreEqual(1, Integer(Length(mResult.NotInBackup)));
  Assert.AreEqual(IncludeTrailingPathDelimiter(TPath.Combine(FFolder, 'Fremdes Gerät')), mResult.NotInBackup[0]);
  Assert.AreEqual('Atlas: working tree before splitting commits', Git(['log', '-1', '--format=%s', mResult.Backup]));
end;

procedure TAtlasGitCommitSplitTests.UnrelatedMixedLineEndingsDoNotBlock;
var
  mBefore: string;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  Git(['config', 'core.autocrlf', 'input']);
  Git(['config', 'core.safecrlf', 'true']);
  Write('Gemischt.txt', 'a'#13#10'b'#10);
  mBefore := State;
  Plan('Gemischt.txt', [[0, 0, 0, 2, cSecondCommit]]);
  mResult := Apply(TAtlasVcsSplitProblem.Rejected);
  Assert.Contains(mResult.Details, 'Gemischt.txt');
  Assert.AreEqual(mBefore, State);
  SetLength(FPlan.Files, 3);
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('?? Gemischt.txt', Git(['status', '--porcelain']));
end;

procedure TAtlasGitCommitSplitTests.FilteredFileIsCommittedAsWhole;
const
  cContent = 'eins'#10'zwei'#10'drei'#10;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  // Wie LFS: Im Repository steht nur ein Verweis.
  Git(['config', 'filter.verweis.clean', 'echo verweis; wc -c']);
  Write('.gitattributes', '*.txt filter=verweis'#10);
  Write('Gross.txt', 'eins'#10);
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Start']);
  Write('Gross.txt', cContent);
  FPlan.Messages := ['Inhalt'];
  Plan('Gross.txt', [[0, 2, 0, 3, cFirstCommit]]);
  FPlan.Files[0].Stamp := TAtlasVcsSplitContent.Stamp(TEncoding.UTF8.GetBytes(cContent));
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('verweis'#10'15', Git(['show', 'HEAD:Gross.txt']).Replace(' ', ''));
end;

procedure TAtlasGitCommitSplitTests.FolderInPlaceOfFile;
var
  mBefore: string;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Write('Teil', cAlt);
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Start']);
  TFile.Delete(TPath.Combine(FFolder, 'Teil'));
  ForceDirectories(TPath.Combine(FFolder, 'Teil'));
  Write('Teil/Neu.pas', cNeu);
  FPlan.Messages := ['Ordner', 'Datei weg'];
  Plan('Teil/Neu.pas', [[0, 0, 0, 2, cFirstCommit]]);
  Plan('Teil', [[0, 2, 0, 0, cSecondCommit]]);
  mBefore := State;
  mResult := Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual(2, Integer(Length(mResult.Commits)));
  Assert.AreEqual(Git(['rev-parse', 'HEAD']), mResult.Commits[0]);
  Assert.AreEqual('', mResult.Commits[1]);
  Assert.AreEqual('Teil/Neu.pas', Git(['ls-tree', '-r', '--name-only', 'HEAD']));
  Assert.AreEqual('', Git(['status', '--porcelain']));
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual(mBefore, State);
end;

procedure TAtlasGitCommitSplitTests.RejectedSecondSplitKeepsUndo;
var
  mStart, mAfterFirst: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  mStart := Git(['rev-parse', 'HEAD']);
  Apply(TAtlasVcsSplitProblem.None);
  Write('Neu.pas', cNeu + #10);
  FPlan := Default(TAtlasVcsSplitPlan);
  FPlan.Messages := ['Leerzeile'];
  Plan('Neu.pas', [[2, 0, 2, 1, cFirstCommit]]);
  WriteHook('commit-msg', 'exit 1');
  mAfterFirst := State;
  Apply(TAtlasVcsSplitProblem.Rejected);
  Assert.AreEqual(mAfterFirst, State);
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual(mStart, Git(['rev-parse', 'HEAD']));
end;

procedure TAtlasGitCommitSplitTests.TrackedButIgnoredFileIsCommitted;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Write('.gitignore', '*.res'#10);
  Write('App.res', 'a'#0'b');
  Git(['add', '-A', '-f']);
  Git(['commit', '-q', '-m', 'Start']);
  Write('App.res', 'a'#0'c');
  FPlan.Messages := ['Ressource'];
  Plan('App.res', [[0, 0, 0, 0, cFirstCommit]]);
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('App.res', Git(['diff-tree', '-r', '--no-commit-id', '--name-only', 'HEAD']));
  Assert.AreEqual('', Git(['status', '--porcelain']));
end;

procedure TAtlasGitCommitSplitTests.SparseCheckoutKeepsOtherFolders;
var
  mBefore: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ForceDirectories(TPath.Combine(FFolder, 'Fern'));
  ForceDirectories(TPath.Combine(FFolder, 'Nah'));
  Write('Fern/Weit.pas', cAlt);
  Write('Nah/Kasse.pas', cKasse);
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', 'Start']);
  Git(['sparse-checkout', 'set', 'Nah']);
  Assert.IsFalse(FileExists(TPath.Combine(FFolder, 'Fern/Weit.pas')));
  Write('Nah/Kasse.pas', cKasseNeu);
  FPlan.Messages := ['Nah'];
  Plan('Nah/Kasse.pas', [[1, 1, 1, 1, cFirstCommit], [4, 0, 4, 1, cFirstCommit]]);
  mBefore := State;
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('Nah/Kasse.pas', Git(['diff-tree', '-r', '--no-commit-id', '--name-only', 'HEAD']));
  Assert.AreEqual('', Git(['status', '--porcelain']));
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual(mBefore, State);
end;

procedure TAtlasGitCommitSplitTests.SplitIndexIsRead;
var
  mBefore: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  Git(['config', 'core.splitIndex', 'true']);
  ChangeThreeFiles;
  Git(['update-index', '--split-index']);
  mBefore := State;
  Apply(TAtlasVcsSplitProblem.None);
  Assert.AreEqual('', Git(['status', '--porcelain']));
  ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
  Assert.AreEqual(mBefore, State);
end;

procedure TAtlasGitCommitSplitTests.FolderWithUmlautAndSpace;
var
  mMain, mBefore: string;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  mMain := FFolder;
  FFolder := TPath.Combine(mMain, 'Prüfung ä');
  try
    ForceDirectories(FFolder);
    InitGit(FRunner, FGit, FFolder, 'Atlas Test');
    FSplit := TAtlasGitVersionControl.Create(FFolder, FRunner, FGit) as IAtlasVcsCommitSplit;
    ChangeThreeFiles;
    mBefore := State;
    Apply(TAtlasVcsSplitProblem.None);
    Assert.AreEqual('', Git(['status', '--porcelain']));
    ExpectSplitUndo(FSplit, TAtlasVcsSplitProblem.None);
    Assert.AreEqual(mBefore, State);
  finally
    FFolder := mMain;
  end;
end;

procedure TAtlasGitCommitSplitTests.TimedOutCommitIsTakenBack;
var
  mBefore, mLock: string;
  mRunner: IAtlasVcsRunner;
  mSplit: IAtlasVcsCommitSplit;
  mResult: TAtlasVcsSplitResult;
begin
  if FGit = '' then
  begin
    Exit;
  end;
  ChangeThreeFiles;
  mLock := TPath.Combine(FFolder, '.git/index.lock');
  mRunner := TTimeoutRunner.Create(FRunner, 'commit --quiet', mLock, 2);
  mSplit := TAtlasGitVersionControl.Create(FFolder, mRunner, FGit) as IAtlasVcsCommitSplit;
  mBefore := State;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, mSplit.Apply(FPlan, mResult));
  Assert.IsFalse(FileExists(mLock), 'die eigene Sperre ist weg');
  Assert.AreEqual(mBefore, State);
end;

{ TAtlasGitCommitSplitToolTests }

procedure TAtlasGitCommitSplitToolTests.MissingToolIsReported;
var
  mSplit: IAtlasVcsCommitSplit;
  mResult: TAtlasVcsSplitResult;
  mProblem: TAtlasVcsSplitProblem;
begin
  mSplit := TAtlasGitVersionControl.Create(Root, TFakeRunner.Create, '') as IAtlasVcsCommitSplit;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mSplit.Apply(Default(TAtlasVcsSplitPlan), mResult));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mSplit.UndoState(mProblem));
end;

procedure TAtlasGitCommitSplitToolTests.TimeoutIsReported;
var
  mRunner: TFakeRunner;
  mKeep: IAtlasVcsRunner;
  mSplit: IAtlasVcsCommitSplit;
  mResult: TAtlasVcsSplitResult;
begin
  mRunner := TFakeRunner.Create;
  mKeep := mRunner;
  mRunner.Outcome := TAtlasVcsOutcome.TimedOut;
  mSplit := TAtlasGitVersionControl.Create(Root, mKeep, 'git') as IAtlasVcsCommitSplit;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, mSplit.Apply(Default(TAtlasVcsSplitPlan), mResult));
  Assert.AreEqual(Cardinal(TAtlasVcsBranchStep.cLongTimeoutMs), mRunner.Timeouts[0]);
end;

procedure TAtlasGitCommitSplitToolTests.RunFileIsReplacedInOneStep;
var
  mFolder, mRunFile, mNewFile: string;
  mCalls: TAtlasGitSplitCalls;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Split-' + TGUID.NewGuid.ToString.Substring(1, 8));
  mRunFile := TPath.Combine(mFolder, TAtlasGitSplitCalls.cRunFile);
  mNewFile := TPath.Combine(mFolder, TAtlasGitSplitCalls.cNewRunFile);
  // Ein Ordner dieses Namens lässt das Schreiben scheitern.
  ForceDirectories(mNewFile);
  mCalls := TAtlasGitSplitCalls.Create(nil, mFolder, mFolder);
  try
    TFile.WriteAllText(mRunFile, 'eins baum', TEncoding.ASCII);
    Assert.WillRaiseDescendant(
      procedure
      begin
        mCalls.Announce('zwei', 'baum');
      end, Exception);
    Assert.AreEqual('eins baum', TFile.ReadAllText(mRunFile, TEncoding.ASCII));
    RemoveDir(mNewFile);
    mCalls.Announce('zwei', 'baum');
    Assert.AreEqual('zwei baum', TFile.ReadAllText(mRunFile, TEncoding.ASCII));
    Assert.IsFalse(FileExists(mNewFile), mNewFile);
  finally
    mCalls.Free;
    RemoveFolder(mFolder);
  end;
end;

procedure TAtlasGitCommitSplitToolTests.LinkedWorktreesKeepTheirOwnBackup;

  /// <summary>Referenz der Sicherung des verknüpften Arbeitsverzeichnisses AName.</summary>
  function RefFor(const AMain, AName: string): string;
  var
    mFolder: string;
    mCalls: TAtlasGitSplitCalls;
  begin
    mFolder := TPath.Combine(AMain, AName);
    ForceDirectories(mFolder);
    TFile.WriteAllText(TPath.Combine(mFolder, 'commondir'), '../..', TEncoding.ASCII);
    mCalls := TAtlasGitSplitCalls.Create(nil, mFolder, mFolder);
    try
      Result := mCalls.BackupRef;
    finally
      mCalls.Free;
    end;
  end;

var
  mMain: string;
begin
  mMain := TPath.Combine(TPath.GetTempPath, 'Atlas-Split-' + TGUID.NewGuid.ToString.Substring(1, 8));
  try
    Assert.AreNotEqual(RefFor(mMain, 'v1.0'), RefFor(mMain, 'v1-0'));
    Assert.AreNotEqual(RefFor(mMain, 'v1-002E0'), RefFor(mMain, 'v1.0'));
    Assert.AreEqual('refs/atlas/split-backup/worktrees/haupt_2', RefFor(mMain, 'haupt_2'));
  finally
    RemoveFolder(mMain);
  end;
end;

end.
