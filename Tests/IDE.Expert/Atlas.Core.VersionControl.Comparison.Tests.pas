unit Atlas.Core.VersionControl.Comparison.Tests;

// Vergleichsbasis (#898, #2583) und Staging (#898) der Umsetzungen für Git, SVN und „keine Versionsverwaltung“ mit
// einem Prozessläufer-Ersatz. Die Ausgaben sind mit git 2.43 und svn 1.14 aufgezeichnet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsComparisonTests = class
  public
    [Test]
    procedure GitResolvesHeadAndUpstream;
    /// <summary>Lokaler Branch vor dem Remote-Branch gleichen Namens; ein Aufruf.</summary>
    [Test]
    procedure GitResolvesBranchLocalFirst;
    [Test]
    procedure GitResolvesRemoteBranchByShortName;
    /// <summary>Gelöschter Branch und Namen, die als Option gelesen würden: Failed.</summary>
    [Test]
    procedure GitRejectsMissingAndUnsafeNames;
    /// <summary>Abzweigpunkt: merge-base mit dem Stand von origin, sonst dem lokalen Hauptbranch.</summary>
    [Test]
    procedure GitBranchPointUsesMergeBase;
    [Test]
    procedure GitBranchPointFindsMainWithoutSetting;
    [Test]
    procedure GitReadsContentAtStand;
    [Test]
    procedure SvnResolvesWithoutServerForWorkingCopy;
    /// <summary>Branch neben dem Trunk des Projekts, Datei mit ihrem Pfad unter dem Branch.</summary>
    [Test]
    procedure SvnReadsOtherBranch;
    /// <summary>Eine Datei, deren Löschung schon übertragen ist, kennt die Arbeitskopie nicht mehr: Atlas liest sie
    /// unter der Adresse des Branches.</summary>
    [Test]
    procedure SvnReadsFileDeletedInBranch;
    /// <summary>Gelöschter Branch und Repository ohne trunk und branches: Failed.</summary>
    [Test]
    procedure SvnMissingBranchHasNoStand;
    /// <summary>Abzweigpunkt: Revision, in der der Branch kopiert wurde.</summary>
    [Test]
    procedure SvnBranchPointIsCopyRevision;
    [Test]
    procedure SvnTrunkHasNoBranchPoint;
    [Test]
    procedure SvnRejectsBadRevisions;
    [Test]
    procedure NullReportsOutcome;
    /// <summary>Der Patch steht unverändert in der Datei, die git apply --cached liest, und ist danach weg.</summary>
    [Test]
    procedure GitStagesPatchFromFile;
    [Test]
    procedure OnlyGitOffersStaging;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Contract.Staging,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.VersionControl.Repository.Null,
  Atlas.Core.VersionControl.TestSupport;

const
  cGitPrefix = '--no-optional-locks -c core.quotepath=off -c color.ui=false ';
  cRefs = 'for-each-ref --format=%(objectname):%(refname) ';
  // svn log --stop-on-copy -q --xml -r 1:HEAD -l 1 ^/Kasse/branches/x@HEAD
  cSvnCopyLog = '<?xml version="1.0" encoding="UTF-8"?>'#10'<log>'#10'<logentry'#10'   revision="17">'#10 +
    '<author>marco</author>'#10'<date>2026-12-22T05:03:06.811862Z</date>'#10'</logentry>'#10'</log>'#10;

function GitVcs(const ARunner: IAtlasVcsRunner): IAtlasVcsComparison;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasGitVersionControl.Create(Root, ARunner, 'git.exe');
  Assert.IsTrue(Supports(mVcs, IAtlasVcsComparison, Result), 'Git bietet den Vergleich an');
end;

function SvnVcs(const ARunner: IAtlasVcsRunner): IAtlasVcsComparison;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasSvnVersionControl.Create(Root, ARunner, 'svn.exe');
  Assert.IsTrue(Supports(mVcs, IAtlasVcsComparison, Result), 'SVN bietet den Vergleich an');
end;

/// <summary>Löst ABase (Text der Einstellung) mit dem Hauptbranch AMain auf und prüft Ergebnis und Stand.</summary>
procedure AssertStand(const AVcs: IAtlasVcsComparison; const ABase, AMain, ARevision, APath: string);
var
  mStand: TAtlasVcsBaseStand;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, AVcs.ResolveBase(TAtlasVcsBase.FromText(ABase), AMain,
    mStand), ABase);
  Assert.AreEqual(ARevision, mStand.Revision, ABase);
  Assert.AreEqual(APath, mStand.Path, ABase);
