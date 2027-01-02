unit Atlas.Common.Sbom.Vulnerabilities.Tests;

// Tests des Abgleichs einer Stückliste mit OSV.dev (#3616, Atlas.Common.Sbom.Vulnerabilities): Der Netzzugriff ist
// gespielt (TRecordingHttp); er merkt sich, was hinausgeht. Geprüft wird, dass nur Paketkennung und Version das Haus
// verlassen, dass ohne Netz eine klare Meldung statt eines Abbruchs kommt, dass gemerkte Antworten die Anfrage ersparen
// und ohne Netz mit ihrem Alter gelten, und der Bericht für die Kommandozeile.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.FakeOsv;

type
  [TestFixture]
  TSbomVulnerabilitiesTests = class
  private
    FHttp: TRecordingHttp;
    FHold: ISbomHttp;
    FOptions: TSbomCheckOptions;
    function Check(const AComponents: TArray<TSbomComponent>): TSbomVulnerabilityReport;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Hinaus gehen nur package und version, an api.osv.dev; keine Pfade, kein Projektname.</summary>
    [Test]
    procedure OnlyPackageAndVersionLeave;
    /// <summary>Komponenten ohne Paketkennung werden nicht abgefragt, zählen aber mit.</summary>
    [Test]
    procedure ComponentsWithoutPackageAreNotQueried;
    /// <summary>Treffer und Lebensende stehen im Bericht wie im Entwurf des Issues.</summary>
    [Test]
    procedure ReportListsHitsAndEndOfLife;
    /// <summary>Ohne Netz: eine Anfrage, dann keine mehr; klare Meldung, Lebensende trotzdem.</summary>
    [Test]
    procedure NoNetworkGivesAClearMessageAndStopsAsking;
    /// <summary>Eine unlesbare Antwort trifft nur ihre Komponente.</summary>
    [Test]
    procedure UnreadableAnswerFailsOnlyItsComponent;
    /// <summary>Mit next_page_token wird die Folgeseite geholt und angehängt.</summary>
    [Test]
    procedure FollowsTheNextPage;
    /// <summary>Ohne Komponente mit Paketkennung: keine Anfrage, nur die Zählzeile.</summary>
    [Test]
    procedure NothingToCheckSaysSo;
    /// <summary>Eine gemerkte Antwort erspart die Anfrage, solange sie jünger als cacheHours ist; eine neue wird
    /// gemerkt.</summary>
    [Test]
    procedure FreshAnswerSavesTheQuery;
    /// <summary>Eine zu alte Antwort wird neu geholt.</summary>
    [Test]
    procedure OldAnswerIsReplaced;
    /// <summary>Kommt keine neue Antwort, gilt die alte mit dem Hinweis auf ihr Alter.</summary>
    [Test]
    procedure OldAnswerServesWithoutNetwork;
    /// <summary>Ein Zeitpunkt in der Zukunft (Uhr verstellt) zählt als alt.</summary>
    [Test]
    procedure AnswerFromTheFutureIsNotTrusted;
    /// <summary>Zwei Dateien desselben Pakets (libeay32, ssleay32): eine Anfrage, dieselbe Antwort.</summary>
    [Test]
    procedure SamePackageIsAskedOnce;
    /// <summary>DLLs aus sbom.knownLibraries werden abgefragt.</summary>
    [Test]
    procedure OwnLibrariesAreChecked;
    /// <summary>Nach LimitMs beginnt keine Anfrage mehr; was bis dahin kam, gilt.</summary>
    [Test]
    procedure TimeLimitStopsAsking;
    /// <summary>Jede Anfrage bekommt nur den Rest von LimitMs; ohne Grenze höchstens 20 Sekunden.</summary>
    [Test]
    procedure RequestsShareTheTimeLimit;
    /// <summary>Lehnt OSV.dev eine Anfrage ab, betrifft das nur ihre Komponente; die nächste wird gefragt.</summary>
    [Test]
    procedure RejectedRequestFailsOnlyItsComponent;
    /// <summary>Hören die Seiten nicht auf, gilt die Komponente als nicht geprüft statt als halb geprüft.</summary>
    [Test]
    procedure EndlessPagesAreNoAnswer;
    /// <summary>„Geprüft“ zählt nur Komponenten mit Antwort; die übrigen stehen in einer eigenen Zeile.</summary>
    [Test]
    procedure CountsOnlyAnswersAsChecked;
    /// <summary>Treffer, die diese Fassung nicht aufführen, nennt der Bericht mit ihrer Zahl, auch aus dem
    /// Zwischenspeicher.</summary>
    [Test]
    procedure UnlistedHitsAreMentioned;
    /// <summary>Findings: dasselbe Paket am selben Ort einmal mit allen Dateinamen; an zwei Orten zweimal; ohne
    /// Befund gar nicht.</summary>
    [Test]
    procedure FindingsJoinFilesOfOnePackage;
    /// <summary>Place: der Ordner der Bibliothek bzw. die Datei der Unit, die die Laufzeitdatei lädt.</summary>
    [Test]
    procedure PlaceIsFolderOrLoadingUnit;
    /// <summary>Das Objekt vulnerabilities in JSON: Stand, Treffer und Lebensende je Komponente.</summary>
    [Test]
    procedure WritesJson;
    /// <summary>Steht eine Schwachstelle auf Seite 1 und unter ihrem Alias auf Seite 2, zählt sie einmal.</summary>
    [Test]
    procedure AliasOnTheNextPageCountsOnce;
    /// <summary>pkg:conan kann OSV.dev nicht beantworten, pkg:github ohne Tag auch nicht: keine Anfrage, nicht
    /// „geprüft“, kein Ausfall.</summary>
    [Test]
    procedure UnanswerablePurlIsNotChecked;
    /// <summary>pkg:apk/alpine und pkg:julia ohne uuid (#4353) stehen als nicht geprüft da, nicht als „keine
    /// Treffer“.</summary>
    [Test]
    procedure AlpineAndJuliaWithoutUuidAreNotChecked;
    /// <summary>pkg:github fragt nach dem Repository; ein Treffer zählt auch mit dem Tag v1.3.1.</summary>
    [Test]
    procedure RepositoryPurlIsAskedAsGit;
    /// <summary>Echte Antworten: Zu SQLite 3.45.1 und PostgreSQL 16.1 kennt nur Bitnami Schwachstellen.</summary>
    [Test]
    procedure PatchVersionsAreFoundAtBitnami;
    /// <summary>Echte Antworten zu PostgreSQL 16.1: Bericht, Meldung und JSON sagen, dass die Treffer für das ganze
    /// Produkt gelten, nicht nur für die Client-Bibliothek; ohne Treffer steht der Satz nicht da.</summary>
    [Test]
    procedure ClientLibraryHitsNameTheWholeProduct;
    /// <summary>Echte Antworten zu OpenSSL 3.0.7: Beide Repositorys zusammen, sortiert.</summary>
    [Test]
    procedure OpenSslHitsOfBothRepositoriesCount;
    /// <summary>Echte Antworten zu OpenSSL 1.0.2u: Der Bericht sagt, dass die Auskunft nicht verlässlich ist, auch in
    /// der Meldung und ohne Treffer.</summary>
    [Test]
    procedure OldOpenSslIsCalledUnreliable;
    /// <summary>Bleibt eine von zwei Abfragen ohne Antwort und hat die andere keine Treffer, ist die Komponente nicht
    /// geprüft, nicht „keine Treffer“.</summary>
    [Test]
    procedure OneFailedQueryIsNotChecked;
    /// <summary>Hat die andere Abfrage Treffer, stehen sie im Bericht und in der Meldung, mit dem Hinweis, dass der
    /// Abgleich unvollständig ist.</summary>
    [Test]
    procedure HitsBesideAFailedQueryAreShown;
    /// <summary>Der nächste Lauf fragt nur die Abfrage, die ohne Antwort blieb.</summary>
    [Test]
    procedure NextRunAsksOnlyTheMissingQuery;
    /// <summary>Ist nur eine von zwei gemerkten Antworten zu alt, gilt der Abgleich als alt, vom Tag der ältesten.
    /// </summary>
    [Test]
    procedure OldestAnswerGivesTheAge;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Internals.JsonWriter,
  Atlas.Common.Sbom.Vulnerabilities;

