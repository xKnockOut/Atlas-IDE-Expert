unit Atlas.IDE.Tracker.Issues.Providers.TeamCity.Tests;

// Tests des CI-Anbieters TeamCity ohne Server (#1435): Adressen der REST-API
// (Konfiguration, Branch, nur benötigte Felder), Zeitangaben von TeamCity,
// Lesen von Build, Testzahlen und Fehlschlägen aus Beispieldateien
// (Tests\Data\TeamCity) und Abfragen über einen Transport mit festen
// Antworten: Erfolg, Fehlschlag, laufend, nicht gefunden, ungültige Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTeamCityProviderTests = class
  public
    [Test]
    procedure ApiUrlsAskOnlyNeededFields;
    [Test]
    procedure ParsesTeamCityTimes;
    [Test]
    procedure ParsesBuildFromFixture;
    [Test]
    procedure MapsStatusAndState;
    [Test]
    procedure NoBuildIsReported;
    [Test]
    procedure RejectsInvalidAnswers;
    [Test]
    procedure ParsesFailuresFromFixture;
    [Test]
    procedure FetchReadsBuildAndFailures;
    /// <summary>Ohne Fehlschläge kein zweiter Aufruf.</summary>
    [Test]
    procedure FetchSuccessNeedsOneCall;
    [Test]
    procedure FetchReportsErrors;
    [Test]
    procedure BuildPage;
    /// <summary>Anmeldung mit Token (Bearer), Benutzer nach Wahl.</summary>
    [Test]
    procedure Login;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.TeamCity;

const
  cBuilds = 'https://tc.firma.de/app/rest/builds?locator=buildType:(id:Atlas_Tests),state:finished,' +
    'canceled:any,failedToStart:any,count:1';
  cFailures = 'https://tc.firma.de/app/rest/testOccurrences?locator=build:(id:48213),status:FAILURE';

function Job: TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create('teamcity', 'https://tc.firma.de', 'Atlas_Tests', False, '');
end;

function Builds(const AStatus, AState: string): string;
begin
  Result := '{"count": 1, "build": [{"id": 77, "status": "' + AStatus + '", "state": "' + AState + '"}]}';
end;

function OutcomeOf(const AStatus, AState: string): TAtlasCiOutcome;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasTeamCityProvider.ParseBuilds(Builds(AStatus, AState), mBuild, mError));
  Result := mBuild.Outcome;
end;

{ TAtlasTeamCityProviderTests }

procedure TAtlasTeamCityProviderTests.ApiUrlsAskOnlyNeededFields;
var
  mUrl: string;
begin
  mUrl := TAtlasTeamCityProvider.BuildsApiUrl(Job);
  Assert.IsTrue(mUrl.StartsWith(cBuilds + '&fields=build(id,status,state,startDate,finishDate,canceledInfo,'), mUrl);
  Assert.IsTrue(mUrl.Contains('testOccurrences(count,passed,failed,ignored)'), mUrl);
  mUrl := TAtlasTeamCityProvider.BuildsApiUrl(TAtlasCiJob.Create('teamcity', 'https://tc.firma.de', 'Atlas_Tests',
    True, 'feature/1435'));
  Assert.IsTrue(mUrl.Contains(',count:1,branch:(name:feature%2F1435)&'), mUrl);
  mUrl := TAtlasTeamCityProvider.FailuresApiUrl(Job, 48213);
  Assert.AreEqual(cFailures + ',count:50&fields=testOccurrence(name,details)', mUrl);
  Assert.AreEqual('', TAtlasTeamCityProvider.FailuresApiUrl(Job, 0));
  Assert.AreEqual('', TAtlasTeamCityProvider.BuildsApiUrl(TAtlasCiJob.Create('teamcity', '', 'x', False, '')));
end;

procedure TAtlasTeamCityProviderTests.ParsesTeamCityTimes;
begin
  Assert.AreEqual(EncodeDateTime(2026, 12, 15, 9, 15, 0, 0), TAtlasTeamCityProvider.ParseTime('20261215T101500+0100'),
    1 / SecsPerDay);
  Assert.AreEqual(EncodeDateTime(2026, 12, 15, 23, 30, 5, 0), TAtlasTeamCityProvider.ParseTime('20261215T183005-0500'),
    1 / SecsPerDay);
  Assert.AreEqual(EncodeDateTime(2026, 12, 15, 10, 15, 0, 0), TAtlasTeamCityProvider.ParseTime('20261215T101500Z'),
    1 / SecsPerDay);
  Assert.AreEqual(Double(0), Double(TAtlasTeamCityProvider.ParseTime('')));
  Assert.AreEqual(Double(0), Double(TAtlasTeamCityProvider.ParseTime('2026-12-15')));
  Assert.AreEqual(Double(0), Double(TAtlasTeamCityProvider.ParseTime('20261345T101500+0100')));
end;