end;

/// <summary>ABase lässt sich nicht auflösen.</summary>
procedure AssertNoStand(const AVcs: IAtlasVcsComparison; const ABase, AMain: string);
var
  mStand: TAtlasVcsBaseStand;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, AVcs.ResolveBase(TAtlasVcsBase.FromText(ABase), AMain,
    mStand), ABase);
  Assert.AreEqual('', mStand.Revision + mStand.Path, ABase);
end;

{ TAtlasVcsComparisonTests }

procedure TAtlasVcsComparisonTests.GitResolvesHeadAndUpstream;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('@{upstream}', cHash1 + #10);
  AssertStand(GitVcs(mRunnerRef), 'workingCopy', '', '', '');
  Assert.AreEqual(0, Integer(Length(mRunner.Calls)), 'HEAD braucht keinen Aufruf');
  AssertStand(GitVcs(mRunnerRef), 'upstream', '', cHash1, '');
  Assert.AreEqual(cGitPrefix + 'rev-parse --verify --quiet @{upstream}^{commit}', mRunner.Calls[0]);
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Fail('@{upstream}');
  AssertNoStand(GitVcs(mRunnerRef), 'upstream', '');
end;

procedure TAtlasVcsComparisonTests.GitResolvesBranchLocalFirst;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  // Ein Muster trifft auch Branches darunter (feature/x/y): nur der genaue Name zählt.
  mRunner.Answer('for-each-ref', cHash2 + ':refs/remotes/origin/feature/x'#10 + 'ffff:refs/heads/feature/x/y'#10 +
    cHash1 + ':refs/heads/feature/x'#10);
  AssertStand(GitVcs(mRunnerRef), 'branch:feature/x', '', cHash1, '');
  Assert.AreEqual(cGitPrefix + cRefs + 'refs/heads/feature/x refs/remotes/feature/x refs/remotes/origin/feature/x',
    mRunner.Calls[0]);
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)));
end;

