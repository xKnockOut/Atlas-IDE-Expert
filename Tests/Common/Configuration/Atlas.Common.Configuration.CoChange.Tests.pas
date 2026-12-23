unit Atlas.Common.Configuration.CoChange.Tests;

// Tests des Abschnitts "coChange" von atlas.json (#3921): Atlas.Common.Configuration.Internals.CoChangeOptions liest
// die Regeln "when" ⇒ "then" mit "match" (any, all) und "why"; "then" als Text oder Liste, "when" und "then" sind
// Pflicht, unbekannte Angaben sind Warnungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConfigurationCoChangeTests = class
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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.History.CoChange,
  Atlas.Common.Configuration.Internals.CoChangeOptions;

procedure TConfigurationCoChangeTests.ReadsRuleWithAllMembers;
var
  mSettings: TServerSettings;
begin
  Assert.AreEqual(0, Integer(Length(SettingsOf('{}').CoChange)), 'Vorgabe: keine Regeln');
  mSettings := SettingsOf('{"coChange": [{"when": "schemas/*.json", "then": ["docs/a.md", "docs/b.md"], ' +
    '"match": "all", "why": "Skript ausführen"}]}');
  Assert.AreEqual(1, Integer(Length(mSettings.CoChange)));
  Assert.AreEqual('schemas/*.json', mSettings.CoChange[0].When);
  Assert.AreEqual(2, Integer(Length(mSettings.CoChange[0].Partners)));
  Assert.AreEqual('docs/b.md', mSettings.CoChange[0].Partners[1]);
  Assert.IsTrue(mSettings.CoChange[0].MatchAll);
  Assert.AreEqual('Skript ausführen', mSettings.CoChange[0].Why);
end;

procedure TConfigurationCoChangeTests.ThenIsTextOrList;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := SettingsOf('{"coChange": [{"when": "README.md", "then": " README_DE.md "}]}');
  Assert.AreEqual(1, Integer(Length(mSettings.CoChange[0].Partners)));
  Assert.AreEqual('README_DE.md', mSettings.CoChange[0].Partners[0]);
  Assert.IsFalse(mSettings.CoChange[0].MatchAll, 'Vorgabe any');
  mSettings := Parse('{"coChange": [{"when": "a", "then": 3}]}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)), 'Zahl statt Text, dann ohne then');
  Assert.AreEqual(0, Integer(Length(mSettings.CoChange)));
end;

procedure TConfigurationCoChangeTests.WhenAndThenAreRequired;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"coChange": [{"then": "b"}, {"when": "a"}, {"when": " ", "then": "b"}, ' +
    '{"when": "a", "then": []}, {"when": "a", "then": ["", " "]}]}', mIssues);
  Assert.AreEqual(5, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.AreEqual(0, Integer(Length(mSettings.CoChange)), 'keine brauchbare Regel');
end;

procedure TConfigurationCoChangeTests.MessageNamesPlaceInFile;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
  mMisses: TArray<TCoChangeMiss>;
begin
  mSettings := Parse('{"coChange": [{"when": "x"}, {"when": "a", "then": "b"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mMisses := TCoChange.Misses(mSettings.CoChange, TArray<string>.Create('a'));
  Assert.AreEqual(1, Integer(Length(mMisses)));
  Assert.Contains(TCoChange.MessageOf(mMisses[0]), 'coChange[1]');
end;

procedure TConfigurationCoChangeTests.MatchIsAnyOrAll;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := SettingsOf('{"coChange": [{"when": "a", "then": "b", "match": "any"}]}');
  Assert.IsFalse(mSettings.CoChange[0].MatchAll);
  mSettings := Parse('{"coChange": [{"when": "a", "then": "b", "match": "some"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsTrue(mIssues[0].Message.Contains('match'), mIssues[0].Message);
  Assert.AreEqual(1, Integer(Length(mSettings.CoChange)), 'die Regel gilt mit any');
  Assert.IsFalse(mSettings.CoChange[0].MatchAll);
end;

procedure TConfigurationCoChangeTests.RuleKnowsItsPlace;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"coChange": [{"when": "a"}, {"when": "b", "then": "c"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mSettings.CoChange)));
  Assert.AreEqual(1, mSettings.CoChange[0].Index);
end;

procedure TConfigurationCoChangeTests.UnknownEntryIsWarned;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{"coChange": [{"when": "a", "then": "b", "grund": "x"}]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsFalse(mIssues[0].IsError, 'unbekannte Angabe ist eine Warnung');
  Assert.AreEqual(1, Integer(Length(mSettings.CoChange)), 'die Regel bleibt');
end;

procedure TConfigurationCoChangeTests.CoChangeMustBeAListOfObjects;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Parse('{"coChange": {"when": "a", "then": "b"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Objekt statt Liste');
  Assert.IsTrue(mIssues[0].IsError);
  Parse('{"coChange": ["a"]}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)), 'Text statt Objekt');
end;

initialization
  TDUnitX.RegisterTestFixture(TConfigurationCoChangeTests);

end.
