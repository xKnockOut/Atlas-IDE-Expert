unit Atlas.IDE.Tracker.Issues.Providers.Jenkins.Tests;

// Tests des CI-Anbieters Jenkins ohne Server (#763): Job aus .atlas,
// Adressen der REST-API (Ordner, Multibranch, Kodierung), Lesen von Build und
// Testbericht aus Beispieldateien (Tests\Data\Jenkins, auch mit Teilberichten)
// und der Ablauf einer Abfrage über einen Transport mit festen Antworten
// (Zeitlimit, Anmeldung abgelehnt, kein Testbericht).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiJobTests = class
  public
    [Test]
    procedure CreateTrimsAndLowercasesProvider;
    [Test]
    procedure ConfiguredNeedsServerJobAndBranch;
    /// <summary>Zugangsdaten nie aus der Adresse übernehmen; Eintrag im Anmeldespeicher je Server.</summary>
    [Test]
    procedure ServerAndCredentialTarget;
    [Test]
    procedure KeysOfOutcomeAndError;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiAddressesTests = class
  public
    /// <summary>Token nur über https und nur an den eingetragenen Server.</summary>
    [Test]
    procedure AuthenticateOnlyOverHttpsAtServer;
    /// <summary>Weiterleitungen nur auf denselben Rechner (http → https erlaubt).</summary>
    [Test]
    procedure RedirectsStayOnHost;
    /// <summary>Artefakte liegen auf einem anderen Rechner: nur über https, nie mit Anmeldung.</summary>
    [Test]
    procedure ArtifactRedirectsNeedHttps;
    [Test]
    procedure ResolveRelativeLocation;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasJenkinsProviderTests = class
  public
    [Test]
    procedure JobUrlWithFoldersAndMultibranch;
    [Test]
    procedure ApiUrlsAskOnlyNeededFields;
    /// <summary>Abnahme: Build-Nummer und Ergebnis aus lastCompletedBuild/api/json.</summary>
    [Test]
    procedure ParsesLastCompletedBuildFromFixture;
    /// <summary>Abnahme: Jenkins-Testbericht (JSON aus einer Beispieldatei) lesen.</summary>
    [Test]
    procedure ParsesTestReportFromFixture;
    [Test]
    procedure ParsesChildReportsFromFixture;
    [Test]
    procedure RejectsInvalidAnswers;
    [Test]
    procedure ErrorOfStatus;
    [Test]
    procedure FetchReadsBuildAndReport;
    [Test]
    procedure FetchWithoutReportKeepsBuild;
    /// <summary>Server nicht erreichbar: kein Build, Fehler statt Ausnahme.</summary>
    [Test]
    procedure FetchReportsNetworkAndAuthErrors;
    [Test]
    procedure FetchWithoutConfigurationDoesNotCallTransport;
    /// <summary>Abnahme: „Im Browser“ öffnet die Build-Seite.</summary>
    [Test]
    procedure BuildPage;
    /// <summary>Anmeldung mit Benutzer und Token (Basic).</summary>
    [Test]
    procedure Login;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.CiAddresses,
  Atlas.IDE.Tracker.Issues.Providers.Jenkins,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Tests.Files;

type
  /// <summary>Transport mit festen Antworten je Adressanfang; zählt die Aufrufe.</summary>
  TFakeTransport = class(TInterfacedObject, IAtlasCiTransport)
  private
    FPrefixes: TArray<string>;
    FStatus: TArray<Integer>;
    FTexts: TArray<string>;
    FFail: TAtlasCiFetchError;
  public
    Calls: TArray<string>;
    Timeouts: TArray<Integer>;
    procedure Answer(const APrefix: string; AStatus: Integer; const AText: string);
    procedure FailWith(AError: TAtlasCiFetchError);
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

{ TFakeTransport }

procedure TFakeTransport.Answer(const APrefix: string; AStatus: Integer; const AText: string);
begin
  FPrefixes := FPrefixes + [APrefix];
  FStatus := FStatus + [AStatus];
  FTexts := FTexts + [AText];
end;

procedure TFakeTransport.FailWith(AError: TAtlasCiFetchError);
begin
  FFail := AError;