const
  cOpenSslTag = 'OpenSSL_1_0_2u';
  cSqliteTag = 'version-3.45.1';
  cHit = TFakeOsv.cOpenSslHit;
  cCacheHours = 24;

function RuntimeLibrary(const AName, AVersion: string): TSbomComponent;
begin
  Result := Default(TSbomComponent);
  Result.Kind := TSbomComponentKind.RuntimeLibrary;
  Result.Name := AName;
  Result.Version := AVersion;
  Result.FileName := 'C:\Projekte\Kasse\Win32\Release\' + AName;
  Result.Reason := 'IdSSLOpenSSLHeaders';
end;

function Library_(const AName: string): TSbomComponent;
begin
  Result := Default(TSbomComponent);
  Result.Kind := TSbomComponentKind.Library_;
  Result.Name := AName;
  Result.Version := '1.0';
  Result.Folder := 'C:\Komponenten\' + AName;
end;

function Kasse: TArray<TSbomComponent>;
begin
  Result := [Library_('Zeos'), RuntimeLibrary('libeay32.dll', '1.0.2.21'), RuntimeLibrary('midas.dll', '29.0'),
    RuntimeLibrary('sqlite3.dll', '3.45.1.0')];
end;

/// <summary>Kennungen der Treffer von ACheck mit Schweregrad.</summary>
function Hits(const ACheck: TSbomComponentCheck): string;
var
  mVuln: TSbomVulnerability;
  mTexts: TArray<string>;
begin
  mTexts := nil;
  for mVuln in ACheck.Vulnerabilities do
  begin
    mTexts := mTexts + [mVuln.Id + ' ' + mVuln.SeverityKey];
  end;
  Result := string.Join(', ', mTexts);
end;

{ TSbomVulnerabilitiesTests }

procedure TSbomVulnerabilitiesTests.Setup;
begin
  FHttp := TRecordingHttp.Create;
  FHold := FHttp;
  FOptions := Default(TSbomCheckOptions);
  FOptions.Http := FHold;
  FOptions.CacheHours := cCacheHours;
  FOptions.Now := EncodeDate(2026, 12, 15);
end;

procedure TSbomVulnerabilitiesTests.TearDown;
begin
  FOptions := Default(TSbomCheckOptions);
  FHttp := nil;
  FHold := nil;
end;

function TSbomVulnerabilitiesTests.Check(const AComponents: TArray<TSbomComponent>): TSbomVulnerabilityReport;
var
  mDocument: TSbomDocument;
begin
  mDocument := Default(TSbomDocument);
  mDocument.Root.Name := 'Kasse';
  mDocument.Components := AComponents;
  Result := TSbomVulnerabilities.Check(mDocument, FOptions);
