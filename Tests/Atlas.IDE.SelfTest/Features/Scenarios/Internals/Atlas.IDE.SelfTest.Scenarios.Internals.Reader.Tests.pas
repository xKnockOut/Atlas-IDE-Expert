unit Atlas.IDE.SelfTest.Scenarios.Internals.Reader.Tests;

// Tests für das Lesen der Szenariodateien (#3638): gültige Sätze mit allen Schritten, Vergleichen und Stellen;
// jeder Fehler in einem Szenario macht nur dieses ungültig (mit Grund und Zeile), eine unlesbare Datei ein einziges
// ungültiges Szenario; Dateien und Ordner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioReaderTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Kopf des Satzes und die Felder eines Szenarios.</summary>
    [Test]
    procedure ReadsSetAndScenario;
    /// <summary>Project und Zeitgrenze erben die Szenarien vom Satz, wenn sie nichts nennen.</summary>
    [Test]
    procedure ScenariosInheritSetDefaults;
    /// <summary>„readyTimeoutMs“ des Satzes gilt für jedes Szenario; ohne Angabe 0 (Vorgabe des Ablaufs), außerhalb
    /// der Grenzen ist die Datei ungültig.</summary>
    [Test]
    procedure ReadyTimeoutComesFromTheSet;
    /// <summary>Befehl, Taste und Warten mit Bedingung und eigener Zeitgrenze.</summary>
    [Test]
    procedure ReadsAllStepKinds;
    /// <summary>Halten, Abmelden (auch mit Package) und Anmelden mit ihren Angaben.</summary>
    [Test]
    procedure ReadsHoldAndModuleSteps;
    /// <summary>Jede Art Störung mit Name, Dauer und Anzahl; ohne Anzahl einmal.</summary>
    [Test]
    procedure ReadsEveryFault;
    /// <summary>Halten, Module und Störungen mit fehlenden, falschen oder überzähligen Angaben.</summary>
    [Test]
    procedure InvalidHoldModuleAndFaultSteps;
    /// <summary>„forEachModule“ mit und ohne Ausnahmen; ein falscher Aufbau nennt den Grund.</summary>
    [Test]
    procedure ReadsForEachModule;
    /// <summary>Alle Vergleiche, Argument und Höchstzeit in den Erwartungen.</summary>
    [Test]
    procedure ReadsAllCompares;
    /// <summary>Stelle als Zeile und Spalte oder hinter einem Text.</summary>
    [Test]
    procedure ReadsPlaces;
    /// <summary>Ein Handschritt braucht weder Datei noch Erwartung, aber seinen Text.</summary>
    [Test]
    procedure ReadsManualScenario;
    /// <summary>Fehler in den Feldern eines Szenarios nennen den Grund.</summary>
    [Test]
    procedure InvalidFieldsNameTheReason;
    /// <summary>Fehler in Schritten, Erwartungen und Stelle nennen den Grund.</summary>
    [Test]
    procedure InvalidStepsExpectationsAndPlaces;
    /// <summary>Ein Fehler lässt die Kennung stehen, wenn sie lesbar war, sonst gibt es eine laufende Nummer.</summary>
    [Test]
    procedure InvalidScenarioKeepsItsId;
    /// <summary>Eine doppelte Kennung macht das zweite Szenario ungültig.</summary>
    [Test]
    procedure DuplicateIdIsInvalid;
    /// <summary>Die Zeile der Kennung steht im Szenario, auch bei doppelter Kennung und Leerraum.</summary>
    [Test]
    procedure RemembersLineOfId;
    /// <summary>Ein Fehler im Kopf oder kein JSON ergibt ein einziges ungültiges Szenario mit dem Dateinamen.</summary>
    [Test]
    procedure BrokenFileIsOneInvalidScenario;
    /// <summary>Eine fehlende Datei und ein fehlender Ordner.</summary>
    [Test]
    procedure MissingFileAndFolder;
    /// <summary>Alle *.json eines Ordners nach Dateiname, andere Dateien nicht.</summary>
    [Test]
    procedure ReadsFolderInNameOrder;
    /// <summary>Gültige Kennungen und die Namen der Schritte.</summary>
    [Test]
    procedure IdsAndStepKeys;
    /// <summary>„restart“ kennt nur den Prüfpunkt, den der Ablauf selbst misst.</summary>
    [Test]
    procedure RestartNeedsTheHangMeter;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Reader;

const
  cExpect = '"expect":[{"probe":"completion.items","contains":"Create"}]';
  cGood = '{"id":"a.one","title":"One","area":"Completion","file":"Main.pas",' + cExpect + '}';

