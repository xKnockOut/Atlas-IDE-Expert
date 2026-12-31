/// <summary>Tests der Regel component-known-vulnerability (#3616).</summary>
unit Rules.Internals.Builtin.SbomVulnerabilities.Tests;

// Tests der Regel component-known-vulnerability (#3616): Befund am Eintrag der .dpr, über den das Programm die Bibliothek
// bzw. die ladende Unit zuerst erreicht, Schweregrad nach dem höchsten Treffer und der Genauigkeit der Zuordnung,
// Meldung mit Kennungen, Lebensende, ladender Unit und Stand; Schweigen ohne Dienst, live und ohne fertigen Index.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Findings.Contract;

type
  /// <summary>Tests von TComponentKnownVulnerabilityRule mit festen Ergebnissen des Abgleichs.</summary>
  [TestFixture]
  TSbomVulnerabilitiesRuleTests = class
  private
    /// <summary>sqlite3.dll mit einer Schwachstelle, geladen von Lib.Basis.</summary>
    function Sqlite: TSbomComponentCheck;
    /// <summary>libeay32.dll 1.0.2u: ungenaue Zuordnung und Lebensende.</summary>
    function OpenSsl: TSbomComponentCheck;
    /// <summary>Der eine Befund zu ACheck.</summary>
    function Run(const ACheck: TSbomComponentCheck): TRuleFinding;
  public
    /// <summary>Eine Laufzeitdatei: am Eintrag, der die ladende Unit erreicht; ab hoch ein Fehler.</summary>
    [Test]
    procedure RuntimeFileIsReportedWhereItsUnitIsReached;
    /// <summary>Eine Bibliothek: am Eintrag, der ihren Ordner erreicht.</summary>
    [Test]
    procedure LibraryIsReportedWhereItsFolderIsReached;
    /// <summary>Ohne bekannten Ort steht der Befund am Programmnamen.</summary>
    [Test]
    procedure UnknownPlaceIsReportedAtTheProgramName;
    /// <summary>Unter hoch bleibt es bei einer Warnung; viele Kennungen kürzt die Meldung.</summary>
    [Test]
    procedure MediumIsAWarningAndIdsAreShortened;
    /// <summary>Ordnet OSV.dev ungenau zu (OpenSSL 1.0.2), ist auch hoch nur eine Warnung mit Hinweis.</summary>
    [Test]
    procedure ImpreciseProductsStayWarnings;
    /// <summary>Gelten die Treffer für ein ganzes Produkt samt Server (PostgreSQL), ist auch hoch nur eine Warnung.
    /// </summary>
    [Test]
    procedure WholeProductHitsStayWarnings;
    /// <summary>Lebensende ohne Treffer (auch ohne Netz) ist eine Warnung.</summary>
    [Test]
    procedure EndOfLifeAloneIsAWarning;
    /// <summary>Eine alte Antwort nennt ihren Tag.</summary>
    [Test]
    procedure StaleAnswerNamesItsDay;
    /// <summary>Ohne Dienst, live, ohne fertigen Index und ohne Treffer schweigt die Regel.</summary>
    [Test]
    procedure SilentWithoutServiceLiveOrIndex;
    /// <summary>Die Regel steht in der Registrierung, projektweit.</summary>
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Rules.Contract,
  Rules.Internals.Builtin.ProjectUnits.Tests,
  Rules.Internals.Builtin.ProjectFiles.Tests,
  Rules.Internals.Builtin.SbomVulnerabilities,
  Atlas.Tests.FixedLibraries,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

/// <summary>Schwachstelle AId mit ASeverity.</summary>
function VulnOf(const AId: string; ASeverity: TSbomSeverity): TSbomVulnerability;
begin
  Result := Default(TSbomVulnerability);
  Result.Id := AId;
  Result.Severity := ASeverity;
end;

/// <summary>Befunde der Regel mit den Bibliotheken ALibraries.</summary>
function RunWith(const ALibraries: ICheckLibraries; AComplete, ALive: Boolean): TArray<TRuleFinding>;
begin
  Result := RunRulesWith(TArray<IRule>.Create(TComponentKnownVulnerabilityRule.Create), cProgram, 'Kasse.dpr',
    KasseProject(cHaupt), TGraphFiles.Create(TArray<string>.Create('Haupt -> Lib.Werkzeug', 'Lib.Werkzeug -> Lib.Basis'),
    AComplete), ALive,
    procedure(var AContext: TRuleContext)
    begin
      AContext.Libraries := ALibraries;
    end);
end;

function TSbomVulnerabilitiesRuleTests.Sqlite: TSbomComponentCheck;
begin
  Result := Default(TSbomComponentCheck);
  Result.Component := 'sqlite3.dll';
  Result.ComponentVersion := '3.45.1.0';
  Result.Package.Product := 'SQLite';
  Result.Package.Version := '3.45.1';
  Result.LoadedBy := 'Lib.Basis';
  Result.Place := 'C:\Lib\Lib.Basis.pas';
  Result.CheckedAt := EncodeDate(2026, 12, 15);
  Result.Vulnerabilities := [VulnOf('CVE-1', TSbomSeverity.High)];
end;