procedure TAtlasTeamCityProviderTests.ParsesBuildFromFixture;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsTrue(TAtlasTeamCityProvider.ParseBuilds(Fixture('TeamCity', 'builds.json'), mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(48213, mBuild.Number);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, mBuild.Outcome);
  Assert.AreEqual(EncodeDateTime(2026, 12, 15, 9, 15, 0, 0), mBuild.StartedUtc, 1 / SecsPerDay);
  Assert.AreEqual(Int64(400000), mBuild.DurationMs);
  Assert.IsTrue(mBuild.TestsKnown);
  Assert.AreEqual(410, mBuild.Passed);
  Assert.AreEqual(3, mBuild.Failed);
  Assert.AreEqual(3, mBuild.Skipped);
end;

procedure TAtlasTeamCityProviderTests.MapsStatusAndState;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Success, OutcomeOf('SUCCESS', 'finished'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, OutcomeOf('FAILURE', 'finished'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, OutcomeOf('ERROR', 'finished'));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, OutcomeOf('SUCCESS', 'running'), 'läuft noch');
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, OutcomeOf('UNKNOWN', 'finished'));
  Assert.IsTrue(TAtlasTeamCityProvider.ParseBuilds('{"build": [{"id": 5, "status": "UNKNOWN", "state": "finished", ' +
    '"canceledInfo": {"user": {"name": "x"}}}]}', mBuild, mError));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Aborted, mBuild.Outcome);
  Assert.IsFalse(mBuild.TestsKnown, 'ohne testOccurrences');
end;

procedure TAtlasTeamCityProviderTests.NoBuildIsReported;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasTeamCityProvider.ParseBuilds('{"count": 0, "href": "/app/rest/builds"}', mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NoBuild, mError);
  Assert.IsFalse(TAtlasTeamCityProvider.ParseBuilds('{"count": 0, "build": []}', mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NoBuild, mError);
end;

procedure TAtlasTeamCityProviderTests.RejectsInvalidAnswers;
var
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  Assert.IsFalse(TAtlasTeamCityProvider.ParseBuilds('<builds count="1"/>', mBuild, mError), 'XML statt JSON');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  Assert.IsFalse(TAtlasTeamCityProvider.ParseBuilds('{"build": [{"status": "SUCCESS"}]}', mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsFalse(TAtlasTeamCityProvider.ParseFailures('[]', mBuild));
  Assert.AreEqual(0, Integer(Length(mBuild.Failures)));
end;

procedure TAtlasTeamCityProviderTests.ParsesFailuresFromFixture;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsTrue(TAtlasTeamCityProvider.ParseFailures(Fixture('TeamCity', 'failures.json'), mBuild));
  Assert.AreEqual(2, Integer(Length(mBuild.Failures)), 'ohne Namen fällt weg');
  Assert.AreEqual('Atlas.Core.Index.Tests.TIndexTests.FindsDeclarations', mBuild.Failures[0].Test,
    'ohne Suite davor');
  Assert.AreEqual('Erwartet 3 Deklarationen, gefunden 0', mBuild.Failures[0].Message);
  Assert.AreEqual('Atlas.Core.Hover.Tests.THoverTests.ShowsDocumentation', mBuild.Failures[1].Test);
end;

procedure TAtlasTeamCityProviderTests.FetchReadsBuildAndFailures;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cBuilds, 200, Fixture('TeamCity', 'builds.json'));
  mTransport.Answer(cFailures, 200, Fixture('TeamCity', 'failures.json'));
  mProvider := TAtlasTeamCityProvider.Create;
  Assert.AreEqual('teamcity', mProvider.Name);
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(3, mBuild.Failed);
  Assert.AreEqual(2, Integer(Length(mBuild.Failures)));
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasTeamCityProviderTests.FetchSuccessNeedsOneCall;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cBuilds, 200, '{"build": [{"id": 9, "status": "SUCCESS", "state": "finished", ' +
    '"testOccurrences": {"count": 4, "passed": 4}}]}');
  mProvider := TAtlasTeamCityProvider.Create;
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Success, mBuild.Outcome);
  Assert.AreEqual(4, mBuild.Passed);
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasTeamCityProviderTests.FetchReportsErrors;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasTeamCityProvider.Create;
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cBuilds, 404, 'No build type found');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mError);
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer(cBuilds, 200, '<html/>');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
  mTransport.FailWith(TAtlasCiFetchError.Timeout);
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError);
  Assert.IsFalse(mProvider.Fetch(TAtlasCiJob.Create('teamcity', 'ftp://tc', 'x', False, ''), mKeep, 5000, mBuild,
    mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
end;

procedure TAtlasTeamCityProviderTests.BuildPage;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := TAtlasTeamCityProvider.Create;
  Assert.AreEqual('https://tc.firma.de/viewLog.html?buildId=48213&buildTypeId=Atlas_Tests',
    mProvider.BuildPage(Job, BuildOf(48213)));
  Assert.AreEqual('', mProvider.BuildPage(Job, BuildOf(0)));
end;

procedure TAtlasTeamCityProviderTests.Login;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := TAtlasTeamCityProvider.Create;
  Assert.AreEqual<TAtlasCiLoginKind>(TAtlasCiLoginKind.TokenOrUser, mProvider.Login(Job).Kind);
  Assert.AreEqual(Job.Server, mProvider.Login(Job).Server);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTeamCityProviderTests);

end.