/// <summary>Eine Datei mit dem Kopf „smoke“ und den Szenarien AScenarios (kommagetrennt).</summary>
function Doc(const AScenarios: string): string;
begin
  Result := '{"set":"smoke","title":"Smoke tests","project":"Demo\\Demo.dproj","timeoutMs":3000,"scenarios":[' +
    AScenarios + ']}';
end;

/// <summary>Das zweite Szenario einer Datei, in der ein gültiges davor steht: So zeigt jeder Fehlerfall auch, dass
/// das Nachbarszenario unberührt bleibt.</summary>
function Second(const AScenario: string): TAtlasScenario;
var
  mSet: TAtlasScenarioSet;
begin
  mSet := TAtlasScenarioReader.ReadText(Doc(cGood + ',' + AScenario), 'smoke.json');
  Assert.AreEqual(2, Integer(Length(mSet.Scenarios)));
  Assert.AreEqual('', mSet.Scenarios[0].Invalid, 'das gültige Szenario davor');
  Result := mSet.Scenarios[1];
end;

/// <summary>Ein Szenario, das alles Nötige hat bis auf das, was AFields (kommagetrennte Felder) ergänzen.</summary>
function WithFields(const AFields: string): string;
begin
  Result := '{"id":"b.bad","title":"Bad","area":"Completion","file":"Main.pas",' + AFields + '}';
end;

procedure AssertInvalid(const AScenario, AReason: string);
var
  mScenario: TAtlasScenario;
begin
  mScenario := Second(AScenario);
  Assert.IsTrue(mScenario.Invalid <> '', 'sollte ungültig sein: ' + AScenario);
  Assert.IsTrue(Pos(AReason, mScenario.Invalid) > 0, 'Grund "' + mScenario.Invalid + '" enthält nicht "' + AReason +
    '"');
end;

{ TAtlasScenarioReaderTests }

procedure TAtlasScenarioReaderTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Scenarios-' + IntToStr(Random(MaxInt)));
end;

procedure TAtlasScenarioReaderTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasScenarioReaderTests.ReadsSetAndScenario;
var
  mSet: TAtlasScenarioSet;
  mScenario: TAtlasScenario;
begin
  mSet := TAtlasScenarioReader.ReadText(Doc(cGood), 'smoke.json');
  Assert.AreEqual('smoke', mSet.Id);
  Assert.AreEqual('Smoke tests', mSet.Title);
  Assert.AreEqual('Demo\Demo.dproj', mSet.Project);
  Assert.AreEqual(3000, mSet.TimeoutMs);
  Assert.AreEqual('smoke.json', mSet.SourceFile);
  Assert.AreEqual(1, Integer(Length(mSet.Scenarios)));
  mScenario := mSet.Scenarios[0];
  Assert.AreEqual('', mScenario.Invalid);
  Assert.AreEqual('a.one', mScenario.Id);
  Assert.AreEqual('One', mScenario.Title);
  Assert.AreEqual('Completion', mScenario.Area);
  Assert.AreEqual('Main.pas', mScenario.FileName);
  Assert.IsTrue(mScenario.NoLogException, 'Ausnahmen im Protokoll gelten als Fehler, wenn nichts anderes steht');
  Assert.IsFalse(mScenario.Manual);
  Assert.AreEqual(0, Integer(Length(mScenario.Steps)));
  Assert.AreEqual('smoke.json', mScenario.SourceFile);
  Assert.AreEqual(1, Integer(Length(mScenario.Expectations)));
  Assert.AreEqual('completion.items', mScenario.Expectations[0].Condition.Probe);
  Assert.IsTrue(mScenario.Expectations[0].Condition.Compare = TAtlasScenarioCompare.Contains);
  Assert.AreEqual('Create', mScenario.Expectations[0].Condition.Text);
  Assert.AreEqual(0, mScenario.Expectations[0].MaxMs);
  Assert.IsTrue(mScenario.Place.Kind = TAtlasScenarioPlaceKind.None);
end;

procedure TAtlasScenarioReaderTests.ScenariosInheritSetDefaults;
var
  mSet: TAtlasScenarioSet;
begin
  mSet := TAtlasScenarioReader.ReadText(Doc(cGood + ',' + WithFields(cExpect + ',"project":"Other.dproj",' +
    '"timeoutMs":800')), 'smoke.json');
  Assert.AreEqual('Demo\Demo.dproj', mSet.Scenarios[0].Project);
  Assert.AreEqual(3000, mSet.Scenarios[0].TimeoutMs);
  Assert.AreEqual('Other.dproj', mSet.Scenarios[1].Project);
  Assert.AreEqual(800, mSet.Scenarios[1].TimeoutMs);
  mSet := TAtlasScenarioReader.ReadText('{"scenarios":[' + cGood + ']}', 'plain.json');
  Assert.AreEqual('plain', mSet.Id, 'ohne "set" der Dateiname');
  Assert.AreEqual('plain', mSet.Title, 'ohne "title" die Kennung');
  Assert.AreEqual('', mSet.Project);
  Assert.AreEqual(TAtlasScenarioReader.cDefaultTimeoutMs, mSet.TimeoutMs);
  Assert.AreEqual(TAtlasScenarioReader.cDefaultTimeoutMs, mSet.Scenarios[0].TimeoutMs);