procedure TAtlasVcsComparisonTests.GitResolvesRemoteBranchByShortName;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('for-each-ref', cHash2 + ':refs/remotes/origin/feature/x'#10);
  AssertStand(GitVcs(mRunnerRef), 'branch:feature/x', '', cHash2, '');
  AssertStand(GitVcs(mRunnerRef), 'branch:origin/feature/x', '', cHash2, '');
end;

procedure TAtlasVcsComparisonTests.GitRejectsMissingAndUnsafeNames;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  AssertNoStand(GitVcs(mRunnerRef), 'branch:weg', '');
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)));
  AssertNoStand(GitVcs(mRunnerRef), 'branch:--output=x', '');
  AssertNoStand(GitVcs(mRunnerRef), 'revision:--all', '');
  AssertNoStand(GitVcs(mRunnerRef), 'branchPoint', '--all');
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)), 'unsichere Namen kommen nie in die Befehlszeile');
  mRunner.Answer('rev-parse', cHash2 + #10);
  AssertStand(GitVcs(mRunnerRef), 'revision:35b70b0', '', cHash2, '');
end;

procedure TAtlasVcsComparisonTests.GitBranchPointUsesMergeBase;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('for-each-ref', 'aaaa:refs/heads/entwicklung'#10 + cHash2 + ':refs/remotes/origin/entwicklung'#10);
  mRunner.Answer('merge-base', cHash1 + #10);
  AssertStand(GitVcs(mRunnerRef), 'branchPoint', 'entwicklung', cHash1, '');
  Assert.AreEqual(cGitPrefix + cRefs + 'refs/remotes/origin/entwicklung refs/heads/entwicklung', mRunner.Calls[0]);
  Assert.AreEqual(cGitPrefix + 'merge-base HEAD ' + cHash2, mRunner.Calls[1], 'origin ist aktueller als lokal');
end;

procedure TAtlasVcsComparisonTests.GitBranchPointFindsMainWithoutSetting;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('for-each-ref', cHash2 + ':refs/heads/master'#10);
  mRunner.Answer('merge-base', cHash1 + #10);
  AssertStand(GitVcs(mRunnerRef), 'branchPoint', '', cHash1, '');
  Assert.AreEqual(cGitPrefix + cRefs + 'refs/remotes/origin/main refs/heads/main refs/remotes/origin/master ' +
    'refs/heads/master', mRunner.Calls[0]);
end;

procedure TAtlasVcsComparisonTests.GitReadsContentAtStand;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mVcs: IAtlasVcsComparison;
  mContent: TBytes;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('show', 'unit A;');
  mVcs := GitVcs(mRunnerRef);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mVcs.ContentAt(Under('src/A.pas'),
    TAtlasVcsBaseStand.Make(cHash1, ''), mContent));
  Assert.AreEqual('unit A;', TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual(cGitPrefix + 'show ' + cHash1 + ':src/A.pas', mRunner.Calls[0]);
  mVcs.ContentAt(Under('src/A.pas'), TAtlasVcsBaseStand.Make('', ''), mContent);
  Assert.AreEqual(cGitPrefix + 'show HEAD:src/A.pas', mRunner.Calls[1]);
end;

procedure TAtlasVcsComparisonTests.SvnResolvesWithoutServerForWorkingCopy;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('cat', 'unit A;');
  AssertStand(SvnVcs(mRunnerRef), 'workingCopy', '', '', '');
  AssertStand(SvnVcs(mRunnerRef), 'upstream', '', 'HEAD', '');
  AssertStand(SvnVcs(mRunnerRef), 'revision:r42', '', '42', '');
  Assert.AreEqual(0, Integer(Length(mRunner.Calls)));
  SvnVcs(mRunnerRef).ContentAt(Under('src/A.pas'), TAtlasVcsBaseStand.Make('', ''), mContent);
  SvnVcs(mRunnerRef).ContentAt(Under('src/A.pas'), TAtlasVcsBaseStand.Make('HEAD', ''), mContent);
  Assert.AreEqual('cat -r BASE src/A.pas@ --non-interactive', mRunner.Calls[0]);
  Assert.AreEqual('cat -r HEAD src/A.pas@ --non-interactive', mRunner.Calls[1]);
end;

procedure TAtlasVcsComparisonTests.SvnReadsOtherBranch;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/branches/x'#10);
  mRunner.Answer('relative-url src/A.pas@', '^/Kasse/branches/x/src/A.pas'#10);
  mRunner.Answer('--show-item revision', '57'#10);
  mRunner.Answer('cat', 'unit A;');
  AssertStand(SvnVcs(mRunnerRef), 'branch:y', '', '57', 'Kasse/branches/y');
  Assert.AreEqual('info --show-item revision ^/Kasse/branches/y@HEAD --non-interactive', mRunner.Calls[1]);
  AssertStand(SvnVcs(mRunnerRef), 'branch:trunk', '', '57', 'Kasse/trunk');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, SvnVcs(mRunnerRef).ContentAt(Under('src/A.pas'),
    TAtlasVcsBaseStand.Make('57', 'Kasse/trunk'), mContent));
  Assert.AreEqual('unit A;', TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual('cat ^/Kasse/trunk/src/A.pas@57 --non-interactive', mRunner.Calls[High(mRunner.Calls)]);
  AssertNoStand(SvnVcs(mRunnerRef), 'branch:-x', '');
end;

procedure TAtlasVcsComparisonTests.SvnReadsFileDeletedInBranch;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Fail('cat -r 41 src/Weg.pas@');
  mRunner.Answer('relative-url .', '^/Kasse/branches/x'#10);
  mRunner.Answer('cat ^/', 'unit Weg;');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, SvnVcs(mRunnerRef).ContentAt(Under('src/Weg.pas'),
    TAtlasVcsBaseStand.Make('41', ''), mContent));
  Assert.AreEqual('unit Weg;', TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual('cat ^/Kasse/branches/x/src/Weg.pas@41 --non-interactive', mRunner.Calls[High(mRunner.Calls)]);
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Fail('cat');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, SvnVcs(mRunnerRef).ContentAt(Under('src/Weg.pas'),
    TAtlasVcsBaseStand.Make('', ''), mContent));
  Assert.AreEqual<Integer>(1, Length(mRunner.Calls), 'BASE steht in der Arbeitskopie');
end;

procedure TAtlasVcsComparisonTests.SvnMissingBranchHasNoStand;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/trunk'#10);
  mRunner.Fail('--show-item revision');
  AssertNoStand(SvnVcs(mRunnerRef), 'branch:weg', '');
  // Ohne trunk oder branches im Pfad ist kein Ort bekannt.
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse'#10);
  AssertNoStand(SvnVcs(mRunnerRef), 'branch:y', '');
end;

procedure TAtlasVcsComparisonTests.SvnBranchPointIsCopyRevision;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/branches/x'#10);
  mRunner.Answer('log', cSvnCopyLog);
  AssertStand(SvnVcs(mRunnerRef), 'branchPoint', '', '17', '');
  Assert.AreEqual('log --stop-on-copy -q --xml -r 1:HEAD -l 1 ^/Kasse/branches/x@HEAD --non-interactive',
    mRunner.Calls[1]);
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/branches/x'#10);
  mRunner.Answer('log', '<log>');
  AssertNoStand(SvnVcs(mRunnerRef), 'branchPoint', '');
end;

procedure TAtlasVcsComparisonTests.SvnTrunkHasNoBranchPoint;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/trunk'#10);
  AssertStand(SvnVcs(mRunnerRef), 'branchPoint', '', '', '');
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)), 'ohne Frage an den Server');
end;

procedure TAtlasVcsComparisonTests.SvnRejectsBadRevisions;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  AssertNoStand(SvnVcs(mRunnerRef), 'revision:-1', '');
  AssertNoStand(SvnVcs(mRunnerRef), 'revision:abc', '');
  AssertStand(SvnVcs(mRunnerRef), 'revision:42', '', '42', '');
  Assert.AreEqual(0, Integer(Length(mRunner.Calls)));
end;

procedure TAtlasVcsComparisonTests.NullReportsOutcome;
var
  mVcs: IAtlasVersionControl;
  mComparison: IAtlasVcsComparison;
  mStand: TAtlasVcsBaseStand;
  mContent: TBytes;
begin
  mVcs := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Disabled);
  Assert.IsTrue(Supports(mVcs, IAtlasVcsComparison, mComparison));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mComparison.ResolveBase(
    TAtlasVcsBase.FromText('upstream'), '', mStand));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mComparison.ContentAt(Under('A.pas'), mStand,
    mContent));
  Assert.AreEqual(0, Integer(Length(mContent)));
end;

procedure TAtlasVcsComparisonTests.GitStagesPatchFromFile;
const
  cPatch = '--- a/src/A.pas'#10'+++ b/src/A.pas'#10'@@ -1,1 +1,1 @@'#10'-alt'#10'+neü'#10;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mVcs: IAtlasVersionControl;
  mStaging: IAtlasVcsStaging;
  mContent: TBytes;
  mCall: string;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('show', 'alt');
  mVcs := TAtlasGitVersionControl.Create(Root, mRunnerRef, 'git.exe');
  Assert.IsTrue(Supports(mVcs, IAtlasVcsStaging, mStaging));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mStaging.StagedContent(Under('src/A.pas'), mContent));
  Assert.AreEqual(cGitPrefix + 'show :src/A.pas', mRunner.Calls[0]);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mStaging.StagePatch(TEncoding.UTF8.GetBytes(cPatch)));
  mCall := mRunner.Calls[1];
  Assert.IsTrue(mCall.StartsWith(cGitPrefix + 'apply --cached --whitespace=nowarn '), mCall);
  Assert.AreEqual(cPatch, mRunner.Inputs[1]);
  Assert.IsFalse(FileExists(mCall.Substring(mCall.LastIndexOf('nowarn ') + 7)), 'Datei bleibt nicht liegen');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mStaging.StagePatch(nil), 'leerer Patch');
  Assert.AreEqual(2, Integer(Length(mRunner.Calls)));
end;

procedure TAtlasVcsComparisonTests.OnlyGitOffersStaging;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasSvnVersionControl.Create(Root, TVcsPartRunner.Create as IAtlasVcsRunner, 'svn.exe');
  Assert.IsFalse(Supports(mVcs, IAtlasVcsStaging));
  mVcs := TAtlasNullVersionControl.Create;
  Assert.IsFalse(Supports(mVcs, IAtlasVcsStaging));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsComparisonTests);

end.
