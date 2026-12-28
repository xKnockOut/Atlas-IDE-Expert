unit Atlas.IDE.Tracker.Issues.Providers.GitLab.Tests;

// Tests des CI-Anbieters GitLab CI ohne Server (#1435): Adressen der REST-API
// (gitlab.com und selbst gehostet, Projektpfad oder Nummer, Branch), Lesen
// von Pipeline und Testbericht aus Beispieldateien (Tests\Data\GitLab) und
// Abfragen über einen Transport mit festen Antworten: Erfolg, Fehlschlag,
// laufend, nicht gefunden, ungültige Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitLabCiProviderTests = class
  public
    [Test]
    procedure ApiUrlsForPathAndSelfHosted;
    [Test]
    procedure ParsesPipelineFromFixture;
    [Test]
    procedure MapsPipelineStatus;
    [Test]
    procedure EmptyListIsNoBuild;
    [Test]
    procedure RejectsInvalidAnswers;
    [Test]
    procedure ParsesTestReportFromFixture;
    /// <summary>Ohne Testbericht liefert GitLab nur Nullen: Die Tests bleiben unbekannt.</summary>
    [Test]
    procedure EmptyTestReportKeepsTestsUnknown;
    [Test]
    procedure FetchReadsPipelineAndReport;
    [Test]
    procedure FetchReportsErrors;
    [Test]
    procedure BuildPageShowsPipelinesOfBranch;
    /// <summary>Anmeldung mit PRIVATE-TOKEN.</summary>
    [Test]
    procedure LoginSendsPrivateToken;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.GitLab;

const
  cProject = 'https://gitlab.com/api/v4/projects/beispiel%2Fatlas';

function Job: TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create('gitlab', 'https://gitlab.com', 'beispiel/atlas', True, 'main');
end;

function StatusOf(const AStatus: string): TAtlasCiOutcome;
var
  mBuild: TAtlasCiBuild;
  mId: Int64;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasGitLabCiProvider.ParsePipelines('[{"id": 9, "iid": 3, "status": "' + AStatus + '"}]', mBuild,
    mId, mError));
  Result := mBuild.Outcome;
end;

{ TAtlasGitLabCiProviderTests }

procedure TAtlasGitLabCiProviderTests.ApiUrlsForPathAndSelfHosted;
begin
  Assert.AreEqual(cProject + '/pipelines?scope=finished&per_page=1&ref=main',
    TAtlasGitLabCiProvider.PipelinesApiUrl(Job));
  Assert.AreEqual('https://git.firma.de/gitlab/api/v4/projects/278964/pipelines?scope=finished&per_page=1',
    TAtlasGitLabCiProvider.PipelinesApiUrl(TAtlasCiJob.Create('gitlab', 'https://git.firma.de/gitlab/', '278964',
    False, 'main')));
  Assert.AreEqual(cProject + '/pipelines/2350000017/test_report',
    TAtlasGitLabCiProvider.TestReportApiUrl(Job, 2350000017));
  Assert.AreEqual('', TAtlasGitLabCiProvider.TestReportApiUrl(Job, 0));
  Assert.AreEqual('', TAtlasGitLabCiProvider.PipelinesApiUrl(TAtlasCiJob.Create('gitlab', '', 'a/b', False, '')));
end;

procedure TAtlasGitLabCiProviderTests.ParsesPipelineFromFixture;
var
  mBuild: TAtlasCiBuild;
  mId: Int64;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasGitLabCiProvider.ParsePipelines(Fixture('GitLab', 'pipelines.json'), mBuild, mId, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(482, mBuild.Number, 'Nummer im Projekt (iid)');
  Assert.AreEqual(Int64(2350000017), mId, 'Kennung über MaxInt');
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, mBuild.Outcome);
  Assert.AreEqual(EncodeDateTime(2026, 12, 15, 9, 15, 0, 0), mBuild.StartedUtc, 1 / SecsPerDay);
  Assert.AreEqual(Int64(400000), mBuild.DurationMs);
end;

