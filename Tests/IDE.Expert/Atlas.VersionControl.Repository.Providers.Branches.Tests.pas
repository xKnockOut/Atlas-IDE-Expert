/// <summary>Branches und ihr Abstand bei Git und SVN (#2586) mit aufgezeichneten Ausgaben: Ort und Verhalten aus
/// vcs.branch.svn.location, Abstand über svn mergeinfo, Übersicht mit Worktrees und gleichwertigem Inhalt.</summary>
unit Atlas.VersionControl.Repository.Providers.Branches.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>AllBranches, Distance und IAtlasVcsBranchOverview von Git und SVN.</summary>
  [TestFixture]
  TAtlasVcsProviderBranchesTests = class
  public
    /// <summary>SVN listet am eingestellten Ort und erkennt den Branch der Arbeitskopie.</summary>
    [Test]
    procedure SvnListsConfiguredPlace;
    /// <summary>Ein Muster ohne eigenen Ordner je Branch und ein Pfad ohne Layout listen nichts.</summary>
    [Test]
    procedure SvnPlaceWithoutFolderFails;
    /// <summary>Gesamt-Checkout: Es gilt der Branch-Ordner über dem gefragten Ordner.</summary>
    [Test]
    procedure SvnScopeDecidesInWholeCheckout;
    /// <summary>Voraus und zurück sind die nicht übernommenen Revisionen aus svn mergeinfo.</summary>
    [Test]
    procedure SvnDistanceCountsEligibleRevisions;
    /// <summary>Ohne lesbare Antwort bleibt der Abstand unbekannt.</summary>
    [Test]
    procedure SvnDistanceUnknownOnFailure;
    /// <summary>Die Übersicht von SVN nennt letzte Revision und Stand.</summary>
    [Test]
    procedure SvnOverviewMeasuresBranches;
    /// <summary>Ein eben angelegter SVN-Branch ohne eigene Revision ist nicht gemergt; ohne lesbares Protokoll bleibt
    /// der Stand unbekannt.</summary>
    [Test]
    procedure SvnUnusedBranchIsNotContained;
    /// <summary>SVN: Nach dem Umbenennen endet der Verlauf an der Kopie; was der Hauptbranch vermerkt hat, zählt
    /// trotzdem als gemergt.</summary>
    [Test]
    procedure SvnRenamedBranchStaysContained;
    /// <summary>svn info schreibt den Branch der Arbeitskopie mit %XX, svn list nicht: Er ist trotzdem der aktuelle.
    /// </summary>
    [Test]
    procedure SvnFindsCurrentBranchWithUmlaut;
    /// <summary>Die Übersicht von Git nennt Worktrees und misst erst auf Anfrage.</summary>
    [Test]
    procedure GitOverviewListsWorktrees;
    /// <summary>Git trennt enthalten, gleichwertig enthalten und nicht gemergt.</summary>
    [Test]
    procedure GitMeasuresMergeState;
    /// <summary>Vor dem Löschen fragt Git jedes Remote einmal, welche Branches es noch hat; ohne Antwort bleibt der
    /// Stand.</summary>
    [Test]
    procedure GitChecksServer;
    /// <summary>SVN merkt sich vor dem Löschen die Revision des Servers.</summary>
    [Test]
    procedure SvnChecksServer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.Core.VersionControl.TestSupport;

const
  cGitPrefix = '--no-optional-locks -c core.quotepath=off -c color.ui=false ';
  /// <summary>Aufruf, mit dem SVN den Pfad der Arbeitskopie erfragt.</summary>
  cSvnWhere = 'info --show-item relative-url . --non-interactive';
  /// <summary>svn log -q eines Branches mit eigener Revision 61 und dem Anlegen in 57.</summary>
  cSvnOwnLog = '-----'#10'r61 | marco | 2026-12-02 10:00:00 +0000'#10'-----'#10 +
    'r57 | marco | 2026-12-01 10:00:00 +0000'#10'-----'#10;

/// <summary>Optionen mit dem Ort ALocation.</summary>
function PlaceOptions(const ALocation: string): TAtlasVcsSvnBranchOptions;
begin
  Result := TAtlasVcsSvnBranchOptions.Default;
  Result.Location := ALocation;
end;