end;

procedure TSbomVulnerabilitiesTests.OnlyPackageAndVersionLeave;
var
  mBody: string;
  mJson: TJSONObject;
begin
  Check(Kasse);
  Assert.AreEqual(4, Integer(FHttp.Bodies.Count));
  Assert.AreEqual('https://api.osv.dev/v1/query', FHttp.Urls[0]);
  for mBody in FHttp.Bodies do
  begin
    Assert.DoesNotContain(mBody, 'Kasse');
    Assert.DoesNotContain(mBody, 'C:');
    Assert.DoesNotContain(mBody, '.dll');
    mJson := TJsonRead.ParseObject(mBody);
    try
      Assert.IsNotNull(mJson, mBody);
      Assert.AreEqual(2, mJson.Count, mBody);
      Assert.IsNotNull(TJsonRead.Obj(mJson, 'package'), mBody);
      Assert.AreNotEqual('', TJsonRead.Text(mJson, 'version'), mBody);
    finally
      mJson.Free;
    end;
  end;
end;

procedure TSbomVulnerabilitiesTests.ComponentsWithoutPackageAreNotQueried;
var
  mReport: TSbomVulnerabilityReport;
begin
  mReport := Check(Kasse);
  Assert.AreEqual(4, mReport.Components);
  Assert.AreEqual(2, Integer(Length(mReport.Checks)));
  Assert.AreEqual('libeay32.dll', mReport.Checks[0].Component);
  Assert.AreEqual('sqlite3.dll', mReport.Checks[1].Component);
end;

procedure TSbomVulnerabilitiesTests.ReportListsHitsAndEndOfLife;
var
  mText: string;
begin
  FHttp.Say(cOpenSslTag, cHit);
  mText := TSbomVulnerabilities.Text(Check(Kasse));
  Assert.AreEqual(
    'libeay32.dll 1.0.2.21 (OpenSSL 1.0.2u)' + sLineBreak +
    '  CVE-2016-7052  hoch  NULL pointer dereference in CRL handling' + sLineBreak +
    '  OpenSSL 1.0.2 seit 2020-01-01 ohne öffentliche Updates' + sLineBreak +
    '  OSV.dev gibt zu OpenSSL 1.0.2u keine verlässliche Auskunft: Schwachstellen können fehlen, gemeldete behoben ' +
    'sein' + sLineBreak +
    'sqlite3.dll 3.45.1.0 (SQLite 3.45.1): keine Treffer bei OSV.dev zu version-3.45.1, Bitnami sqlite 3.45.1 ' +
    '(kein Beleg für Sicherheit)' + sLineBreak +
    'Geprüft: 2 von 4 Komponenten (2 ohne Paketkennung)', mText);
end;

procedure TSbomVulnerabilitiesTests.NoNetworkGivesAClearMessageAndStopsAsking;
var
  mReport: TSbomVulnerabilityReport;
  mText: string;
begin
  FHttp.Failure := 'Could not resolve host: api.osv.dev';
  mReport := Check(Kasse);
  Assert.AreEqual(1, Integer(FHttp.Bodies.Count), 'nach dem ersten Fehlschlag keine weitere Anfrage');
  Assert.AreEqual(Ord(TSbomCheckState.Failed), Ord(mReport.Checks[1].State));
  mText := TSbomVulnerabilities.Text(mReport);
  Assert.Contains(mText, 'libeay32.dll 1.0.2.21 (OpenSSL 1.0.2u): nicht geprüft');
  Assert.Contains(mText, 'OpenSSL 1.0.2 seit 2020-01-01 ohne öffentliche Updates');
  Assert.Contains(mText, 'OSV.dev nicht erreichbar: Could not resolve host: api.osv.dev');
end;

procedure TSbomVulnerabilitiesTests.UnreadableAnswerFailsOnlyItsComponent;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.Say(cSqliteTag, '<html>502</html>');
  mReport := Check(Kasse);
  Assert.AreEqual(4, Integer(FHttp.Bodies.Count));
  Assert.AreEqual(Ord(TSbomCheckState.Checked), Ord(mReport.Checks[0].State));
  Assert.AreEqual(Ord(TSbomCheckState.Failed), Ord(mReport.Checks[1].State));
  Assert.Contains(TSbomVulnerabilities.Text(mReport), 'Antwort von OSV.dev nicht lesbar');
end;

procedure TSbomVulnerabilitiesTests.FollowsTheNextPage;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.Say(cOpenSslTag, '{"vulns":[],"next_page_token":"seite2"}');
  FHttp.Say('seite2', cHit);
  mReport := Check([RuntimeLibrary('libeay32.dll', '1.0.2.21')]);
  Assert.AreEqual(4, Integer(FHttp.Bodies.Count), 'zwei Seiten je Repository');
  Assert.Contains(FHttp.Bodies[1], '"page_token":"seite2"');
  Assert.AreEqual(1, Integer(Length(mReport.Checks[0].Vulnerabilities)));
end;

procedure TSbomVulnerabilitiesTests.NothingToCheckSaysSo;
var
  mReport: TSbomVulnerabilityReport;
begin
  mReport := Check([Library_('Zeos'), RuntimeLibrary('midas.dll', '29.0')]);
  Assert.AreEqual(0, Integer(FHttp.Bodies.Count));
  Assert.AreEqual('Geprüft: 0 von 2 Komponenten (2 ohne Paketkennung)', TSbomVulnerabilities.Text(mReport));