function TSbomVulnerabilitiesRuleTests.OpenSsl: TSbomComponentCheck;
begin
  Result := Default(TSbomComponentCheck);
  Result.Component := 'libeay32.dll';
  Result.ComponentVersion := '1.0.2.21';
  Result.Package.Product := 'OpenSSL';
  Result.Package.Version := '1.0.2u';
  Result.Package.Imprecise := True;
  Result.EndOfLife.Branch := 'OpenSSL 1.0.2';
  Result.EndOfLife.Since := EncodeDate(2020, 1, 1);
end;

function TSbomVulnerabilitiesRuleTests.Run(const ACheck: TSbomComponentCheck): TRuleFinding;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunWith(TFixedLibraries.WithChecks([ACheck]), True, False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.PositionMessages(mFindings));
  Result := mFindings[0];
end;

procedure TSbomVulnerabilitiesRuleTests.RuntimeFileIsReportedWhereItsUnitIsReached;
var
  mFinding: TRuleFinding;
begin
  mFinding := Run(Sqlite);
  Assert.AreEqual('3:2 sqlite3.dll 3.45.1.0 (SQLite 3.45.1): OSV.dev kennt eine Schwachstelle, Schweregrad hoch: CVE-1. ' +
    'Geladen von Lib.Basis.|', TRuleAssert.PositionMessages([mFinding]));
  Assert.AreEqual(cComponentKnownVulnerabilityRuleId, mFinding.RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFinding.Severity));
end;

procedure TSbomVulnerabilitiesRuleTests.LibraryIsReportedWhereItsFolderIsReached;
var
  mCheck: TSbomComponentCheck;
begin
  mCheck := Sqlite;
  mCheck.LoadedBy := '';
  mCheck.Place := 'C:\Lib';
  Assert.StartsWith('3:2 ', TRuleAssert.PositionMessages([Run(mCheck)]));
end;

procedure TSbomVulnerabilitiesRuleTests.UnknownPlaceIsReportedAtTheProgramName;
var
  mCheck: TSbomComponentCheck;
begin
  mCheck := Sqlite;
  mCheck.Place := '';
  Assert.StartsWith('0:8 ', TRuleAssert.PositionMessages([Run(mCheck)]));
end;

procedure TSbomVulnerabilitiesRuleTests.MediumIsAWarningAndIdsAreShortened;
var
  mCheck: TSbomComponentCheck;
  mFinding: TRuleFinding;
begin
  mCheck := Sqlite;
  mCheck.Vulnerabilities := [VulnOf('CVE-1', TSbomSeverity.Medium), VulnOf('CVE-2', TSbomSeverity.Low),
    VulnOf('CVE-3', TSbomSeverity.Low), VulnOf('CVE-4', TSbomSeverity.Unknown), VulnOf('CVE-5', TSbomSeverity.Unknown)];
  mFinding := Run(mCheck);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFinding.Severity));
  Assert.Contains(mFinding.Message,
    'OSV.dev kennt 5 Schwachstellen, höchster Schweregrad mittel: CVE-1, CVE-2, CVE-3 und 2 weitere.');
end;

procedure TSbomVulnerabilitiesRuleTests.ImpreciseProductsStayWarnings;
var
  mCheck: TSbomComponentCheck;
  mFinding: TRuleFinding;
begin
  mCheck := OpenSsl;
  mCheck.Vulnerabilities := [VulnOf('CVE-1', TSbomSeverity.Critical)];
  mFinding := Run(mCheck);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFinding.Severity));
  Assert.Contains(mFinding.Message, 'Die Fassungen von OpenSSL ordnet OSV.dev ungenau zu');
end;

procedure TSbomVulnerabilitiesRuleTests.WholeProductHitsStayWarnings;
var
  mCheck: TSbomComponentCheck;
begin
  mCheck := Sqlite;
  mCheck.Package.WholeProduct := True;
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(Run(mCheck).Severity));
end;

procedure TSbomVulnerabilitiesRuleTests.EndOfLifeAloneIsAWarning;
var
  mFinding: TRuleFinding;
begin
  mFinding := Run(OpenSsl);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFinding.Severity));
  Assert.AreEqual('libeay32.dll 1.0.2.21 (OpenSSL 1.0.2u): ' +
    'OpenSSL 1.0.2 bekommt seit 2020-01-01 keine öffentlichen Updates.', mFinding.Message);
end;

procedure TSbomVulnerabilitiesRuleTests.StaleAnswerNamesItsDay;
var
  mCheck: TSbomComponentCheck;
begin
  mCheck := Sqlite;
  mCheck.Stale := True;
  Assert.EndsWith('Stand der Antwort: 2026-12-15.', Run(mCheck).Message);
end;

procedure TSbomVulnerabilitiesRuleTests.SilentWithoutServiceLiveOrIndex;
begin
  Assert.AreEqual(0, Integer(Length(RunWith(nil, True, False))), 'ohne Dienst');
  Assert.AreEqual(0, Integer(Length(RunWith(TFixedLibraries.WithChecks([Sqlite]), True, True))), 'live');
  Assert.AreEqual(0, Integer(Length(RunWith(TFixedLibraries.WithChecks([Sqlite]), False, False))), 'Index nicht fertig');
  Assert.AreEqual(0, Integer(Length(RunWith(TFixedLibraries.WithChecks(nil), True, False))), 'ohne Treffer');
end;

procedure TSbomVulnerabilitiesRuleTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cComponentKnownVulnerabilityRuleId));
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomVulnerabilitiesRuleTests);

end.
