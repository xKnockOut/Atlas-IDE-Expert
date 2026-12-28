/// <summary>Zeitlimit und Abbruch schreibender Aufrufe von git und svn: welches Zeitlimit gilt, welche Sperre
/// danach weg ist, und Holen in zwei Schritten.</summary>
unit Atlas.VersionControl.Repository.Providers.Interrupted.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.TestSupport;

type
  /// <summary>Anbieter mit einem Prozessläufer-Ersatz in einem Ordner mit .git.</summary>
  [TestFixture]
  TAtlasVcsInterruptedTests = class
  private
    FRunner: TFakeRunner;
    FRunnerRef: IAtlasVcsRunner;
    FFolder: string;
    /// <summary>Git-Anbieter in FFolder mit 5 s Zeitlimit.</summary>
    function Git: IAtlasVersionControl;
    /// <summary>SVN-Anbieter in FFolder mit 5 s Zeitlimit.</summary>
    function Svn: IAtlasVersionControl;
    /// <summary>Datei AName unter .git.</summary>
    function GitFile(const AName: string): string;
    /// <summary>Aufruf AIndex (ohne die festen Optionen) hat das Zeitlimit ATimeoutMs.</summary>
    procedure AssertCall(AIndex: Integer; const ACall: string; ATimeoutMs: Cardinal);
  public
    /// <summary>Neuer Ordner mit .git und ein Prozessläufer-Ersatz.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt beides frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Lange Schritte und der Wechsel des Branches: 10 min, andere das Zeitlimit des Anbieters.</summary>
    [Test]
    procedure GitWritingStepsAreLong;
    /// <summary>Ein abgebrochener Merge lässt keine index.lock zurück.</summary>
    [Test]
    [TestCase('TimedOut', 'TimedOut')]
    [TestCase('Cancelled', 'Cancelled')]
    procedure GitRemovesItsLockAfterAbort(const AOutcome: string);
    /// <summary>Eine Sperre, die es vorher schon gab, gehört einem anderen git; nach einem Fehler räumt git selbst
    /// auf.</summary>
    [Test]
    procedure GitKeepsForeignLock;
    /// <summary>Holen: Abruf mit dem Zeitlimit des Aufrufers, Vorspulen auf den geholten Commit mit dem langen.
    /// </summary>
    [Test]
    procedure GitPullFetchesThenFastForwards;
    /// <summary>Ohne verfolgten Branch, mit mehreren und mit unlesbarer FETCH_HEAD wird nichts zusammengeführt.
    /// </summary>
    [Test]
    [TestCase('Missing', '-')]
    [TestCase('Other', '%1	not-for-merge	branch main')]
    [TestCase('Two', '%1		branch a|%2		branch b')]
    [TestCase('Broken', 'kaputt		branch a')]
    procedure GitPullNeedsOneCommit(const AFetchHead: string);
    /// <summary>Mit submodule.recurse zieht Holen die Submodule nach, sonst nicht.</summary>
    [Test]
    procedure GitPullUpdatesSubmodulesWhenConfigured;
    /// <summary>svn update und switch: 10 min; nach dem Zeitlimit hebt cleanup die Sperren auf.</summary>
    [Test]
    procedure SvnCleansUpAfterTimeout;
    /// <summary>Endet die IDE, räumt cleanup trotzdem auf, aber nur kurz; altes svn ohne --include-externals.
    /// </summary>
    [Test]
    procedure SvnCleansUpAfterCancel;
    /// <summary>Nach Erfolg, einem Fehler und einem abgebrochenen Aufruf am Server gibt es nichts aufzuräumen.
    /// </summary>
    [Test]
    procedure SvnCleansUpOnlyTheWorkingCopy;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.TypInfo,
  Atlas.Tests.TempFolder,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn;

const
  /// <summary>Zeitlimit der Anbieter in diesen Tests.</summary>
  cShort = 5000;
  /// <summary>Lange Schritte.</summary>
  cLong = TAtlasVcsBranchStep.cLongTimeoutMs;
  cLock = 'index.lock';

type
  /// <summary>Hinterlässt nach jedem Aufruf die Sperre LockName, wie ein git, das mittendrin endet.</summary>
  TLockingRunner = class(TFakeRunner, IAtlasVcsRunner)
  public
    /// <summary>Vollständiger Name der Sperre.</summary>
    LockName: string;
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

{ TLockingRunner }

function TLockingRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Result := inherited Run(AExecutable, AArguments, AWorkingDir, ATimeoutMs);
  TFile.WriteAllText(LockName, '');
end;