end;

function TFakeTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
var
  mIndex: Integer;
begin
  Calls := Calls + [AUrl];
  Timeouts := Timeouts + [ATimeoutMs];
  AStatus := 0;
  AText := '';
  AError := FFail;
  if FFail <> TAtlasCiFetchError.None then
  begin
    Exit(False);
  end;
  for mIndex := 0 to High(FPrefixes) do
  begin
    if Copy(AUrl, 1, Length(FPrefixes[mIndex])) = FPrefixes[mIndex] then
    begin
      AStatus := FStatus[mIndex];
      AText := FTexts[mIndex];
      Exit(True);
    end;
  end;
  AStatus := 404;
  Result := True;
end;

/// <summary>Datei aus Tests\Data\Jenkins.</summary>
function Fixture(const AName: string): string;
begin
  Result := TTestData.Fixture('Jenkins', AName);
end;

function Job: TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create('jenkins', 'https://ci.firma.de', 'team/kasse', False, 'main');
end;

{ TAtlasCiJobTests }

procedure TAtlasCiJobTests.CreateTrimsAndLowercasesProvider;
var
  mValue: TAtlasCiJob;
begin
  mValue := TAtlasCiJob.Create(' Jenkins ', ' https://ci.firma.de/jenkins// ', '/team/kasse/', True, ' main ');
  Assert.AreEqual('jenkins', mValue.Provider);
  Assert.AreEqual('https://ci.firma.de/jenkins', mValue.Url);
  Assert.AreEqual('team/kasse', mValue.Job);
  Assert.AreEqual('main', mValue.Branch);
  Assert.AreEqual('main', mValue.JobBranch);
  Assert.AreEqual('jenkins|https://ci.firma.de/jenkins|team/kasse|main', mValue.Key);
  mValue.Multibranch := False;
  Assert.AreEqual('', mValue.JobBranch, 'ohne Multibranch gehört der Branch nicht zum Job');
end;

procedure TAtlasCiJobTests.ConfiguredNeedsServerJobAndBranch;
begin
  Assert.IsTrue(Job.Configured);
  Assert.IsFalse(TAtlasCiJob.Create('jenkins', '', 'kasse', False, '').Configured);
  Assert.IsFalse(TAtlasCiJob.Create('jenkins', 'ci.firma.de', 'kasse', False, '').Configured, 'ohne Schema');
  Assert.IsFalse(TAtlasCiJob.Create('jenkins', 'https://ci', '', False, '').Configured);
  Assert.IsFalse(TAtlasCiJob.Create('', 'https://ci', 'kasse', False, '').Configured);
  Assert.IsFalse(TAtlasCiJob.Create('jenkins', 'https://ci', 'kasse', True, '').Configured,
    'Multibranch ohne Branch');
  Assert.IsTrue(TAtlasCiJob.Create('jenkins', 'https://ci', 'kasse', True, 'main').Configured);
end;

procedure TAtlasCiJobTests.ServerAndCredentialTarget;
begin
  Assert.AreEqual('https://ci.firma.de:8443',
    TAtlasCiJob.Create('jenkins', 'HTTPS://CI.Firma.de:8443/jenkins', 'k', False, '').Server);
  Assert.AreEqual('Atlas:ci:https://ci.firma.de:8443',
    TAtlasCiJob.Create('jenkins', 'https://ci.firma.de:8443/jenkins', 'k', False, '').CredentialTarget);
  Assert.AreEqual('', TAtlasCiJob.Create('jenkins', 'https://user:token@ci.firma.de', 'k', False, '').Server,
    'Zugangsdaten in der Adresse');
  Assert.AreEqual('', TAtlasCiJob.Create('jenkins', 'ftp://ci', 'k', False, '').Server);
  Assert.AreEqual('', TAtlasCiJob.Create('jenkins', '', 'k', False, '').CredentialTarget);
  Assert.IsTrue(Job.Secure);
  Assert.IsFalse(TAtlasCiJob.Create('jenkins', 'http://ci', 'k', False, '').Secure);
end;

