/// <summary>Tests zum Abschnitt ruleChecks von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Rules.Internals.Checks.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "ruleChecks".</summary>
  [TestFixture]
  TRulesChecksSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsRuleChecksSwitch;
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
  Rules.Internals.Checks.Settings;

{ TRulesChecksSettingsTests }

procedure TRulesChecksSettingsTests.ReadsRuleChecksSwitch;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Modul-Schalter Prüfregeln (#1454): Vorgabe an, aus über settings.json bzw. jede Ebene.
  Assert.IsTrue(TRuleCheckSettings.From(Parse('{}', mIssues)).Enabled);
  mSettings := Parse('{"ruleChecks": {"enabled": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TRuleCheckSettings.From(mSettings).Enabled);
  Parse('{"ruleChecks": {"enabled": 1, "x": 2}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'kein Wahrheitswert, unbekannte Angabe');
  Parse('{"ruleChecks": true}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'kein Objekt');
  mSettings := TConfigurationParser.ParseLayered('{}', '{"ruleChecks": {"enabled": false}}', mIssues);
  Assert.IsFalse(TRuleCheckSettings.From(mSettings).Enabled);
end;

procedure TRulesChecksSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"ruleChecks": {"enabled": false}}', '{}',
    mIssues);
  Assert.IsFalse(TRuleCheckSettings.From(mSettings).Enabled, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"ruleChecks": {"enabled": false}}',
    '{"ruleChecks": {}}', mIssues);
  Assert.IsTrue(TRuleCheckSettings.From(mSettings).Enabled, 'Datei ersetzt den Abschnitt');
end;

procedure TRulesChecksSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"ruleChecks": {"enabled": false}}', mIssues);
  mCopy := mSettings;
  TRuleCheckSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TRuleCheckSettings.From(mCopy).Enabled, 'Kopie');
  Assert.IsTrue(TRuleCheckSettings.From(mSettings).Enabled, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TRulesChecksSettingsTests);

end.