/// <summary>Führt AArguments über AVcs als Schritt aus; ALong wählt das lange Zeitlimit.</summary>
function RunStep(const AVcs: IAtlasVersionControl; const AArguments: TArray<string>; ALong: Boolean): TAtlasVcsOutcome;
var
  mBranching: IAtlasVcsBranching;
begin
  Assert.IsTrue(Supports(AVcs, IAtlasVcsBranching, mBranching));
  Result := mBranching.RunStep(TAtlasVcsBranchStep.Make(AArguments, False, False, ALong));
end;

/// <summary>Holen über AVcs.</summary>
function Pull(const AVcs: IAtlasVersionControl): TAtlasVcsOutcome;
var
  mUpdate: IAtlasVcsUpdate;
begin
  Assert.IsTrue(Supports(AVcs, IAtlasVcsUpdate, mUpdate));
  Result := mUpdate.Pull;
end;

{ TAtlasVcsInterruptedTests }

procedure TAtlasVcsInterruptedTests.Setup;
begin
  FRunner := TFakeRunner.Create;
  FRunnerRef := FRunner;
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Abbruch-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, '.git'));
end;

procedure TAtlasVcsInterruptedTests.TearDown;
begin
  FRunner := nil;
  FRunnerRef := nil;
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasVcsInterruptedTests.Git: IAtlasVersionControl;
begin
  Result := TAtlasGitVersionControl.Create(FFolder, FRunnerRef, 'git.exe', cShort);
end;

function TAtlasVcsInterruptedTests.Svn: IAtlasVersionControl;
begin
  Result := TAtlasSvnVersionControl.Create(FFolder, FRunnerRef, 'svn.exe', cShort, '');
end;

function TAtlasVcsInterruptedTests.GitFile(const AName: string): string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, '.git'), AName);
end;

procedure TAtlasVcsInterruptedTests.AssertCall(AIndex: Integer; const ACall: string; ATimeoutMs: Cardinal);
begin
  Assert.IsTrue(AIndex < Length(FRunner.Calls), ACall);
  Assert.AreEqual(ACall, FRunner.Calls[AIndex].Replace(cGitPrefix, '').Replace(cGitRemotePrefix, ''));
  Assert.AreEqual<Cardinal>(ATimeoutMs, FRunner.Timeouts[AIndex], ACall);
end;

procedure TAtlasVcsInterruptedTests.GitWritingStepsAreLong;
var
  mBranching: IAtlasVcsBranching;
begin
  RunStep(Git, ['checkout', 'x'], True);
  AssertCall(0, 'checkout x', cLong);
  RunStep(Git, ['branch', 'x'], False);
  AssertCall(1, 'branch x', cShort);
  Assert.IsTrue(Supports(Git, IAtlasVcsBranching, mBranching));
  mBranching.SwitchBranch('feature/x');
  AssertCall(2, 'checkout --quiet feature/x --', cLong);
end;

procedure TAtlasVcsInterruptedTests.GitRemovesItsLockAfterAbort(const AOutcome: string);
var
  mRunner: TLockingRunner;
  mOutcome: TAtlasVcsOutcome;
begin
  mOutcome := TAtlasVcsOutcome(GetEnumValue(TypeInfo(TAtlasVcsOutcome), AOutcome));
  mRunner := TLockingRunner.Create;
  FRunner := mRunner;
  FRunnerRef := mRunner;
  mRunner.LockName := GitFile(cLock);
  mRunner.Fail('merge', mOutcome);
  Assert.AreEqual<TAtlasVcsOutcome>(mOutcome, RunStep(Git, ['merge', 'x'], True));
  Assert.IsFalse(TFile.Exists(mRunner.LockName), 'sonst scheitert schon merge --abort');
end;

procedure TAtlasVcsInterruptedTests.GitKeepsForeignLock;
var
  mRunner: TLockingRunner;
begin
  mRunner := TLockingRunner.Create;
  FRunner := mRunner;
  FRunnerRef := mRunner;
  mRunner.LockName := GitFile(cLock);
  mRunner.Fail('merge', TAtlasVcsOutcome.TimedOut);
  TFile.WriteAllText(mRunner.LockName, 'fremd');
  RunStep(Git, ['merge', 'x'], True);
  Assert.IsTrue(TFile.Exists(mRunner.LockName), 'vorher schon da');
  TFile.Delete(mRunner.LockName);
  mRunner.Fail('merge', TAtlasVcsOutcome.Failed);
  RunStep(Git, ['merge', 'x'], True);
  Assert.IsTrue(TFile.Exists(mRunner.LockName), 'git endete selbst: die Sperre gehört einem anderen');
