unit Atlas.VersionControl.Repository.BranchNames.Tests;

// Tests für Branch-Namen und Basen (#1286, #1288).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsBranchNamesTests = class
  public
    [Test]
    procedure ValidFollowsCheckRefFormat;
    /// <summary>#1286: issues.branchBase, sonst Hauptbranch des Projekts, sonst geraten.</summary>
    [Test]
    procedure BasesPreferBranchBaseThenMainBranch;
    /// <summary>Stand des Integrationsbranches (#3855): Server vor lokalem Branch, geraten main und master, unter SVN
    /// BASE.</summary>
    [Test]
    procedure MainRevisionsPreferTheServer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.BranchNames;

{ TAtlasVcsBranchNamesTests }

procedure TAtlasVcsBranchNamesTests.ValidFollowsCheckRefFormat;
begin
  Assert.IsTrue(TAtlasVcsBranchNames.Valid('feature/753-x'));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid(''));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid('-x'));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid('a/.b'));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid('a.lock'));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid('a b'));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid('a@{b'));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid('@'));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid('a//b'));
  Assert.IsFalse(TAtlasVcsBranchNames.Valid('a/'));
end;

procedure TAtlasVcsBranchNamesTests.BasesPreferBranchBaseThenMainBranch;
var
  mBases: TArray<string>;
begin
  mBases := TAtlasVcsBranchNames.Bases(False, '', '');
  Assert.AreEqual(2, Integer(Length(mBases)));
  Assert.AreEqual('main', mBases[0]);
  Assert.AreEqual('master', mBases[1]);
  mBases := TAtlasVcsBranchNames.Bases(True, '', '');
  Assert.AreEqual('trunk', string.Join(',', mBases));
  Assert.AreEqual('develop', string.Join(',', TAtlasVcsBranchNames.Bases(False, '', ' develop ')));
  Assert.AreEqual('develop', string.Join(',', TAtlasVcsBranchNames.Bases(True, '', 'develop')));
  Assert.AreEqual('release', string.Join(',', TAtlasVcsBranchNames.Bases(False, 'release', 'develop')));
end;

procedure TAtlasVcsBranchNamesTests.MainRevisionsPreferTheServer;
begin
  Assert.AreEqual('origin/develop,develop', string.Join(',', TAtlasVcsBranchNames.MainRevisions(False, 'develop')));
  Assert.AreEqual('origin/main,main,origin/master,master',
    string.Join(',', TAtlasVcsBranchNames.MainRevisions(False, '')));
  // Mit Remote eingetragen: so nehmen, wie er dasteht.
  Assert.AreEqual('origin/Prepare/v2', string.Join(',', TAtlasVcsBranchNames.MainRevisions(False,
    'origin/Prepare/v2')));
  Assert.AreEqual(1, Integer(Length(TAtlasVcsBranchNames.MainRevisions(True, 'develop'))));
  Assert.AreEqual('', TAtlasVcsBranchNames.MainRevisions(True, 'develop')[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsBranchNamesTests);

end.
