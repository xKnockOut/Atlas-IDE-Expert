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
    /// <summary>Echte Antwort zu zlib 1.3.1: Zwei der vier Treffer nennen nur CVSS 4.0; auch sie haben eine Stufe und
    /// stehen danach sortiert.</summary>
    [Test]
    procedure HitsWithOnlyCvss4HaveASeverity;
    /// <summary>Nennt ein Treffer mehrere Vektoren, gilt der höchste Schweregrad.</summary>
    [Test]
    procedure HighestVectorCounts;
    /// <summary>Ohne summary die erste Zeile von details, gekürzt.</summary>
    [Test]
    procedure SummaryFallsBackToTheFirstLineOfDetails;
    /// <summary>Treffer nach Schweregrad (höchster zuerst), dann nach Kennung.</summary>
    [Test]
    procedure HitsAreSortedBySeverityThenId;
    /// <summary>Leere Antwort: keine Treffer; next_page_token kommt heraus; kein JSON: False.</summary>
    [Test]
    procedure EmptyPagedAndBrokenAnswers;
    /// <summary>Treffer, die den Tag nicht aufführen, zählt Unlisted: Der Bericht nennt ihre Zahl.</summary>
    [Test]
    procedure HitsWithoutTheTagAreCounted;
    /// <summary>Steht eine Schwachstelle unter zwei Kennungen in der Antwort (aliases), zählt sie einmal.</summary>
    [Test]
    procedure AliasesCountOnce;
    /// <summary>Nennt erst der frühere Treffer den späteren als Alias, zählt trotzdem nur einer.</summary>
    [Test]
    procedure AliasOfTheEarlierHitCountsOnce;
    /// <summary>pkg:github, pkg:gitlab und pkg:bitbucket führt OSV.dev nicht; Paketregister und Git-Tags schon.
    /// </summary>
    [Test]
    procedure RepositoryPurlsHaveNoAnswer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Osv,
  Atlas.Tests.Files;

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

/// <summary>AJson als Antwort zu OpenSSL 1.0.2u.</summary>
function PageOf(const AJson: string): TSbomOsvPage;
begin
  Assert.IsTrue(TSbomOsv.TryParse(AJson, GitPackage, Result), AJson);
end;

function Parsed(const AJson: string): TArray<TSbomVulnerability>;
begin
  Result := PageOf(AJson).Vulnerabilities;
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

procedure TSbomOsvTests.HitsWithOnlyCvss4HaveASeverity;
var
  mPackage: TSbomPackageId;
  mPage: TSbomOsvPage;
  mVuln: TSbomVulnerability;
  mText: string;
begin
  mPackage := Default(TSbomPackageId);
  mPackage.Repository := 'https://github.com/madler/zlib';
  mPackage.Tag := 'v1.3.1';
  Assert.IsTrue(TSbomOsv.TryParse(TTestData.Fixture('Osv', 'zlib-1.3.1.json'), mPackage, mPage));
  mText := '';
  for mVuln in mPage.Vulnerabilities do
  begin
    mText := mText + mVuln.Id + ' ' + mVuln.SeverityKey + ', ';
  end;
  Assert.AreEqual('CVE-2026-3381 critical, CVE-2026-85091 high, CVE-2026-22184 medium, CVE-2026-27171 low, ', mText);
end;

procedure TSbomOsvTests.HighestVectorCounts;
var
  mVulns: TArray<TSbomVulnerability>;
begin
  mVulns := Parsed('{"vulns":[{"id":"CVE-1","affected":[{"versions":["' + cTag + '"]}],"severity":[' +
    '{"type":"CVSS_V3","score":"CVSS:3.1/AV:L/AC:H/PR:N/UI:N/S:U/C:N/I:N/A:L"},' +
    '{"type":"CVSS_V4","score":"CVSS:4.0/AV:L/AC:L/AT:N/PR:N/UI:P/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N"}]}]}');
  Assert.AreEqual(Ord(TSbomSeverity.High), Ord(mVulns[0].Severity));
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
  mPage: TSbomOsvPage;
begin
  mPage := PageOf('{}');
  Assert.AreEqual(0, Integer(Length(mPage.Vulnerabilities)));
  Assert.AreEqual(0, mPage.Unlisted);
  Assert.AreEqual('', mPage.NextToken);
  Assert.AreEqual('p2', PageOf('{"vulns":[],"next_page_token":"p2"}').NextToken);
  Assert.IsFalse(TSbomOsv.TryParse('<html>Bad Gateway</html>', GitPackage, mPage));
end;

procedure TSbomOsvTests.HitsWithoutTheTagAreCounted;
begin
  Assert.AreEqual(2, PageOf(Answer([Vuln('CVE-1', '"OpenSSL_1_0_2e"', '', ''), Vuln('CVE-2', '', '', ''),
    Vuln('CVE-3', '"' + cTag + '"', '', '')])).Unlisted);
end;

procedure TSbomOsvTests.AliasesCountOnce;
begin
  Assert.AreEqual('CVE-1 CVE-2', Ids(Parsed(
    '{"vulns":[{"id":"CVE-1","affected":[{"versions":["' + cTag + '"]}]},' +
    '{"id":"GHSA-a","aliases":["CVE-9","CVE-1"],"affected":[{"versions":["' + cTag + '"]}]},' +
    '{"id":"CVE-2","aliases":["GHSA-b"],"affected":[{"versions":["' + cTag + '"]}]}]}')));
end;

procedure TSbomOsvTests.AliasOfTheEarlierHitCountsOnce;
begin
  Assert.AreEqual('GHSA-a', Ids(Parsed(
    '{"vulns":[{"id":"GHSA-a","aliases":["CVE-1"],"affected":[{"versions":["' + cTag + '"]}]},' +
    '{"id":"CVE-1","affected":[{"versions":["' + cTag + '"]}]}]}')));
end;

/// <summary>Art der Package-URL APurl, die OSV.dev nicht beantwortet; '' = beantwortet.</summary>
function UnansweredType(const APurl: string): string;
var
  mPackage: TSbomPackageId;
begin
  mPackage := Default(TSbomPackageId);
  mPackage.Purl := APurl;
  Result := TSbomOsv.UnansweredType(mPackage);
end;

procedure TSbomOsvTests.RepositoryPurlsHaveNoAnswer;
begin
  Assert.AreEqual('pkg:github', UnansweredType('pkg:github/pyscripter/synedit@2.1.6'));
  Assert.AreEqual('pkg:gitlab', UnansweredType('PKG:GitLab/a/b@1'));
  Assert.AreEqual('pkg:bitbucket', UnansweredType('pkg:bitbucket/a/b@1'));
  Assert.AreEqual('', UnansweredType('pkg:npm/spring@1.2.3'));
  Assert.AreEqual('', UnansweredType('pkg:nuget/github/x@1'));
  Assert.AreEqual('', TSbomOsv.UnansweredType(GitPackage));
end;

end.
