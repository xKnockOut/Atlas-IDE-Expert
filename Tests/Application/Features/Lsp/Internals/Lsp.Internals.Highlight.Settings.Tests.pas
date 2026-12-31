/// <summary>Tests zum Abschnitt highlight von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Lsp.Internals.Highlight.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "highlight".</summary>
  [TestFixture]
  THighlightSettingsTests = class
  public
    /// <summary>Vorgaben, Schalter, eigene Ausstiegspunkte und Meldungen (#307).</summary>
    [Test]
    procedure ReadsHighlight;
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
  Lsp.Internals.Highlight.Settings;

{ THighlightSettingsTests }

procedure THighlightSettingsTests.ReadsHighlight;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(THighlightSettings.From(mSettings).BlockPairs);
  Assert.IsTrue(THighlightSettings.From(mSettings).Directives);
  Assert.IsTrue(THighlightSettings.From(mSettings).ExitPoints);
  Assert.AreEqual(4, Integer(Length(THighlightSettings.From(mSettings).ExitKeywords)));
  mSettings := Parse('{"highlight": {"exitPoints": false, "exitKeywords": ["Exit", "Fail"]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THighlightSettings.From(mSettings).ExitPoints);
  Assert.IsTrue(THighlightSettings.From(mSettings).BlockPairs);
  Assert.AreEqual('Fail', THighlightSettings.From(mSettings).ExitKeywords[1]);
  Parse('{"highlight": {"blockPairs": 1, "foo": true}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
end;

procedure THighlightSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"highlight": {"blockPairs": false}}', '{}', mIssues);
  Assert.IsFalse(THighlightSettings.From(mSettings).BlockPairs, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"highlight": {"blockPairs": false}}',
    '{"highlight": {}}', mIssues);
  Assert.IsTrue(THighlightSettings.From(mSettings).BlockPairs, 'Datei ersetzt den Abschnitt');
end;

procedure THighlightSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"highlight": {"blockPairs": false}}', mIssues);
  mCopy := mSettings;
  THighlightSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(THighlightSettings.From(mCopy).BlockPairs, 'Kopie');
  Assert.IsTrue(THighlightSettings.From(mSettings).BlockPairs, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(THighlightSettingsTests);

end.