/// <summary>SVN-Anbieter an Root, dessen Arbeitskopie auf ARelativeUrl zeigt; AScope ist der gefragte Ordner.</summary>
function SvnAt(ARunner: TFakeRunner; const ARelativeUrl, AScope: string): IAtlasVersionControl;
begin
  ARunner.Answer('info .', ARelativeUrl + #10);
  Result := TAtlasSvnVersionControl.Create(Root, ARunner, 'svn.exe', 5000, AScope);
end;

/// <summary>Geschichte des Anbieters AVcs.</summary>
function HistoryOf(const AVcs: IAtlasVersionControl): IAtlasVcsHistory;
begin
  Assert.IsTrue(Supports(AVcs, IAtlasVcsHistory, Result), 'IAtlasVcsHistory');
end;

/// <summary>Branch-Übersicht des Anbieters AVcs.</summary>
function OverviewOf(const AVcs: IAtlasVersionControl): IAtlasVcsBranchOverview;
begin
  Assert.IsTrue(Supports(AVcs, IAtlasVcsBranchOverview, Result), 'IAtlasVcsBranchOverview');
end;

{ TAtlasVcsProviderBranchesTests }

procedure TAtlasVcsProviderBranchesTests.SvnListsConfiguredPlace;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRefs: TArray<TAtlasVcsRef>;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('list', cSvnListSample);
  mVcs := SvnAt(mRunner, '^/Kasse/zweige/release-2/src', '');
  // zweige ist kein übliches Layout: Der Ort steht fest in der Einstellung.
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    HistoryOf(mVcs).AllBranches(PlaceOptions('^/Kasse/zweige/{name}'), mRefs));
  Assert.AreEqual(cSvnWhere, mRunner.Calls[0]);
  Assert.AreEqual('list --xml ^/Kasse/zweige --non-interactive', mRunner.Calls[1]);
  Assert.AreEqual(2, Integer(Length(mRefs)));
  Assert.IsFalse(mRefs[0].Current);
  Assert.IsTrue(mRefs[1].Current, 'Arbeitskopie in einem Unterordner von release-2');
  Assert.AreEqual('57', mRefs[0].Revision);
  mRunner.Answers[1] := '^/Kasse/trunk';
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    HistoryOf(mVcs).AllBranches(TAtlasVcsSvnBranchOptions.Default, mRefs));
  Assert.AreEqual('list --xml ^/Kasse/branches --non-interactive', mRunner.Calls[3], 'Projektwurzel vor branches');
  Assert.IsFalse(mRefs[1].Current, 'trunk');
end;

procedure TAtlasVcsProviderBranchesTests.SvnPlaceWithoutFolderFails;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRefs: TArray<TAtlasVcsRef>;
  mFolder: string;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('list', cSvnListSample);
  mVcs := SvnAt(mRunner, '^/Kasse/trunk', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    HistoryOf(mVcs).AllBranches(PlaceOptions('^/Kasse/{name}/quellen'), mRefs));
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)), 'ohne svn list');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OverviewOf(mVcs).BranchesFolder(PlaceOptions('^/Kasse/{name}/quellen'), mFolder));
  Assert.AreEqual('', mFolder);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OverviewOf(mVcs).BranchesFolder(TAtlasVcsSvnBranchOptions.Default, mFolder));
  Assert.AreEqual('Kasse/branches', mFolder);
  mRunner.Answers[1] := '^/sonstiges';
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    HistoryOf(mVcs).AllBranches(TAtlasVcsSvnBranchOptions.Default, mRefs), 'ohne Layout keine Projektwurzel');
  Assert.AreEqual(0, Integer(Length(mRefs)));
end;

procedure TAtlasVcsProviderBranchesTests.SvnScopeDecidesInWholeCheckout;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRefs: TArray<TAtlasVcsRef>;
  mScope: string;
begin
  mScope := Under('Kasse/branches/release-2/Src');
  mRunner := TFakeRunner.Create;
  mRunner.Answer('list', cSvnListSample);
  mRunner.Answer('info ' + mScope, '^/Kasse/branches/release-2/Src');
  mVcs := SvnAt(mRunner, '^/', mScope);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    HistoryOf(mVcs).AllBranches(TAtlasVcsSvnBranchOptions.Default, mRefs));
  Assert.AreEqual('list --xml ^/Kasse/branches --non-interactive', mRunner.Calls[2]);
  Assert.IsTrue(mRefs[1].Current, 'release-2');
end;