end;

procedure TSbomVulnerabilitiesTests.FreshAnswerSavesTheQuery;
var
  mReport: TSbomVulnerabilityReport;
begin
  FOptions.Cache := TMemoryVulnerabilityCache.Create;
  FHttp.Say(cOpenSslTag, cHit);
  Check(Kasse);
  Assert.AreEqual(4, Integer(FHttp.Bodies.Count));
  FOptions.Now := IncHour(FOptions.Now, cCacheHours - 1);
  mReport := Check(Kasse);
  Assert.AreEqual(4, Integer(FHttp.Bodies.Count), 'innerhalb der Frist keine Anfrage');
  Assert.AreEqual('CVE-2016-7052', mReport.Checks[0].Vulnerabilities[0].Id);
  Assert.IsFalse(mReport.Checks[0].Stale);
  Assert.AreEqual(EncodeDate(2026, 12, 15), mReport.Checks[0].CheckedAt, 'Zeitpunkt der Antwort, nicht jetzt');
end;

procedure TSbomVulnerabilitiesTests.OldAnswerIsReplaced;
var
  mReport: TSbomVulnerabilityReport;
begin
  FOptions.Cache := TMemoryVulnerabilityCache.Create;
  Check(Kasse);
  FHttp.Say(cOpenSslTag, cHit);
  FOptions.Now := IncHour(FOptions.Now, cCacheHours);
  mReport := Check(Kasse);
  Assert.AreEqual(8, Integer(FHttp.Bodies.Count));
  Assert.AreEqual(1, Integer(Length(mReport.Checks[0].Vulnerabilities)));
  Assert.AreEqual(FOptions.Now, mReport.Checks[0].CheckedAt);
end;

procedure TSbomVulnerabilitiesTests.OldAnswerServesWithoutNetwork;
var
  mReport: TSbomVulnerabilityReport;
  mText: string;
begin
  FOptions.Cache := TMemoryVulnerabilityCache.Create;
  FHttp.Say(cOpenSslTag, cHit);
  Check([RuntimeLibrary('libeay32.dll', '1.0.2.21')]);
  FHttp.Failure := 'kein Netz';
  FOptions.Now := IncDay(FOptions.Now, 3);
  mReport := Check(Kasse);
  Assert.IsTrue(mReport.Checks[0].Stale);
  Assert.AreEqual(Ord(TSbomCheckState.Checked), Ord(mReport.Checks[0].State));
  Assert.AreEqual(Ord(TSbomCheckState.Failed), Ord(mReport.Checks[1].State), 'nichts gemerkt: nicht geprüft');
  mText := TSbomVulnerabilities.Text(mReport);
  Assert.Contains(mText, 'CVE-2016-7052');
  Assert.Contains(mText, '  Antwort vom 2026-12-15, keine neue: OSV.dev nicht erreichbar: kein Netz');
  FOptions.Http := nil;
  Assert.IsTrue(Check(Kasse).Checks[0].Stale, 'auch ganz ohne Netzzugriff');
end;

procedure TSbomVulnerabilitiesTests.AnswerFromTheFutureIsNotTrusted;
begin
  FOptions.Cache := TMemoryVulnerabilityCache.Create;
  Check(Kasse);
  FOptions.Now := IncHour(FOptions.Now, -1);
  Check(Kasse);
  Assert.AreEqual(8, Integer(FHttp.Bodies.Count));
end;

procedure TSbomVulnerabilitiesTests.SamePackageIsAskedOnce;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.Say(cOpenSslTag, cHit);
  mReport := Check([RuntimeLibrary('libeay32.dll', '1.0.2.21'), RuntimeLibrary('ssleay32.dll', '1.0.2.21')]);
  Assert.AreEqual(2, Integer(FHttp.Bodies.Count), 'je Repository einmal');
  Assert.AreEqual('ssleay32.dll', mReport.Checks[1].Component);
  Assert.AreEqual(Ord(TSbomCheckState.Checked), Ord(mReport.Checks[1].State));
  Assert.AreEqual(1, Integer(Length(mReport.Checks[1].Vulnerabilities)));
end;

procedure TSbomVulnerabilitiesTests.OwnLibrariesAreChecked;
var
  mSetting: TSbomKnownLibrarySetting;
  mReport: TSbomVulnerabilityReport;
begin
  mSetting := Default(TSbomKnownLibrarySetting);
  mSetting.FileMask := 'zlib*.dll';
  mSetting.Product := 'zlib';
  mSetting.Repository := 'https://github.com/madler/zlib';
  mSetting.Tag := 'v{version}';
  FOptions.KnownLibraries := [mSetting];
  mReport := Check([RuntimeLibrary('zlib1.dll', '1.3.1.0')]);
  Assert.AreEqual('zlib', mReport.Checks[0].Package.Product);
  Assert.AreEqual('1.3.1', mReport.Checks[0].Package.Version);
  Assert.Contains(FHttp.Bodies[0], 'https://github.com/madler/zlib');
  Assert.Contains(FHttp.Bodies[0], 'v1.3.1');
end;

procedure TSbomVulnerabilitiesTests.TimeLimitStopsAsking;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.DelayMs := 20;
  FOptions.LimitMs := 10;
  mReport := Check([RuntimeLibrary('libmysql.dll', '8.4.3.0'), RuntimeLibrary('sqlite3.dll', '3.45.1.0')]);
  Assert.AreEqual(1, Integer(FHttp.Bodies.Count), 'die zweite Anfrage beginnt nicht mehr');
  Assert.AreEqual(Ord(TSbomCheckState.Checked), Ord(mReport.Checks[0].State));
  Assert.AreEqual(Ord(TSbomCheckState.Failed), Ord(mReport.Checks[1].State));
  Assert.AreEqual('Zeitlimit für OSV.dev erreicht', mReport.FirstError);
