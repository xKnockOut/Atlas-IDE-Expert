/// <summary>Tests zum Abschnitt directives von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Lsp.Internals.Directives.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "directives".</summary>
  [TestFixture]
  TLspDirectivesSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsDirectives;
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
  Lsp.Internals.Directives.Settings;

{ TLspDirectivesSettingsTests }

procedure TLspDirectivesSettingsTests.ReadsDirectives;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TDirectiveSettings.From(mSettings).Completion);
  Assert.IsTrue(TDirectiveSettings.From(mSettings).Hover);
  mSettings := Parse('{"directives": {"completion": false, "hover": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TDirectiveSettings.From(mSettings).Completion);
  Assert.IsFalse(TDirectiveSettings.From(mSettings).Hover);
  Parse('{"directives": {"x": 1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Parse('{"directives": 1}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TLspDirectivesSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"directives": {"hover": false}}', '{}',
    mIssues);
  Assert.IsFalse(TDirectiveSettings.From(mSettings).Hover, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"directives": {"hover": false}}',
    '{"directives": {}}', mIssues);
  Assert.IsTrue(TDirectiveSettings.From(mSettings).Hover, 'Datei ersetzt den Abschnitt');
end;

procedure TLspDirectivesSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"directives": {"hover": false}}', mIssues);
  mCopy := mSettings;
  TDirectiveSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TDirectiveSettings.From(mCopy).Hover, 'Kopie');
  Assert.IsTrue(TDirectiveSettings.From(mSettings).Hover, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TLspDirectivesSettingsTests);

end.