procedure TAtlasGitLabCiProviderTests.MapsPipelineStatus;
begin
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Success, StatusOf('success'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, StatusOf('failed'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Aborted, StatusOf('canceled'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.NotBuilt, StatusOf('skipped'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.NotBuilt, StatusOf('manual'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, StatusOf('running'), 'läuft noch');
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, StatusOf('pending'));
end;

procedure TAtlasGitLabCiProviderTests.EmptyListIsNoBuild;
var
  mBuild: TAtlasCiBuild;
  mId: Int64;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasGitLabCiProvider.ParsePipelines('[]', mBuild, mId, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NoBuild, mError);
end;

procedure TAtlasGitLabCiProviderTests.RejectsInvalidAnswers;
var
  mBuild: TAtlasCiBuild;
  mId: Int64;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasGitLabCiProvider.ParsePipelines('{"message": "401"}', mBuild, mId, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.IsFalse(TAtlasGitLabCiProvider.ParsePipelines('[{"iid": 3, "status": "success"}]', mBuild, mId, mError),
    'ohne Kennung');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsFalse(TAtlasGitLabCiProvider.ParseTestReport('[]', mBuild));
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasGitLabCiProviderTests.ParsesTestReportFromFixture;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsTrue(TAtlasGitLabCiProvider.ParseTestReport(Fixture('GitLab', 'test-report.json'), mBuild));
  Assert.IsTrue(mBuild.TestsKnown);
  Assert.AreEqual(410, mBuild.Passed);
  Assert.AreEqual(3, mBuild.Failed, 'failed und error');
  Assert.AreEqual(3, mBuild.Skipped);
  Assert.AreEqual(3, Integer(Length(mBuild.Failures)));
  Assert.AreEqual('Atlas.Core.Index.Tests.TIndexTests.FindsDeclarations', mBuild.Failures[0].Test);
  Assert.AreEqual('Erwartet 3 Deklarationen, gefunden 0', mBuild.Failures[0].Message);
  Assert.AreEqual('Atlas.Core.Hover.Tests.THoverTests.ShowsDocumentation', mBuild.Failures[1].Test);
  Assert.AreEqual('OpensFile', mBuild.Failures[2].Test, 'ohne Klasse nur der Name');
  Assert.AreEqual('', mBuild.Failures[2].Message);
end;

procedure TAtlasGitLabCiProviderTests.EmptyTestReportKeepsTestsUnknown;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsTrue(TAtlasGitLabCiProvider.ParseTestReport('{"total_count": 0, "test_suites": []}', mBuild));
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasGitLabCiProviderTests.FetchReadsPipelineAndReport;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cProject + '/pipelines?', 200, Fixture('GitLab', 'pipelines.json'));
  mTransport.Answer(cProject + '/pipelines/2350000017/test_report', 200, Fixture('GitLab', 'test-report.json'));
  mProvider := TAtlasGitLabCiProvider.Create;
  Assert.AreEqual('gitlab', mProvider.Name);
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(482, mBuild.Number);
  Assert.IsTrue(mBuild.TestsKnown);
  Assert.AreEqual(3, mBuild.Failed);
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasGitLabCiProviderTests.FetchReportsErrors;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasGitLabCiProvider.Create;
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cProject + '/pipelines?', 200, '[]');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NoBuild, mError);
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)));
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cProject, 401, '{"message": "401 Unauthorized"}');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cProject + '/pipelines?', 200, '[{"id": 5, "iid": 2, "status": "success"}]');
  mTransport.Answer(cProject + '/pipelines/5/test_report', 500, '');
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError), 'Bericht fehlt: Pipeline zählt');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasGitLabCiProviderTests.BuildPageShowsPipelinesOfBranch;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := TAtlasGitLabCiProvider.Create;
  Assert.AreEqual('https://gitlab.com/beispiel/atlas/-/pipelines?ref=main', mProvider.BuildPage(Job, BuildOf(482)));
  Assert.AreEqual('https://git.firma.de/team/kasse/-/pipelines', mProvider.BuildPage(TAtlasCiJob.Create('gitlab',
    'https://git.firma.de', 'team/kasse', False, ''), BuildOf(1)));
  Assert.AreEqual('https://git.firma.de/team/kasse/-/pipelines/901', mProvider.BuildPage(TAtlasCiJob.Create('gitlab',
    'https://git.firma.de', 'team/kasse', True, 'main'), BuildOf(1, 901)), 'Seite der Pipeline');
  Assert.AreEqual('', mProvider.BuildPage(TAtlasCiJob.Create('gitlab', 'https://git.firma.de', '278964', False, ''),
    BuildOf(1, 901)), 'Nummer statt Pfad: keine Seite');
  Assert.AreEqual('', mProvider.BuildPage(Job, BuildOf(0)));
end;

procedure TAtlasGitLabCiProviderTests.LoginSendsPrivateToken;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := TAtlasGitLabCiProvider.Create;
  Assert.AreEqual<TAtlasCiLoginKind>(TAtlasCiLoginKind.PrivateToken, mProvider.Login(Job).Kind);
  Assert.AreEqual('https://gitlab.com', mProvider.Login(Job).Server);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitLabCiProviderTests);

end.