procedure TAtlasCiJobTests.KeysOfOutcomeAndError;
var
  mOutcome: TAtlasCiOutcome;
  mError: TAtlasCiFetchError;
begin
  for mOutcome := Low(TAtlasCiOutcome) to High(TAtlasCiOutcome) do
  begin
    Assert.AreEqual<TAtlasCiOutcome>(mOutcome, TAtlasCiBuild.OutcomeOf(TAtlasCiBuild.OutcomeKey(mOutcome)));
  end;
  for mError := Low(TAtlasCiFetchError) to High(TAtlasCiFetchError) do
  begin
    Assert.AreEqual<TAtlasCiFetchError>(mError, TAtlasCiBuild.ErrorOf(TAtlasCiBuild.ErrorKey(mError)));
  end;
  Assert.AreEqual('', TAtlasCiBuild.ErrorKey(TAtlasCiFetchError.None));
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, TAtlasCiBuild.OutcomeOf('seltsam'));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Network, TAtlasCiBuild.ErrorOf('seltsam'));
end;

{ TAtlasCiAddressesTests }

procedure TAtlasCiAddressesTests.AuthenticateOnlyOverHttpsAtServer;
begin
  Assert.IsTrue(TAtlasCiAddresses.MayAuthenticate('https://ci.firma.de/job/x/api/json', 'https://ci.firma.de'));
  Assert.IsTrue(TAtlasCiAddresses.MayAuthenticate('HTTPS://CI.firma.de/job', 'https://ci.firma.de'));
  Assert.IsFalse(TAtlasCiAddresses.MayAuthenticate('http://ci.firma.de/job', 'http://ci.firma.de'), 'nie über http');
  Assert.IsFalse(TAtlasCiAddresses.MayAuthenticate('https://login.example/job', 'https://ci.firma.de'));
  Assert.IsFalse(TAtlasCiAddresses.MayAuthenticate('https://ci.firma.de:8443/job', 'https://ci.firma.de'),
    'anderer Port');
  Assert.IsFalse(TAtlasCiAddresses.MayAuthenticate('https://ci.firma.de.example/job', 'https://ci.firma.de'));
end;

procedure TAtlasCiAddressesTests.RedirectsStayOnHost;
begin
  Assert.IsTrue(TAtlasCiAddresses.RedirectAllowed('https://ci/job/a', 'https://ci/job/a/'));
  Assert.IsTrue(TAtlasCiAddresses.RedirectAllowed('http://ci/job/a', 'https://ci/job/a'), 'http → https');
  Assert.IsTrue(TAtlasCiAddresses.RedirectAllowed('http://ci:8080/job/a', 'https://ci:8443/job/a'));
  Assert.IsFalse(TAtlasCiAddresses.RedirectAllowed('https://ci/job/a', 'http://ci/job/a'), 'nicht zurück auf http');
  Assert.IsFalse(TAtlasCiAddresses.RedirectAllowed('https://ci/job/a', 'https://sso.example/login'));
  Assert.IsFalse(TAtlasCiAddresses.RedirectAllowed('https://ci/job/a', ''));
  Assert.IsFalse(TAtlasCiAddresses.RedirectAllowed('https://ci/job/a', 'https://user@ci/job/a'));
  Assert.AreEqual('ci.firma.de', TAtlasCiAddresses.HostOf('https://ci.firma.de:8443'));
end;

procedure TAtlasCiAddressesTests.ArtifactRedirectsNeedHttps;
const
  cApi = 'https://api.github.com/repos/a/b/actions/artifacts/1/zip';
  cStorage = 'https://ergebnisse.blob.example/actions-results/1.zip?sig=x';
begin
  Assert.IsTrue(TAtlasCiAddresses.ArtifactRedirectAllowed(cApi, cStorage));
  Assert.IsFalse(TAtlasCiAddresses.ArtifactRedirectAllowed(cApi, 'http://ergebnisse.blob.example/1.zip'));
  Assert.IsFalse(TAtlasCiAddresses.ArtifactRedirectAllowed(cApi, ''));
  Assert.IsFalse(TAtlasCiAddresses.ArtifactRedirectAllowed(cApi, 'https://user@ergebnisse.blob.example/1.zip'));
  Assert.IsFalse(TAtlasCiAddresses.MayAuthenticate(cStorage, 'https://api.github.com'), 'ohne Token');
