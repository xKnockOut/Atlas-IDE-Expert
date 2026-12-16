unit Atlas.Common.Sbom.Vulnerabilities.Tests;

// Tests des Abgleichs einer Stückliste mit OSV.dev (#3616, Atlas.Common.Sbom.Vulnerabilities): Der Netzzugriff ist
// gespielt (TRecordingHttp); er merkt sich, was hinausgeht. Geprüft wird, dass nur Paketkennung und Version das Haus
// verlassen, dass ohne Netz eine klare Meldung statt eines Abbruchs kommt, und der Bericht für die Kommandozeile.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Gespielter Netzzugriff: Antwort nach einem Stück des Rumpfs (Tag, page_token; die zuletzt gesagte
  /// passende gilt), merkt sich Adressen und Rümpfe.</summary>
  TRecordingHttp = class(TInterfacedObject, ISbomHttp)
  public
    Answers: TList<TPair<string, string>>;
    Urls: TList<string>;
    Bodies: TList<string>;
    /// <summary>Grund, mit dem jeder Aufruf scheitert; '' = antworten.</summary>
    Failure: string;
    constructor Create;
    destructor Destroy; override;
    procedure Say(const APart, AAnswer: string);
    function Post(const AUrl, ABody: string; out AResponse, AError: string): Boolean;
  end;

  [TestFixture]
  TSbomVulnerabilitiesTests = class
  private
    FHttp: TRecordingHttp;
    FHold: ISbomHttp;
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
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Sbom.Vulnerabilities;

const
  cOpenSslTag = 'OpenSSL_1_0_2u';
  cSqliteTag = 'version-3.45.1';
  cHit = '{"vulns":[{"id":"CVE-2023-0286","summary":"X.400 address type confusion",' +
    '"database_specific":{"severity":"HIGH"},"affected":[{"versions":["OpenSSL_1_0_2u"]}]}]}';

constructor TRecordingHttp.Create;
begin
  inherited Create;
  Answers := TList<TPair<string, string>>.Create;
  Urls := TList<string>.Create;
  Bodies := TList<string>.Create;
end;

destructor TRecordingHttp.Destroy;
begin
  Bodies.Free;
  Urls.Free;
  Answers.Free;
  inherited;
end;

procedure TRecordingHttp.Say(const APart, AAnswer: string);
begin
  Answers.Add(TPair<string, string>.Create(APart, AAnswer));
end;

function TRecordingHttp.Post(const AUrl, ABody: string; out AResponse, AError: string): Boolean;
var
  mPair: TPair<string, string>;
begin
  Urls.Add(AUrl);
  Bodies.Add(ABody);
  AResponse := '';
  AError := Failure;
  if Failure <> '' then
  begin
    Exit(False);
  end;
  AResponse := '{}';
  for mPair in Answers do
  begin
    if ABody.Contains(mPair.Key) then
    begin
      AResponse := mPair.Value;
    end;
  end;
  Result := True;
end;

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

{ TSbomVulnerabilitiesTests }

procedure TSbomVulnerabilitiesTests.Setup;
begin
  FHttp := TRecordingHttp.Create;
  FHold := FHttp;
end;

procedure TSbomVulnerabilitiesTests.TearDown;
begin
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
  Result := TSbomVulnerabilities.Check(mDocument, FHold, EncodeDate(2026, 12, 15));
end;

procedure TSbomVulnerabilitiesTests.OnlyPackageAndVersionLeave;
var
  mBody: string;
  mJson: TJSONObject;
begin
  Check(Kasse);
  Assert.AreEqual(2, FHttp.Bodies.Count);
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
    '  CVE-2023-0286  hoch  X.400 address type confusion' + sLineBreak +
    '  OpenSSL 1.0.2 seit 2020-01-01 ohne öffentliche Updates' + sLineBreak +
    'sqlite3.dll 3.45.1.0 (SQLite 3.45.1): keine bekannten Lücken' + sLineBreak +
    'Geprüft: 2 von 4 Komponenten (2 ohne Paketkennung)', mText);
end;

procedure TSbomVulnerabilitiesTests.NoNetworkGivesAClearMessageAndStopsAsking;
var
  mReport: TSbomVulnerabilityReport;
  mText: string;
begin
  FHttp.Failure := 'Could not resolve host: api.osv.dev';
  mReport := Check(Kasse);
  Assert.AreEqual(1, FHttp.Bodies.Count, 'nach dem ersten Fehlschlag keine weitere Anfrage');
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
  Assert.AreEqual(2, FHttp.Bodies.Count);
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
  Assert.AreEqual(2, FHttp.Bodies.Count);
  Assert.Contains(FHttp.Bodies[1], '"page_token":"seite2"');
  Assert.AreEqual(1, Integer(Length(mReport.Checks[0].Vulnerabilities)));
end;

procedure TSbomVulnerabilitiesTests.NothingToCheckSaysSo;
var
  mReport: TSbomVulnerabilityReport;
begin
  mReport := Check([Library_('Zeos'), RuntimeLibrary('midas.dll', '29.0')]);
  Assert.AreEqual(0, FHttp.Bodies.Count);
  Assert.AreEqual('Geprüft: 0 von 2 Komponenten (2 ohne Paketkennung)', TSbomVulnerabilities.Text(mReport));
end;

end.
