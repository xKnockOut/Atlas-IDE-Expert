unit Atlas.Common.Sbom.Osv.Tests;

// Tests der Abfrage bei OSV.dev (#3616, Atlas.Common.Sbom.Osv): Was im Rumpf der Anfrage steht (nur Paketkennung und
// Version) und wie die Antwort gelesen wird: Treffer eines Git-Repositorys zählen nur, wenn OSV den Tag als betroffen
// nennt (sonst Fehlalarme aus anderen Zweigen), Schweregrad aus der Datenbank oder dem CVSS-Vektor.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomOsvTests = class
  public
    /// <summary>Git-Repository und Tag: package mit name und ecosystem GIT, dazu version; sonst nichts.</summary>
    [Test]
    procedure GitRequestCarriesOnlyRepositoryAndTag;
    /// <summary>Package-URL: nur package.purl; die Folgeseite mit page_token.</summary>
    [Test]
    procedure PurlRequestAndNextPage;
    /// <summary>Ein Treffer, dessen versions den Tag nicht nennt, fällt weg (Fix im Zweig der Fassung).</summary>
    [Test]
    procedure GitHitsNeedTheTagInVersions;
    /// <summary>Schweregrad aus database_specific.severity, sonst aus dem CVSS-3-Vektor; ohne beides Unknown.
    /// </summary>
    [Test]
    procedure SeverityFromDatabaseOrCvss;
    /// <summary>Ohne summary die erste Zeile von details, gekürzt.</summary>
    [Test]
    procedure SummaryFallsBackToTheFirstLineOfDetails;
    /// <summary>Treffer nach Schweregrad (höchster zuerst), dann nach Kennung.</summary>
    [Test]
    procedure HitsAreSortedBySeverityThenId;
    /// <summary>Leere Antwort: keine Treffer; next_page_token kommt heraus; kein JSON: False.</summary>
    [Test]
    procedure EmptyPagedAndBrokenAnswers;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Osv;

const
  cRepository = 'https://github.com/openssl/openssl';
  cTag = 'OpenSSL_1_0_2u';

function GitPackage: TSbomPackageId;
begin
  Result := Default(TSbomPackageId);
  Result.Repository := cRepository;
  Result.Tag := cTag;
  Result.Product := 'OpenSSL';
  Result.Version := '1.0.2u';
end;

/// <summary>Ein Eintrag der Antwort; AVersions als JSON-Liste ohne Klammern, ASeverity/ACvss leer = ohne.</summary>
function Vuln(const AId, AVersions, ADatabaseSeverity, ACvss: string): string;
begin
  Result := '{"id":"' + AId + '","summary":"Summary of ' + AId + '","affected":[{"versions":[' + AVersions + ']}]';
  if ADatabaseSeverity <> '' then
  begin
    Result := Result + ',"database_specific":{"severity":"' + ADatabaseSeverity + '"}';
  end;
  if ACvss <> '' then
  begin
    Result := Result + ',"severity":[{"type":"CVSS_V3","score":"' + ACvss + '"}]';
  end;
  Result := Result + '}';
end;

function Answer(const AVulns: array of string): string;
begin
  Result := '{"vulns":[' + string.Join(',', AVulns) + ']}';
end;

function Parsed(const AJson: string): TArray<TSbomVulnerability>;
var
  mNext: string;
begin
  Assert.IsTrue(TSbomOsv.TryParse(AJson, GitPackage, Result, mNext), AJson);
end;

function Ids(const AVulns: TArray<TSbomVulnerability>): string;
var
  mVuln: TSbomVulnerability;
begin
  Result := '';
  for mVuln in AVulns do
  begin
    Result := Result + mVuln.Id + ' ';
  end;
  Result := Trim(Result);
end;

{ TSbomOsvTests }

procedure TSbomOsvTests.GitRequestCarriesOnlyRepositoryAndTag;
begin
  Assert.AreEqual('{"package":{"name":"https://github.com/openssl/openssl","ecosystem":"GIT"},' +
    '"version":"OpenSSL_1_0_2u"}', TSbomOsv.RequestBody(GitPackage, ''));