end;

procedure TAtlasScenarioReaderTests.ReadyTimeoutComesFromTheSet;
var
  mSet: TAtlasScenarioSet;
begin
  mSet := TAtlasScenarioReader.ReadText('{"readyTimeoutMs":900000,"scenarios":[' + cGood + ']}', 'scale.json');
  Assert.AreEqual(900000, mSet.ReadyTimeoutMs);
  Assert.AreEqual(900000, mSet.Scenarios[0].ReadyTimeoutMs);
  mSet := TAtlasScenarioReader.ReadText('{"scenarios":[' + cGood + ']}', 'plain.json');
  Assert.AreEqual(0, mSet.Scenarios[0].ReadyTimeoutMs);
  mSet := TAtlasScenarioReader.ReadText('{"readyTimeoutMs":5,"scenarios":[' + cGood + ']}', 'short.json');
  Assert.AreEqual(1, Integer(Length(mSet.Scenarios)));
  Assert.IsTrue(Pos('readyTimeoutMs', mSet.Scenarios[0].Invalid) > 0, mSet.Scenarios[0].Invalid);
end;

procedure TAtlasScenarioReaderTests.ReadsAllStepKinds;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Second(WithFields('"steps":[{"command":"atlas.completion.invoke"},{"key":"Ctrl+Space"},' +
    '{"waitFor":"completion.items","notEmpty":true},' +
    '{"waitFor":"hover.text","argument":"x","contains":"TFoo","timeoutMs":2500}],' + cExpect));
  Assert.AreEqual('', mScenario.Invalid);
  Assert.AreEqual(4, Integer(Length(mScenario.Steps)));
  Assert.IsTrue(mScenario.Steps[0].Kind = TAtlasScenarioStepKind.Command);
  Assert.AreEqual('atlas.completion.invoke', mScenario.Steps[0].Command);
  Assert.IsTrue(mScenario.Steps[1].Kind = TAtlasScenarioStepKind.Key);
  Assert.AreEqual('Ctrl+Space', mScenario.Steps[1].Command);
  Assert.IsTrue(mScenario.Steps[2].Kind = TAtlasScenarioStepKind.WaitFor);
  Assert.AreEqual('completion.items', mScenario.Steps[2].Condition.Probe);
  Assert.IsTrue(mScenario.Steps[2].Condition.Compare = TAtlasScenarioCompare.NotEmpty);
  Assert.AreEqual(3000, mScenario.Steps[2].TimeoutMs, 'ohne eigene Zeitgrenze die des Szenarios');
  Assert.AreEqual('x', mScenario.Steps[3].Condition.Argument);
  Assert.AreEqual('TFoo', mScenario.Steps[3].Condition.Text);
  Assert.AreEqual(2500, mScenario.Steps[3].TimeoutMs);
end;

procedure TAtlasScenarioReaderTests.ReadsHoldAndModuleSteps;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Second(WithFields('"steps":[{"hold":"module.lateCalls","argument":"atlas.notes","empty":true,' +
    '"forMs":5000},{"unload":"atlas.notes"},{"unload":"atlas.notes","package":true},{"load":"atlas.notes"}],' +
    cExpect));
  Assert.AreEqual('', mScenario.Invalid);
  Assert.AreEqual(4, Integer(Length(mScenario.Steps)));
  Assert.IsTrue(mScenario.Steps[0].Kind = TAtlasScenarioStepKind.Hold);
  Assert.AreEqual('module.lateCalls', mScenario.Steps[0].Condition.Probe);
  Assert.AreEqual('atlas.notes', mScenario.Steps[0].Condition.Argument);
  Assert.IsTrue(mScenario.Steps[0].Condition.Compare = TAtlasScenarioCompare.IsEmpty);
  Assert.AreEqual(5000, mScenario.Steps[0].ForMs);
  Assert.IsTrue(mScenario.Steps[1].Kind = TAtlasScenarioStepKind.Unload);
  Assert.AreEqual('atlas.notes', mScenario.Steps[1].Command);
  Assert.IsFalse(mScenario.Steps[1].WholePackage);
  Assert.IsTrue(mScenario.Steps[2].WholePackage);
  Assert.IsTrue(mScenario.Steps[3].Kind = TAtlasScenarioStepKind.Load);
  Assert.AreEqual('atlas.notes', mScenario.Steps[3].Command);
