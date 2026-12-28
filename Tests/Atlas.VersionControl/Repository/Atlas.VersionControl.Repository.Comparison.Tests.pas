unit Atlas.VersionControl.Repository.Comparison.Tests;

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
    /// <summary>Fehlt die Datei im Commit, zeigt das der Baum; fehlt der Commit, ist nichts bekannt.</summary>
    [Test]
    procedure GitTellsMissingFileFromMissingCommit;
    /// <summary>Windows schreibt den Namen anders als der Index: noch einmal mit dessen Schreibweise, aber nur, wenn
    /// sie eindeutig ist und das Dateisystem beides für dieselbe Datei hält.</summary>
    [Test]
    procedure GitFindsFileInOtherSpelling;
    [Test]
    procedure SvnResolvesWithoutServerForWorkingCopy;
    /// <summary>Branch neben dem Trunk des Projekts, Datei mit ihrem Pfad unter dem Branch.</summary>
    [Test]
    procedure SvnReadsOtherBranch;
    /// <summary>Eine Datei, deren Löschung schon übertragen ist, kennt die Arbeitskopie nicht mehr: Atlas liest sie
    /// unter der Adresse des Branches.</summary>
    [Test]
    procedure SvnReadsFileDeletedInBranch;
    /// <summary>Nur die Kennung für einen fehlenden Pfad heißt „neu“; ein Server, der nicht antwortet, nicht.</summary>
    [Test]
    [TestCase('Warning', 'svn: warning: W160013: path not found|svn: E200009: Could not cat all targets,Ok')]
    [TestCase('LaterFile', 'svn: E195012: Unable to find repository location,Ok')]
    [TestCase('Refused', 'svn: E170013: Unable to connect|svn: E160013: path not found,Failed')]
    [TestCase('Login', 'svn: E170001: Authorization failed,LoginNeeded')]
    procedure SvnTellsMissingFileFromSilentServer(const AError, AOutcome: string);
    /// <summary>Gelöschter Branch und Repository ohne trunk und branches: Failed.</summary>
    [Test]
    procedure SvnMissingBranchHasNoStand;
    /// <summary>Abzweigpunkt: Revision, in der der Branch kopiert wurde.</summary>
    [Test]
    procedure SvnBranchPointIsCopyRevision;
    [Test]
    procedure SvnTrunkHasNoBranchPoint;
    /// <summary>Ein ausgecheckter Unterordner von trunk zweigt nirgends ab, auch nicht dort, wo er entstand.</summary>
    [Test]
    procedure SvnSubfolderOfTrunkHasNoBranchPoint;
    /// <summary>Ein einfach angelegter Ordner ist kein Branch; von einer Kopie zählt nur die des Branches
    /// oder eines Ordners darüber.</summary>
    [Test]
    [TestCase('Plain', '/Kasse/branches/x,,')]
    [TestCase('Parent', '/Kasse/branches,/Kasse/zweige,17')]
    [TestCase('Child', '/Kasse/branches/x/Src,/Lib/Src,')]
    [TestCase('Neighbour', '/Kasse/branches/xy,/Kasse/trunk,')]
    procedure SvnBranchPointNeedsCopyOfTheBranch(const APath, ASource, ARevision: string);
    /// <summary>Branch in einem Ordner (branches/features/x): Die Datei steht im anderen Branch ohne diesen Rest.
    /// </summary>
    [Test]
    procedure SvnReadsOtherBranchFromNestedBranch;
    /// <summary>Ausgecheckter Ordner des Projekts, den es im anderen Branch auch gibt: Die Datei fehlt dort.</summary>
    [Test]
    procedure SvnFileMissingInOtherBranchStaysMissing;
    [Test]
    procedure SvnRejectsBadRevisions;
    [Test]
    procedure NullReportsOutcome;
    /// <summary>Der Patch steht unverändert in der Datei, die git apply --cached liest, und ist danach weg.</summary>
    [Test]
    procedure GitStagesPatchFromFile;
    /// <summary>Attribute und core.autocrlf entscheiden, ob git Kodierung und Zeilenenden umwandelt.</summary>
    [Test]
    [TestCase('Plain', 'unspecified,unspecified,unspecified,,False,False')]
    [TestCase('AutoCrLf', 'unspecified,unspecified,unspecified,true,False,True')]
    [TestCase('AutoCrLfInput', 'unspecified,unspecified,unspecified,input,False,True')]
    [TestCase('AutoCrLfOff', 'unspecified,unspecified,unspecified,false,False,False')]
    [TestCase('Text', 'unspecified,set,unspecified,,False,True')]
    [TestCase('TextAuto', 'unspecified,auto,unspecified,,False,True')]
    [TestCase('NoText', 'unspecified,unset,unspecified,true,False,False')]
    [TestCase('EndOfLine', 'unspecified,unspecified,crlf,,False,True')]
    [TestCase('Encoding', 'windows-1252,unset,unspecified,,True,False')]
    procedure GitTellsStagedForm(const AEncoding, AText, AEndOfLine, AAutoCrLf: string; AUtf8, ALineFeeds: Boolean);
    [Test]
    procedure GitWithoutAnswerTellsNoStagedForm;
    [Test]
    procedure OnlyGitOffersStaging;
    [Test]
    procedure StagingMarkerFollowsTheIndex;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.TypInfo,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Contract.Staging,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn,
  Atlas.VersionControl.Repository.Null,
  Atlas.VersionControl.Repository.TestSupport;