end;

procedure TSbomOsvTests.PurlRequestAndNextPage;
var
  mPackage: TSbomPackageId;
begin
  mPackage := Default(TSbomPackageId);
  mPackage.Purl := 'pkg:github/pyscripter/synedit@2.1.6';
  Assert.AreEqual('{"package":{"purl":"pkg:github/pyscripter/synedit@2.1.6"}}', TSbomOsv.RequestBody(mPackage, ''));
  Assert.AreEqual('{"package":{"purl":"pkg:github/pyscripter/synedit@2.1.6"},"page_token":"abc"}',
    TSbomOsv.RequestBody(mPackage, 'abc'));
end;

procedure TSbomOsvTests.GitHitsNeedTheTagInVersions;
begin
  Assert.AreEqual('CVE-2021-23840', Ids(Parsed(Answer([
    Vuln('CVE-2016-0701', '"OpenSSL_1_0_2e","OpenSSL_1_1_0"', '', ''),
    Vuln('CVE-2021-23840', '"OpenSSL_1_0_2t","OpenSSL_1_0_2u"', '', '')]))));
end;

procedure TSbomOsvTests.SeverityFromDatabaseOrCvss;
var
  mVulns: TArray<TSbomVulnerability>;
begin
  mVulns := Parsed(Answer([Vuln('A-1', '"' + cTag + '"', 'MODERATE', 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H'),
    Vuln('A-2', '"' + cTag + '"', '', 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:N/I:N/A:H'),
    Vuln('A-3', '"' + cTag + '"', '', '')]));
  Assert.AreEqual('A-2 A-1 A-3', Ids(mVulns));
  Assert.AreEqual(Ord(TSbomSeverity.High), Ord(mVulns[0].Severity), 'CVSS 7.5');
  Assert.AreEqual(Ord(TSbomSeverity.Medium), Ord(mVulns[1].Severity), 'MODERATE geht dem Vektor vor');
  Assert.AreEqual(Ord(TSbomSeverity.Unknown), Ord(mVulns[2].Severity));
end;

procedure TSbomOsvTests.SummaryFallsBackToTheFirstLineOfDetails;
var
  mVulns: TArray<TSbomVulnerability>;
begin
  mVulns := Parsed('{"vulns":[{"id":"CVE-1","details":"There is a type confusion vulnerability relating to X.400 ' +
    'address processing inside an X.509 GeneralName that is long enough to be cut.\nSecond line",' +
    '"affected":[{"versions":["' + cTag + '"]}]}]}');
  Assert.AreEqual(1, Integer(Length(mVulns)));
  Assert.StartsWith('There is a type confusion vulnerability', mVulns[0].Summary);
  Assert.DoesNotContain(mVulns[0].Summary, 'Second line');
  Assert.IsTrue(Length(mVulns[0].Summary) <= TSbomOsv.cSummaryLength, mVulns[0].Summary);
end;

procedure TSbomOsvTests.HitsAreSortedBySeverityThenId;
begin
  Assert.AreEqual('C-1 C-2 B-1', Ids(Parsed(Answer([Vuln('B-1', '"' + cTag + '"', 'LOW', ''),
    Vuln('C-2', '"' + cTag + '"', 'CRITICAL', ''), Vuln('C-1', '"' + cTag + '"', 'CRITICAL', '')]))));
end;

procedure TSbomOsvTests.EmptyPagedAndBrokenAnswers;
var
  mVulns: TArray<TSbomVulnerability>;
  mNext: string;
begin
  Assert.IsTrue(TSbomOsv.TryParse('{}', GitPackage, mVulns, mNext));
  Assert.AreEqual(0, Integer(Length(mVulns)));
  Assert.AreEqual('', mNext);
  Assert.IsTrue(TSbomOsv.TryParse('{"vulns":[],"next_page_token":"p2"}', GitPackage, mVulns, mNext));
  Assert.AreEqual('p2', mNext);
  Assert.IsFalse(TSbomOsv.TryParse('<html>Bad Gateway</html>', GitPackage, mVulns, mNext));
end;

end.
