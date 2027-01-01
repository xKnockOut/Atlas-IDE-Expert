unit Adapters.Checks.Libraries.Tests;

// Tests von Adapters.Checks.Libraries (#3614, #3615): Der Dienst für sbom-component-incomplete nennt die Bibliotheken des
// Projekts, denen Version oder Lizenz fehlt (erkannt oder in sbom.components eingetragen), mit Ordner, Zahl der
// Units und der Datei, aus der die Lizenz erkannt wurde; für license-not-allowed und license-review nennt er alle
// Bibliotheken mit der Stufe, die sbom.licenses ihrer Lizenz gibt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Tests.SbomDiskProject,
  Core.Sbom;

type
  [TestFixture]
  TCoreSbomLibrariesTests = class
  private
    FProject: TSbomDiskProject;
    function Host: TCoreSbomHost;
    function IncompleteWith(const ASettings: TServerSettings): TArray<TCheckLibrary>;
    function UsedWith(const ASettings: TServerSettings): TArray<TCheckLibrary>;
    /// <summary>Befunde des Abgleichs als "Datei Fassung" je Zeile; SQLite hat Treffer. ARequests ist die Zahl der
    /// Anfragen.</summary>
    function VulnerableFiles(out ARequests: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Weder Version noch Lizenz erkannt: Die Bibliothek steht in der Liste, mit Ordner und Zahl der Units.
    /// </summary>
    [Test]
    procedure ReportsLibraryWithoutVersionAndLicense;
    /// <summary>Eingetragene Version und Lizenz machen die Bibliothek vollständig.</summary>
    [Test]
    procedure EnteredDetailsCompleteTheLibrary;
    /// <summary>Fehlt nur die Lizenz oder nur die Version, steht die Bibliothek mit dem Vorhandenen in der Liste.
    /// </summary>
    [Test]
    procedure ReportsWhatIsStillMissing;
    /// <summary>Ein Ziel ohne Projekt gibt eine leere Liste statt einer Ausnahme.</summary>
    [Test]
    procedure UnknownProjectGivesNothing;
    /// <summary>Used nennt auch vollständige Bibliotheken, Incomplete nur die unvollständigen.</summary>
    [Test]
    procedure UsedListsCompleteLibrariesToo;
    /// <summary>Ein Objekt bildet die Stückliste je Projekt nur einmal: Es gibt weiter den ersten Stand, wenn sich
    /// die Dateien ändern; ein neues Objekt (die nächste Prüfung) sieht den neuen.</summary>
    [Test]
    procedure BuildsTheListOncePerCheck;
    /// <summary>Eine Lizenz aus sbom.licenses.deny gibt die Stufe Denied, mit Kennung und Muster.</summary>
    [Test]
    procedure DeniedLicenseGivesTheDeniedLevel;
    /// <summary>Eine Lizenz aus sbom.licenses.review gibt die Stufe Review; ohne Muster Allowed.</summary>
    [Test]
    procedure ReviewLicenseGivesTheReviewLevel;
    /// <summary>Eine Bibliothek ohne Lizenz ist nicht verboten; das meldet sbom-component-incomplete.</summary>
    [Test]
    procedure LibraryWithoutLicenseIsAllowed;
    /// <summary>Der Stand ändert sich mit sbom.components und sbom.licenses.</summary>
    [Test]
    procedure FingerprintFollowsTheSettings;
    /// <summary>Vulnerable nennt nur Komponenten mit Treffern, mit dem kurzen Zeitlimit der Prüfung; mit
    /// sbom.vulnerabilities off fragt es nicht (#3616).</summary>
    [Test]
    procedure VulnerableListsOnlyFindings;
    /// <summary>Eine DLL, die nur neben der Win64-exe liegt, wird auch geprüft, wenn Win32 die Vorgabe ist.</summary>
    [Test]
    procedure VulnerableChecksEveryWindowsPlatform;
    /// <summary>Dieselbe DLL für Win32 und Win64 ist ein Befund und eine Abfrage; zwei Fassungen sind zwei.</summary>
    [Test]
    procedure LibrariesOfAllPlatformsAreMerged;
    /// <summary>Bleibt eine Antwort aus, steht das im Protokoll (stderr); die Regel selbst meldet nur Treffer.
    /// </summary>
    [Test]
    procedure MissingAnswersAreLogged;
    /// <summary>Ohne Netzzugriff (LSP, MCP) gelten nur gemerkte Antworten; das ist kein Ausfall und steht nicht im
    /// Protokoll.</summary>
    [Test]
    procedure WithoutNetworkNothingIsLogged;
    /// <summary>Kam keine neue Antwort und gilt eine alte ohne Treffer, steht auch das im Protokoll.</summary>
    [Test]
    procedure OldAnswersAreLogged;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Licenses.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Logging.Providers.RecentSink,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.FakeOsv,
  Adapters.Sbom.Files,
  Adapters.Checks.Libraries,
  Core.Sbom.Vulnerabilities,
  Atlas.Common.Sbom.Settings;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New(nil);
end;

procedure TCoreSbomLibrariesTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
end;

procedure TCoreSbomLibrariesTests.TearDown;
begin
  FreeAndNil(FProject);
end;

function TCoreSbomLibrariesTests.Host: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Files := DiskFiles;
end;

function TCoreSbomLibrariesTests.IncompleteWith(const ASettings: TServerSettings): TArray<TCheckLibrary>;
var
  mLibraries: ICheckLibraries;
begin
  mLibraries := TSbomCheckLibraries.Create(ASettings, Host);
  Result := mLibraries.Incomplete(FProject.SourceFile);
end;

/// <summary>Die Bibliothek Spring der Liste; die übrigen (der Testaufbau legt noch eine Bibliothek neben das
/// Projekt) interessieren hier nicht.</summary>
function SpringOf(const ALibraries: TArray<TCheckLibrary>; out ALibrary: TCheckLibrary): Boolean;
var
  mLibrary: TCheckLibrary;
begin
  for mLibrary in ALibraries do
  begin
    if mLibrary.Name = 'Spring' then
    begin
      ALibrary := mLibrary;
      Exit(True);
    end;
  end;
  ALibrary := Default(TCheckLibrary);
  Result := False;
end;

procedure TCoreSbomLibrariesTests.ReportsLibraryWithoutVersionAndLicense;
var
  mLibrary: TCheckLibrary;
begin
  Assert.IsTrue(SpringOf(IncompleteWith(TServerSettings.Default), mLibrary), 'Spring fehlt in der Liste');
  Assert.AreEqual('Spring', mLibrary.Name);
  Assert.IsTrue(mLibrary.UnitCount > 0, 'Units der Bibliothek');
  Assert.IsTrue(mLibrary.Folder.EndsWith('Spring'), 'Ordner der Bibliothek: ' + mLibrary.Folder);
  Assert.AreEqual('', mLibrary.Version);
  Assert.AreEqual('', mLibrary.License);
  Assert.AreEqual('', mLibrary.LicenseFile);
end;

procedure TCoreSbomLibrariesTests.EnteredDetailsCompleteTheLibrary;
var
  mLibrary: TCheckLibrary;
begin
  Assert.IsFalse(SpringOf(IncompleteWith(FProject.SpringSettings('2.0.1', 'Apache-2.0')), mLibrary), 'Spring ist vollständig');
end;

procedure TCoreSbomLibrariesTests.ReportsWhatIsStillMissing;
var
  mLibrary: TCheckLibrary;
begin
  Assert.IsTrue(SpringOf(IncompleteWith(FProject.SpringSettings('2.0.1', '')), mLibrary));
  Assert.AreEqual('2.0.1', mLibrary.Version);
  Assert.AreEqual('', mLibrary.License);
  Assert.IsTrue(SpringOf(IncompleteWith(FProject.SpringSettings('', 'MIT')), mLibrary));
  Assert.AreEqual('', mLibrary.Version);
  Assert.AreEqual('MIT', mLibrary.License);
end;

function TCoreSbomLibrariesTests.UsedWith(const ASettings: TServerSettings): TArray<TCheckLibrary>;
var
  mLibraries: ICheckLibraries;
begin
  mLibraries := TSbomCheckLibraries.Create(ASettings, Host);
  Result := mLibraries.Used(FProject.SourceFile);
end;

procedure TCoreSbomLibrariesTests.UsedListsCompleteLibrariesToo;
var
  mLibrary: TCheckLibrary;
begin
  Assert.IsTrue(SpringOf(UsedWith(FProject.SpringSettings('2.0.1', 'Apache-2.0')), mLibrary), 'Spring fehlt in Used');
  Assert.AreEqual('Apache-2.0', mLibrary.License);
  Assert.IsFalse(SpringOf(IncompleteWith(FProject.SpringSettings('2.0.1', 'Apache-2.0')), mLibrary), 'aber nicht in Incomplete');
end;

procedure TCoreSbomLibrariesTests.BuildsTheListOncePerCheck;
var
  mLibraries: ICheckLibraries;
  mLibrary: TCheckLibrary;
  mUnits: Integer;
begin
  mLibraries := TSbomCheckLibraries.Create(TServerSettings.Default, Host);
  Assert.IsTrue(SpringOf(mLibraries.Incomplete(FProject.SourceFile), mLibrary), 'Spring fehlt in der Liste');
  mUnits := mLibrary.UnitCount;
  FProject.Add('Kasse/MainForm.pas', 'unit MainForm; interface uses Spring.Neu; implementation end.'#13#10);
  FProject.Add('Lib/Spring/Spring.Neu.pas', 'unit Spring.Neu; interface implementation end.'#13#10);
  Assert.IsTrue(SpringOf(mLibraries.Used(FProject.SourceFile), mLibrary));
  Assert.AreEqual(mUnits, mLibrary.UnitCount, 'dieselbe Prüfung');
  Assert.IsTrue(SpringOf(UsedWith(TServerSettings.Default), mLibrary));
  Assert.AreEqual(mUnits + 1, mLibrary.UnitCount, 'die nächste Prüfung');
end;

procedure TCoreSbomLibrariesTests.DeniedLicenseGivesTheDeniedLevel;
var
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mLibrary: TCheckLibrary;
begin
  mSettings := FProject.SpringSettings('2.0.1', 'MIT OR GPL-3.0-only');
  mSbom := TSbomSettings.From(mSettings);
  mSbom.LicenseDeny := ['GPL-*'];
  mSbom.StoreIn(mSettings);
  Assert.IsTrue(SpringOf(UsedWith(mSettings), mLibrary));
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(mLibrary.Verdict.Level), 'MIT darf man wählen');
  mSettings := FProject.SpringSettings('2.0.1', 'GPL-3.0-only');
  mSbom := TSbomSettings.From(mSettings);
  mSbom.LicenseDeny := ['GPL-*'];
  mSbom.StoreIn(mSettings);
  Assert.IsTrue(SpringOf(UsedWith(mSettings), mLibrary));
  Assert.AreEqual(Ord(TLicenseLevel.Denied), Ord(mLibrary.Verdict.Level));
  Assert.AreEqual('GPL-3.0-only', mLibrary.Verdict.Id);
  Assert.AreEqual('GPL-*', mLibrary.Verdict.Pattern);
end;

procedure TCoreSbomLibrariesTests.ReviewLicenseGivesTheReviewLevel;
var
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mLibrary: TCheckLibrary;
begin
  mSettings := FProject.SpringSettings('2.0.1', 'LGPL-2.1-only');
  mSbom := TSbomSettings.From(mSettings);
  mSbom.LicenseReview := ['LGPL-*'];
  mSbom.StoreIn(mSettings);
  Assert.IsTrue(SpringOf(UsedWith(mSettings), mLibrary));
  Assert.AreEqual(Ord(TLicenseLevel.Review), Ord(mLibrary.Verdict.Level));
  Assert.AreEqual('LGPL-*', mLibrary.Verdict.Pattern);
  Assert.IsTrue(SpringOf(UsedWith(FProject.SpringSettings('2.0.1', 'LGPL-2.1-only')), mLibrary));
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(mLibrary.Verdict.Level), 'ohne Muster nichts zu prüfen');
end;

procedure TCoreSbomLibrariesTests.LibraryWithoutLicenseIsAllowed;
var
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mLibrary: TCheckLibrary;
begin
  mSettings := TServerSettings.Default;
  mSbom := TSbomSettings.From(mSettings);
  mSbom.LicenseDeny := ['*-*'];
  mSbom.StoreIn(mSettings);
  Assert.IsTrue(SpringOf(UsedWith(mSettings), mLibrary));
  Assert.AreEqual('', mLibrary.License);
  Assert.AreEqual(Ord(TLicenseLevel.Allowed), Ord(mLibrary.Verdict.Level));
end;

procedure TCoreSbomLibrariesTests.FingerprintFollowsTheSettings;
var
  mBase, mOther: TServerSettings;
  mSbom: TSbomSettings;
  mPlain: string;
begin
  mBase := FProject.SpringSettings('2.0.1', 'MIT');
  mPlain := (TSbomCheckLibraries.Create(mBase, Host) as ICheckLibraries).Fingerprint;
  Assert.AreEqual(mPlain, (TSbomCheckLibraries.Create(mBase, Host) as ICheckLibraries).Fingerprint, 'gleich bleibt gleich');
  mOther := FProject.SpringSettings('2.0.2', 'MIT');
  Assert.AreNotEqual(mPlain, (TSbomCheckLibraries.Create(mOther, Host) as ICheckLibraries).Fingerprint, 'Version');
  mOther := mBase;
  mSbom := TSbomSettings.From(mOther);
  mSbom.LicenseDeny := ['GPL-*'];
  mSbom.StoreIn(mOther);
  Assert.AreNotEqual(mPlain, (TSbomCheckLibraries.Create(mOther, Host) as ICheckLibraries).Fingerprint, 'deny');
  mOther := mBase;
  mSbom := TSbomSettings.From(mOther);
  mSbom.LicenseReview := ['MPL-*'];
  mSbom.StoreIn(mOther);
  Assert.AreNotEqual(mPlain, (TSbomCheckLibraries.Create(mOther, Host) as ICheckLibraries).Fingerprint, 'review');
end;

procedure TCoreSbomLibrariesTests.UnknownProjectGivesNothing;
var
  mLibraries: ICheckLibraries;
begin
  mLibraries := TSbomCheckLibraries.Create(TServerSettings.Default, Host);
  Assert.AreEqual(0, Integer(Length(mLibraries.Incomplete(FProject.Path('gibt-es-nicht.dpr')))));
end;

procedure TCoreSbomLibrariesTests.VulnerableListsOnlyFindings;
var
  mHttp: TRecordingHttp;
  mHold: ISbomHttp;
  mLibraries: ICheckLibraries;
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mFound: TArray<TSbomComponentCheck>;
begin
  mHttp := TRecordingHttp.Create;
  mHold := mHttp;
  mSettings := TFakeOsv.SpringSettings(FProject);
  mLibraries := TSbomCheckLibraries.Create(mSettings, TFakeOsv.Host(mHold));
  Assert.AreEqual(0, Integer(Length(mLibraries.Vulnerable(FProject.SourceFile))), 'ohne Treffer');
  mHttp.Say('spring', TFakeOsv.cSpringHit);
  mFound := mLibraries.Vulnerable(FProject.SourceFile);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Spring', mFound[0].Component);
  Assert.IsTrue(mFound[0].Place.EndsWith('Spring'), mFound[0].Place);
  Assert.IsTrue(mHttp.Timeouts[0] <= TCoreSbomVulnerabilities.cCheckTimeoutSeconds * MSecsPerSec);
  mSbom := TSbomSettings.From(mSettings);
  mSbom.Vulnerabilities := TSbomVulnerabilitySource.Off;
  mSbom.StoreIn(mSettings);
  mLibraries := TSbomCheckLibraries.Create(mSettings, TFakeOsv.Host(mHold));
  Assert.AreEqual(0, Integer(Length(mLibraries.Vulnerable(FProject.SourceFile))), 'ausgeschaltet');
  Assert.AreEqual(2, Integer(mHttp.Timeouts.Count));
  mFound := nil;
end;

function TCoreSbomLibrariesTests.VulnerableFiles(out ARequests: Integer): string;
var
  mHttp: TRecordingHttp;
  mHold: ISbomHttp;
  mLibraries: ICheckLibraries;
  mCheck: TSbomComponentCheck;
begin
  mHttp := TRecordingHttp.Create;
  mHold := mHttp;
  mHttp.SayReal('Bitnami', 'sqlite-3.45.1-bitnami.json');
  mLibraries := TSbomCheckLibraries.Create(TFakeOsv.SpringSettings(FProject),
    TFakeOsv.Host(mHold, TMemoryVulnerabilityCache.Create));
  Result := '';
  for mCheck in mLibraries.Vulnerable(FProject.SourceFile) do
  begin
    Assert.EndsWith('MainForm.pas', mCheck.Place, 'Stelle der ladenden Unit');
    Result := Result + mCheck.Component + ' ' + mCheck.ComponentVersion + #10;
  end;
  ARequests := mHttp.Bodies.Count;
end;

procedure TCoreSbomLibrariesTests.VulnerableChecksEveryWindowsPlatform;
var
  mRequests: Integer;
begin
  FProject.LoadSqlite;
  FProject.AddSqlite('Win64', 1);
  FProject.AddSqlite('Linux64', 3);
  Assert.AreEqual('', VulnerableFiles(mRequests), 'nur Win32 aktiviert');
  FProject.EnableMorePlatforms;
  Assert.AreEqual('sqlite3.dll 3.45.1.0'#10, VulnerableFiles(mRequests));
end;

procedure TCoreSbomLibrariesTests.LibrariesOfAllPlatformsAreMerged;
const
  cSpringAndSqlite = 3;
var
  mRequests: Integer;
begin
  FProject.LoadSqlite;
  FProject.EnableMorePlatforms;
  FProject.AddSqlite('Win32', 1);
  FProject.AddSqlite('Win64', 1);
  Assert.AreEqual('sqlite3.dll 3.45.1.0'#10, VulnerableFiles(mRequests));
  Assert.AreEqual(cSpringAndSqlite, mRequests);
  FProject.AddSqlite('Win64', 2);
  Assert.AreEqual('sqlite3.dll 3.45.1.0'#10'sqlite3.dll 3.45.2.0'#10, VulnerableFiles(mRequests));
end;

/// <summary>Vulnerable für das Projekt AProject mit dem Netzzugriff AHttp und dem Zwischenspeicher ACache; liefert,
/// was im Protokoll steht.</summary>
function LogOf(AProject: TSbomDiskProject; const AHttp: ISbomHttp; const ACache: ISbomVulnerabilityCache = nil):
  string;
var
  mLoggerObject: TLogger;
  mLogger: ILogger;
  mSink: TRecentLogSink;
  mSinkHold: ILogSink;
  mLibraries: ICheckLibraries;
begin
  mLoggerObject := TLogger.Create;
  mLogger := mLoggerObject;
  mSink := TRecentLogSink.Create;
  mSinkHold := mSink;
  mLoggerObject.AddSink(mSinkHold, TLogLevel.Warning);
  mLibraries := TSbomCheckLibraries.Create(TFakeOsv.SpringSettings(AProject), TFakeOsv.Host(AHttp, ACache), mLogger);
  Assert.AreEqual(0, Integer(Length(mLibraries.Vulnerable(AProject.SourceFile))));
  Result := string.Join(#10, mSink.Lines);
end;

procedure TCoreSbomLibrariesTests.MissingAnswersAreLogged;
var
  mHttp: TRecordingHttp;
  mHold: ISbomHttp;
  mLog: string;
begin
  mHttp := TRecordingHttp.Create;
  mHold := mHttp;
  mHttp.Failure := 'kein Netz';
  mLog := LogOf(FProject, mHold);
  Assert.Contains(mLog, '1 Komponente(n) nicht mit OSV.dev abgeglichen');
  Assert.Contains(mLog, 'OSV.dev nicht erreichbar: kein Netz');
end;

procedure TCoreSbomLibrariesTests.WithoutNetworkNothingIsLogged;
begin
  Assert.AreEqual('', LogOf(FProject, nil));
end;

procedure TCoreSbomLibrariesTests.OldAnswersAreLogged;
var
  mHttp: TRecordingHttp;
  mHold: ISbomHttp;
  mCache: ISbomVulnerabilityCache;
  mOld: TSbomCachedVulnerabilities;
  mLog: string;
begin
  mOld := Default(TSbomCachedVulnerabilities);
  mOld.Package := TFakeOsv.cSpringPurl;
  mOld.CheckedAt := EncodeDate(2025, 1, 5);
  mCache := TMemoryVulnerabilityCache.Create;
  mCache.Put(mOld);
  mHttp := TRecordingHttp.Create;
  mHold := mHttp;
  mHttp.Failure := 'kein Netz';
  mLog := LogOf(FProject, mHold, mCache);
  Assert.Contains(mLog, '1 Komponente(n) nur mit einer alten Antwort von OSV.dev abgeglichen');
  Assert.Contains(mLog, 'Antwort vom 2025-01-05, keine neue: OSV.dev nicht erreichbar: kein Netz');
  Assert.AreEqual('', LogOf(FProject, nil, mCache), 'ohne Netzzugriff mit Absicht');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreSbomLibrariesTests);

end.