const
  cRefs = 'for-each-ref --format=%(objectname):%(refname) ';
  // svn log --stop-on-copy -q -v --xml -r 1:HEAD -l 1 ^/Kasse/branches/x@HEAD
  cSvnCopyLog = '<?xml version="1.0" encoding="UTF-8"?>'#10'<log>'#10'<logentry'#10'   revision="17">'#10 +
    '<author>marco</author>'#10'<date>2026-12-22T05:03:06.811862Z</date>'#10'<paths>'#10'<path'#10'   action="A"'#10 +
    '   copyfrom-path="/Kasse/trunk"'#10'   copyfrom-rev="16"'#10'   kind="dir">/Kasse/branches/x</path>'#10 +
    '</paths>'#10'</logentry>'#10'</log>'#10;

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
  mFound: Boolean;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('show', 'unit A;');
  mVcs := GitVcs(mRunnerRef);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mVcs.ContentAt(Under('src/A.pas'),
    TAtlasVcsBaseStand.Make(cHash1, ''), mContent, mFound));
  Assert.AreEqual('unit A;', TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual(cGitPrefix + 'show ' + cHash1 + ':src/A.pas', mRunner.Calls[0]);
  mVcs.ContentAt(Under('src/A.pas'), TAtlasVcsBaseStand.Make('', ''), mContent, mFound);
  Assert.AreEqual(cGitPrefix + 'show HEAD:src/A.pas', mRunner.Calls[1]);
end;

procedure TAtlasVcsComparisonTests.GitTellsMissingFileFromMissingCommit;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
  mFound: Boolean;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Fail('show');
  mRunner.Fail('ls-tree --name-only ' + cHash2);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, GitVcs(mRunnerRef).ContentAt(Under('src/A.pas'),
    TAtlasVcsBaseStand.Make(cHash1, ''), mContent, mFound));
  Assert.IsFalse(mFound);
  Assert.AreEqual(cGitPrefix + 'ls-files -z -- :(icase,literal)src/A.pas', mRunner.Calls[1], 'andere Schreibweise?');
  Assert.AreEqual(cGitPrefix + 'ls-tree --name-only ' + cHash1 + ' -- src/A.pas', mRunner.Calls[2]);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, GitVcs(mRunnerRef).ContentAt(Under('src/A.pas'),
    TAtlasVcsBaseStand.Make(cHash2, ''), mContent, mFound), 'Commit fehlt');
  Assert.IsFalse(mFound);
end;