end;

procedure TSbomVulnerabilitiesTests.RequestsShareTheTimeLimit;
begin
  Check(Kasse);
  Assert.AreEqual(20000, FHttp.Timeouts[0], 'ohne Grenze');
  FHttp.Timeouts.Clear;
  FHttp.DelayMs := 20;
  FOptions.LimitMs := 5000;
  Check(Kasse);
  Assert.IsTrue(FHttp.Timeouts[0] <= FOptions.LimitMs);
  Assert.IsTrue(FHttp.Timeouts[1] <= FHttp.Timeouts[0] - FHttp.DelayMs, 'nur noch der Rest');
end;

procedure TSbomVulnerabilitiesTests.RejectedRequestFailsOnlyItsComponent;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.Failure := 'curl: (22) The requested URL returned error: 400';
  FHttp.FailureOutcome := TSbomHttpOutcome.Rejected;
  mReport := Check(Kasse);
  Assert.AreEqual(4, Integer(FHttp.Bodies.Count));
  Assert.AreEqual('OSV.dev lehnt die Anfrage ab: ' + FHttp.Failure, mReport.Checks[0].Error);
end;

procedure TSbomVulnerabilitiesTests.EndlessPagesAreNoAnswer;
var
  mReport: TSbomVulnerabilityReport;
begin
  FOptions.Cache := TMemoryVulnerabilityCache.Create;
  FHttp.Say(cOpenSslTag, '{"vulns":[],"next_page_token":"weiter"}');
  mReport := Check([RuntimeLibrary('libeay32.dll', '1.0.2.21')]);
  Assert.AreEqual(Ord(TSbomCheckState.Failed), Ord(mReport.Checks[0].State));
  Assert.AreEqual('Antwort von OSV.dev hat mehr als 10 Seiten', mReport.FirstError);
  Assert.AreEqual(20, Integer(FHttp.Bodies.Count), 'zehn Seiten je Repository');
end;

procedure TSbomVulnerabilitiesTests.CountsOnlyAnswersAsChecked;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.Say(cSqliteTag, '<html>502</html>');
  mReport := Check(Kasse);
  Assert.AreEqual(1, mReport.Unanswered);
  Assert.EndsWith('Geprüft: 1 von 4 Komponenten (2 ohne Paketkennung)' + sLineBreak +
    'Ohne Antwort von OSV.dev: 1', TSbomVulnerabilities.Text(mReport));
end;

procedure TSbomVulnerabilitiesTests.UnlistedHitsAreMentioned;
const
  cLine = '  Treffer zum selben Repository, die diese Fassung nicht aufführen: 1 (zählen nicht)';
var
  mSqlite: TArray<TSbomComponent>;
begin
  FOptions.Cache := TMemoryVulnerabilityCache.Create;
  mSqlite := [RuntimeLibrary('sqlite3.dll', '3.45.1.0')];
  FHttp.Say(cSqliteTag, '{"vulns":[{"id":"CVE-2025-6965","affected":[{"versions":["version-3.44.0"]}]}]}');
  Assert.Contains(TSbomVulnerabilities.Text(Check(mSqlite)),
    'zu version-3.45.1, Bitnami sqlite 3.45.1 (kein Beleg für Sicherheit)' +
    sLineBreak + cLine);
  Assert.Contains(TSbomVulnerabilities.Text(Check(mSqlite)), cLine);
  Assert.AreEqual(2, Integer(FHttp.Bodies.Count), 'der zweite Lauf fragt nicht mehr');
end;

procedure TSbomVulnerabilitiesTests.FindingsJoinFilesOfOnePackage;
var
  mFindings: TArray<TSbomComponentCheck>;
  mComponents: TArray<TSbomComponent>;
begin
  FHttp.Say(cOpenSslTag, cHit);
  mComponents := [RuntimeLibrary('libeay32.dll', '1.0.2.21'), RuntimeLibrary('ssleay32.dll', '1.0.2.21'),
    RuntimeLibrary('ssleay32.dll', '1.0.2.21'), RuntimeLibrary('sqlite3.dll', '3.45.1.0')];
  mComponents[2].Folder := 'C:\Anderswo';
  mFindings := TSbomVulnerabilities.Findings(Check(mComponents));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('libeay32.dll, ssleay32.dll', mFindings[0].Component);
  Assert.StartsWith('libeay32.dll, ssleay32.dll 1.0.2.21 (OpenSSL 1.0.2u): OSV.dev kennt eine Schwachstelle',
    TSbomVulnerabilities.FindingText(mFindings[0]));
  Assert.AreEqual('C:\Anderswo', mFindings[1].Place);
end;

procedure TSbomVulnerabilitiesTests.PlaceIsFolderOrLoadingUnit;
var
  mDocument: TSbomDocument;
  mUnit: TSbomUnit;
  mReport: TSbomVulnerabilityReport;
