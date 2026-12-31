unit Atlas.Common.History.Internals.CoChange.Settings.Tests;

// Tests des Abschnitts "coChange" von atlas.json (#3921): Atlas.Common.History.Internals.CoChange.Settings liest
// die Regeln "when" ⇒ "then" mit "match" (any, all) und "why"; "then" als Text oder Liste, "when" und "then" sind
// Pflicht, unbekannte Angaben sind Warnungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoChangeSettingsTests = class
  public
    [Test]
    procedure ReadsRuleWithAllMembers;
    [Test]
    procedure ThenIsTextOrList;
    [Test]
    procedure WhenAndThenAreRequired;
    /// <summary>Der Befund nennt die Stelle in der atlas.json, auch wenn davor eine Regel wegfiel.</summary>
    [Test]
    procedure MessageNamesPlaceInFile;
    [Test]
    procedure MatchIsAnyOrAll;
    /// <summary>Eine übersprungene Regel verschiebt die Nummern der übrigen nicht.</summary>
    [Test]
    procedure RuleKnowsItsPlace;
    [Test]
    procedure UnknownEntryIsWarned;
    [Test]
    procedure CoChangeMustBeAListOfObjects;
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
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.History.CoChange,
  Atlas.Common.History.Internals.CoChange.Settings,
  Atlas.Common.Configuration.Parser;

procedure TCoChangeSettingsTests.ReadsRuleWithAllMembers;
var
  mSettings: TServerSettings;
begin
  Assert.AreEqual(0, Integer(Length(TCoChangeSettings.From(SettingsOf('{}')).Rules)), 'Vorgabe: keine Regeln');
  mSettings := SettingsOf('{"coChange": [{"when": "schemas/*.json", "then": ["docs/a.md", "docs/b.md"], ' +
    '"match": "all", "why": "Skript ausführen"}]}');
  Assert.AreEqual(1, Integer(Length(TCoChangeSettings.From(mSettings).Rules)));
  Assert.AreEqual('schemas/*.json', TCoChangeSettings.From(mSettings).Rules[0].When);
  Assert.AreEqual(2, Integer(Length(TCoChangeSettings.From(mSettings).Rules[0].Partners)));
  Assert.AreEqual('docs/b.md', TCoChangeSettings.From(mSettings).Rules[0].Partners[1]);
  Assert.IsTrue(TCoChangeSettings.From(mSettings).Rules[0].MatchAll);
  Assert.AreEqual('Skript ausführen', TCoChangeSettings.From(mSettings).Rules[0].Why);
end;

procedure TCoChangeSettingsTests.ThenIsTextOrList;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := SettingsOf('{"coChange": [{"when": "README.md", "then": " README_DE.md "}]}');
  Assert.AreEqual(1, Integer(Length(TCoChangeSettings.From(mSettings).Rules[0].Partners)));
  Assert.AreEqual('README_DE.md', TCoChangeSettings.From(mSettings).Rules[0].Partners[0]);
  Assert.IsFalse(TCoChangeSettings.From(mSettings).Rules[0].MatchAll, 'Vorgabe any');
  mSettings := Parse('{"coChange": [{"when": "a", "then": 3}]}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'Zahl statt Text, dann ohne then');
  Assert.AreEqual(0, Integer(Length(TCoChangeSettings.From(mSettings).Rules)));
end;

procedure TCoChangeSettingsTests.WhenAndThenAreRequired;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"coChange": [{"then": "b"}, {"when": "a"}, {"when": " ", "then": "b"}, ' +
    '{"when": "a", "then": []}, {"when": "a", "then": ["", " "]}]}', mIssues);
  Assert.AreEqual(5, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.AreEqual(0, Integer(Length(TCoChangeSettings.From(mSettings).Rules)), 'keine brauchbare Regel');
end;

procedure TCoChangeSettingsTests.MessageNamesPlaceInFile;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
  mMisses: TArray<TCoChangeMiss>;
begin
  mSettings := Parse('{"coChange": [{"when": "x"}, {"when": "a", "then": "b"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mMisses := TCoChange.Misses(TCoChangeSettings.From(mSettings).Rules, TArray<string>.Create('a'));
  Assert.AreEqual(1, Integer(Length(mMisses)));
  Assert.Contains(TCoChange.MessageOf(mMisses[0]), 'coChange[1]');
end;

procedure TCoChangeSettingsTests.MatchIsAnyOrAll;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := SettingsOf('{"coChange": [{"when": "a", "then": "b", "match": "any"}]}');
  Assert.IsFalse(TCoChangeSettings.From(mSettings).Rules[0].MatchAll);
  mSettings := Parse('{"coChange": [{"when": "a", "then": "b", "match": "some"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsTrue(mIssues[0].Message.Contains('match'), mIssues[0].Message);
  Assert.AreEqual(1, Integer(Length(TCoChangeSettings.From(mSettings).Rules)), 'die Regel gilt mit any');
  Assert.IsFalse(TCoChangeSettings.From(mSettings).Rules[0].MatchAll);
end;

procedure TCoChangeSettingsTests.RuleKnowsItsPlace;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"coChange": [{"when": "a"}, {"when": "b", "then": "c"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(TCoChangeSettings.From(mSettings).Rules)));
  Assert.AreEqual(1, TCoChangeSettings.From(mSettings).Rules[0].Index);
end;

procedure TCoChangeSettingsTests.UnknownEntryIsWarned;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"coChange": [{"when": "a", "then": "b", "grund": "x"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsFalse(mIssues[0].IsError, 'unbekannte Angabe ist eine Warnung');
  Assert.AreEqual(1, Integer(Length(TCoChangeSettings.From(mSettings).Rules)), 'die Regel bleibt');
end;

procedure TCoChangeSettingsTests.CoChangeMustBeAListOfObjects;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Parse('{"coChange": {"when": "a", "then": "b"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Objekt statt Liste');
  Assert.IsTrue(mIssues[0].IsError);
  Parse('{"coChange": ["a"]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Text statt Objekt');
end;

procedure TCoChangeSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"coChange": [{"when": "a", "then": "b"}]}', '{}',
    mIssues);
  Assert.AreEqual(1, Integer(Length(TCoChangeSettings.From(mSettings).Rules)), 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"coChange": [{"when": "a", "then": "b"}]}',
    '{"coChange": []}', mIssues);
  Assert.AreEqual(0, Integer(Length(TCoChangeSettings.From(mSettings).Rules)), 'Datei ersetzt den Abschnitt');
end;

procedure TCoChangeSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"coChange": [{"when": "a", "then": "b"}]}', mIssues);
  mCopy := mSettings;
  TCoChangeSettings.Default.StoreIn(mSettings);
  Assert.AreEqual(1, Integer(Length(TCoChangeSettings.From(mCopy).Rules)), 'Kopie');
  Assert.AreEqual(0, Integer(Length(TCoChangeSettings.From(mSettings).Rules)), 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoChangeSettingsTests);

end.
