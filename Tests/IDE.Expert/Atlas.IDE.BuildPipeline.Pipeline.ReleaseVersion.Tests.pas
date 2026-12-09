unit Atlas.IDE.BuildPipeline.Pipeline.ReleaseVersion.Tests;

// Tests der Versionsquelle des Release-Wächters (#2642): Konstante oder Tag (build.releaseVersionSource), Auflösung
// mit gefälschten Abfragen, Antwort des Servers, SVN-Tag aus dem Pfad und Wahl unter mehreren Tags.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasReleaseVersionTests = class
  public
    [Test]
    procedure EmptySourceChecksNothing;
    [Test]
    procedure ConstantGivesVersion;
    [Test]
    procedure ConstantTextWithWordsGivesItsNumber;
    [Test]
    procedure ConstantFailureKeepsServerText;
    [Test]
    procedure ConstantWithoutNumber;
    [Test]
    procedure WithoutServerThereIsNoConstant;
    [Test]
    procedure TagGivesVersion;
    [Test]
    procedure TagProblems;
    [Test]
    procedure TagIsRecognizedInAnyCase;
    [Test]
    procedure TagOfTheProjectState;
    [Test]
    procedure SvnTagFromBranchPath;
    [Test]
    procedure PicksTagWithNumber;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.ReleaseVersion;

function Lookups(const AValue: string; AFound: Boolean; const ATag: string;
  AHasTag: Boolean): TAtlasVersionLookups;
begin
  Result := Default(TAtlasVersionLookups);
  Result.Constant :=
    function(const APath: string; out AResult, AError: string): Boolean
    begin
      AResult := AValue;
      AError := 'Server: ' + APath;
      Result := AFound;
    end;
  Result.Tag :=
    function(out AName: string): Boolean
    begin
      AName := ATag;
      Result := AHasTag;
    end;
end;

procedure TAtlasReleaseVersionTests.EmptySourceChecksNothing;
var
  mResult: TAtlasResolvedVersion;
begin
  mResult := TAtlasReleaseVersion.Resolve('  ', Lookups('1.0', True, 'v1.0', True));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.NoSource, mResult.Problem);
  Assert.AreEqual('', mResult.Version);
end;

procedure TAtlasReleaseVersionTests.ConstantGivesVersion;
var
  mResult: TAtlasResolvedVersion;
begin
  mResult := TAtlasReleaseVersion.Resolve('App.Version.cProduct', Lookups('2.0.1', True, '', False));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.None, mResult.Problem);
  Assert.AreEqual('2.0.1', mResult.Version);
  Assert.AreEqual('App.Version.cProduct', mResult.Name);
  Assert.IsFalse(mResult.IsTag);
end;

procedure TAtlasReleaseVersionTests.ConstantTextWithWordsGivesItsNumber;
var
  mResult: TAtlasResolvedVersion;
begin
  mResult := TAtlasReleaseVersion.Resolve('App.cVersion', Lookups('Version 2.4.0-beta', True, '', False));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.None, mResult.Problem);
  Assert.AreEqual('2.4.0', mResult.Version);
end;

procedure TAtlasReleaseVersionTests.ConstantFailureKeepsServerText;
var
  mResult: TAtlasResolvedVersion;
begin
  mResult := TAtlasReleaseVersion.Resolve('App.cVersion', Lookups('', False, '', False));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.ConstantFailed, mResult.Problem);
  Assert.AreEqual('Server: App.cVersion', mResult.Detail);
  Assert.AreEqual('', mResult.Version);
end;

procedure TAtlasReleaseVersionTests.ConstantWithoutNumber;
var
  mResult: TAtlasResolvedVersion;
begin
  mResult := TAtlasReleaseVersion.Resolve('App.cVersion', Lookups('beta', True, '', False));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.NoNumber, mResult.Problem);
  Assert.AreEqual('beta', mResult.Detail);
  mResult := TAtlasReleaseVersion.Resolve('App.cVersion', Lookups('7', True, '', False));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.NoNumber, mResult.Problem,
    'Eine Zahl ohne Punkt ist keine Version');
end;

procedure TAtlasReleaseVersionTests.WithoutServerThereIsNoConstant;
var
  mLookups: TAtlasVersionLookups;
  mResult: TAtlasResolvedVersion;
begin
  mLookups := Lookups('1.0', True, '', False);
  mLookups.Constant := nil;
  mResult := TAtlasReleaseVersion.Resolve('App.cVersion', mLookups);
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.ServerMissing, mResult.Problem);
end;