begin
  mUnit := Default(TSbomUnit);
  mUnit.Name := 'Datenbank';
  mUnit.FileName := 'C:\Projekte\Kasse\Datenbank.pas';
  mDocument := Default(TSbomDocument);
  mDocument.Units := [mUnit];
  mDocument.Components := [Library_('Zeos'), RuntimeLibrary('sqlite3.dll', '3.45.1.0'),
    RuntimeLibrary('libpq.dll', '16.2')];
  mDocument.Components[0].Purl := 'pkg:generic/zeos@7.3';
  mDocument.Components[1].LoadedBy := 'datenbank';
  mReport := TSbomVulnerabilities.Check(mDocument, FOptions);
  Assert.AreEqual('C:\Komponenten\Zeos', mReport.Checks[0].Place);
  Assert.AreEqual(mUnit.FileName, mReport.Checks[1].Place);
  Assert.AreEqual('datenbank', mReport.Checks[1].LoadedBy);
  Assert.AreEqual('', mReport.Checks[2].Place);
end;

/// <summary>AReport als JSON.</summary>
function JsonOf(const AReport: TSbomVulnerabilityReport): string;
var
  mWriter: TSbomJsonWriter;
begin
  mWriter := TSbomJsonWriter.Create;
  try
    mWriter.OpenObject;
    TSbomVulnerabilities.Write(mWriter, AReport);
    mWriter.CloseObject;
    Result := mWriter.Json;
  finally
    mWriter.Free;
  end;
end;

procedure TSbomVulnerabilitiesTests.WritesJson;
var
  mRoot, mReport: TJSONObject;
  mItems, mVulns: TArray<TJSONObject>;
begin
  FHttp.Say(cOpenSslTag, cHit);
  mRoot := TJsonRead.ParseObject(JsonOf(Check(Kasse)));
  try
    mReport := TJsonRead.Obj(mRoot, 'vulnerabilities');
    Assert.AreEqual('osv', TJsonRead.Text(mReport, 'source'));
    Assert.AreEqual(2, TJsonRead.Int(mReport, 'checked'));
    Assert.AreEqual(0, TJsonRead.Int(mReport, 'unanswered'));
    Assert.AreEqual(4, TJsonRead.Int(mReport, 'components'));
    mItems := TJsonRead.Objects(mReport, 'items');
    Assert.AreEqual('libeay32.dll', TJsonRead.Text(mItems[0], 'component'));
    Assert.AreEqual('checked', TJsonRead.Text(mItems[0], 'state'));
    Assert.AreEqual('2026-12-15T00:00:00.000Z', TJsonRead.Text(mItems[0], 'checkedAt'));
    Assert.AreEqual('2020-01-01', TJsonRead.Text(TJsonRead.Obj(mItems[0], 'endOfLife'), 'since'));
    Assert.IsTrue(TJsonRead.FlagOr(mItems[0], 'unreliable', False));
    Assert.IsFalse(TJsonRead.FlagOr(mItems[1], 'unreliable', True));
    mVulns := TJsonRead.Objects(mItems[0], 'vulnerabilities');
    Assert.AreEqual('high', TJsonRead.Text(mVulns[0], 'severity'));
    Assert.IsNull(TJsonRead.Obj(mItems[1], 'endOfLife'), 'ohne Lebensende kein Objekt');
  finally
    mRoot.Free;
  end;
end;

procedure TSbomVulnerabilitiesTests.AliasOnTheNextPageCountsOnce;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.Say(cOpenSslTag, cHit.Replace('"summary"', '"aliases":["GHSA-a"],"summary"')
    .Replace(']}]}]}', ']}]}],"next_page_token":"seite2"}'));
  FHttp.Say('seite2', '{"vulns":[{"id":"GHSA-a","affected":[{"versions":["OpenSSL_1_0_2u"]}]},' +
    '{"id":"CVE-2","affected":[{"versions":["OpenSSL_1_0_2u"]}]}]}');
  mReport := Check([RuntimeLibrary('libeay32.dll', '1.0.2.21')]);
  Assert.AreEqual(4, Integer(FHttp.Bodies.Count));
  Assert.AreEqual(2, Integer(Length(mReport.Checks[0].Vulnerabilities)));
  Assert.AreEqual('CVE-2016-7052', mReport.Checks[0].Vulnerabilities[0].Id);
  Assert.AreEqual('CVE-2', mReport.Checks[0].Vulnerabilities[1].Id);
end;

procedure TSbomVulnerabilitiesTests.RepositoryPurlIsAskedAsGit;
var
  mZlib: TSbomComponent;
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.SayReal('https://github.com/madler/zlib', 'zlib-1.3.1.json');
  mZlib := Library_('zlib');
  mZlib.Version := '1.3.1';
  mZlib.Purl := 'pkg:github/madler/zlib';
  mReport := Check([mZlib]);
  Assert.AreEqual(1, Integer(FHttp.Bodies.Count));
  Assert.AreEqual('CVE-2026-3381 critical, CVE-2026-85091 high, CVE-2026-22184 medium, CVE-2026-27171 low',
    Hits(mReport.Checks[0]));
  Assert.StartsWith('zlib 1.3.1 (pkg:github/madler/zlib@1.3.1)' + sLineBreak, TSbomVulnerabilities.Text(mReport));
  FHttp.Answers.Clear;
  Assert.Contains(TSbomVulnerabilities.Text(Check([mZlib])), 'keine Treffer bei OSV.dev zu 1.3.1 / v1.3.1 (');
end;

procedure TSbomVulnerabilitiesTests.UnanswerablePurlIsNotChecked;
var
  mSynEdit, mPng: TSbomComponent;
  mReport: TSbomVulnerabilityReport;