procedure TAtlasVcsProviderBranchesTests.SvnDistanceCountsEligibleRevisions;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mAhead, mBehind: Integer;
begin
  mRunner := TFakeRunner.Create;
  // Letztes Argument ist das Ziel: nach trunk = voraus, in den Branch = zurück.
  mRunner.Answer('mergeinfo ^/Kasse/trunk@', 'r57'#10'r61'#10);
  mRunner.Answer('mergeinfo ^/Kasse/branches/ATL-12@', 'r60'#10);
  mVcs := SvnAt(mRunner, '^/Kasse/trunk', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    HistoryOf(mVcs).Distance('ATL-12', '', TAtlasVcsSvnBranchOptions.Default, mAhead, mBehind));
  Assert.AreEqual(2, mAhead);
  Assert.AreEqual(1, mBehind);
  Assert.AreEqual(cSvnWhere, mRunner.Calls[0]);
  Assert.AreEqual('mergeinfo --show-revs eligible ^/Kasse/branches/ATL-12@ ^/Kasse/trunk@ --non-interactive',
    mRunner.Calls[1]);
  Assert.AreEqual('mergeinfo --show-revs eligible ^/Kasse/trunk@ ^/Kasse/branches/ATL-12@ --non-interactive',
    mRunner.Calls[2]);
  // Eigener Hauptbranch, relativ zur Projektwurzel.
  mRunner.Answer('mergeinfo ^/Kasse/branches/release-2@', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, HistoryOf(mVcs).Distance('ATL-12', 'branches/release-2',
    TAtlasVcsSvnBranchOptions.Default, mAhead, mBehind));
  Assert.AreEqual(0, mAhead, 'alles übernommen');
end;

procedure TAtlasVcsProviderBranchesTests.SvnDistanceUnknownOnFailure;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mAhead, mBehind: Integer;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('mergeinfo', 'svn: kaputt'#10);
  mVcs := SvnAt(mRunner, '^/Kasse/trunk', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    HistoryOf(mVcs).Distance('ATL-12', 'trunk', TAtlasVcsSvnBranchOptions.Default, mAhead, mBehind));
  Assert.AreEqual(-1, mAhead);
  Assert.AreEqual(-1, mBehind);
  mRunner.Calls := nil;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    HistoryOf(mVcs).Distance('--all', 'trunk', TAtlasVcsSvnBranchOptions.Default, mAhead, mBehind), 'unsicherer Name');
  Assert.AreEqual(0, Integer(Length(mRunner.Calls)), 'ohne Prozess');
end;

procedure TAtlasVcsProviderBranchesTests.SvnOverviewMeasuresBranches;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('list', cSvnListSample);
  mRunner.Answer('mergeinfo ^/Kasse/trunk@', '');
  mRunner.Answer('mergeinfo', 'r60'#10);
  mRunner.Answer('log', cSvnOwnLog);
  mVcs := SvnAt(mRunner, '^/Kasse/branches/release-2', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OverviewOf(mVcs).ListBranches(TAtlasVcsSvnBranchOptions.Default, mBranches));
  Assert.AreEqual(2, Integer(Length(mBranches)));
  Assert.AreEqual('ATL-12-tracker', mBranches[0].Name);
  Assert.AreEqual('ATL-12-tracker', mBranches[0].LocalName);
  Assert.AreEqual('57', mBranches[0].Tip);
  Assert.IsTrue(mBranches[0].TipDate > 0, 'Zeit');
  Assert.AreEqual('marco', mBranches[0].Author);
  Assert.IsTrue(mBranches[0].Remote, 'liegt auf dem Server');
  Assert.IsTrue(mBranches[1].Current);
  Assert.AreEqual(-1, mBranches[0].Ahead, 'erst MeasureBranch misst');
  Assert.IsTrue(mBranches[0].State = TAtlasVcsBranchMergeState.Unknown);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OverviewOf(mVcs).MeasureBranch('trunk', TAtlasVcsSvnBranchOptions.Default, mBranches[0]));
  Assert.AreEqual(0, mBranches[0].Ahead);
  Assert.AreEqual(1, mBranches[0].Behind);
  Assert.IsTrue(mBranches[0].State = TAtlasVcsBranchMergeState.Contained);
end;

procedure TAtlasVcsProviderBranchesTests.SvnUnusedBranchIsNotContained;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mBranch: TAtlasVcsBranchStatus;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('mergeinfo', '');
  mRunner.Answer('log', '-----'#10'r57 | marco | 2026-12-01 10:00:00 +0000'#10'-----'#10);
  mVcs := SvnAt(mRunner, '^/Kasse/trunk', '');
  mBranch := Default(TAtlasVcsBranchStatus);
  mBranch.Name := 'KASSE-50';
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OverviewOf(mVcs).MeasureBranch('trunk', TAtlasVcsSvnBranchOptions.Default, mBranch));
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Unused);
  Assert.AreEqual('log -q --stop-on-copy -l 2 ^/Kasse/branches/KASSE-50@ --non-interactive',
    mRunner.Calls[High(mRunner.Calls) - 1]);
  Assert.AreEqual('mergeinfo --show-revs merged ^/Kasse/branches/KASSE-50@ ^/Kasse/trunk@ --non-interactive',
    mRunner.Calls[High(mRunner.Calls)]);
  mRunner.Fail('log', TAtlasVcsOutcome.LoginNeeded);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.LoginNeeded,
    OverviewOf(mVcs).MeasureBranch('trunk', TAtlasVcsSvnBranchOptions.Default, mBranch));
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Unknown);
end;

