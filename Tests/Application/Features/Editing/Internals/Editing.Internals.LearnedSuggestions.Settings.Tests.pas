/// <summary>Tests zum Abschnitt suggestions von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.
/// </summary>
unit Editing.Internals.LearnedSuggestions.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "suggestions".</summary>
  [TestFixture]
  TSuggestionSettingsTests = class
  public
    /// <summary>Eigene Muster; ungültige fallen mit Fehler weg (#1890).</summary>
    [Test]
    procedure ReadsSuggestionPatterns;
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
  Editing.Internals.LearnedSuggestions.Settings;

{ TSuggestionSettingsTests }

procedure TSuggestionSettingsTests.ReadsSuggestionPatterns;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(0, Integer(Length(TSuggestionSettings.From(mSettings).Patterns)),
    'Ohne atlas.json keine eigenen Muster (#1890)');
  mSettings := Parse('{"suggestions": {"patterns": [{"after": " Log.Enter ", "insert": ["try", "  $|", "finally", ' +
    '"  Log.Leave;", "end;"]}]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(1, Integer(Length(TSuggestionSettings.From(mSettings).Patterns)));
  Assert.AreEqual('Log.Enter', TSuggestionSettings.From(mSettings).Patterns[0].After);
  Assert.AreEqual(5, Integer(Length(TSuggestionSettings.From(mSettings).Patterns[0].Insert)));
  Assert.AreEqual('  Log.Leave;', TSuggestionSettings.From(mSettings).Patterns[0].Insert[3]);
  // Ohne Zeilen, ohne Auslöser und kein Objekt: alle fallen mit Fehler weg, das gültige bleibt.
  mSettings := Parse('{"suggestions": {"patterns": [{"after": "A"}, {"insert": ["x"]}, 3, ' +
    '{"after": "B", "insert": ["y"]}]}}', mIssues);
  Assert.AreEqual(1, Integer(Length(TSuggestionSettings.From(mSettings).Patterns)));
  Assert.AreEqual('B', TSuggestionSettings.From(mSettings).Patterns[0].After);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  mSettings := Parse('{"suggestions": {"patterns": {}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TSuggestionSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings :=
    TConfigurationParser.ParseLayered('{"suggestions": {"patterns": [{"after": "A", "insert": ["b"]}]}}', '{}',
    mIssues);
  Assert.AreEqual(1, Integer(Length(TSuggestionSettings.From(mSettings).Patterns)), 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"suggestions": {"patterns": [{"after": "A", "insert": ["b"]}]}}',
    '{"suggestions": {}}', mIssues);
  Assert.AreEqual(0, Integer(Length(TSuggestionSettings.From(mSettings).Patterns)), 'Datei ersetzt den Abschnitt');
end;

procedure TSuggestionSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"suggestions": {"patterns": [{"after": "A", "insert": ["b"]}]}}', mIssues);
  mCopy := mSettings;
  TSuggestionSettings.Default.StoreIn(mSettings);
  Assert.AreEqual(1, Integer(Length(TSuggestionSettings.From(mCopy).Patterns)), 'Kopie');
  Assert.AreEqual(0, Integer(Length(TSuggestionSettings.From(mSettings).Patterns)), 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TSuggestionSettingsTests);

end.