begin
  mSynEdit := Library_('SynEdit');
  mSynEdit.Purl := 'pkg:github/pyscripter/synedit@da39a3ee5e6b4b0d3255bfef95601890afd80709';
  mPng := Library_('libpng');
  mPng.Purl := 'pkg:conan/libpng@1.6.40';
  mReport := Check([mSynEdit, mPng, RuntimeLibrary('sqlite3.dll', '3.45.1.0')]);
  Assert.AreEqual(2, Integer(FHttp.Bodies.Count), 'nur SQLite');
  Assert.AreEqual(Ord(TSbomCheckState.Unsupported), Ord(mReport.Checks[0].State));
  Assert.AreEqual(2, mReport.Unsupported);
  Assert.AreEqual(0, mReport.Unanswered);
  Assert.AreEqual(
    'SynEdit 1.0 (pkg:github/pyscripter/synedit@da39a3ee5e6b4b0d3255bfef95601890afd80709): nicht geprüft (die ' +
    'Package-URL nennt kein Repository bei github.com mit einem Tag als Fassung)' + sLineBreak +
    'libpng 1.0 (pkg:conan/libpng@1.6.40): nicht geprüft (OSV.dev beantwortet keine Package-URLs der Art ' +
    'pkg:conan)' + sLineBreak +
    'sqlite3.dll 3.45.1.0 (SQLite 3.45.1): keine Treffer bei OSV.dev zu version-3.45.1, Bitnami sqlite 3.45.1 ' +
    '(kein Beleg für Sicherheit)' + sLineBreak +
    'Geprüft: 1 von 3 Komponenten (0 ohne Paketkennung)' + sLineBreak +
    'Von OSV.dev nicht zu beantworten: 2', TSbomVulnerabilities.Text(mReport));
end;

procedure TSbomVulnerabilitiesTests.AlpineAndJuliaWithoutUuidAreNotChecked;
var
  mAlpine, mJulia: TSbomComponent;
  mText: string;
begin
  mAlpine := Library_('openssl');
  mAlpine.Purl := 'pkg:apk/alpine/openssl@3.1.0-r0?distro=alpine-3.18';
  mJulia := Library_('HTTP');
  mJulia.Purl := 'pkg:julia/HTTP@1.0.0';
  mText := TSbomVulnerabilities.Text(Check([mAlpine, mJulia]));
  Assert.AreEqual(0, Integer(FHttp.Bodies.Count));
  Assert.Contains(mText, 'nicht geprüft (OSV.dev beantwortet keine Package-URLs der Art pkg:apk/alpine)');
  Assert.Contains(mText, 'nicht geprüft (der Package-URL fehlt der Qualifier uuid)');
end;

procedure TSbomVulnerabilitiesTests.PatchVersionsAreFoundAtBitnami;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.SayReal('sqlite/sqlite', 'sqlite-3.45.1.json');
  FHttp.SayReal('"sqlite"', 'sqlite-3.45.1-bitnami.json');
  FHttp.SayReal('postgres/postgres', 'postgresql-16.1.json');
  FHttp.SayReal('"postgresql"', 'postgresql-16.1-bitnami.json');
  mReport := Check([RuntimeLibrary('sqlite3.dll', '3.45.1.0'), RuntimeLibrary('libpq.dll', '16.0.1.0')]);
  Assert.AreEqual('CVE-2025-3277 critical, CVE-2025-6965 high', Hits(mReport.Checks[0]));
  Assert.AreEqual('CVE-2024-7348 high, CVE-2024-10977 low', Hits(mReport.Checks[1]));
  Assert.AreEqual(0, mReport.Unanswered);
end;

procedure TSbomVulnerabilitiesTests.ClientLibraryHitsNameTheWholeProduct;
const
  cText = 'Die Treffer gelten für ganz PostgreSQL samt Server, nicht nur für die Client-Bibliothek: prüfen, ob sie ' +
    'zutreffen';
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.SayReal('"postgresql"', 'postgresql-16.1-bitnami.json');
  mReport := Check([RuntimeLibrary('libpq.dll', '16.0.1.0')]);
  Assert.Contains(TSbomVulnerabilities.Text(mReport), sLineBreak + '  ' + cText + sLineBreak);
  Assert.Contains(TSbomVulnerabilities.FindingText(mReport.Checks[0]), ' ' + cText + '.');
  Assert.Contains(JsonOf(mReport), '"wholeProduct": true');
  FHttp.Answers.Clear;
  mReport := Check([RuntimeLibrary('libpq.dll', '16.2'), RuntimeLibrary('libpq.dll', '12.5')]);
  Assert.DoesNotContain(TSbomVulnerabilities.Text(mReport), 'Client-Bibliothek');
  Assert.DoesNotContain(TSbomVulnerabilities.FindingText(mReport.Checks[1]), 'Client-Bibliothek', 'nur das Lebensende');
end;

procedure TSbomVulnerabilitiesTests.OpenSslHitsOfBothRepositoriesCount;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.SayReal('openssl/openssl"', 'openssl-3.0.7.json');
  FHttp.SayReal('kzalewski', 'openssl-3.0.7-fork.json');
  mReport := Check([RuntimeLibrary('libssl-3.dll', '3.0.7.0')]);
  Assert.AreEqual('CVE-2022-3996 high, CVE-2022-4450 high, CVE-2023-0286 high, CVE-2022-4203 medium',
    Hits(mReport.Checks[0]));
  Assert.IsFalse(mReport.Checks[0].Package.Unreliable);
end;