end;

procedure TAtlasScenarioReaderTests.ReadsEveryFault;
var
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
begin
  mScenario := Second(WithFields('"steps":[{"fault":"server.kill"},{"fault":"server.stall","ms":10000},' +
    '{"fault":"provider.throw","name":"Hover","count":3},{"fault":"module.timerThrow","name":"DesignerBar"},' +
    '{"fault":"module.timerStall","name":"DesignerBar","ms":2500,"count":2}],' + cExpect));
  Assert.AreEqual('', mScenario.Invalid);
  Assert.AreEqual(5, Integer(Length(mScenario.Steps)));
  for mStep in mScenario.Steps do
  begin
    Assert.IsTrue(mStep.Kind = TAtlasScenarioStepKind.Fault);
  end;
  Assert.IsTrue(mScenario.Steps[0].Fault.Kind = TAtlasFaultKind.ServerKill);
  Assert.AreEqual('server.kill', mScenario.Steps[0].Command, 'Name der Störung für Ergebnis und Fenster');
  Assert.IsTrue(mScenario.Steps[1].Fault.Kind = TAtlasFaultKind.ServerStall);
  Assert.AreEqual(10000, mScenario.Steps[1].Fault.Ms);
  Assert.IsTrue(mScenario.Steps[2].Fault.Kind = TAtlasFaultKind.ProviderThrow);
  Assert.AreEqual('Hover', mScenario.Steps[2].Fault.Name);
  Assert.AreEqual(3, mScenario.Steps[2].Fault.Count);
  Assert.IsTrue(mScenario.Steps[3].Fault.Kind = TAtlasFaultKind.TimerThrow);
  Assert.AreEqual(1, mScenario.Steps[3].Fault.Count, 'ohne Anzahl einmal');
  Assert.IsTrue(mScenario.Steps[4].Fault.Kind = TAtlasFaultKind.TimerStall);
  Assert.AreEqual(2500, mScenario.Steps[4].Fault.Ms);
  Assert.AreEqual(2, mScenario.Steps[4].Fault.Count);
end;

procedure TAtlasScenarioReaderTests.InvalidHoldModuleAndFaultSteps;
begin
  AssertInvalid(WithFields('"steps":[{"hold":"p.x","empty":true}],' + cExpect), '"forMs" is missing');
  AssertInvalid(WithFields('"steps":[{"hold":"p.x","empty":true,"forMs":0}],' + cExpect), '"forMs" must be a whole');
  AssertInvalid(WithFields('"steps":[{"hold":"p.x","forMs":100}],' + cExpect), 'needs exactly one of');
  AssertInvalid(WithFields('"steps":[{"hold":"p.x","empty":true,"forMs":100,"timeoutMs":100}],' + cExpect),
    'unknown key "timeoutMs" in a hold step');
  AssertInvalid(WithFields('"steps":[{"unload":""}],' + cExpect), '"unload" must not be empty');
  AssertInvalid(WithFields('"steps":[{"unload":"a","package":1}],' + cExpect), '"package" must be true or false');
  AssertInvalid(WithFields('"steps":[{"load":"a","package":true}],' + cExpect), 'unknown key "package" in a load step');
  AssertInvalid(WithFields('"steps":[{"fault":"server.sleep"}],' + cExpect), 'unknown fault "server.sleep"');
  AssertInvalid(WithFields('"steps":[{"fault":"server.kill","ms":5}],' + cExpect),
    'unknown key "ms" in a server.kill fault');
  AssertInvalid(WithFields('"steps":[{"fault":"server.stall"}],' + cExpect), '"ms" is missing');
  AssertInvalid(WithFields('"steps":[{"fault":"server.stall","ms":100,"name":"x"}],' + cExpect), 'unknown key "name"');
  AssertInvalid(WithFields('"steps":[{"fault":"provider.throw"}],' + cExpect), '"name" is missing');
  AssertInvalid(WithFields('"steps":[{"fault":"provider.throw","name":"x","count":0}],' + cExpect),
    '"count" must be a whole number');
  AssertInvalid(WithFields('"steps":[{"fault":"module.timerStall","name":"x"}],' + cExpect), '"ms" is missing');
end;