procedure TAtlasVcsProviderBranchesTests.SvnRenamedBranchStaysContained;
var
  mRunner: TVcsPartRunner;
  mVcs: IAtlasVersionControl;
  mBranch: TAtlasVcsBranchStatus;
begin
  mRunner := TVcsPartRunner.Create;
  mRunner.Answer('--show-revs merged', 'r19'#10'r20'#10);
  mRunner.Answer('--stop-on-copy', '-----'#10'r57 | marco | 2026-12-01 10:00:00 +0000'#10'-----'#10);
  mRunner.Answer('relative-url', '^/Kasse/trunk'#10);
  mVcs := TAtlasSvnVersionControl.Create(Root, mRunner, 'svn.exe', 5000, '');
  mBranch := Default(TAtlasVcsBranchStatus);
  mBranch.Name := 'KASSE-50';
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OverviewOf(mVcs).MeasureBranch('trunk', TAtlasVcsSvnBranchOptions.Default, mBranch));
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Contained);
end;

procedure TAtlasVcsProviderBranchesTests.SvnFindsCurrentBranchWithUmlaut;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mRefs: TArray<TAtlasVcsRef>;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('list', '<?xml version="1.0"?><lists><list path="x">' +
    '<entry kind="dir"><name>Änderung #1</name><commit revision="57"><author>marco</author>' +
    '<date>2026-12-01T10:00:00.000000Z</date></commit></entry></list></lists>');
  mVcs := SvnAt(mRunner, '^/Kasse/branches/%C3%84nderung%20%231/Src', '');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    HistoryOf(mVcs).AllBranches(TAtlasVcsSvnBranchOptions.Default, mRefs));
  Assert.AreEqual(1, Integer(Length(mRefs)));
  Assert.IsTrue(mRefs[0].Current);
end;

procedure TAtlasVcsProviderBranchesTests.GitOverviewListsWorktrees;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mBranches: TArray<TAtlasVcsBranchStatus>;
  mFolder: string;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('for-each-ref', 'refs/heads/main'#0 + cHash1 + #0'1761600000'#0#0'*'#0'Mara Lang'#0#10 +
    'refs/heads/feature/x'#0 + cHash2 + #0'1761600000'#0'gone'#0' '#0'Jonas'#0'refs/remotes/origin/feature/x'#10 +
    'refs/remotes/origin/feature/x'#0 + cHash2 + #0'1761600000'#0#0' '#0'Jonas'#0#10);
  mRunner.Answer('for-each-ref refs/heads', 'refs/heads/main'#10);
  mRunner.Answer('worktree', 'worktree ' + Root + #10'HEAD ' + cHash1 + #10'branch refs/heads/main'#10#10 +
    'worktree ' + Under('../w2') + #10'HEAD ' + cHash2 + #10'branch refs/heads/feature/x'#10#10);
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe', 5000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OverviewOf(mVcs).ListBranches(TAtlasVcsSvnBranchOptions.Default, mBranches));
  Assert.AreEqual(3, Integer(Length(mBranches)));
  Assert.AreEqual('', mBranches[0].Worktree, 'eigene Arbeitskopie');
  Assert.AreEqual(Under('../w2'), mBranches[1].Worktree);
  Assert.IsTrue(mBranches[1].Gone);
  Assert.AreEqual('Jonas', mBranches[1].Author);
  Assert.AreEqual(cGitPrefix + 'worktree list --porcelain', mRunner.Calls[1]);
  Assert.AreEqual(3, Integer(Length(mRunner.Calls)), 'ohne Abstand');
  Assert.AreEqual(cGitPrefix + 'for-each-ref --merged=HEAD --format=%(refname) refs/heads', mRunner.Calls[2]);
  Assert.IsTrue(mBranches[0].PlainDelete);
  Assert.IsFalse(mBranches[1].PlainDelete);
  Assert.IsTrue(mBranches[2].Held = TAtlasVcsCleanupBlock.Worktree, 'entfernter zum Branch im anderen Ordner');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OverviewOf(mVcs).BranchesFolder(TAtlasVcsSvnBranchOptions.Default, mFolder));
  Assert.AreEqual('', mFolder, 'Git kennt keinen Ort');
end;

procedure TAtlasVcsProviderBranchesTests.GitMeasuresMergeState;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mBranch: TAtlasVcsBranchStatus;

  procedure Measure(const ADistance, AMergeTree: string);
  begin
    mRunner.Calls := nil;
    mRunner.Answers[0] := ADistance;
    mRunner.Answers[1] := AMergeTree;
    Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
      OverviewOf(mVcs).MeasureBranch('main', TAtlasVcsSvnBranchOptions.Default, mBranch));
  end;

begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('rev-list', '');
  mRunner.Answer('merge-tree', '');
  mRunner.Answer('rev-parse', cHash1 + #10);
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe', 5000);
  mBranch := Default(TAtlasVcsBranchStatus);
  mBranch.Name := 'feature/x';
  Measure('3'#9'0'#10, '');
  Assert.AreEqual(0, mBranch.Ahead);
  Assert.AreEqual(3, mBranch.Behind);
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Contained);
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)), 'enthalten: ohne merge-tree');
  Assert.AreEqual(cGitPrefix + 'rev-list --left-right --count main...refs/heads/feature/x --', mRunner.Calls[0]);
  Measure('3'#9'2'#10, cHash1 + #10);
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Equivalent, 'gleicher Baum');
  Measure('3'#9'2'#10, cHash2 + #10);
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Unmerged, 'anderer Baum');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OverviewOf(mVcs).MeasureBranch('-x', TAtlasVcsSvnBranchOptions.Default, mBranch), 'unsichere Basis');
  Assert.IsTrue(mBranch.State = TAtlasVcsBranchMergeState.Unknown);
  Assert.AreEqual(-1, mBranch.Ahead);
