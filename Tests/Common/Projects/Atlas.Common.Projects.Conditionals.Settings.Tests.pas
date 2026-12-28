/// <summary>Tests zum Abschnitt conditionals von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Projects.Conditionals.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "conditionals".</summary>
  [TestFixture]
  TProjectsConditionalsSettingsTests = class
  public
    /// <summary>Symbole, die außerhalb des Projekts gesetzt sind (#572).</summary>
    [Test]
    procedure ReadsExternal;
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
  Atlas.Common.Projects.Conditionals.Settings;

{ TProjectsConditionalsSettingsTests }

procedure TProjectsConditionalsSettingsTests.ReadsExternal;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"conditionals": {"external": ["LOKAL", "FREMD"]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('LOKAL|FREMD', string.Join('|', TConditionalSettings.From(mSettings).External));
  mSettings := Parse('{"conditionals": {"external": "LOKAL", "x": 1}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'keine Liste, unbekannte Angabe');
  Assert.AreEqual(0, Integer(Length(TConditionalSettings.From(mSettings).External)));
end;

procedure TProjectsConditionalsSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"conditionals": {"external": ["LOKAL"]}}', '{}',
    mIssues);
  Assert.AreEqual(1, Integer(Length(TConditionalSettings.From(mSettings).External)), 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"conditionals": {"external": ["LOKAL"]}}',
    '{"conditionals": {}}', mIssues);
  Assert.AreEqual(0, Integer(Length(TConditionalSettings.From(mSettings).External)), 'Datei ersetzt den Abschnitt');
end;

procedure TProjectsConditionalsSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"conditionals": {"external": ["LOKAL"]}}', mIssues);
  mCopy := mSettings;
  TConditionalSettings.Default.StoreIn(mSettings);
  Assert.AreEqual(1, Integer(Length(TConditionalSettings.From(mCopy).External)), 'Kopie');
  Assert.AreEqual(0, Integer(Length(TConditionalSettings.From(mSettings).External)), 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectsConditionalsSettingsTests);

end.