procedure TAtlasScenarioReaderTests.ReadsForEachModule;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Second(WithFields('"forEachModule":{"exclude":["atlas.designer","atlas.editor"]},' + cExpect));
  Assert.AreEqual('', mScenario.Invalid);
  Assert.IsTrue(mScenario.ForEachModule);
  Assert.AreEqual(2, Integer(Length(mScenario.ExcludedModules)));
  Assert.AreEqual('atlas.editor', mScenario.ExcludedModules[1]);
  mScenario := Second(WithFields('"forEachModule":{},' + cExpect));
  Assert.IsTrue(mScenario.ForEachModule);
  Assert.AreEqual(0, Integer(Length(mScenario.ExcludedModules)));
  Assert.IsFalse(Second(WithFields(cExpect)).ForEachModule);
  AssertInvalid(WithFields('"forEachModule":true,' + cExpect), '"forEachModule" must be an object');
  AssertInvalid(WithFields('"forEachModule":{"skip":[]},' + cExpect), 'unknown key "skip" in "forEachModule"');
  AssertInvalid(WithFields('"forEachModule":{"exclude":"a"},' + cExpect), '"exclude" must be a list of strings');
  AssertInvalid(WithFields('"forEachModule":{"exclude":["a",1]},' + cExpect), '"exclude" must be a list of strings');
end;

procedure TAtlasScenarioReaderTests.ReadsAllCompares;
var
  mScenario: TAtlasScenario;
  mExpect: TArray<TAtlasScenarioExpectation>;
begin
  mScenario := Second(WithFields('"expect":[' +
    '{"probe":"p.a","contains":"a"},' +
    '{"probe":"p.b","equals":"b"},' +
    '{"probe":"p.c","equals":["x","y"]},' +
    '{"probe":"p.d","item":"c"},' +
    '{"probe":"p.e","count":2},' +
    '{"probe":"p.f","countAtLeast":3},' +
    '{"probe":"p.g","empty":true},' +
    '{"probe":"p.h","notEmpty":true,"argument":"File.pas","maxMs":250},' +
    '{"probe":"p.i","below":500},' +
    '{"probe":"p.j","atLeast":1500}]'));
  Assert.AreEqual('', mScenario.Invalid);
  mExpect := mScenario.Expectations;
  Assert.AreEqual(10, Integer(Length(mExpect)));
  Assert.IsTrue(mExpect[0].Condition.Compare = TAtlasScenarioCompare.Contains);
  Assert.IsTrue(mExpect[1].Condition.Compare = TAtlasScenarioCompare.Same);
  Assert.AreEqual('b', mExpect[1].Condition.Text);
  Assert.IsFalse(mExpect[1].Condition.SameList);
  Assert.IsTrue(mExpect[2].Condition.SameList);
  Assert.AreEqual(2, Integer(Length(mExpect[2].Condition.Texts)));
  Assert.AreEqual('y', mExpect[2].Condition.Texts[1]);
  Assert.IsTrue(mExpect[3].Condition.Compare = TAtlasScenarioCompare.HasItem);
  Assert.AreEqual('c', mExpect[3].Condition.Text);
  Assert.IsTrue(mExpect[4].Condition.Compare = TAtlasScenarioCompare.CountIs);
  Assert.AreEqual(2, mExpect[4].Condition.Number);
  Assert.IsTrue(mExpect[5].Condition.Compare = TAtlasScenarioCompare.CountAtLeast);
  Assert.AreEqual(3, mExpect[5].Condition.Number);
  Assert.IsTrue(mExpect[6].Condition.Compare = TAtlasScenarioCompare.IsEmpty);
  Assert.IsTrue(mExpect[7].Condition.Compare = TAtlasScenarioCompare.NotEmpty);
  Assert.AreEqual('File.pas', mExpect[7].Condition.Argument);
  Assert.AreEqual(250, mExpect[7].MaxMs);
  Assert.IsTrue(mExpect[8].Condition.Compare = TAtlasScenarioCompare.Below);
  Assert.AreEqual(500, mExpect[8].Condition.Number);
  Assert.IsTrue(mExpect[9].Condition.Compare = TAtlasScenarioCompare.AtLeast);
  Assert.AreEqual(1500, mExpect[9].Condition.Number);
end;

procedure TAtlasScenarioReaderTests.ReadsPlaces;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Second(WithFields('"place":{"line":12,"column":7},' + cExpect));
  Assert.AreEqual('', mScenario.Invalid);
  Assert.IsTrue(mScenario.Place.Kind = TAtlasScenarioPlaceKind.Position);
  Assert.AreEqual(12, mScenario.Place.Line);
  Assert.AreEqual(7, mScenario.Place.Column);
  mScenario := Second(WithFields('"place":{"line":5},' + cExpect));
  Assert.AreEqual(1, mScenario.Place.Column, 'ohne Spalte die erste');
  mScenario := Second(WithFields('"place":{"afterText":"x.Create","occurrence":2},' + cExpect));
  Assert.IsTrue(mScenario.Place.Kind = TAtlasScenarioPlaceKind.AfterText);
  Assert.AreEqual('x.Create', mScenario.Place.Text);
  Assert.AreEqual(2, mScenario.Place.Occurrence);
  mScenario := Second(WithFields('"place":{"afterText":"x"},' + cExpect));
  Assert.AreEqual(1, mScenario.Place.Occurrence, 'ohne Angabe das erste Vorkommen');
