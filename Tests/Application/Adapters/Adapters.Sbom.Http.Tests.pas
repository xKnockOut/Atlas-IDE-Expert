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
    /// <summary>Zeitüberschreitung des Prozesses ist ein eigener Grund.</summary>
    [Test]
    procedure TimeoutIsReported;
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
  cArguments = '--silent --show-error --fail --max-time 20 --header Content-Type: application/json --data-binary ' +
    cBody + ' ' + cUrl;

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
  Result := TSbomCurlHttp.Create(FHold, ACurl, 20) as ISbomHttp;
end;

procedure TSbomCurlHttpTests.PostsTheBodyAndReturnsStdout;
var
  mResponse, mError: string;
begin
  FRunner.Say(cArguments, '{"vulns":[{"id":"CVE-2023-0286","summary":"Größe"}]}');
  Assert.IsTrue(Http(cCurl).Post(cUrl, cBody, mResponse, mError), mError);
  Assert.AreEqual('{"vulns":[{"id":"CVE-2023-0286","summary":"Größe"}]}', mResponse);
  Assert.AreEqual(cCurl + ': ' + cArguments, FRunner.Calls[0]);
  Assert.IsTrue(FRunner.LastTimeout > 20000, 'Prozess-Zeitlimit über dem von curl');
end;

procedure TSbomCurlHttpTests.FailureNamesTheFirstLineOfStderr;
var
  mResult: TAtlasVcsRunResult;
  mResponse, mError: string;
begin
  mResult := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 6, nil);
  mResult.ErrorText := 'curl: (6) Could not resolve host: api.osv.dev' + sLineBreak + 'more';
  FRunner.Answers.AddOrSetValue(cArguments, mResult);
  Assert.IsFalse(Http(cCurl).Post(cUrl, cBody, mResponse, mError));
  Assert.AreEqual('curl: (6) Could not resolve host: api.osv.dev', mError);
end;

procedure TSbomCurlHttpTests.TimeoutIsReported;
var
  mResponse, mError: string;
begin
  FRunner.Answers.AddOrSetValue(cArguments, TAtlasVcsRunResult.Make(TAtlasVcsOutcome.TimedOut, 0, nil));
  Assert.IsFalse(Http(cCurl).Post(cUrl, cBody, mResponse, mError));
  Assert.Contains(mError, 'Zeitüberschreitung');
end;

procedure TSbomCurlHttpTests.MissingCurlStartsNothing;
var
  mResponse, mError: string;
begin
  Assert.IsFalse(Http('').Post(cUrl, cBody, mResponse, mError));
  Assert.Contains(mError, 'curl');
  Assert.AreEqual(0, FRunner.Calls.Count);
end;

end.
