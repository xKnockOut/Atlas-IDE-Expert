unit Atlas.Common.Sbom.Internals.Osv.Tests;

// Tests der Abfrage bei OSV.dev (#3616, Atlas.Common.Sbom.Internals.Osv): Was im Rumpf der Anfrage steht (nur Paketkennung und
// Version) und wie die Antwort gelesen wird: Treffer eines Git-Repositorys zählen nur, wenn OSV den Tag als betroffen
// nennt (sonst Fehlalarme aus anderen Zweigen), Schweregrad aus der Datenbank oder dem CVSS-Vektor, Treffer mehrerer
// Quellen zusammengeführt. Tests/Data/Osv enthält gekürzte echte Antworten.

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
    /// <summary>Zwei verschiedene CVE-Kennungen bleiben zwei Schwachstellen, auch wenn ein dritter Eintrag beide
    /// nennt.</summary>
    [Test]
    procedure DifferentCvesStaySeparate;
    /// <summary>Paket von Bitnami: name, ecosystem und version; jeder Treffer zählt, OSV.dev vergleicht selbst.
    /// </summary>
    [Test]
    procedure BitnamiComparesItself;
    /// <summary>Echte Antworten zu SQLite 3.45.0: Was Repository und Bitnami beide kennen, steht einmal da, mit der
    /// CVE-Kennung und dem höheren Schweregrad.</summary>
    [Test]
    procedure SourcesOfSqliteAreMerged;
    /// <summary>Bitnami nennt zu einigen Schwachstellen keine behobene Fassung: Die Tabelle in KnownLibraries ergänzt
    /// sie, sonst träfe der Eintrag jede künftige Fassung.</summary>
    [Test]
    procedure FixedVersionIsNoHitWithoutUpperBound;
    /// <summary>Nicht aufgeführte Treffer zählen je Schwachstelle einmal und nicht, wenn eine andere Quelle sie als
    /// Treffer nennt.</summary>
    [Test]
    procedure UnlistedCountIgnoresKnownHits;
    /// <summary>OSV.dev führt Repositorys klein geschrieben: So geht die Adresse hinaus.</summary>
    [Test]
    procedure RepositoryIsAskedInLowerCase;
    [Test]
    procedure LaterHitJoinsEarlierOnes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Internals.Osv,
  Atlas.Tests.Files;

const
  cRepository = 'https://github.com/openssl/openssl';
  cTag = 'OpenSSL_1_0_2u';

function OpenSsl: TSbomLookup;
begin
  Result := TSbomLookup.Git(cRepository, [cTag]);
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
  Assert.IsTrue(TSbomOsv.TryParse(AJson, OpenSsl, Result), AJson);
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

/// <summary>Treffer der abgelegten Antwort AFixture auf ALookup.</summary>
function HitsOf(const AFixture: string; const ALookup: TSbomLookup): TArray<TSbomVulnerability>;
var
  mPage: TSbomOsvPage;
begin
  Assert.IsTrue(TSbomOsv.TryParse(TTestData.Fixture('Osv', AFixture), ALookup, mPage), AFixture);
  Result := mPage.Vulnerabilities;
end;

/// <summary>Kennung und Schweregrad je Treffer.</summary>
function Severities(const AVulns: TArray<TSbomVulnerability>): string;
var
  mVuln: TSbomVulnerability;
  mTexts: TArray<string>;
begin
  mTexts := nil;
  for mVuln in AVulns do
  begin
    mTexts := mTexts + [mVuln.Id + ' ' + mVuln.SeverityKey];
  end;
  Result := string.Join(', ', mTexts);
end;

{ TSbomOsvTests }

procedure TSbomOsvTests.GitRequestCarriesOnlyRepositoryAndTag;
begin
  Assert.AreEqual('{"package":{"name":"https://github.com/openssl/openssl","ecosystem":"GIT"},' +
    '"version":"OpenSSL_1_0_2u"}', TSbomOsv.RequestBody(OpenSsl, ''));