end;

procedure TAtlasScenarioReaderTests.ReadsManualScenario;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Second('{"id":"m.one","title":"By hand","area":"Hands","manual":true,' +
    '"manualText":"Check the colour of the gutter."}');
  Assert.AreEqual('', mScenario.Invalid);
  Assert.IsTrue(mScenario.Manual);
  Assert.AreEqual('Check the colour of the gutter.', mScenario.ManualText);
  Assert.AreEqual('', mScenario.FileName);
  Assert.AreEqual(0, Integer(Length(mScenario.Expectations)));
end;

procedure TAtlasScenarioReaderTests.InvalidFieldsNameTheReason;
begin
  AssertInvalid(WithFields(cExpect + ',"colour":"red"'), 'unknown key "colour" in a scenario');
  AssertInvalid('{"title":"T","area":"A","file":"M.pas",' + cExpect + '}', '"id" is missing');
  AssertInvalid('{"id":"a b","title":"T","area":"A","file":"M.pas",' + cExpect + '}', 'may only contain');
  AssertInvalid('{"id":"x","area":"A","file":"M.pas",' + cExpect + '}', '"title" is missing');
  AssertInvalid('{"id":"x","title":"T","file":"M.pas",' + cExpect + '}', '"area" is missing');
  AssertInvalid('{"id":"x","title":"T","area":"A",' + cExpect + '}', '"file" is missing');
  AssertInvalid(WithFields('"steps":[{"command":"atlas.x"}]'), 'needs at least one expectation');
  AssertInvalid(WithFields(cExpect + ',"noLogException":"yes"'), '"noLogException" must be true or false');
  AssertInvalid(WithFields(cExpect + ',"timeoutMs":50'), '"timeoutMs" must be a whole number from 100');
  AssertInvalid(WithFields(cExpect + ',"timeoutMs":"slow"'), '"timeoutMs" must be a whole number');
  AssertInvalid('{"id":"m","title":"T","area":"A","manual":true}', '"manualText" is missing');
  AssertInvalid(WithFields('"steps":["x"],' + cExpect), '"steps" must be a list of objects');
  AssertInvalid(WithFields('"expect":"x"'), '"expect" must be a list of objects');
end;

procedure TAtlasScenarioReaderTests.InvalidStepsExpectationsAndPlaces;
begin
  AssertInvalid(WithFields('"steps":[{"command":"a","key":"b"}],' + cExpect),
    'exactly one of command, key, waitFor, hold, unload, load, fault');
  AssertInvalid(WithFields('"steps":[{}],' + cExpect), 'exactly one of command, key, waitFor');
  AssertInvalid(WithFields('"steps":[{"command":"a","argument":"b"}],' + cExpect),
    'unknown key "argument" in a command step');
  AssertInvalid(WithFields('"steps":[{"waitFor":"p.x","file":"b"}],' + cExpect), 'in a waitFor step');
  AssertInvalid(WithFields('"steps":[{"waitFor":"p.x"}],' + cExpect), 'needs exactly one of');
  AssertInvalid(WithFields('"steps":[{"command":""}],' + cExpect), '"command" must not be empty');
  AssertInvalid(WithFields('"steps":[{"key":"Ctrl+Foo"}],' + cExpect), 'unknown key combination "Ctrl+Foo"');
  AssertInvalid(WithFields('"expect":[{"probe":"p.a","contain":"x"}]'), 'unknown key "contain" in an expectation');
  AssertInvalid(WithFields('"expect":[{"probe":"p.a","contains":"x","count":1}]'), 'needs exactly one of');
  AssertInvalid(WithFields('"expect":[{"probe":"p.a"}]'), 'needs exactly one of');
  AssertInvalid(WithFields('"expect":[{"contains":"x"}]'), '"probe" is missing');
  AssertInvalid(WithFields('"expect":[{"probe":"p.a","contains":5}]'), '"contains" must be a string');
  AssertInvalid(WithFields('"expect":[{"probe":"p.a","equals":["x",5]}]'), 'only strings');
  AssertInvalid(WithFields('"expect":[{"probe":"p.a","count":-1}]'), '"count" must be a whole number');
  AssertInvalid(WithFields('"expect":[{"probe":"p.a","empty":false}]'), '"empty" must be true');
  AssertInvalid(WithFields('"expect":[{"probe":"p.a","empty":true,"maxMs":0}]'), '"maxMs" must be a whole number');
  AssertInvalid(WithFields('"place":{"line":1,"afterText":"x"},' + cExpect), '"place" needs either');
  AssertInvalid(WithFields('"place":{"column":1},' + cExpect), '"place" needs either');
  AssertInvalid(WithFields('"place":{"afterText":"x","column":2},' + cExpect), 'has no "column"');
  AssertInvalid(WithFields('"place":{"line":1,"occurrence":2},' + cExpect), 'has no "occurrence"');
  AssertInvalid(WithFields('"place":{"line":0},' + cExpect), '"line" must be a whole number');
  AssertInvalid(WithFields('"place":{"row":1},' + cExpect), 'unknown key "row" in "place"');
  AssertInvalid(WithFields('"place":"x",' + cExpect), '"place" must be an object');