end;

/// <summary>Branch ALocalName auf ARemote; ohne ARemote ein lokaler.</summary>
function BranchAt(const ARemote, ALocalName: string): TAtlasVcsBranchStatus;
begin
  Result := Default(TAtlasVcsBranchStatus);
  Result.Remote := ARemote <> '';
  Result.RemoteName := ARemote;
  Result.LocalName := ALocalName;
  Result.Name := (ARemote + '/' + ALocalName).TrimLeft(['/']);
end;

procedure TAtlasVcsProviderBranchesTests.GitChecksServer;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('ls-remote origin', cHash1 + #9'refs/heads/feature/x'#13#10 + cHash1 + #9'refs/heads/main'#13#10);
  mRunner.Answer('ls-remote fork', '');
  mVcs := TAtlasGitVersionControl.Create(Root, mRunner, 'git.exe', 5000);
  mBranches := [BranchAt('origin', 'feature/x'), BranchAt('origin', 'x'), BranchAt('', 'x'), BranchAt('fork', 'x')];
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, OverviewOf(mVcs).CheckServer(mBranches));
  Assert.IsFalse(mBranches[0].Gone);
  Assert.IsTrue(mBranches[1].Gone, 'feature/x ist nicht x');
  Assert.IsFalse(mBranches[2].Gone, 'lokal');
  Assert.IsTrue(mBranches[3].Gone);
  Assert.AreEqual(2, Integer(Length(mRunner.Calls)), 'je Remote einmal');
  mBranches[1].Gone := False;
  mRunner.Fail('ls-remote', TAtlasVcsOutcome.TimedOut);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, OverviewOf(mVcs).CheckServer(mBranches));
  Assert.IsFalse(mBranches[1].Gone);
end;

procedure TAtlasVcsProviderBranchesTests.SvnChecksServer;
var
  mRunner: TFakeRunner;
  mVcs: IAtlasVersionControl;
  mBranches: TArray<TAtlasVcsBranchStatus>;
begin
  mRunner := TFakeRunner.Create;
  mRunner.Answer('info ^/', '61'#10);
  mVcs := SvnAt(mRunner, '^/Kasse/trunk', '');
  mBranches := [BranchAt('', 'KASSE-50')];
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, OverviewOf(mVcs).CheckServer(mBranches));
  Assert.AreEqual('61', mBranches[0].Peg);
  Assert.AreEqual('info --show-item revision ^/ --non-interactive', mRunner.Calls[High(mRunner.Calls)]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsProviderBranchesTests);

end.
