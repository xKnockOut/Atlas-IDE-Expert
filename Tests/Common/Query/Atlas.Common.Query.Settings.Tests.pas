/// <summary>Tests zum Abschnitt query von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Query.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "query".</summary>
  [TestFixture]
  TQuerySettingsTests = class
  public
    /// <summary>Hauptschalter, Vorgabe an; anderes meldet der Leser.</summary>
    [Test]
    procedure ReadsSwitch;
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
  Atlas.Common.Query.Settings;

{ TQuerySettingsTests }

procedure TQuerySettingsTests.ReadsSwitch;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.IsTrue(TQuerySettings.From(Parse('{}', mIssues)).Enabled);
  mSettings := Parse('{"query": {"enabled": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TQuerySettings.From(mSettings).Enabled);
  mSettings := Parse('{"query": {"enabled": 1, "x": 2}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'kein Wahrheitswert, unbekannte Angabe');
  Assert.IsTrue(TQuerySettings.From(mSettings).Enabled);
end;

procedure TQuerySettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"query": {"enabled": false}}', '{}',
    mIssues);
  Assert.IsFalse(TQuerySettings.From(mSettings).Enabled, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"query": {"enabled": false}}',
    '{"query": {}}', mIssues);
  Assert.IsTrue(TQuerySettings.From(mSettings).Enabled, 'Datei ersetzt den Abschnitt');
end;

procedure TQuerySettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"query": {"enabled": false}}', mIssues);
  mCopy := mSettings;
  TQuerySettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TQuerySettings.From(mCopy).Enabled, 'Kopie');
  Assert.IsTrue(TQuerySettings.From(mSettings).Enabled, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TQuerySettingsTests);

end.
