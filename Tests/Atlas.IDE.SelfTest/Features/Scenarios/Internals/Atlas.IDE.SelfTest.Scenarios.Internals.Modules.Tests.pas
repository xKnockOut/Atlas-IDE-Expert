unit Atlas.IDE.SelfTest.Scenarios.Internals.Modules.Tests;

// Tests für „forEachModule“ (#3926): Aus einem Szenario wird je Modul eins, {module} steht für dessen Kennung,
// ausgenommene Module und Szenarien ohne „forEachModule“ bleiben, wie sie sind.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioModulesTests = class
  public
    /// <summary>Je Modul ein Szenario an derselben Stelle der Liste; die Nachbarn bleiben.</summary>
    [Test]
    procedure MakesOneScenarioPerModule;
    /// <summary>{module} wird in Titel, Schritten, Bedingungen und Erwartungen ersetzt.</summary>
    [Test]
    procedure ReplacesThePlaceholderEverywhere;
    /// <summary>Ausgenommene Module fehlen, ohne Rücksicht auf Groß- und Kleinschreibung.</summary>
    [Test]
    procedure LeavesOutExcludedModules;
    /// <summary>Ohne Module (Base gibt sie nicht her) wird das Szenario ungültig, statt still zu fehlen.</summary>
    [Test]
    procedure WithoutModulesTheScenarioIsInvalid;
    /// <summary>Ein ungültiges Szenario bleibt, damit sein Grund einmal erscheint.</summary>
    [Test]
    procedure KeepsAnInvalidScenario;
    /// <summary>Zwei Szenarien je Modul teilen sich keine Felder: Ein Schritt des einen ändert den des anderen
    /// nicht.</summary>
    [Test]
    procedure ScenariosDoNotShareTheirSteps;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Reader,
  Atlas.IDE.SelfTest.Scenarios.Internals.Modules;

const
  cExpect = '"expect":[{"probe":"module.state","argument":"{module}","empty":true}]';
  cHead = '"area":"Modules","file":"Main.pas",';
  cPlain = '{"id":"plain","title":"Plain {module}",' + cHead + cExpect + '}';
  cEach = '{"id":"unload","title":"Unload {module}","forEachModule":{"exclude":["Atlas.Designer"]},' + cHead +
    '"steps":[{"unload":"{module}"},{"hold":"module.lateCalls","argument":"{module}","empty":true,"forMs":500},' +
    '{"waitFor":"p.x","equals":["{module}","b"]},{"load":"{module}"}],' + cExpect + '}';

/// <summary>Der Satz aus den Szenarien AScenarios (kommagetrennt), aufgeteilt auf AModules.</summary>
function Expanded(const AScenarios: string; const AModules: TArray<string>): TArray<TAtlasScenario>;
begin
  Result := TAtlasScenarioModules.Expand(TAtlasScenarioReader.ReadText('{"scenarios":[' + AScenarios + ']}',
    'unload.json').Scenarios, AModules);
end;

{ TAtlasScenarioModulesTests }

procedure TAtlasScenarioModulesTests.MakesOneScenarioPerModule;
var
  mScenarios: TArray<TAtlasScenario>;
begin
  mScenarios := Expanded(cPlain + ',' + cEach + ',' + '{"id":"last","title":"Last",' + cHead + cExpect + '}',
    TArray<string>.Create('atlas.notes', 'atlas.bookmarks'));
  Assert.AreEqual(4, Integer(Length(mScenarios)));
  Assert.AreEqual('plain', mScenarios[0].Id);
  Assert.AreEqual('Plain {module}', mScenarios[0].Title, 'ohne forEachModule bleibt der Text');
  Assert.AreEqual('unload.atlas.notes', mScenarios[1].Id);
  Assert.AreEqual('unload.atlas.bookmarks', mScenarios[2].Id);
  Assert.AreEqual('last', mScenarios[3].Id);
  Assert.AreEqual('', mScenarios[1].Invalid);
  Assert.IsFalse(mScenarios[1].ForEachModule, 'schon aufgeteilt');
  Assert.AreEqual(mScenarios[1].SourceLine, mScenarios[2].SourceLine);
end;

procedure TAtlasScenarioModulesTests.ReplacesThePlaceholderEverywhere;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Expanded(cEach, TArray<string>.Create('atlas.notes'))[0];
  Assert.AreEqual('Unload atlas.notes', mScenario.Title);
  Assert.AreEqual('atlas.notes', mScenario.Steps[0].Command);
  Assert.AreEqual('atlas.notes', mScenario.Steps[1].Condition.Argument);
  Assert.AreEqual('module.lateCalls', mScenario.Steps[1].Condition.Probe);
  Assert.AreEqual('atlas.notes', mScenario.Steps[2].Condition.Texts[0]);
  Assert.AreEqual('b', mScenario.Steps[2].Condition.Texts[1]);
  Assert.AreEqual('atlas.notes', mScenario.Steps[3].Command);
  Assert.AreEqual('atlas.notes', mScenario.Expectations[0].Condition.Argument);
end;

procedure TAtlasScenarioModulesTests.LeavesOutExcludedModules;
var
  mScenarios: TArray<TAtlasScenario>;
begin
  mScenarios := Expanded(cEach, TArray<string>.Create('atlas.designer', 'atlas.notes'));
  Assert.AreEqual(1, Integer(Length(mScenarios)));
  Assert.AreEqual('unload.atlas.notes', mScenarios[0].Id);
end;

procedure TAtlasScenarioModulesTests.WithoutModulesTheScenarioIsInvalid;
var
  mScenarios: TArray<TAtlasScenario>;
begin
  mScenarios := Expanded(cEach, nil);
  Assert.AreEqual(1, Integer(Length(mScenarios)));
  Assert.AreEqual('unload', mScenarios[0].Id);
  Assert.AreEqual(TAtlasScenarioModules.cNoModules, mScenarios[0].Invalid);
  mScenarios := Expanded(cEach, TArray<string>.Create('atlas.designer'));
  Assert.AreEqual(TAtlasScenarioModules.cNoModules, mScenarios[0].Invalid, 'alle ausgenommen');
end;

procedure TAtlasScenarioModulesTests.KeepsAnInvalidScenario;
var
  mScenarios: TArray<TAtlasScenario>;
begin
  mScenarios := Expanded('{"id":"bad","title":"Bad","forEachModule":{},"area":"Modules","file":"Main.pas"}',
    TArray<string>.Create('atlas.notes', 'atlas.bookmarks'));
  Assert.AreEqual(1, Integer(Length(mScenarios)));
  Assert.AreEqual('bad', mScenarios[0].Id);
  Assert.IsTrue(Pos('at least one expectation', mScenarios[0].Invalid) > 0, mScenarios[0].Invalid);
end;

procedure TAtlasScenarioModulesTests.ScenariosDoNotShareTheirSteps;
var
  mScenarios: TArray<TAtlasScenario>;
begin
  mScenarios := Expanded(cEach, TArray<string>.Create('atlas.notes', 'atlas.bookmarks'));
  mScenarios[0].Steps[0].Command := 'x';
  mScenarios[0].Steps[2].Condition.Texts[0] := 'x';
  mScenarios[0].Expectations[0].Condition.Argument := 'x';
  Assert.AreEqual('atlas.bookmarks', mScenarios[1].Steps[0].Command);
  Assert.AreEqual('atlas.bookmarks', mScenarios[1].Steps[2].Condition.Texts[0]);
  Assert.AreEqual('atlas.bookmarks', mScenarios[1].Expectations[0].Condition.Argument);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioModulesTests);

end.