end;

procedure TAtlasCiAddressesTests.ResolveRelativeLocation;
begin
  Assert.AreEqual('https://ci:8443/job/b/', TAtlasCiAddresses.Resolve('https://ci:8443/job/a', '/job/b/'));
  Assert.AreEqual('https://other/x', TAtlasCiAddresses.Resolve('https://ci/job/a', ' https://other/x '));
  Assert.AreEqual('//other/x', TAtlasCiAddresses.Resolve('https://ci/job/a', '//other/x'),
    'ohne Schema bleibt ungültig');
end;

{ TAtlasJenkinsProviderTests }

procedure TAtlasJenkinsProviderTests.JobUrlWithFoldersAndMultibranch;
begin
  Assert.AreEqual('https://ci.firma.de/job/team/job/kasse', TAtlasJenkinsProvider.JobUrl(Job));
  Assert.AreEqual('https://ci.firma.de/jenkins/job/Kasse%20Neu',
    TAtlasJenkinsProvider.JobUrl(TAtlasCiJob.Create('jenkins', 'https://ci.firma.de/jenkins/', 'Kasse Neu', False,
    'main')));
  // Multibranch: Jenkins führt den Branch kodiert, in der Adresse noch einmal kodiert.
  Assert.AreEqual('https://ci/job/kasse/job/feature%252F763-tests',
    TAtlasJenkinsProvider.JobUrl(TAtlasCiJob.Create('jenkins', 'https://ci', 'kasse', True, 'feature/763-tests')));
  Assert.AreEqual('https://ci/job/kasse/job/main',
    TAtlasJenkinsProvider.JobUrl(TAtlasCiJob.Create('jenkins', 'https://ci', 'kasse', True, 'main')));
  Assert.AreEqual('%C3%BC%2F', TAtlasJenkinsProvider.Encode(#$00FC'/'));
  Assert.AreEqual('', TAtlasJenkinsProvider.JobUrl(TAtlasCiJob.Create('jenkins', '', 'kasse', False, '')));
end;

procedure TAtlasJenkinsProviderTests.ApiUrlsAskOnlyNeededFields;
var
  mUrl: string;
begin
  Assert.AreEqual('https://ci.firma.de/job/team/job/kasse/lastCompletedBuild/api/json?' +
    'tree=number,result,timestamp,duration', TAtlasJenkinsProvider.BuildApiUrl(Job));
  mUrl := TAtlasJenkinsProvider.TestReportApiUrl(Job, 482);
  Assert.StartsWith('https://ci.firma.de/job/team/job/kasse/482/testReport/api/json?tree=passCount,failCount,' +
    'skipCount,suites%5Bcases%5BclassName,name,status,errorDetails%5D%5D', mUrl);
  Assert.Contains(mUrl, 'childReports%5Bresult%5B');
  Assert.DoesNotContain(mUrl, '[', 'eckige Klammern kodiert');
  Assert.AreEqual('', TAtlasJenkinsProvider.TestReportApiUrl(Job, 0));
end;

procedure TAtlasJenkinsProviderTests.ParsesLastCompletedBuildFromFixture;
var
  mBuild: TAtlasCiBuild;
begin
  Assert.IsTrue(TAtlasJenkinsProvider.ParseBuild(Fixture('last-completed-build.json'), mBuild));
  Assert.AreEqual(482, mBuild.Number);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unstable, mBuild.Outcome);
  Assert.AreEqual(Int64(61234), mBuild.DurationMs);
  // 1792138800500 ms = 2026-10-16 08:20:00,5 UTC
  Assert.IsTrue(Abs(mBuild.StartedUtc - (EncodeDate(2026, 10, 16) + EncodeTime(8, 20, 0, 500))) < 1 / 86400000 * 2);
  Assert.IsFalse(mBuild.TestsKnown, 'Tests erst aus dem Testbericht');
end;

procedure TAtlasJenkinsProviderTests.ParsesTestReportFromFixture;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  mBuild.Number := 482;
  Assert.IsTrue(TAtlasJenkinsProvider.ParseTestReport(Fixture('test-report.json'), mBuild));
  Assert.IsTrue(mBuild.TestsKnown);
  Assert.AreEqual(410, mBuild.Passed);
  Assert.AreEqual(2, mBuild.Failed);
  Assert.AreEqual(3, mBuild.Skipped);
  Assert.AreEqual(2, Integer(Length(mBuild.Failures)), 'FAILED und REGRESSION, nicht FIXED');
  Assert.AreEqual('Atlas.Core.Index.Tests.TIndexTests.FindsDeclarations', mBuild.Failures[0].Test);
  Assert.AreEqual('Erwartet 3 Deklarationen, gefunden 0', mBuild.Failures[0].Message, 'nur die erste Zeile');
  Assert.AreEqual('Atlas.Core.Hover.Tests.THoverTests.ShowsDocumentation', mBuild.Failures[1].Test);
  Assert.AreEqual(482, mBuild.Number, 'Build bleibt');
end;

procedure TAtlasJenkinsProviderTests.ParsesChildReportsFromFixture;
var
  mBuild: TAtlasCiBuild;
begin
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsTrue(TAtlasJenkinsProvider.ParseTestReport(Fixture('test-report-child.json'), mBuild));
  Assert.AreEqual(42, mBuild.Passed, 'Teilberichte zusammengezählt');
  Assert.AreEqual(1, mBuild.Failed);
  Assert.AreEqual(1, mBuild.Skipped);
  Assert.AreEqual(1, Integer(Length(mBuild.Failures)));
  Assert.AreEqual('Win32.Atlas.Tests.TRechnerTests.Summe', mBuild.Failures[0].Test);
end;

procedure TAtlasJenkinsProviderTests.RejectsInvalidAnswers;
var
  mBuild: TAtlasCiBuild;
  mText: string;
  mIndex: Integer;
begin
  Assert.IsFalse(TAtlasJenkinsProvider.ParseBuild('<html>Login</html>', mBuild));
  Assert.IsFalse(TAtlasJenkinsProvider.ParseBuild('{"result": "SUCCESS"}', mBuild), 'ohne Nummer');
  Assert.IsFalse(TAtlasJenkinsProvider.ParseBuild('{"number": 0}', mBuild));
  Assert.IsTrue(TAtlasJenkinsProvider.ParseBuild('{"number": 5, "result": null}', mBuild), 'läuft noch');
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Unknown, mBuild.Outcome);
  mBuild := TAtlasCiBuild.Empty;
  Assert.IsFalse(TAtlasJenkinsProvider.ParseTestReport('[]', mBuild));
  Assert.IsFalse(mBuild.TestsKnown);
  // Mehr Fehlschläge als MaxFailures: gezählt alle, gespeichert höchstens MaxFailures; lange Meldung gekürzt.
  mText := '{"failCount": 70, "suites": [{"cases": [';
  for mIndex := 1 to 70 do
  begin
    if mIndex > 1 then
    begin
      mText := mText + ',';
    end;
    mText := mText + '{"className": "U.T", "name": "M' + IntToStr(mIndex) + '", "status": "FAILED", ' +
      '"errorDetails": "' + StringOfChar('x', 400) + '"}';
  end;
  mText := mText + ']}]}';
  Assert.IsTrue(TAtlasJenkinsProvider.ParseTestReport(mText, mBuild));
  Assert.AreEqual(70, mBuild.Failed);
  Assert.AreEqual(TAtlasCiBuild.cMaxFailures, Integer(Length(mBuild.Failures)));
  Assert.AreEqual(TAtlasJenkinsProvider.cMaxMessage, Integer(Length(mBuild.Failures[0].Message)));
