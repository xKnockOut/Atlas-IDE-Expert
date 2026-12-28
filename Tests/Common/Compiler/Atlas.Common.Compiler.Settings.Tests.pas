/// <summary>Tests zum Abschnitt compiler von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Compiler.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "compiler".</summary>
  [TestFixture]
  TCompilerSettingsTests = class
  public
    /// <summary>Beim Speichern, Weg zum Compiler (#261) und Fallen des Projekts (#2618).</summary>
    [Test]
    procedure ReadsOnSaveBackendAndTraps;
    /// <summary>#1904: Alte Einträge "backend": "ide" und "ideCommand" melden keinen Fehler; ide gilt als off.
    /// </summary>
    [Test]
    procedure IgnoresRemovedIdeBackend;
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
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Compiler.Settings;

{ TCompilerSettingsTests }

procedure TCompilerSettingsTests.ReadsOnSaveBackendAndTraps;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Vorgabe aus: Das Plugin wählt „Nach dem Speichern“ selbst.
  mSettings := Parse('{}', mIssues);
  Assert.IsFalse(TCompilerSettings.From(mSettings).OnSave);
  mSettings := Parse('{"compiler": {"onSave": true}}', mIssues);
  Assert.IsTrue(TCompilerSettings.From(mSettings).OnSave);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  mSettings := Parse('{"compiler": {"onSave": "nein", "x": 1}}', mIssues);
  Assert.IsFalse(TCompilerSettings.From(mSettings).OnSave);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"compiler": {"onSave": true}}', '{}', mIssues);
  Assert.IsTrue(TCompilerSettings.From(mSettings).OnSave);
  // Weg zum Compiler (#261): Vorgabe auto.
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(Ord(TCompilerBackendSetting.Auto), Ord(TCompilerSettings.From(mSettings).Backend));
  Assert.AreEqual(0, Integer(Length(mIssues)));
  mSettings := Parse('{"compiler": {"backend": "off"}}', mIssues);
  Assert.AreEqual(Ord(TCompilerBackendSetting.Off), Ord(TCompilerSettings.From(mSettings).Backend));
  mSettings := Parse('{"compiler": {"backend": "dcc"}}', mIssues);
  Assert.AreEqual(Ord(TCompilerBackendSetting.Dcc), Ord(TCompilerSettings.From(mSettings).Backend));
  mSettings := Parse('{"compiler": {"backend": "msbuild"}}', mIssues);
  Assert.AreEqual(Ord(TCompilerBackendSetting.Auto), Ord(TCompilerSettings.From(mSettings).Backend),
    'ungültig = Vorgabe');
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Fallen des Projekts (#2618): Vorgabe leer, Pfad wird ohne Leerraum am Rand übernommen, kein Text ist ein Fehler.
  Assert.AreEqual('', TCompilerSettings.From(Parse('{}', mIssues)).TrapCatalog);
  mSettings := Parse('{"compiler": {"trapCatalog": " Docs\\Fallen.json "}}', mIssues);
  Assert.AreEqual('Docs\Fallen.json', TCompilerSettings.From(mSettings).TrapCatalog);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  mSettings := Parse('{"compiler": {"trapCatalog": 3}}', mIssues);
  Assert.AreEqual('', TCompilerSettings.From(mSettings).TrapCatalog);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TCompilerSettingsTests.IgnoresRemovedIdeBackend;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"compiler": {"backend": "ide", "ideCommand": "C:\\Werkzeug\\bau.ps1"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)), 'alter Wert ohne Meldung');
  Assert.AreEqual(Ord(TCompilerBackendSetting.Off), Ord(TCompilerSettings.From(mSettings).Backend));
  // Auch ein Eintrag falschen Typs wird übergangen.
  mSettings := Parse('{"compiler": {"ideCommand": 3}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(Ord(TCompilerBackendSetting.Auto), Ord(TCompilerSettings.From(mSettings).Backend));
  mIssues := nil;
end;

procedure TCompilerSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"compiler": {"onSave": true}}', '{}',
    mIssues);
  Assert.IsTrue(TCompilerSettings.From(mSettings).OnSave, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"compiler": {"onSave": true}}',
    '{"compiler": {}}', mIssues);
  Assert.IsFalse(TCompilerSettings.From(mSettings).OnSave, 'Datei ersetzt den Abschnitt');
end;

procedure TCompilerSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"compiler": {"onSave": true}}', mIssues);
  mCopy := mSettings;
  TCompilerSettings.Default.StoreIn(mSettings);
  Assert.IsTrue(TCompilerSettings.From(mCopy).OnSave, 'Kopie');
  Assert.IsFalse(TCompilerSettings.From(mSettings).OnSave, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TCompilerSettingsTests);

end.
