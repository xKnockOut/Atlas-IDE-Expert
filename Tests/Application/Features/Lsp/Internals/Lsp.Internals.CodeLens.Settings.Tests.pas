/// <summary>Tests zum Abschnitt codeLens von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Lsp.Internals.CodeLens.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "codeLens".</summary>
  [TestFixture]
  TCodeLensSettingsTests = class
  public
    /// <summary>Vorgabe, Schalter und Meldungen (#66).</summary>
    [Test]
    procedure ReadsCodeLens;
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
  Lsp.Internals.CodeLens.Settings;

{ TCodeLensSettingsTests }

procedure TCodeLensSettingsTests.ReadsCodeLens;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TCodeLensSettings.From(mSettings).Metrics, 'Kennzahlen standardmäßig an (#66)');
  mSettings := Parse('{"codeLens": {"metrics": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TCodeLensSettings.From(mSettings).Metrics);
  mSettings := Parse('{"codeLens": {"metrics": 1, "x": true}}', mIssues);
  Assert.IsTrue(TCodeLensSettings.From(mSettings).Metrics);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsFalse(mIssues[1].IsError);
  Parse('{"codeLens": true}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Die Datei ersetzt den Block aus dem Editor.
  mSettings := TConfigurationParser.ParseLayered('{"codeLens": {"metrics": false}}',
    '{"codeLens": {}}', mIssues);
  Assert.IsTrue(TCodeLensSettings.From(mSettings).Metrics);
end;

procedure TCodeLensSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"codeLens": {"metrics": false}}', '{}', mIssues);
  Assert.IsFalse(TCodeLensSettings.From(mSettings).Metrics, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"codeLens": {"metrics": false}}',
    '{"codeLens": {}}', mIssues);
  Assert.IsTrue(TCodeLensSettings.From(mSettings).Metrics, 'Datei ersetzt den Abschnitt');
end;

procedure TCodeLensSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"codeLens": {"metrics": false}}', mIssues);
  mCopy := mSettings;
  TCodeLensSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TCodeLensSettings.From(mCopy).Metrics, 'Kopie');
  Assert.IsTrue(TCodeLensSettings.From(mSettings).Metrics, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TCodeLensSettingsTests);

end.
