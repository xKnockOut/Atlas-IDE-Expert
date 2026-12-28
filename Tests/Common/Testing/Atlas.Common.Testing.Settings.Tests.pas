/// <summary>Tests zum Abschnitt tests von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Testing.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "tests".</summary>
  [TestFixture]
  TTestingSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsAffectedTests;
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsTraceSettings;
    /// <summary>Nennt die Datei den Abschnitt nicht, bleiben die Werte der unteren Ebene; nennt sie ihn, ersetzt sie
    /// ihn ganz.</summary>
    [Test]
    procedure LayersWholeSection;
    /// <summary>Eine Kopie der Einstellungen behält ihre Werte, wenn das Original neue bekommt.</summary>
    [Test]
    procedure CopiesKeepTheirValues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Testing.Settings;

{ TTestingSettingsTests }

procedure TTestingSettingsTests.ReadsAffectedTests;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Betroffene Tests (#1353): Vorgabe an, Tiefe 3.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TTestsSettings.From(mSettings).Affected);
  Assert.AreEqual(3, TTestsSettings.From(mSettings).AffectedDepth);
  mSettings := Parse('{"tests": {"affected": false, "affectedDepth": 5}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TTestsSettings.From(mSettings).Affected);
  Assert.AreEqual(5, TTestsSettings.From(mSettings).AffectedDepth);
  // Leckprüfung einrichten (#1880): Das Plugin schreibt tests.leakSetup in settings.json, der Server kennt es.
  Assert.IsTrue(TTestsSettings.From(mSettings).LeakSetup);
  mSettings := Parse('{"tests": {"leakSetup": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TTestsSettings.From(mSettings).LeakSetup);
  // Außerhalb von 1 bis 5 bleibt die Vorgabe; unbekannte Schlüssel sind Warnungen.
  mSettings := Parse('{"tests": {"affectedDepth": 0, "x": 1}}', mIssues);
  Assert.AreEqual(3, TTestsSettings.From(mSettings).AffectedDepth);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsFalse(mIssues[1].IsError);
  Parse('{"tests": []}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"tests": {"affected": false}}', '{}', mIssues);
  Assert.IsFalse(TTestsSettings.From(mSettings).Affected);
  // Ordner der Vergleichsdateien (#1881): Vorgabe Tests\Erwartet, leer ist ein Fehler und lässt die Vorgabe.
  Assert.AreEqual(TTestsSettings.cDefaultApprovalFolder, TTestsSettings.From(mSettings).ApprovalFolder);
  mSettings := Parse('{"tests": {"approvalFolder": "Golden"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('Golden', TTestsSettings.From(mSettings).ApprovalFolder);
  mSettings := Parse('{"tests": {"approvalFolder": " "}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.AreEqual(TTestsSettings.cDefaultApprovalFolder, TTestsSettings.From(mSettings).ApprovalFolder);
  // Kategorie der Benchmark-Tests (#2622): Vorgabe Benchmark, leer ist ein Fehler und lässt die Vorgabe.
  Assert.AreEqual('Benchmark', TTestsSettings.From(mSettings).BenchmarkCategory);
  mSettings := Parse('{"tests": {"benchmark": {"category": " Messung "}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('Messung', TTestsSettings.From(mSettings).BenchmarkCategory);
  mSettings := Parse('{"tests": {"benchmark": {"category": ""}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.AreEqual('Benchmark', TTestsSettings.From(mSettings).BenchmarkCategory);
  Parse('{"tests": {"benchmark": {"runs": 7}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'die Läufe stehen beim Plugin, nicht in der atlas.json');
  Parse('{"tests": {"benchmark": 3}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TTestingSettingsTests.ReadsTraceSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Spuren der Tests (#2625): ohne Angabe leer (das Plugin nimmt dann seine Vorgabe).
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(0, Integer(Length(TTestsSettings.From(mSettings).TracesFolders)));
  Assert.AreEqual(0, Integer(Length(TTestsSettings.From(mSettings).TracesRegistry)));
  Assert.AreEqual(0, Integer(Length(TTestsSettings.From(mSettings).TracesAllow)));
  mSettings := Parse('{"tests": {"traces": {"folders": ["%APPDATA%\\Demo", "{project}"], ' +
    '"registry": ["HKCU\\Software\\Demo"], "allow": ["*\\cache"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('%APPDATA%\Demo|{project}', string.Join('|', TTestsSettings.From(mSettings).TracesFolders));
  Assert.AreEqual('HKCU\Software\Demo', string.Join('|', TTestsSettings.From(mSettings).TracesRegistry));
  Assert.AreEqual('*\cache', string.Join('|', TTestsSettings.From(mSettings).TracesAllow));
  // Keine Liste ist ein Fehler und lässt die Vorgabe; unbekannte Schlüssel melden sich.
  mSettings := Parse('{"tests": {"traces": {"folders": "C:\\Temp"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.AreEqual(0, Integer(Length(TTestsSettings.From(mSettings).TracesFolders)));
  Parse('{"tests": {"traces": {"keys": []}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"tests": {"traces": 3}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TTestingSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"tests": {"affected": false}}', '{}',
    mIssues);
  Assert.IsFalse(TTestsSettings.From(mSettings).Affected, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"tests": {"affected": false}}',
    '{"tests": {}}', mIssues);
  Assert.IsTrue(TTestsSettings.From(mSettings).Affected, 'Datei ersetzt den Abschnitt');
end;

procedure TTestingSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"tests": {"affected": false}}', mIssues);
  mCopy := mSettings;
  TTestsSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TTestsSettings.From(mCopy).Affected, 'Kopie');
  Assert.IsTrue(TTestsSettings.From(mSettings).Affected, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TTestingSettingsTests);

end.