end;

procedure TAtlasJenkinsProviderTests.ErrorOfStatus;
begin
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, TAtlasJenkinsProvider.ErrorOfStatus(401));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, TAtlasJenkinsProvider.ErrorOfStatus(403));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, TAtlasJenkinsProvider.ErrorOfStatus(404));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Server, TAtlasJenkinsProvider.ErrorOfStatus(500));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Server, TAtlasJenkinsProvider.ErrorOfStatus(302));
end;

procedure TAtlasJenkinsProviderTests.FetchReadsBuildAndReport;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://ci.firma.de/job/team/job/kasse/lastCompletedBuild/', 200,
    Fixture('last-completed-build.json'));
  mTransport.Answer('https://ci.firma.de/job/team/job/kasse/482/testReport/', 200, Fixture('test-report.json'));
  mProvider := TAtlasJenkinsProvider.Create;
  Assert.AreEqual('jenkins', mProvider.Name);
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(482, mBuild.Number);
  Assert.IsTrue(mBuild.TestsKnown);
  Assert.AreEqual(2, mBuild.Failed);
  Assert.AreEqual(2, Integer(Length(mTransport.Calls)));
  Assert.IsTrue(mTransport.Timeouts[0] <= 5000);
  Assert.IsTrue(mTransport.Timeouts[1] <= 5000, 'eine Zeitgrenze für beide Aufrufe');
