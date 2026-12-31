/// <summary>Tests zum Abschnitt dfmPropertyRules von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.
/// </summary>
unit Rules.Internals.DfmProperties.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "dfmPropertyRules".</summary>
  [TestFixture]
  TDfmPropertySettingsTests = class
  public
    /// <summary>Vorgabe, alle Glieder und Meldungen (#309); die Datei geht dem Editor vor.</summary>
    [Test]
    procedure ReadsDfmPropertyRules;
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
  Atlas.Common.Severity.Contract,
  Rules.Contract.DfmProperties,
  Rules.Internals.DfmProperties.Settings;

{ TDfmPropertySettingsTests }

procedure TDfmPropertySettingsTests.ReadsDfmPropertyRules;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  Assert.AreEqual(0, Integer(Length(TDfmPropertySettings.From(Parse('{}', mIssues)).Rules)));
  mSettings := Parse('{"dfmPropertyRules": [' +
    '{"class": "TLabel", "property": "Transparent", "condition": "=", "value": "True", "fix": "auto"},' +
    '{"class": "TForm", "property": "Position", "condition": "<>", "value": "poDesigned", "message": "Zentriert",' +
    ' "severity": "hint", "includeDescendants": false, "exclude": ["**/Alt/*.dfm"]},' +
    '{"class": "TEdit", "property": "Hint", "condition": "notEmpty", "fix": "none"}]}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(3, Integer(Length(TDfmPropertySettings.From(mSettings).Rules)));
  Assert.AreEqual('TLabel', TDfmPropertySettings.From(mSettings).Rules[0].ClassName);
  Assert.AreEqual('Transparent', TDfmPropertySettings.From(mSettings).Rules[0].PropertyPath);
  Assert.AreEqual<TDfmCondition>(TDfmCondition.Equal, TDfmPropertySettings.From(mSettings).Rules[0].Condition);
  Assert.AreEqual<TDfmFixMode>(TDfmFixMode.Auto, TDfmPropertySettings.From(mSettings).Rules[0].Fix);
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Warning, TDfmPropertySettings.From(mSettings).Rules[0].Severity);
  Assert.IsTrue(TDfmPropertySettings.From(mSettings).Rules[0].IncludeDescendants);
  Assert.AreEqual<TDfmCondition>(TDfmCondition.NotEqual, TDfmPropertySettings.From(mSettings).Rules[1].Condition);
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Hint, TDfmPropertySettings.From(mSettings).Rules[1].Severity);
  Assert.IsFalse(TDfmPropertySettings.From(mSettings).Rules[1].IncludeDescendants);
  Assert.AreEqual('Zentriert', TDfmPropertySettings.From(mSettings).Rules[1].Message);
  Assert.AreEqual('**/Alt/*.dfm', TDfmPropertySettings.From(mSettings).Rules[1].Exclude[0]);
  Assert.AreEqual<TDfmCondition>(TDfmCondition.NotEmpty, TDfmPropertySettings.From(mSettings).Rules[2].Condition);
  Assert.AreEqual<TDfmFixMode>(TDfmFixMode.None, TDfmPropertySettings.From(mSettings).Rules[2].Fix);
  // Fehlerhafte Regeln: ohne property, = ohne value, unbekannte Bedingung, unbekannter Schlüssel.
  mSettings := Parse('{"dfmPropertyRules": [{"class": "TLabel"}, {"class": "TA", "property": "B", "condition": "="},' +
    ' {"class": "TA", "property": "B", "condition": "gleich", "value": "1", "x": 1}, 5]}', mIssues);
  Assert.AreEqual(5, Integer(Length(mIssues)));
  Assert.AreEqual(1, Integer(Length(TDfmPropertySettings.From(mSettings).Rules)));
  Parse('{"dfmPropertyRules": {}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Editor zuerst, die Datei hat Vorrang.
  mSettings := TConfigurationParser.ParseLayered('{"dfmPropertyRules": []}',
    '{"dfmPropertyRules": [{"class": "TA", "property": "B", "value": "1"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(TDfmPropertySettings.From(mSettings).Rules)));
end;

procedure TDfmPropertySettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings :=
    TConfigurationParser.ParseLayered('{"dfmPropertyRules": [{"class": "TA", "property": "B", "value": "1"}]}', '{}',
    mIssues);
  Assert.AreEqual(1, Integer(Length(TDfmPropertySettings.From(mSettings).Rules)), 'Datei nennt den Abschnitt nicht');
  mSettings :=
    TConfigurationParser.ParseLayered('{"dfmPropertyRules": [{"class": "TA", "property": "B", "value": "1"}]}',
    '{"dfmPropertyRules": []}', mIssues);
  Assert.AreEqual(0, Integer(Length(TDfmPropertySettings.From(mSettings).Rules)), 'Datei ersetzt den Abschnitt');
end;

procedure TDfmPropertySettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"dfmPropertyRules": [{"class": "TA", "property": "B", "value": "1"}]}', mIssues);
  mCopy := mSettings;
  TDfmPropertySettings.Default.StoreIn(mSettings);
  Assert.AreEqual(1, Integer(Length(TDfmPropertySettings.From(mCopy).Rules)), 'Kopie');
  Assert.AreEqual(0, Integer(Length(TDfmPropertySettings.From(mSettings).Rules)), 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TDfmPropertySettingsTests);

end.