end;

procedure TAtlasVcsInterruptedTests.GitPullFetchesThenFastForwards;
begin
  TFile.WriteAllText(GitFile('FETCH_HEAD'), cHash1 + #9#9'branch ''x'' of /srv/x'#10 + cHash2 +
    #9'not-for-merge'#9'branch ''main'' of /srv/x'#10);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, Pull(Git));
  Assert.AreEqual(2, Integer(Length(FRunner.Calls)));
  AssertCall(0, 'fetch --quiet', cShort);
  Assert.IsTrue(FRunner.Calls[0].StartsWith(cGitRemotePrefix), 'ohne Rückfrage nach Zugangsdaten');
  AssertCall(1, 'merge --ff-only --quiet ' + cHash1, cLong);
  Assert.AreEqual(FFolder, FRunner.WorkingDirs[1]);
  FRunner.Fail('merge', TAtlasVcsOutcome.Failed);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, Pull(Git), 'Branch weicht ab');
  FRunner.Fail('fetch', TAtlasVcsOutcome.TimedOut);
  FRunner.Calls := nil;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, Pull(Git));
  Assert.AreEqual(1, Integer(Length(FRunner.Calls)), 'nichts geholt, nichts zusammenführen');
end;

procedure TAtlasVcsInterruptedTests.GitPullNeedsOneCommit(const AFetchHead: string);
begin
  if AFetchHead <> '-' then
  begin
    TFile.WriteAllText(GitFile('FETCH_HEAD'), AFetchHead.Replace('%1', cHash1).Replace('%2', cHash2)
      .Replace('\t', #9).Replace('|', #10) + #10);
  end;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, Pull(Git));
  Assert.AreEqual(1, Integer(Length(FRunner.Calls)), 'nur der Abruf');
end;

procedure TAtlasVcsInterruptedTests.GitPullUpdatesSubmodulesWhenConfigured;
begin
  TFile.WriteAllText(GitFile('FETCH_HEAD'), cHash1 + #9#9'branch ''x'' of /srv/x'#10);
  TFile.WriteAllText(TPath.Combine(FFolder, '.gitmodules'), '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, Pull(Git));
  Assert.AreEqual(3, Integer(Length(FRunner.Calls)), 'nur gefragt');
  FRunner.Calls := nil;
  FRunner.Timeouts := nil;
  FRunner.Answer('config', 'true'#10);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, Pull(Git));
  AssertCall(3, 'submodule update --recursive', cLong);
end;

procedure TAtlasVcsInterruptedTests.SvnCleansUpAfterTimeout;
begin
  FRunner.Fail('update', TAtlasVcsOutcome.TimedOut);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, Pull(Svn));
  AssertCall(0, 'update . --non-interactive', cLong);
  AssertCall(1, 'cleanup --include-externals . --non-interactive', cLong);
  Assert.AreEqual(FFolder, FRunner.WorkingDirs[1]);
  Assert.AreEqual(2, Integer(Length(FRunner.Calls)));
  FRunner.Fail('switch', TAtlasVcsOutcome.TimedOut);
  RunStep(Svn, ['switch', '^/trunk'], True);
  AssertCall(3, 'cleanup --include-externals . --non-interactive', cLong);
end;

procedure TAtlasVcsInterruptedTests.SvnCleansUpAfterCancel;
begin
  FRunner.Fail('switch', TAtlasVcsOutcome.Cancelled);
  FRunner.Fail('cleanup', TAtlasVcsOutcome.Failed);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Cancelled, RunStep(Svn, ['switch', '^/trunk'], True));
  AssertCall(1, 'cleanup --include-externals . --non-interactive', TAtlasVcsCommand.cDefaultTimeoutMs);
  AssertCall(2, 'cleanup . --non-interactive', TAtlasVcsCommand.cDefaultTimeoutMs);
end;

procedure TAtlasVcsInterruptedTests.SvnCleansUpOnlyTheWorkingCopy;
begin
  Pull(Svn);
  FRunner.Fail('update', TAtlasVcsOutcome.Failed);
  Pull(Svn);
  Assert.AreEqual(2, Integer(Length(FRunner.Calls)));
  FRunner.Fail('copy', TAtlasVcsOutcome.TimedOut);
  RunStep(Svn, ['copy', '^/trunk', '^/branches/x'], False);
  AssertCall(2, 'copy ^/trunk ^/branches/x --non-interactive', cShort);
  Assert.AreEqual(3, Integer(Length(FRunner.Calls)), 'copy am Server sperrt nichts');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsInterruptedTests);

end.