end;

procedure TSbomOsvTests.PurlRequestAndNextPage;
var
  mLookup: TSbomLookup;
begin
  mLookup := TSbomLookup.PackageUrl('pkg:npm/spring@1.2.3');
  Assert.AreEqual('{"package":{"purl":"pkg:npm/spring@1.2.3"}}', TSbomOsv.RequestBody(mLookup, ''));
  Assert.AreEqual('{"package":{"purl":"pkg:npm/spring@1.2.3"},"page_token":"abc"}',
    TSbomOsv.RequestBody(mLookup, 'abc'));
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
  mVulns: TArray<TSbomVulnerability>;
begin
  mVulns := HitsOf('zlib-1.3.1.json', TSbomLookup.Git('https://github.com/madler/zlib', ['v1.3.1']));
  Assert.AreEqual('CVE-2026-3381 critical, CVE-2026-85091 high, CVE-2026-22184 medium, CVE-2026-27171 low',
    Severities(mVulns));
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
  Assert.AreEqual(0, Integer(Length(mPage.Unlisted)));
  Assert.AreEqual('', mPage.NextToken);
  Assert.AreEqual('p2', PageOf('{"vulns":[],"next_page_token":"p2"}').NextToken);
  Assert.IsFalse(TSbomOsv.TryParse('<html>Bad Gateway</html>', OpenSsl, mPage));
end;

procedure TSbomOsvTests.HitsWithoutTheTagAreCounted;
begin
  Assert.AreEqual('CVE-1 CVE-2', string.Join(' ', PageOf(Answer([Vuln('CVE-1', '"OpenSSL_1_0_2e"', '', ''),
    Vuln('CVE-2', '', '', ''), Vuln('CVE-3', '"' + cTag + '"', '', '')])).Unlisted));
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
  Assert.AreEqual('CVE-1', Ids(Parsed(
    '{"vulns":[{"id":"GHSA-a","aliases":["CVE-1"],"affected":[{"versions":["' + cTag + '"]}]},' +
    '{"id":"CVE-1","affected":[{"versions":["' + cTag + '"]}]}]}')));
end;

/// <summary>Treffer AId mit den weiteren Kennungen AAliases und dem Schweregrad ASeverity.</summary>
function Hit(const AId: string; const AAliases: TArray<string>; ASeverity: TSbomSeverity): TSbomVulnerability;
begin
  Result := Default(TSbomVulnerability);
  Result.Id := AId;
  Result.Aliases := AAliases;
  Result.Severity := ASeverity;
end;

procedure TSbomOsvTests.DifferentCvesStaySeparate;
begin
  Assert.AreEqual('CVE-1 high, CVE-2 low', Severities(TSbomOsv.Distinct([
    Hit('GHSA-a', ['CVE-1', 'CVE-2'], TSbomSeverity.High), Hit('CVE-1', ['GHSA-a'], TSbomSeverity.Medium),
    Hit('CVE-2', ['GHSA-a'], TSbomSeverity.Low)])));
end;

procedure TSbomOsvTests.BitnamiComparesItself;
var
  mLookup: TSbomLookup;
begin
  mLookup := TSbomLookup.Bitnami('sqlite', '3.45.1');
  Assert.AreEqual('{"package":{"name":"sqlite","ecosystem":"Bitnami"},"version":"3.45.1"}',
    TSbomOsv.RequestBody(mLookup, ''));
  Assert.AreEqual('CVE-2025-3277 critical, CVE-2025-6965 high',
    Severities(HitsOf('sqlite-3.45.1-bitnami.json', mLookup)));
end;

procedure TSbomOsvTests.FixedVersionIsNoHitWithoutUpperBound;
const
  cFile = 'sqlite-3.45.1-bitnami.json';