end;

procedure TAtlasJenkinsProviderTests.FetchWithoutReportKeepsBuild;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://ci.firma.de/job/team/job/kasse/lastCompletedBuild/', 200,
    '{"number": 12, "result": "FAILURE"}');
  mProvider := TAtlasJenkinsProvider.Create;
  Assert.IsTrue(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError), 'Testbericht fehlt (404)');
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.None, mError);
  Assert.AreEqual(12, mBuild.Number);
  Assert.AreEqual<TAtlasCiOutcome>(TAtlasCiOutcome.Failure, mBuild.Outcome);
  Assert.IsFalse(mBuild.TestsKnown);
end;

procedure TAtlasJenkinsProviderTests.FetchReportsNetworkAndAuthErrors;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mProvider := TAtlasJenkinsProvider.Create;
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.FailWith(TAtlasCiFetchError.Timeout);
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Timeout, mError);
  Assert.AreEqual(0, mBuild.Number);
  Assert.AreEqual(1, Integer(Length(mTransport.Calls)), 'nach dem Zeitlimit kein zweiter Aufruf');

  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://ci.firma.de/', 401, '');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Unauthorized, mError);

  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mTransport.Answer('https://ci.firma.de/', 200, '<html>Anmeldung</html>');
  Assert.IsFalse(mProvider.Fetch(Job, mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Invalid, mError);
end;

procedure TAtlasJenkinsProviderTests.FetchWithoutConfigurationDoesNotCallTransport;
var
  mTransport: TFakeTransport;
  mKeep: IAtlasCiTransport;
  mProvider: IAtlasCiProvider;
  mBuild: TAtlasCiBuild;
  mError: TAtlasCiFetchError;
begin
  mTransport := TFakeTransport.Create;
  mKeep := mTransport;
  mProvider := TAtlasJenkinsProvider.Create;
  Assert.IsFalse(mProvider.Fetch(TAtlasCiJob.Create('jenkins', '', 'kasse', False, ''), mKeep, 5000, mBuild, mError));
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, mError);
  Assert.AreEqual(0, Integer(Length(mTransport.Calls)));
end;

procedure TAtlasJenkinsProviderTests.BuildPage;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := TAtlasJenkinsProvider.Create;
  Assert.AreEqual('https://ci.firma.de/job/team/job/kasse/482/', mProvider.BuildPage(Job, BuildOf(482)));
  Assert.AreEqual('', mProvider.BuildPage(Job, BuildOf(0)));
end;

procedure TAtlasJenkinsProviderTests.Login;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := TAtlasJenkinsProvider.Create;
  Assert.AreEqual<TAtlasCiLoginKind>(TAtlasCiLoginKind.UserAndToken, mProvider.Login(Job).Kind);
  Assert.AreEqual(Job.Server, mProvider.Login(Job).Server);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiJobTests);
  TDUnitX.RegisterTestFixture(TAtlasCiAddressesTests);
  TDUnitX.RegisterTestFixture(TAtlasJenkinsProviderTests);

end.