end;

procedure TAtlasScenarioReaderTests.InvalidScenarioKeepsItsId;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Second(WithFields(cExpect + ',"colour":"red"'));
  Assert.AreEqual('b.bad', mScenario.Id, 'die Kennung war lesbar');
  Assert.AreEqual('Bad', mScenario.Title);
  mScenario := Second('{"title":"T","area":"A","file":"M.pas",' + cExpect + '}');
  Assert.AreEqual('scenario-2', mScenario.Id, 'ohne Kennung die laufende Nummer');
  Assert.AreEqual('scenario-2', mScenario.Title, 'und als Titel');
  mScenario := Second('{"id":"c.only"}');
  Assert.AreEqual('c.only', mScenario.Id);
  Assert.AreEqual('c.only', mScenario.Title, 'ohne Titel die Kennung');
  Assert.AreEqual(TAtlasScenarioReader.cFileArea, mScenario.Area, 'ohne Bereich der der Dateien');
end;

procedure TAtlasScenarioReaderTests.DuplicateIdIsInvalid;
var
  mSet: TAtlasScenarioSet;
begin
  mSet := TAtlasScenarioReader.ReadText(Doc(cGood + ',' + cGood), 'smoke.json');
  Assert.AreEqual('', mSet.Scenarios[0].Invalid);
  Assert.AreEqual('duplicate id "a.one"', mSet.Scenarios[1].Invalid);
end;

procedure TAtlasScenarioReaderTests.RemembersLineOfId;
var
  mText: string;
  mSet: TAtlasScenarioSet;
begin
  mText := '{"set":"s","scenarios":[' + #10 +
    cGood + ',' + #10 +
    cGood + ',' + #10 +
    StringReplace(cGood, '"id":"a.one"', '"id" :  "b.two"', []) + ']}';
  mSet := TAtlasScenarioReader.ReadText(mText, 'lines.json');
  Assert.AreEqual(2, mSet.Scenarios[0].SourceLine);
  Assert.AreEqual(3, mSet.Scenarios[1].SourceLine, 'doppelte Kennung: die eigene Zeile');
  Assert.AreEqual(4, mSet.Scenarios[2].SourceLine, 'Leerraum um den Doppelpunkt');
end;

procedure TAtlasScenarioReaderTests.BrokenFileIsOneInvalidScenario;
var
  mSet: TAtlasScenarioSet;
begin
  mSet := TAtlasScenarioReader.ReadText('not json', 'x.json');
  Assert.AreEqual(1, Integer(Length(mSet.Scenarios)));
  Assert.AreEqual('x.json', mSet.Scenarios[0].Id);
  Assert.AreEqual(TAtlasScenarioReader.cFileArea, mSet.Scenarios[0].Area);
  Assert.IsTrue(Pos('not a JSON object', mSet.Scenarios[0].Invalid) > 0);
  Assert.AreEqual(1, mSet.Scenarios[0].SourceLine);
  mSet := TAtlasScenarioReader.ReadText('', 'x.json');
  Assert.IsTrue(Pos('not a JSON object', mSet.Scenarios[0].Invalid) > 0, 'leere Datei');
  mSet := TAtlasScenarioReader.ReadText('[]', 'x.json');
  Assert.IsTrue(Pos('not a JSON object', mSet.Scenarios[0].Invalid) > 0, 'ein Array statt eines Objekts');
  mSet := TAtlasScenarioReader.ReadText('{"unknown":1,"scenarios":[]}', 'x.json');
  Assert.IsTrue(Pos('unknown key "unknown" in the file', mSet.Scenarios[0].Invalid) > 0);
  mSet := TAtlasScenarioReader.ReadText('{"set":"s"}', 'x.json');
  Assert.IsTrue(Pos('"scenarios" must be a list', mSet.Scenarios[0].Invalid) > 0);
  mSet := TAtlasScenarioReader.ReadText('{"scenarios":[1]}', 'x.json');
  Assert.IsTrue(Pos('only objects', mSet.Scenarios[0].Invalid) > 0);
  mSet := TAtlasScenarioReader.ReadText('{"set":"s","timeoutMs":5,"scenarios":[]}', 'x.json');
  Assert.IsTrue(Pos('"timeoutMs" must be a whole number', mSet.Scenarios[0].Invalid) > 0);
  mSet := TAtlasScenarioReader.ReadText('{"scenarios":[]}', 'empty.json');
  Assert.AreEqual(0, Integer(Length(mSet.Scenarios)), 'ein Satz ohne Szenarien ist gültig');