procedure TAtlasVcsComparisonTests.GitFindsFileInOtherSpelling;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
  mFound: Boolean;

  // Liest src/a.pas, wenn der Index AIndex nennt.
  procedure Read(const AIndex: string);
  begin
    mRunner := TVcsPartRunner.Create;
    mRunnerRef := mRunner;
    mRunner.Answer('show HEAD:src/A.pas', 'unit A;');
    mRunner.Fail('show');
    mRunner.Answer('ls-files', AIndex);
    mRunner.Answer('core.ignorecase', 'true'#10);
    Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, GitVcs(mRunnerRef).ContentAt(Under('src/a.pas'),
      TAtlasVcsBaseStand.Make('', ''), mContent, mFound));
  end;

begin
  Read('src/A.pas'#0);
  Assert.IsTrue(mFound, 'steht als A.pas im Index');
  Assert.AreEqual('unit A;', TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual(cGitPrefix + 'show HEAD:src/A.pas', mRunner.Calls[High(mRunner.Calls)]);
  Read('src/A.pas'#0'src/a.PAS'#0);
  Assert.IsFalse(mFound, 'nicht eindeutig');
  Read('src/a.pas'#0);
  Assert.IsFalse(mFound, 'gleich geschrieben: im Commit fehlt sie wirklich');
end;

procedure TAtlasVcsComparisonTests.SvnTellsMissingFileFromSilentServer(const AError, AOutcome: string);
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
  mFound: Boolean;
  mExpected: TAtlasVcsOutcome;
begin
  mExpected := TAtlasVcsOutcome(GetEnumValue(TypeInfo(TAtlasVcsOutcome), AOutcome));
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url', '^/Kasse/branches/x/src/A.pas'#10);
  mRunner.FailWith('cat', AError.Replace('|', #10));
  Assert.AreEqual<TAtlasVcsOutcome>(mExpected, SvnVcs(mRunnerRef).ContentAt(Under('src/A.pas'),
    TAtlasVcsBaseStand.Make('HEAD', ''), mContent, mFound), 'eigener Pfad');
  Assert.IsFalse(mFound);
  Assert.AreEqual<TAtlasVcsOutcome>(mExpected, SvnVcs(mRunnerRef).ContentAt(Under('src/A.pas'),
    TAtlasVcsBaseStand.Make('57', 'Kasse/trunk'), mContent, mFound), 'anderer Branch');
  Assert.IsFalse(mFound);
end;

procedure TAtlasVcsComparisonTests.SvnResolvesWithoutServerForWorkingCopy;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
  mFound: Boolean;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('cat', 'unit A;');
  AssertStand(SvnVcs(mRunnerRef), 'workingCopy', '', '', '');
  AssertStand(SvnVcs(mRunnerRef), 'upstream', '', 'HEAD', '');
  AssertStand(SvnVcs(mRunnerRef), 'revision:r42', '', '42', '');
  Assert.AreEqual(0, Integer(Length(mRunner.Calls)));
  SvnVcs(mRunnerRef).ContentAt(Under('src/A.pas'), TAtlasVcsBaseStand.Make('', ''), mContent, mFound);
  SvnVcs(mRunnerRef).ContentAt(Under('src/A.pas'), TAtlasVcsBaseStand.Make('HEAD', ''), mContent, mFound);
  Assert.AreEqual('cat -r BASE src/A.pas@ --non-interactive', mRunner.Calls[0]);
  Assert.AreEqual('cat -r HEAD src/A.pas@ --non-interactive', mRunner.Calls[1]);
end;

procedure TAtlasVcsComparisonTests.SvnReadsOtherBranch;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
  mFound: Boolean;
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
    TAtlasVcsBaseStand.Make('57', 'Kasse/trunk'), mContent, mFound));
  Assert.AreEqual('unit A;', TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual('cat ^/Kasse/trunk/src/A.pas@57 --non-interactive', mRunner.Calls[High(mRunner.Calls)]);
  AssertNoStand(SvnVcs(mRunnerRef), 'branch:-x', '');
end;

procedure TAtlasVcsComparisonTests.SvnReadsFileDeletedInBranch;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
  mFound: Boolean;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.FailWith('cat -r 41 src/Weg.pas@', 'svn: E155010: The node was not found');
  mRunner.Answer('relative-url .', '^/Kasse/branches/x'#10);
  mRunner.Answer('cat ^/', 'unit Weg;');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, SvnVcs(mRunnerRef).ContentAt(Under('src/Weg.pas'),
    TAtlasVcsBaseStand.Make('41', ''), mContent, mFound));
  Assert.IsTrue(mFound);
  Assert.AreEqual('unit Weg;', TEncoding.UTF8.GetString(mContent));
  Assert.AreEqual('cat ^/Kasse/branches/x/src/Weg.pas@41 --non-interactive', mRunner.Calls[High(mRunner.Calls)]);
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.FailWith('cat', 'svn: E155010: The node was not found');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, SvnVcs(mRunnerRef).ContentAt(Under('src/Weg.pas'),
    TAtlasVcsBaseStand.Make('', ''), mContent, mFound));
  Assert.IsFalse(mFound);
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
  Assert.AreEqual('log --stop-on-copy -q -v --xml -r 1:HEAD -l 1 ^/Kasse/branches/x@HEAD --non-interactive',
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

procedure TAtlasVcsComparisonTests.SvnSubfolderOfTrunkHasNoBranchPoint;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/trunk/Src'#10);
  AssertStand(SvnVcs(mRunnerRef), 'branchPoint', '', '', '');
  Assert.AreEqual(1, Integer(Length(mRunner.Calls)), 'ohne Frage an den Server');
end;

procedure TAtlasVcsComparisonTests.SvnBranchPointNeedsCopyOfTheBranch(const APath, ASource, ARevision: string);
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mCopy: string;
begin
  mCopy := '';
  if ASource <> '' then
  begin
    mCopy := ' copyfrom-path="' + ASource + '" copyfrom-rev="3"';
  end;
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/branches/x'#10);
  mRunner.Answer('log', '<log><logentry revision="17"><paths><path action="A"' + mCopy + ' kind="dir">' + APath +
    '</path><path action="M" kind="dir">/Kasse/branches/x</path></paths></logentry></log>');
  AssertStand(SvnVcs(mRunnerRef), 'branchPoint', '', ARevision, '');
end;

procedure TAtlasVcsComparisonTests.SvnReadsOtherBranchFromNestedBranch;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
  mFound: Boolean;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/branches/features/x'#10);
  mRunner.Answer('relative-url src/A.pas@', '^/Kasse/branches/features/x/src/A.pas'#10);
  mRunner.FailWith('cat ^/Kasse/trunk/x/', 'svn: E160013: path not found');
  mRunner.Fail('info ^/Kasse/trunk/x@57');
  mRunner.Answer('cat ^/Kasse/trunk/src/A.pas@57', 'unit A;');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, SvnVcs(mRunnerRef).ContentAt(Under('src/A.pas'),
    TAtlasVcsBaseStand.Make('57', 'Kasse/trunk'), mContent, mFound));
  Assert.IsTrue(mFound);
  Assert.AreEqual('unit A;', TEncoding.UTF8.GetString(mContent));
end;

procedure TAtlasVcsComparisonTests.SvnFileMissingInOtherBranchStaysMissing;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mContent: TBytes;
  mFound: Boolean;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('relative-url .', '^/Kasse/branches/x/Src'#10);
  mRunner.Answer('relative-url A.pas@', '^/Kasse/branches/x/Src/A.pas'#10);
  mRunner.FailWith('cat ^/Kasse/trunk/Src/', 'svn: E160013: path not found');
  mRunner.Answer('cat', 'andere Datei');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, SvnVcs(mRunnerRef).ContentAt(Under('A.pas'),
    TAtlasVcsBaseStand.Make('57', 'Kasse/trunk'), mContent, mFound));
  Assert.IsFalse(mFound, 'trunk/Src gibt es: nicht trunk/A.pas lesen');
  Assert.AreEqual('info ^/Kasse/trunk/Src@57 --non-interactive', mRunner.Calls[High(mRunner.Calls)]);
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
  mFound: Boolean;
begin
  mVcs := TAtlasNullVersionControl.Create(TAtlasVcsOutcome.Disabled);
  Assert.IsTrue(Supports(mVcs, IAtlasVcsComparison, mComparison));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mComparison.ResolveBase(
    TAtlasVcsBase.FromText('upstream'), '', mStand));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Disabled, mComparison.ContentAt(Under('A.pas'), mStand,
    mContent, mFound));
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

procedure TAtlasVcsComparisonTests.GitTellsStagedForm(const AEncoding, AText, AEndOfLine, AAutoCrLf: string; AUtf8,
  ALineFeeds: Boolean);
const
  cPath = 'src/A.pas'#0;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mStaging: IAtlasVcsStaging;
  mForm: TAtlasVcsStagedForm;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Answer('check-attr', cPath + 'working-tree-encoding'#0 + AEncoding + #0 + cPath + 'text'#0 + AText + #0 +
    cPath + 'eol'#0 + AEndOfLine + #0);
  if AAutoCrLf = '' then
  begin
    mRunner.Fail('core.autocrlf');
  end
  else
  begin
    mRunner.Answer('core.autocrlf', AAutoCrLf + #10);
  end;
  Assert.IsTrue(Supports(GitVcs(mRunnerRef), IAtlasVcsStaging, mStaging));
  mForm := mStaging.StagedForm(Under('src/A.pas'));
  Assert.AreEqual(cGitPrefix + 'check-attr -z working-tree-encoding text eol -- src/A.pas', mRunner.Calls[0]);
  Assert.AreEqual(AUtf8, mForm.Utf8, 'Kodierung');
  Assert.AreEqual(ALineFeeds, mForm.LineFeeds, 'Zeilenenden');
end;

procedure TAtlasVcsComparisonTests.GitWithoutAnswerTellsNoStagedForm;
var
  mRunner: TVcsPartRunner;
  mRunnerRef: IAtlasVcsRunner;
  mStaging: IAtlasVcsStaging;
  mForm: TAtlasVcsStagedForm;
begin
  mRunner := TVcsPartRunner.Create;
  mRunnerRef := mRunner;
  mRunner.Fail('check-attr');
  Assert.IsTrue(Supports(GitVcs(mRunnerRef), IAtlasVcsStaging, mStaging));
  mForm := mStaging.StagedForm(Under('src/A.pas'));
  Assert.IsFalse(mForm.Utf8 or mForm.LineFeeds);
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

procedure TAtlasVcsComparisonTests.StagingMarkerFollowsTheIndex;
const
  cDays = 2;
var
  mRoot, mIndex, mBefore: string;
  mVcs: IAtlasVersionControl;
  mStaging: IAtlasVcsStaging;
  mCommitMarker: string;
begin
  mRoot := TPath.Combine(TPath.GetTempPath, 'AtlasIndex-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(TPath.Combine(mRoot, '.git'));
  try
    mVcs := TAtlasGitVersionControl.Create(mRoot, TVcsPartRunner.Create as IAtlasVcsRunner, 'git.exe');
    Assert.IsTrue(Supports(mVcs, IAtlasVcsStaging, mStaging));
    mBefore := mStaging.StagingMarker;
    mCommitMarker := mVcs.ChangeMarker;
    mIndex := TPath.Combine(TPath.Combine(mRoot, '.git'), 'index');
    TFile.WriteAllText(mIndex, 'a');
    Assert.AreNotEqual(mBefore, mStaging.StagingMarker, 'Index angelegt');
    mBefore := mStaging.StagingMarker;
    Assert.AreEqual(mBefore, mStaging.StagingMarker, 'unverändert');
    TFile.SetLastWriteTime(mIndex, Now - cDays);
    Assert.AreNotEqual(mBefore, mStaging.StagingMarker, 'git add an anderer Stelle');
    Assert.AreEqual(mCommitMarker, mVcs.ChangeMarker, 'Der Index gehört nicht zur Marke der Commits');
  finally
    mStaging := nil;
    mVcs := nil;
    TDirectory.Delete(mRoot, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsComparisonTests);

end.