procedure TSbomVulnerabilitiesTests.OldOpenSslIsCalledUnreliable;
const
  cText = 'OSV.dev gibt zu OpenSSL 1.0.2u keine verlässliche Auskunft';
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.SayReal('openssl/openssl"', 'openssl-1.0.2u.json');
  FHttp.SayReal('kzalewski', 'openssl-1.0.2u-fork.json');
  mReport := Check([RuntimeLibrary('libeay32.dll', '1.0.2.21')]);
  Assert.AreEqual('CVE-2016-7052 high, CVE-2016-8610 high, CVE-2017-3737 medium', Hits(mReport.Checks[0]));
  Assert.AreEqual(4, mReport.Checks[0].Unlisted);
  Assert.Contains(TSbomVulnerabilities.Text(mReport), cText);
  Assert.Contains(TSbomVulnerabilities.FindingText(mReport.Checks[0]), cText);
  Assert.DoesNotContain(TSbomVulnerabilities.FindingText(mReport.Checks[0]), 'ungenau', 'ein Hinweis genügt');
  FHttp.Answers.Clear;
  mReport := Check([RuntimeLibrary('libeay32.dll', '1.0.2.21')]);
  Assert.Contains(TSbomVulnerabilities.Text(mReport), cText);
  Assert.Contains(TSbomVulnerabilities.FindingText(mReport.Checks[0]), cText, 'nur das Lebensende');
end;

procedure TSbomVulnerabilitiesTests.OneFailedQueryIsNotChecked;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.Say('Bitnami', '<html>502</html>');
  mReport := Check([RuntimeLibrary('sqlite3.dll', '3.45.1.0')]);
  Assert.AreEqual(Ord(TSbomCheckState.Failed), Ord(mReport.Checks[0].State));
  Assert.AreEqual(1, mReport.Unanswered);
  Assert.StartsWith('sqlite3.dll 3.45.1.0 (SQLite 3.45.1): nicht geprüft (Antwort von OSV.dev nicht lesbar)',
    TSbomVulnerabilities.Text(mReport));
end;

procedure TSbomVulnerabilitiesTests.HitsBesideAFailedQueryAreShown;
var
  mReport: TSbomVulnerabilityReport;
begin
  FHttp.SayReal('sqlite/sqlite', 'sqlite-3.45.0.json');
  FHttp.Say('Bitnami', '<html>502</html>');
  mReport := Check([RuntimeLibrary('sqlite3.dll', '3.45.0.0')]);
  Assert.AreEqual(Ord(TSbomCheckState.Failed), Ord(mReport.Checks[0].State));
  Assert.AreEqual(4, Integer(Length(mReport.Checks[0].Vulnerabilities)));
  Assert.Contains(TSbomVulnerabilities.Text(mReport), sLineBreak +
    '  Abgleich unvollständig: Antwort von OSV.dev nicht lesbar');
  Assert.EndsWith('Ohne Antwort von OSV.dev: 1', TSbomVulnerabilities.Text(mReport));
  Assert.AreEqual(1, Integer(Length(TSbomVulnerabilities.Findings(mReport))));
  Assert.Contains(TSbomVulnerabilities.FindingText(mReport.Checks[0]), 'Der Abgleich ist unvollständig');
end;

procedure TSbomVulnerabilitiesTests.NextRunAsksOnlyTheMissingQuery;
var
  mReport: TSbomVulnerabilityReport;
  mSqlite: TArray<TSbomComponent>;
begin
  FOptions.Cache := TMemoryVulnerabilityCache.Create;
  mSqlite := [RuntimeLibrary('sqlite3.dll', '3.45.0.0')];
  FHttp.SayReal('sqlite/sqlite', 'sqlite-3.45.0.json');
  FHttp.Say('Bitnami', '<html>502</html>');
  Check(mSqlite);
  FHttp.Bodies.Clear;
  FHttp.SayReal('Bitnami', 'sqlite-3.45.0-bitnami.json');
  mReport := Check(mSqlite);
  Assert.AreEqual(1, Integer(FHttp.Bodies.Count));
  Assert.Contains(FHttp.Bodies[0], 'Bitnami');
  Assert.AreEqual(Ord(TSbomCheckState.Checked), Ord(mReport.Checks[0].State));
  Assert.AreEqual(4, Integer(Length(mReport.Checks[0].Vulnerabilities)),
    'auch aus dem Zwischenspeicher zusammengeführt');
end;

procedure TSbomVulnerabilitiesTests.OldestAnswerGivesTheAge;
var
  mReport: TSbomVulnerabilityReport;
  mSqlite: TArray<TSbomComponent>;
  mFirst: TDateTime;
begin
  FOptions.Cache := TMemoryVulnerabilityCache.Create;
  mSqlite := [RuntimeLibrary('sqlite3.dll', '3.45.0.0')];
  mFirst := FOptions.Now;
  FHttp.Say('Bitnami', '<html>502</html>');
  Check(mSqlite);
  FHttp.Answers.Clear;
  FOptions.Now := IncHour(mFirst, cCacheHours - 1);
  Assert.IsFalse(Check(mSqlite).Checks[0].Stale, 'beide jung');
  FOptions.Now := IncHour(mFirst, cCacheHours + 1);
  FHttp.Failure := 'kein Netz';
  mReport := Check(mSqlite);
  Assert.AreEqual(Ord(TSbomCheckState.Checked), Ord(mReport.Checks[0].State));
  Assert.IsTrue(mReport.Checks[0].Stale);
  Assert.AreEqual(mFirst, mReport.Checks[0].CheckedAt);
end;

end.