procedure TAtlasReleaseVersionTests.TagGivesVersion;
var
  mResult: TAtlasResolvedVersion;
begin
  mResult := TAtlasReleaseVersion.Resolve('tag', Lookups('', False, 'v1.4.0', True));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.None, mResult.Problem);
  Assert.AreEqual('1.4.0', mResult.Version);
  Assert.AreEqual('v1.4.0', mResult.Name);
  Assert.IsTrue(mResult.IsTag);
end;

procedure TAtlasReleaseVersionTests.TagProblems;
var
  mLookups: TAtlasVersionLookups;
  mResult: TAtlasResolvedVersion;
begin
  mResult := TAtlasReleaseVersion.Resolve('tag', Lookups('', False, '', False));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.NoTag, mResult.Problem);
  mResult := TAtlasReleaseVersion.Resolve('tag', Lookups('', False, 'nightly', True));
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.NoNumber, mResult.Problem);
  Assert.AreEqual('nightly', mResult.Detail);
  mLookups := Lookups('', False, 'v1.0', True);
  mLookups.Tag := nil;
  mResult := TAtlasReleaseVersion.Resolve('tag', mLookups);
  Assert.AreEqual<TAtlasVersionProblem>(TAtlasVersionProblem.NoTag, mResult.Problem);
end;

procedure TAtlasReleaseVersionTests.TagIsRecognizedInAnyCase;
var
  mResult: TAtlasResolvedVersion;
begin
  mResult := TAtlasReleaseVersion.Resolve(' TAG ', Lookups('', False, '2.0.0', True));
  Assert.IsTrue(mResult.IsTag);
  Assert.AreEqual('2.0.0', mResult.Version);
end;

procedure TAtlasReleaseVersionTests.TagOfTheProjectState;
var
  mVcs: TAtlasProjectVcs;
begin
  mVcs := TAtlasProjectVcs.Empty;
  Assert.AreEqual('', TAtlasReleaseVersion.TagOf(mVcs), 'unbekannter Stand');
  mVcs.Known := True;
  mVcs.Kind := 'git';
  mVcs.Branch := 'main';
  Assert.AreEqual('', TAtlasReleaseVersion.TagOf(mVcs), 'kein Tag am HEAD');
  mVcs.Tags := 'v2.1.0,v2.1.0-rc1';
  Assert.AreEqual('v2.1.0', TAtlasReleaseVersion.TagOf(mVcs));
  mVcs.Tags := 'nightly,v1.0';
  Assert.AreEqual('v1.0', TAtlasReleaseVersion.TagOf(mVcs));
  mVcs.Kind := 'svn';
  mVcs.Tags := '';
  mVcs.Branch := 'tags/2.2.1';
  Assert.AreEqual('2.2.1', TAtlasReleaseVersion.TagOf(mVcs));
  mVcs.Branch := 'trunk';
  Assert.AreEqual('', TAtlasReleaseVersion.TagOf(mVcs));
  mVcs.Kind := 'none';
  mVcs.Branch := 'tags/2.2.1';
  Assert.AreEqual('', TAtlasReleaseVersion.TagOf(mVcs), 'ohne Arbeitskopie');
end;

procedure TAtlasReleaseVersionTests.SvnTagFromBranchPath;
begin
  Assert.AreEqual('2.2.1', TAtlasReleaseVersion.SvnTag('tags/2.2.1'));
  Assert.AreEqual('2.2.1', TAtlasReleaseVersion.SvnTag('/tags/2.2.1/'));
  Assert.AreEqual('2.0', TAtlasReleaseVersion.SvnTag('tags/rel/2.0'));
  Assert.AreEqual('', TAtlasReleaseVersion.SvnTag('trunk'));
  Assert.AreEqual('', TAtlasReleaseVersion.SvnTag('branches/2.2'));
  Assert.AreEqual('', TAtlasReleaseVersion.SvnTag('tags'));
  Assert.AreEqual('', TAtlasReleaseVersion.SvnTag(''));
end;

procedure TAtlasReleaseVersionTests.PicksTagWithNumber;
begin
  Assert.AreEqual('v1.2.3', TAtlasReleaseVersion.PickTag(TArray<string>.Create('nightly', 'v1.2.3', 'v1.2.2')));
  // Keiner trägt eine Versionsnummer: der erste, damit die Meldung ihn nennen kann.
  Assert.AreEqual('nightly', TAtlasReleaseVersion.PickTag(TArray<string>.Create('nightly', 'latest')));
  Assert.AreEqual('', TAtlasReleaseVersion.PickTag(nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasReleaseVersionTests);

end.
