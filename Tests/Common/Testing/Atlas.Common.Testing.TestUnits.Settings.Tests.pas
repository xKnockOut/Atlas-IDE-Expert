/// <summary>Tests zum Abschnitt testUnits von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Testing.TestUnits.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "testUnits".</summary>
  [TestFixture]
  TTestingTestUnitsSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsTestUnits;
    /// <summary>Nennt die Datei den Abschnitt nicht, bleiben die Werte der unteren Ebene; nennt sie ihn, ersetzt sie
    /// ihn ganz.</summary>
    [Test]
    procedure LayersWholeSection;
    /// <summary>Eine Kopie der Einstellungen behält ihre Werte, wenn das Original neue bekommt.</summary>
    [Test]
    procedure CopiesKeepTheirValues;
    /// <summary>#4613: Die Meldung zum fehlenden {unit} folgt der Sprache.</summary>
    [Test]
    procedure PatternIssueFollowsTheLanguage;
  end;

implementation

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Testing.TestUnits.Settings;

{ TTestingTestUnitsSettingsTests }

procedure TTestingTestUnitsSettingsTests.ReadsTestUnits;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('{unit}.Tests', TTestUnitSettings.From(mSettings).Pattern);
  Assert.AreEqual('', TTestUnitSettings.From(mSettings).Folder);
  Assert.AreEqual('', TTestUnitSettings.From(mSettings).Project);
  mSettings := Parse('{"testUnits": {"pattern": "Test.{unit}", "folder": "Tests/Unit", ' +
    '"project": "Tests/Tests.dproj"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('Test.{unit}', TTestUnitSettings.From(mSettings).Pattern);
  Assert.AreEqual('Tests/Unit', TTestUnitSettings.From(mSettings).Folder);
  Assert.AreEqual('Tests/Tests.dproj', TTestUnitSettings.From(mSettings).Project);
  mSettings := Parse('{"testUnits": {"pattern": "Tests", "project": "Tests.exe", "x": 1}}', mIssues);
  // Muster ohne {unit} und Projekt ohne .dproj/.dpr (Fehler), "x" unbekannt (Warnung).
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.AreEqual('{unit}.Tests', TTestUnitSettings.From(mSettings).Pattern,
    'ungültiges Muster bleibt bei der Vorgabe');
  // #2800: Platzhalter im Ordner und Quellordner.
  mSettings := Parse('{"testUnits": {"folder": "Tests/{path}", "sourceRoot": "Source;Lib"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('Tests/{path}', TTestUnitSettings.From(mSettings).Folder);
  Assert.AreEqual('Source;Lib', TTestUnitSettings.From(mSettings).SourceRoot);
  mSettings := Parse('{"testUnits": {"folder": "Tests/{pfad}"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'unbekannter Platzhalter');
  Assert.AreEqual('', TTestUnitSettings.From(mSettings).Folder);
end;

procedure TTestingTestUnitsSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"testUnits": {"folder": "Tests"}}', '{}',
    mIssues);
  Assert.AreEqual('Tests', TTestUnitSettings.From(mSettings).Folder, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"testUnits": {"folder": "Tests"}}',
    '{"testUnits": {}}', mIssues);
  Assert.AreEqual('', TTestUnitSettings.From(mSettings).Folder, 'Datei ersetzt den Abschnitt');
end;

procedure TTestingTestUnitsSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"testUnits": {"folder": "Tests"}}', mIssues);
  mCopy := mSettings;
  TTestUnitSettings.Default.StoreIn(mSettings);
  Assert.AreEqual('Tests', TTestUnitSettings.From(mCopy).Folder, 'Kopie');
  Assert.AreEqual('', TTestUnitSettings.From(mSettings).Folder, 'Original');
end;

procedure TTestingTestUnitsSettingsTests.PatternIssueFollowsTheLanguage;
var
  mIssues: TArray<TConfigurationIssue>;
  mOld: TTextLanguage;
begin
  mOld := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    Parse('{"testUnits": {"pattern": "Tests"}}', mIssues);
  finally
    TAtlasLocale.Use(mOld);
  end;
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.Contains(mIssues[0].Message, '"testUnits.pattern" must contain {unit}');
end;

initialization
  TDUnitX.RegisterTestFixture(TTestingTestUnitsSettingsTests);

end.