end;

procedure TAtlasScenarioReaderTests.MissingFileAndFolder;
var
  mSet: TAtlasScenarioSet;
begin
  mSet := TAtlasScenarioReader.ReadFile(TPath.Combine(FFolder, 'missing.json'));
  Assert.AreEqual(1, Integer(Length(mSet.Scenarios)));
  Assert.IsTrue(Pos('cannot read the file', mSet.Scenarios[0].Invalid) > 0);
  Assert.AreEqual('missing.json', mSet.Scenarios[0].Id);
  Assert.AreEqual(0, Integer(Length(TAtlasScenarioReader.ReadFolder(FFolder))), 'kein Ordner, keine Sätze');
end;

procedure TAtlasScenarioReaderTests.ReadsFolderInNameOrder;
var
  mSets: TArray<TAtlasScenarioSet>;
begin
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'b.json'), '{"set":"second","scenarios":[' + cGood + ']}',
    TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(FFolder, 'a.json'), '{"set":"first","scenarios":[]}', TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(FFolder, 'c.txt'), 'x', TEncoding.UTF8);
  mSets := TAtlasScenarioReader.ReadFolder(FFolder);
  Assert.AreEqual(2, Integer(Length(mSets)));
  Assert.AreEqual('first', mSets[0].Id);
  Assert.AreEqual('second', mSets[1].Id);
  Assert.AreEqual('a.one', mSets[1].Scenarios[0].Id);
  Assert.AreEqual(TPath.Combine(FFolder, 'b.json'), mSets[1].SourceFile);
end;

procedure TAtlasScenarioReaderTests.RestartNeedsTheHangMeter;
const
  cText = '{"set": "x", "title": "x", "project": "p.dproj", "scenarios": [{"id": "a", "title": "a", "area": "a", ' +
    '"file": "a.pas", "steps": [{"restart": "%s"}], "expect": [{"probe": "hang.max", "below": 5}]}]}';
var
  mSet: TAtlasScenarioSet;
begin
  mSet := TAtlasScenarioReader.ReadText(Format(cText, ['hang.max']), 'x.json');
  Assert.AreEqual('', mSet.Scenarios[0].Invalid);
  Assert.AreEqual(Ord(TAtlasScenarioStepKind.Restart), Ord(mSet.Scenarios[0].Steps[0].Kind));
  mSet := TAtlasScenarioReader.ReadText(Format(cText, ['guard.tripped']), 'x.json');
  Assert.AreNotEqual('', mSet.Scenarios[0].Invalid);
end;

procedure TAtlasScenarioReaderTests.IdsAndStepKeys;
var
  mKeys: TArray<string>;
begin
  Assert.IsTrue(TAtlasScenarioReader.IsValidId('a.one-2_x'));
  Assert.IsTrue(TAtlasScenarioReader.IsValidId('1abc'));
  Assert.IsFalse(TAtlasScenarioReader.IsValidId(''));
  Assert.IsFalse(TAtlasScenarioReader.IsValidId('.a'));
  Assert.IsFalse(TAtlasScenarioReader.IsValidId('-a'));
  Assert.IsFalse(TAtlasScenarioReader.IsValidId('_a'));
  Assert.IsFalse(TAtlasScenarioReader.IsValidId('a b'));
  Assert.IsFalse(TAtlasScenarioReader.IsValidId('a"b'));
  Assert.IsFalse(TAtlasScenarioReader.IsValidId('ä'));
  mKeys := TAtlasScenarioReader.StepKeys;
  Assert.AreEqual(8, Integer(Length(mKeys)));
  Assert.AreEqual('command', mKeys[0]);
  Assert.AreEqual('key', mKeys[1]);
  Assert.AreEqual('waitFor', mKeys[2]);
  Assert.AreEqual('hold', mKeys[3]);
  Assert.AreEqual('unload', mKeys[4]);
  Assert.AreEqual('load', mKeys[5]);
  Assert.AreEqual('fault', mKeys[6]);
  Assert.AreEqual('restart', mKeys[7]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioReaderTests);

end.
