unit Adapters.Sbom.Http.Tests;

// Tests des Netzzugriffs für den Abgleich der Stückliste (#3616): Adapters.Sbom.Http schickt die Anfrage über curl
// (Prozessläufer der Versionsverwaltung). Der Läufer ist gespielt (TScriptedRunner); nichts davon startet curl oder
// geht ins Netz.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract,
  Atlas.VersionControl.Repository.Contract,
  Adapters.Sbom.Repository.Tests;

type
  [TestFixture]
  TSbomCurlHttpTests = class
  private
    FRunner: TScriptedRunner;
    FHold: IAtlasVcsRunner;
    function Http(const ACurl: string): ISbomHttp;
    /// <summary>Ausgang einer Anfrage, bei der curl mit AExitCode und AErrorText auf stderr endet; Grund in AError.
    /// </summary>
    function OutcomeOf(AExitCode: Integer; const AErrorText: string; out AError: string): TSbomHttpOutcome;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>curl bekommt Rumpf, Kopfzeile, Zeitlimit und Adresse; die Antwort ist stdout als UTF-8.</summary>
    [Test]
    procedure PostsTheBodyAndReturnsStdout;
    /// <summary>Ein Exit-Code ungleich 0 gibt die erste Zeile von stderr als Grund.</summary>
    [Test]
    procedure FailureNamesTheFirstLineOfStderr;
    /// <summary>Zeitüberschreitung des Prozesses und das Zeitlimit von curl (Exit-Code 28) sind ein eigener Ausgang.
    /// </summary>
    [Test]
    procedure TimeoutIsReported;
    /// <summary>HTTP 400 lehnt nur diese Anfrage ab; 429 und 5xx betreffen den Dienst.</summary>
    [Test]
    procedure HttpStatusDecidesTheOutcome;
    /// <summary>Das Zeitlimit geht mit Millisekunden an curl, unabhängig von den Ländereinstellungen.</summary>
    [Test]
    procedure TimeoutGoesToCurlInMilliseconds;
    /// <summary>Ohne curl: Grund, kein Prozess.</summary>
    [Test]
    procedure MissingCurlStartsNothing;
  end;

implementation

uses
  System.SysUtils,
  Adapters.Sbom.Http;

const
  cCurl = '/usr/bin/curl';
  cUrl = 'https://api.osv.dev/v1/query';
  cBody = '{"package":{"purl":"pkg:github/a/b@1.0"}}';
  cArguments = '--silent --show-error --fail --max-time 20.000 --header Content-Type: application/json --data-binary ' +
    cBody + ' ' + cUrl;
  cTimeoutMs = 20000;

{ TSbomCurlHttpTests }

procedure TSbomCurlHttpTests.Setup;
begin
  FRunner := TScriptedRunner.Create;
  FHold := FRunner;
end;

procedure TSbomCurlHttpTests.TearDown;
begin
  FRunner := nil;
  FHold := nil;
end;

function TSbomCurlHttpTests.Http(const ACurl: string): ISbomHttp;
begin
  Result := TSbomCurlHttp.Create(FHold, ACurl) as ISbomHttp;
end;

function TSbomCurlHttpTests.OutcomeOf(AExitCode: Integer; const AErrorText: string;
  out AError: string): TSbomHttpOutcome;
var
  mResult: TAtlasVcsRunResult;
  mResponse: string;
begin
  mResult := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, AExitCode, nil);
  mResult.ErrorText := AErrorText;
  FRunner.Answers.AddOrSetValue(cArguments, mResult);
  Result := Http(cCurl).Post(cUrl, cBody, cTimeoutMs, mResponse, AError);
end;

procedure TSbomCurlHttpTests.PostsTheBodyAndReturnsStdout;
var
  mResponse, mError: string;
begin
  FRunner.Say(cArguments, '{"vulns":[{"id":"CVE-2023-0286","summary":"Größe"}]}');
  Assert.AreEqual(Ord(TSbomHttpOutcome.Answered), Ord(Http(cCurl).Post(cUrl, cBody, cTimeoutMs, mResponse, mError)),
    mError);
  Assert.AreEqual('{"vulns":[{"id":"CVE-2023-0286","summary":"Größe"}]}', mResponse);
  Assert.AreEqual(cCurl + ': ' + cArguments, FRunner.Calls[0]);
  Assert.IsTrue(FRunner.LastTimeout > 20000, 'Prozess-Zeitlimit über dem von curl');
end;

procedure TSbomCurlHttpTests.FailureNamesTheFirstLineOfStderr;
var
  mError: string;
begin
  Assert.AreEqual(Ord(TSbomHttpOutcome.Unreachable), Ord(OutcomeOf(6,
    'curl: (6) Could not resolve host: api.osv.dev' + sLineBreak + 'more', mError)));
  Assert.AreEqual('curl: (6) Could not resolve host: api.osv.dev', mError);
end;

procedure TSbomCurlHttpTests.TimeoutIsReported;
var
  mResponse, mError: string;
begin
  FRunner.Answers.AddOrSetValue(cArguments, TAtlasVcsRunResult.Make(TAtlasVcsOutcome.TimedOut, 0, nil));
  Assert.AreEqual(Ord(TSbomHttpOutcome.TimedOut), Ord(Http(cCurl).Post(cUrl, cBody, cTimeoutMs, mResponse, mError)));
  Assert.Contains(mError, 'Zeitüberschreitung');
  Assert.AreEqual(Ord(TSbomHttpOutcome.TimedOut), Ord(OutcomeOf(28, 'curl: (28) Operation timed out', mError)));
end;

procedure TSbomCurlHttpTests.HttpStatusDecidesTheOutcome;
const
  cReturned = 'curl: (22) The requested URL returned error: ';
var
  mError: string;
begin
  Assert.AreEqual(Ord(TSbomHttpOutcome.Rejected), Ord(OutcomeOf(22, cReturned + '400', mError)));
  Assert.AreEqual(cReturned + '400', mError);
  Assert.AreEqual(Ord(TSbomHttpOutcome.Unreachable), Ord(OutcomeOf(22, cReturned + '429', mError)));
  Assert.AreEqual(Ord(TSbomHttpOutcome.Unreachable), Ord(OutcomeOf(22, cReturned + '503 Service Unavailable', mError)));
  Assert.AreEqual(Ord(TSbomHttpOutcome.Rejected), Ord(OutcomeOf(22, '', mError)), 'ohne lesbaren Status');
end;

procedure TSbomCurlHttpTests.TimeoutGoesToCurlInMilliseconds;
var
  mResponse, mError: string;
begin
  Http(cCurl).Post(cUrl, cBody, 1250, mResponse, mError);
  Assert.Contains(FRunner.Calls[0], '--max-time 1.250 ');
end;

procedure TSbomCurlHttpTests.MissingCurlStartsNothing;
var
  mResponse, mError: string;
begin
  Assert.AreEqual(Ord(TSbomHttpOutcome.Unreachable), Ord(Http('').Post(cUrl, cBody, cTimeoutMs, mResponse, mError)));
  Assert.Contains(mError, 'curl');
  Assert.AreEqual(0, Integer(FRunner.Calls.Count));
end;

end.
