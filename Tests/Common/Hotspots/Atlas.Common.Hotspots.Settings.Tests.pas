/// <summary>Tests zum Abschnitt hotspots von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Hotspots.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "hotspots".</summary>
  [TestFixture]
  THotspotsSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsHotspotsSettings;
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
  Atlas.Common.Hotspots.Settings;

{ THotspotsSettingsTests }

procedure THotspotsSettingsTests.ReadsHotspotsSettings;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Hotspots (#1354)
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(THotspotSettings.From(mSettings).Enabled);
  Assert.AreEqual(12, THotspotSettings.From(mSettings).Months);
  Assert.AreEqual(5, THotspotSettings.From(mSettings).CouplingMinCommits);
  mSettings := Parse('{"hotspots": {"enabled": false, "months": 24, "coupling": {"minCommits": 8}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THotspotSettings.From(mSettings).Enabled);
  Assert.AreEqual(24, THotspotSettings.From(mSettings).Months);
  Assert.AreEqual(8, THotspotSettings.From(mSettings).CouplingMinCommits);
  mSettings := Parse('{"hotspots": {"enabled": 1, "months": 61, "coupling": {"minCommits": 1, "y": 2}, "x": true}}',
    mIssues);
  Assert.AreEqual(5, Integer(Length(mIssues)));
  Assert.IsTrue(THotspotSettings.From(mSettings).Enabled);
  Assert.AreEqual(12, THotspotSettings.From(mSettings).Months);
  Assert.AreEqual(5, THotspotSettings.From(mSettings).CouplingMinCommits);
  Parse('{"hotspots": {"months": 0, "coupling": {"minCommits": 1001}}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Parse('{"hotspots": {"months": 2.5, "coupling": []}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Parse('{"hotspots": []}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"hotspots": {"months": 6}}',
    '{"hotspots": {"coupling": {"minCommits": 3}}}', mIssues);
  // Die Datei setzt "hotspots" und hat damit für den ganzen Schlüssel Vorrang.
  Assert.AreEqual(12, THotspotSettings.From(mSettings).Months);
  Assert.AreEqual(3, THotspotSettings.From(mSettings).CouplingMinCommits);
end;

procedure THotspotsSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"hotspots": {"enabled": false}}', '{}',
    mIssues);
  Assert.IsFalse(THotspotSettings.From(mSettings).Enabled, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"hotspots": {"enabled": false}}',
    '{"hotspots": {}}', mIssues);
  Assert.IsTrue(THotspotSettings.From(mSettings).Enabled, 'Datei ersetzt den Abschnitt');
end;

procedure THotspotsSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"hotspots": {"enabled": false}}', mIssues);
  mCopy := mSettings;
  THotspotSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(THotspotSettings.From(mCopy).Enabled, 'Kopie');
  Assert.IsTrue(THotspotSettings.From(mSettings).Enabled, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(THotspotsSettingsTests);

end.