begin
  // CVE-2025-6965 steht dort ohne „fixed“, behoben ist sie seit 3.50.2.
  Assert.Contains(Severities(HitsOf(cFile, TSbomLookup.Bitnami('sqlite', '3.50.1'))), 'CVE-2025-6965');
  Assert.DoesNotContain(Severities(HitsOf(cFile, TSbomLookup.Bitnami('sqlite', '3.50.2'))), 'CVE-2025-6965');
  Assert.DoesNotContain(Severities(HitsOf(cFile, TSbomLookup.Bitnami('sqlite', '3.100.0'))), 'CVE-2025-6965');
  // Dasselbe für CVE-2024-0232: behoben seit 3.43.2.
  Assert.Contains(Severities(HitsOf(cFile, TSbomLookup.Bitnami('sqlite', '3.43.1'))), 'CVE-2024-0232');
  Assert.DoesNotContain(Severities(HitsOf(cFile, TSbomLookup.Bitnami('sqlite', '3.43.2'))), 'CVE-2024-0232');
end;

procedure TSbomOsvTests.SourcesOfSqliteAreMerged;
var
  mGit, mBitnami, mAll: TArray<TSbomVulnerability>;
begin
  mGit := HitsOf('sqlite-3.45.0.json', TSbomLookup.Git('https://github.com/sqlite/sqlite', ['version-3.45.0']));
  mBitnami := HitsOf('sqlite-3.45.0-bitnami.json', TSbomLookup.Bitnami('sqlite', '3.45.0'));
  Assert.AreEqual(4, Integer(Length(mGit)));
  Assert.AreEqual(3, Integer(Length(mBitnami)));
  mAll := TSbomOsv.Distinct(mGit + mBitnami);
  TSbomOsv.Sort(mAll);
  Assert.AreEqual('CVE-2025-29087 high, CVE-2025-6965 high, CVE-2026-11824 high, CVE-2026-154740 high',
    Severities(mAll));
  Assert.AreEqual(Severities(mAll).Length, Severities(TSbomOsv.Distinct(mBitnami + mGit)).Length,
    'gleich viele in anderer Reihenfolge');
end;

procedure TSbomOsvTests.UnlistedCountIgnoresKnownHits;
begin
  Assert.AreEqual(1, TSbomOsv.UnlistedCount(['CVE-1', 'CVE-2', 'CVE-3', 'CVE-3', 'GHSA-a'],
    [Hit('CVE-1', ['GHSA-a'], TSbomSeverity.High), Hit('CVE-2', nil, TSbomSeverity.High)]));
end;

procedure TSbomOsvTests.RepositoryIsAskedInLowerCase;
begin
  Assert.AreEqual('{"package":{"name":"https://github.com/davegamble/cjson","ecosystem":"GIT"},"version":"v1.7.17"}',
    TSbomOsv.RequestBody(TSbomLookup.Git('https://github.com/DaveGamble/cJSON', ['v1.7.17']), ''));
end;

procedure TSbomOsvTests.LaterHitJoinsEarlierOnes;
begin
  // A und B haben nichts gemeinsam; erst C nennt beide.
  Assert.AreEqual('GHSA-a high', Severities(TSbomOsv.Distinct([Hit('GHSA-a', ['X-1'], TSbomSeverity.Medium),
    Hit('GHSA-b', ['X-2'], TSbomSeverity.High), Hit('GHSA-c', ['X-1', 'X-2'], TSbomSeverity.Low)])));
  // Auch mit einer CVE: Die Meldung ohne gemeinsame Kennung geht über die dritte in ihr auf.
  Assert.AreEqual('CVE-1 high', Severities(TSbomOsv.Distinct([Hit('CVE-1', nil, TSbomSeverity.Medium),
    Hit('GHSA-b', ['X-2'], TSbomSeverity.High), Hit('GHSA-c', ['CVE-1', 'X-2'], TSbomSeverity.Low)])));
end;

end.
