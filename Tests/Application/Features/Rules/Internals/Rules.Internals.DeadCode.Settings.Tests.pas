/// <summary>Tests zum Abschnitt deadCode von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Rules.Internals.DeadCode.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "deadCode".</summary>
  [TestFixture]
  TRulesDeadCodeSettingsTests = class
  public
    /// <summary>Attribute und Muster, die Symbole am Leben halten (#64).</summary>
    [Test]
    procedure ReadsLists;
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
  Rules.Internals.DeadCode.Settings;

{ TRulesDeadCodeSettingsTests }

procedure TRulesDeadCodeSettingsTests.ReadsLists;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"deadCode": {"keepAttributes": ["Published"], "keepPatterns": ["Do*", "On*"]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('Published', string.Join('|', TDeadCodeSettings.From(mSettings).KeepAttributes));
  Assert.AreEqual('Do*|On*', string.Join('|', TDeadCodeSettings.From(mSettings).KeepPatterns));
  mSettings := Parse('{"deadCode": {"keepAttributes": "Published", "x": 1}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'keine Liste, unbekannte Angabe');
  Assert.AreEqual(0, Integer(Length(TDeadCodeSettings.From(mSettings).KeepAttributes)));
end;

procedure TRulesDeadCodeSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"deadCode": {"keepPatterns": ["Do*"]}}', '{}',
    mIssues);
  Assert.AreEqual(1, Integer(Length(TDeadCodeSettings.From(mSettings).KeepPatterns)),
    'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"deadCode": {"keepPatterns": ["Do*"]}}',
    '{"deadCode": {}}', mIssues);
  Assert.AreEqual(0, Integer(Length(TDeadCodeSettings.From(mSettings).KeepPatterns)), 'Datei ersetzt den Abschnitt');
end;

procedure TRulesDeadCodeSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"deadCode": {"keepPatterns": ["Do*"]}}', mIssues);
  mCopy := mSettings;
  TDeadCodeSettings.Default.StoreIn(mSettings);
  Assert.AreEqual(1, Integer(Length(TDeadCodeSettings.From(mCopy).KeepPatterns)), 'Kopie');
  Assert.AreEqual(0, Integer(Length(TDeadCodeSettings.From(mSettings).KeepPatterns)), 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TRulesDeadCodeSettingsTests);

end.
