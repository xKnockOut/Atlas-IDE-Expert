unit Atlas.IDE.Tests.Testing.Internals.Explorer.Tests;

// Tests des Baummodells im Fenster „Atlas-Tests“ (#1776): Knoten, Stand,
// Zähler und Dauer, ignorierte und veraltete Tests, Filter und Suche,
// Namen für --run einer Mehrfachauswahl, Einzelheiten und Stacktrace.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestExplorerTests = class
  public
    [Test]
    procedure BuildsTreeWithTallies;
    [Test]
    procedure StatesAndCounters;
    [Test]
    procedure IgnoredTestDoesNotCount;
    [Test]
    procedure StalePassedIsGrey;
    [Test]
    procedure FilterKeepsPathToMatches;
    [Test]
    procedure SearchMatchesFullName;
    [Test]
    procedure RowsLinkVisibleParents;
    [Test]
    procedure RunNamesSkipChildrenOfSelected;
    [Test]
    procedure UnitsSortedByName;
    [Test]
    procedure StackLinesTakeLongestUnit;
    [Test]
    procedure DetailLinesOfFailure;
    [Test]
    procedure DetailLinesWithoutRun;
    [Test]
    procedure MergedReplacesByName;
    [Test]
    procedure FlakyFilterAndMark;
    [Test]
    procedure FlakyDetailLines;
    [Test]
    procedure SlowerMarkOnTestAndCases;
    [Test]
    procedure ChangesFilterAndMark;
    [Test]
    procedure ChangeCountsCountTestsOnly;
    [Test]
    procedure ChangeDetailLine;
    [Test]
    procedure FilterChangeMapsOnlyComparisonFilters;
    [Test]
    procedure HungTestHasOwnState;
    [Test]
    procedure HungCaseAndFixtureAreMarked;
    [Test]
    procedure HungShowsUnderFailedFilter;
    [Test]
    procedure NoHungMarkWithoutHang;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestExplorerChoiceTests = class
  public
    [Test]
    procedure ProjectKeepsChoiceThenActiveThenFirst;
    [Test]
    procedure StatusInOrder;
    [Test]
    procedure StaleCountAndDetailName;
    [Test]
    procedure DebugSelectionOfOneAndMany;
    [Test]
    procedure SeriesSubjectAndShuffleNames;
    [Test]
    procedure HungLineNamesFirstHungNode;
    [Test]
    procedure BenchmarkNamesOfChosenNodes;
    [Test]
    procedure TraceStepsAreOnePerFixture;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestExplorerLayoutTests = class
  public
    [Test]
    procedure KeepsWantedHeightWithRoom;
    [Test]
    procedure ShrinksToKeepTreeMinimum;
    [Test]
    procedure NeverBelowDetailsMinimum;
    [Test]
    procedure SharesTooLittleSpaceByMinimums;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Stale,
  Atlas.IDE.Tests.Testing.Internals.Flaky,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Series,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Internals.Explorer,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.IDE.Tests.Testing.Internals.RunChanges,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

const
  cFile = 'C:\Projekt\Demo.Tests.pas';
  // Indizes der Knoten von DemoUnit in Build.
  cUnitNode = 0;
  cFixtureNode = 1;
  cAddiert = 2;
  cTeilt = 3;
  cEins = 4;
  cZwei = 5;
  cSpaeter = 6;

function DemoLines: TArray<string>;
begin
  Result := TArray<string>.Create(
    'unit Demo.Tests;',
    'interface',
    'uses DUnitX.TestFramework;',
    'type',
    '  [TestFixture]',
    '  TRechnerTests = class',
    '  public',
    '    [Test]',
    '    procedure Addiert;',
    '    [Test]',
    '    [TestCase(''Eins'', ''1'')]',
    '    [TestCase(''Zwei'', ''2'')]',
    '    procedure Teilt(A: Integer);',
    '    [Test]',
    '    [Ignore(''später'')]',
    '    procedure Spaeter;',
    '  end;',
    'implementation',
    'procedure TRechnerTests.Addiert;',
    'begin',
    'end;',
    'procedure TRechnerTests.Teilt(A: Integer);',
    'begin',
    'end;',
    'procedure TRechnerTests.Spaeter;',
    'begin',
    'end;',
    'end.');
end;

function DemoUnit(const AStaleKeys: TArray<string>): TAtlasTestUnitInput;
begin
  Result := Default(TAtlasTestUnitInput);
  Result.FileName := cFile;
  Result.Found := TDUnitXSource.Scan(DemoLines);
  Result.StaleKeys := AStaleKeys;
end;

function CaseOf(const AMethod, ACase: string; AOutcome: TTestOutcome; ADurationMs: Int64): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := 'Demo.Tests';
  Result.Fixture := 'TRechnerTests';
  Result.Method := AMethod;
  Result.CaseName := ACase;
  Result.FullName := TDUnitXCommandLine.CaseName('Demo.Tests', 'TRechnerTests', AMethod, ACase);
  Result.Outcome := AOutcome;
  Result.DurationMs := ADurationMs;
end;

/// <summary>Addiert bestanden (12 ms), Teilt.Eins fehlgeschlagen (3 ms), Teilt.Zwei nicht gelaufen.</summary>
function DemoResults: TArray<TTestCaseResult>;
var
  mFailed: TTestCaseResult;
begin
  mFailed := CaseOf('Teilt', 'Eins', TTestOutcome.Failed, 3);
  mFailed.Message := 'Expected 2 but got 3';
  mFailed.HasValues := True;
  mFailed.Expected := '2';
  mFailed.Actual := '3';
  mFailed.StackTrace := 'DUnitX.Assert 120' + #10 + 'Demo.Tests 22 +1 TRechnerTests.Teilt';
  Result := TArray<TTestCaseResult>.Create(CaseOf('Addiert', '', TTestOutcome.Passed, 12), mFailed);
end;

function DemoNodes: TArray<TAtlasTestNode>;
begin
  Result := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil)), DemoResults);
end;

function RowTexts: TAtlasTestRowTexts;
begin
  Result := Default(TAtlasTestRowTexts);
  Result.Ignored := '%s (ignoriert)';
  Result.DecimalSeparator := ',';
end;

function DetailTexts: TAtlasTestDetailTexts;
begin
  Result := Default(TAtlasTestDetailTexts);
  Result.Passed := 'Bestanden (%s)';
  Result.NotRun := 'Noch nicht gelaufen.';
  Result.Skipped := 'Übersprungen: %s';
  Result.Message := 'Meldung: %s';
  Result.Expected := 'Erwartet: %s';
  Result.Actual := 'Erhalten: %s';
  Result.Stack := 'Stacktrace:';
  Result.DecimalSeparator := ',';
end;

{ TAtlasTestExplorerTests }

procedure TAtlasTestExplorerTests.BuildsTreeWithTallies;
var
  mNodes: TArray<TAtlasTestNode>;
begin
  mNodes := DemoNodes;
  Assert.AreEqual(7, Integer(Length(mNodes)), 'Unit, Fixture, Addiert, Teilt, zwei Fälle, Spaeter');
  Assert.AreEqual<TAtlasTestNodeKind>(TAtlasTestNodeKind.TestUnit, mNodes[cUnitNode].Kind);
  Assert.AreEqual(-1, mNodes[cUnitNode].Parent);
  Assert.AreEqual('Demo.Tests', mNodes[cUnitNode].Caption);
  Assert.AreEqual(cUnitNode, mNodes[cFixtureNode].Parent);
  Assert.AreEqual('TRechnerTests', mNodes[cFixtureNode].Caption);
  Assert.AreEqual(cFixtureNode, mNodes[cTeilt].Parent);
  Assert.AreEqual(cTeilt, mNodes[cZwei].Parent);
  Assert.AreEqual<TAtlasTestNodeKind>(TAtlasTestNodeKind.TestCase, mNodes[cZwei].Kind);
  Assert.AreEqual('Demo.Tests.TRechnerTests.Teilt.Zwei', mNodes[cZwei].FullName);
  Assert.AreEqual(18, mNodes[cAddiert].Line, 'Sprung zum Methodenkopf im implementation-Teil');
  Assert.AreEqual(11, mNodes[cZwei].Line, 'Sprung zum [TestCase] des Falls');
  // Spaeter ist ignoriert: drei Tests (Addiert und zwei Fälle), zwei mit Ergebnis.
  Assert.AreEqual(3, mNodes[cFixtureNode].Tally.Total);
  Assert.AreEqual(2, mNodes[cFixtureNode].Tally.Ran);
  Assert.AreEqual(1, mNodes[cFixtureNode].Tally.Passed);
  Assert.AreEqual(1, mNodes[cFixtureNode].Tally.Failed);
  Assert.AreEqual(Int64(15), mNodes[cUnitNode].Tally.DurationMs, 'Summe der Dauer');
  Assert.AreEqual(Int64(12), mNodes[cUnitNode].Tally.SlowestMs, 'langsamster Test');
end;

procedure TAtlasTestExplorerTests.StatesAndCounters;
var
  mNodes: TArray<TAtlasTestNode>;
  mTotal, mPassed, mFailed, mNotRun: Integer;
begin
  mNodes := DemoNodes;
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.Passed, TAtlasTestExplorer.StateOf(mNodes[cAddiert]));
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.Failed, TAtlasTestExplorer.StateOf(mNodes[cEins]));
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.NotRun, TAtlasTestExplorer.StateOf(mNodes[cZwei]));
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.Failed, TAtlasTestExplorer.StateOf(mNodes[cTeilt]), 'ein Fall rot');
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.Failed, TAtlasTestExplorer.StateOf(mNodes[cFixtureNode]));
  Assert.AreEqual('1/3', TAtlasTestExplorer.Counter(mNodes[cFixtureNode]));
  Assert.AreEqual('TRechnerTests · 1/3 · 15 ms', TAtlasTestExplorer.RowText(mNodes[cFixtureNode], RowTexts));
  Assert.AreEqual('Addiert · 12 ms', TAtlasTestExplorer.RowText(mNodes[cAddiert], RowTexts),
    'ein einzelner Test ohne Zähler');
  Assert.AreEqual('Teilt · 0/2 · 3 ms', TAtlasTestExplorer.RowText(mNodes[cTeilt], RowTexts));
  Assert.AreEqual('Zwei', TAtlasTestExplorer.RowText(mNodes[cZwei], RowTexts), 'ohne Lauf ohne Dauer');
  TAtlasTestExplorer.Totals(mNodes, mTotal, mPassed, mFailed, mNotRun);
  Assert.AreEqual(3, mTotal);
  Assert.AreEqual(1, mPassed);
  Assert.AreEqual(1, mFailed);
  Assert.AreEqual(1, mNotRun);
end;

procedure TAtlasTestExplorerTests.IgnoredTestDoesNotCount;
var
  mNodes: TArray<TAtlasTestNode>;
begin
  mNodes := DemoNodes;
  Assert.IsTrue(mNodes[cSpaeter].Ignored);
  Assert.AreEqual(0, mNodes[cSpaeter].Tally.Total);
  Assert.AreEqual('Spaeter (ignoriert)', TAtlasTestExplorer.RowText(mNodes[cSpaeter], RowTexts));
  Assert.IsFalse(mNodes[cFixtureNode].Ignored, 'Fixture mit anderen Tests');
end;

procedure TAtlasTestExplorerTests.StalePassedIsGrey;
var
  mNodes: TArray<TAtlasTestNode>;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(
    TArray<string>.Create(TAtlasTestStamps.KeyOf('Demo.Tests', 'TRechnerTests', 'Addiert')))), DemoResults);
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.Stale, TAtlasTestExplorer.StateOf(mNodes[cAddiert]), 'bestanden, aber veraltet');
  Assert.AreEqual('0/3', TAtlasTestExplorer.Counter(mNodes[cFixtureNode]), 'veraltet zählt nicht als bestanden');
end;

procedure TAtlasTestExplorerTests.FilterKeepsPathToMatches;
var
  mNodes: TArray<TAtlasTestNode>;
  mVisible: TArray<Boolean>;
begin
  mNodes := DemoNodes;
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.Failed], '', 500);
  Assert.IsTrue(mVisible[cEins], 'fehlgeschlagener Fall');
  Assert.IsTrue(mVisible[cTeilt] and mVisible[cFixtureNode] and mVisible[cUnitNode], 'Weg dorthin');
  Assert.IsFalse(mVisible[cAddiert]);
  Assert.IsFalse(mVisible[cZwei]);
  Assert.IsFalse(mVisible[cSpaeter]);
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.NotRun], '', 500);
  Assert.IsTrue(mVisible[cZwei], 'nicht gelaufen');
  Assert.IsFalse(mVisible[cSpaeter], 'ignoriert gilt nicht als nicht gelaufen');
  Assert.IsFalse(mVisible[cEins]);
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.Slow], '', 10);
  Assert.IsTrue(mVisible[cAddiert], '12 ms über 10 ms');
  Assert.IsFalse(mVisible[cEins], '3 ms');
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.Failed, TAtlasTestFilter.Slow], '', 10);
  Assert.IsTrue(mVisible[cAddiert] and mVisible[cEins], 'mehrere Filter mit oder');
  mVisible := TAtlasTestExplorer.Visible(mNodes, [], '', 500);
  Assert.IsTrue(mVisible[cSpaeter] and mVisible[cZwei] and mVisible[cAddiert], 'ohne Filter alles');
end;

procedure TAtlasTestExplorerTests.SearchMatchesFullName;
var
  mNodes: TArray<TAtlasTestNode>;
  mVisible: TArray<Boolean>;
begin
  mNodes := DemoNodes;
  mVisible := TAtlasTestExplorer.Visible(mNodes, [], 'ZWEI', 500);
  Assert.IsTrue(mVisible[cZwei], 'ohne Groß-/Kleinschreibung');
  Assert.IsTrue(mVisible[cTeilt] and mVisible[cFixtureNode] and mVisible[cUnitNode]);
  Assert.IsFalse(mVisible[cEins]);
  Assert.IsFalse(mVisible[cAddiert]);
  mVisible := TAtlasTestExplorer.Visible(mNodes, [], 'rechner', 500);
  Assert.IsTrue(mVisible[cAddiert] and mVisible[cEins] and mVisible[cSpaeter], 'Fixture im Namen: alle darunter');
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.Failed], 'addiert', 500);
  Assert.IsFalse(mVisible[cUnitNode], 'Filter und Suche zugleich: kein Treffer');
end;

procedure TAtlasTestExplorerTests.RowsLinkVisibleParents;
var
  mNodes: TArray<TAtlasTestNode>;
  mRows: TArray<TAtlasTestRow>;
begin
  mNodes := DemoNodes;
  mRows := TAtlasTestExplorer.Rows(mNodes, TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.Failed], '', 500),
    RowTexts);
  Assert.AreEqual(4, Integer(Length(mRows)), 'Unit, Fixture, Teilt, Eins');
  Assert.AreEqual(-1, mRows[0].Parent);
  Assert.AreEqual(0, mRows[1].Parent);
  Assert.AreEqual(1, mRows[2].Parent);
  Assert.AreEqual(2, mRows[3].Parent);
  Assert.AreEqual(cEins, mRows[3].Node);
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.Failed, mRows[3].State);
  Assert.AreEqual('Eins · 3 ms', mRows[3].Text);
end;

procedure TAtlasTestExplorerTests.RunNamesSkipChildrenOfSelected;
var
  mUnits: TArray<TAtlasTestUnitInput>;
  mNodes: TArray<TAtlasTestNode>;
  mNames, mExpected: TArray<string>;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil));
  mNodes := TAtlasTestExplorer.Build(mUnits, nil);
  // Fixture und ein Fall darin: nur die Fixture.
  mNames := TAtlasTestExplorer.RunNames(mUnits, mNodes, TArray<Integer>.Create(cEins, cFixtureNode));
  mExpected := TDUnitXCommandLine.RunNames(mUnits[0].Found, 0, -1, -1);
  Assert.AreEqual(Integer(Length(mExpected)), Integer(Length(mNames)));
  Assert.AreEqual(mExpected[0], mNames[0]);
  // Test und ein Fall eines anderen Tests: beide, keiner doppelt.
  mNames := TAtlasTestExplorer.RunNames(mUnits, mNodes, TArray<Integer>.Create(cAddiert, cEins, cAddiert));
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('Demo.Tests.TRechnerTests.Addiert', mNames[0]);
  Assert.AreEqual('Demo.Tests.TRechnerTests.Teilt.Eins', mNames[1]);
  // Die Testunit: alle Fixtures.
  mNames := TAtlasTestExplorer.RunNames(mUnits, mNodes, TArray<Integer>.Create(cUnitNode));
  Assert.AreEqual(mExpected[0], mNames[0]);
  Assert.AreEqual(0, Integer(Length(TAtlasTestExplorer.RunNames(mUnits, mNodes, nil))), 'ohne Auswahl nichts');
end;

procedure TAtlasTestExplorerTests.UnitsSortedByName;
var
  mFirst, mSecond: TAtlasTestUnitInput;
  mNodes: TArray<TAtlasTestNode>;
  mLines: TArray<string>;
begin
  mFirst := DemoUnit(nil);
  mLines := DemoLines;
  mLines[0] := 'unit Alpha.Tests;';
  mSecond := Default(TAtlasTestUnitInput);
  mSecond.FileName := 'C:\Projekt\Alpha.Tests.pas';
  mSecond.Found := TDUnitXSource.Scan(mLines);
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(mFirst, mSecond), nil);
  Assert.AreEqual('Alpha.Tests', mNodes[0].Caption);
  Assert.AreEqual(1, mNodes[0].UnitIndex, 'Index in die Eingabe bleibt');
  Assert.AreEqual('Demo.Tests', mNodes[7].Caption);
  Assert.AreEqual(7, mNodes[8].Parent);
end;

procedure TAtlasTestExplorerTests.StackLinesTakeLongestUnit;
var
  mRefs: TArray<TAtlasTestUnitRef>;
  mLines: TArray<TAtlasTestStackLine>;
begin
  SetLength(mRefs, 2);
  mRefs[0].UnitName := 'Demo';
  mRefs[0].FileName := 'C:\Projekt\Demo.pas';
  mRefs[1].UnitName := 'Demo.Tests';
  mRefs[1].FileName := cFile;
  mLines := TAtlasTestExplorer.StackLines('DUnitX.Assert 120' + #13#10 + 'Demo.Tests 22 +1 TRechnerTests.Teilt' + #10 +
    'Demo.pas:7' + #10 + #10, mRefs);
  Assert.AreEqual(3, Integer(Length(mLines)), 'leere Zeilen fallen weg');
  Assert.AreEqual('', mLines[0].FileName, 'DUnitX ist keine Unit des Projekts');
  Assert.AreEqual(-1, mLines[0].Line);
  Assert.AreEqual('DUnitX.Assert 120', mLines[0].Text, 'ohne Zeilenende');
  Assert.AreEqual(cFile, mLines[1].FileName, 'Demo.Tests statt Demo');
  Assert.AreEqual(21, mLines[1].Line);
  Assert.AreEqual('C:\Projekt\Demo.pas', mLines[2].FileName);
  Assert.AreEqual(6, mLines[2].Line);
end;

procedure TAtlasTestExplorerTests.DetailLinesOfFailure;
var
  mNodes: TArray<TAtlasTestNode>;
  mUnits: TArray<TAtlasTestUnitInput>;
  mRefs: TArray<TAtlasTestUnitRef>;
  mLines: TArray<TAtlasTestStackLine>;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil));
  mNodes := TAtlasTestExplorer.Build(mUnits, DemoResults);
  SetLength(mRefs, 1);
  mRefs[0].UnitName := 'Demo.Tests';
  mRefs[0].FileName := cFile;
  // Der Test Teilt: der Fehlschlag seines Falls zuerst.
  mLines := TAtlasTestExplorer.DetailLines(TAtlasTestExplorer.ResultsOf(mNodes[cTeilt], mUnits, DemoResults), mRefs,
    DetailTexts);
  Assert.AreEqual(6, Integer(Length(mLines)));
  Assert.AreEqual('Meldung: Expected 2 but got 3', mLines[0].Text);
  Assert.AreEqual('Erwartet: 2', mLines[1].Text);
  Assert.AreEqual('Erhalten: 3', mLines[2].Text);
  Assert.AreEqual('Stacktrace:', mLines[3].Text);
  Assert.AreEqual(cFile, mLines[5].FileName);
  Assert.AreEqual(21, mLines[5].Line);
  mLines := TAtlasTestExplorer.DetailLines(TAtlasTestExplorer.ResultsOf(mNodes[cAddiert], mUnits, DemoResults), mRefs,
    DetailTexts);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('Bestanden (12 ms)', mLines[0].Text);
end;

procedure TAtlasTestExplorerTests.DetailLinesWithoutRun;
var
  mNodes: TArray<TAtlasTestNode>;
  mUnits: TArray<TAtlasTestUnitInput>;
  mLines: TArray<TAtlasTestStackLine>;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil));
  mNodes := TAtlasTestExplorer.Build(mUnits, DemoResults);
  Assert.AreEqual(0, Integer(Length(TAtlasTestExplorer.ResultsOf(mNodes[cZwei], mUnits, DemoResults))));
  Assert.AreEqual(0, Integer(Length(TAtlasTestExplorer.ResultsOf(mNodes[cUnitNode], mUnits, DemoResults))),
    'eine Testunit hat keine Einzelheiten');
  mLines := TAtlasTestExplorer.DetailLines(nil, nil, DetailTexts);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual('Noch nicht gelaufen.', mLines[0].Text);
end;

procedure TAtlasTestExplorerTests.MergedReplacesByName;
var
  mOld, mFresh, mMerged: TArray<TTestCaseResult>;
begin
  mOld := DemoResults;
  mFresh := TArray<TTestCaseResult>.Create(CaseOf('Teilt', 'Eins', TTestOutcome.Passed, 4));
  mFresh[0].FullName := LowerCase(mFresh[0].FullName);
  mMerged := TAtlasTestRun.Merged(mOld, mFresh);
  Assert.AreEqual(2, Integer(Length(mMerged)), 'Fall ersetzt, nicht doppelt');
  Assert.AreEqual('Addiert', mMerged[0].Method);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Passed, mMerged[1].Outcome, 'neues Ergebnis hinten');
end;

/// <summary>DemoUnit, in der Teilt wackelt: grün, rot, grün, rot.</summary>
function FlakyUnit: TAtlasTestUnitInput;
var
  mFlaky: TAtlasFlakyTest;
begin
  Result := DemoUnit(nil);
  mFlaky := Default(TAtlasFlakyTest);
  mFlaky.Key := TAtlasTestStamps.KeyOf('Demo.Tests', 'TRechnerTests', 'Teilt');
  mFlaky.Results := TArray<Boolean>.Create(True, False, True, False);
  mFlaky.Failed := 2;
  mFlaky.LastMessage := 'Expected 2 but got 3' + #10 + 'bei Zeile 7';
  Result.Flaky := TArray<TAtlasFlakyTest>.Create(mFlaky);
end;

procedure TAtlasTestExplorerTests.FlakyFilterAndMark;
var
  mNodes: TArray<TAtlasTestNode>;
  mVisible: TArray<Boolean>;
  mTexts: TAtlasTestRowTexts;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(FlakyUnit), DemoResults);
  Assert.AreEqual(1, mNodes[cTeilt].Flaky);
  Assert.AreEqual(1, mNodes[cEins].Flaky, 'jeder Fall wackelt mit seinem Test');
  Assert.AreEqual(1, mNodes[cFixtureNode].Flaky, 'Fälle zählen nicht extra');
  Assert.AreEqual(1, mNodes[cUnitNode].Flaky);
  Assert.AreEqual(0, mNodes[cAddiert].Flaky);
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.Flaky], '', 500);
  Assert.IsTrue(mVisible[cEins] and mVisible[cZwei] and mVisible[cTeilt], 'Teilt mit seinen Fällen');
  Assert.IsTrue(mVisible[cFixtureNode] and mVisible[cUnitNode], 'Weg dorthin');
  Assert.IsFalse(mVisible[cAddiert]);
  Assert.IsFalse(mVisible[cSpaeter]);
  mVisible := TAtlasTestExplorer.Visible(DemoNodes, [TAtlasTestFilter.Flaky], '', 500);
  Assert.IsFalse(mVisible[cUnitNode], 'ohne Verlauf wackelt nichts');
  mTexts := RowTexts;
  mTexts.Flaky := '%s · wackelt';
  Assert.AreEqual('Zwei · wackelt', TAtlasTestExplorer.RowText(mNodes[cZwei], mTexts));
  Assert.AreEqual('Addiert · 12 ms', TAtlasTestExplorer.RowText(mNodes[cAddiert], mTexts));
  Assert.AreEqual('TRechnerTests · 1/3 · 15 ms', TAtlasTestExplorer.RowText(mNodes[cFixtureNode], mTexts),
    'Fixture ohne Marke');
end;

/// <summary>DemoUnit, in der Teilt um das 3,1fache langsamer geworden ist (#2398).</summary>
function SlowerUnit: TAtlasTestUnitInput;
var
  mTrend: TAtlasTestTrend;
begin
  Result := DemoUnit(nil);
  mTrend := Default(TAtlasTestTrend);
  mTrend.Key := TAtlasTestStamps.KeyOf('Demo.Tests', 'TRechnerTests', 'Teilt');
  mTrend.Factor10 := 31;
  mTrend.Slower := True;
  Result.Slowdowns := TArray<TAtlasTestTrend>.Create(mTrend);
end;

procedure TAtlasTestExplorerTests.SlowerMarkOnTestAndCases;
var
  mNodes: TArray<TAtlasTestNode>;
  mTexts: TAtlasTestRowTexts;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(SlowerUnit), DemoResults);
  Assert.AreEqual(31, mNodes[cTeilt].SlowFactor10);
  Assert.AreEqual(31, mNodes[cEins].SlowFactor10, 'jeder Fall teilt die Marke seines Tests');
  Assert.AreEqual(0, mNodes[cAddiert].SlowFactor10);
  Assert.AreEqual(0, mNodes[cFixtureNode].SlowFactor10, 'Fixture und Unit zeigen keine Marke');
  mTexts := RowTexts;
  Assert.AreEqual('Teilt · 0/2 · 3 ms', TAtlasTestExplorer.RowText(mNodes[cTeilt], mTexts), 'ohne Text keine Marke');
  mTexts.Slower := '%s · %s× langsamer';
  Assert.AreEqual('Teilt · 0/2 · 3 ms · 3,1× langsamer', TAtlasTestExplorer.RowText(mNodes[cTeilt], mTexts));
  Assert.AreEqual('Addiert · 12 ms', TAtlasTestExplorer.RowText(mNodes[cAddiert], mTexts));
  Assert.AreEqual('TRechnerTests · 1/3 · 15 ms', TAtlasTestExplorer.RowText(mNodes[cFixtureNode], mTexts));
end;

function ChangeEntry(const AMethod: string; AChange: TAtlasTestChange; APassed: Boolean): TAtlasTestChangeEntry;
begin
  Result := Default(TAtlasTestChangeEntry);
  Result.Key := TAtlasTestStamps.KeyOf('Demo.Tests', 'TRechnerTests', AMethod);
  Result.Change := AChange;
  Result.Passed := APassed;
  Result.BeforeUtc := EncodeDate(2026, 12, 9) + EncodeTime(11, 2, 0, 0);
  Result.BeforePassed := not APassed;
end;

/// <summary>DemoUnit mit der Einteilung nach dem letzten Lauf: Addiert neu rot, Teilt wieder grün.</summary>
function ChangesUnit: TAtlasTestUnitInput;
begin
  Result := DemoUnit(nil);
  Result.Changes := TArray<TAtlasTestChangeEntry>.Create(ChangeEntry('Addiert', TAtlasTestChange.NewRed, False),
    ChangeEntry('Teilt', TAtlasTestChange.Fixed, True));
end;

procedure TAtlasTestExplorerTests.ChangesFilterAndMark;
var
  mNodes: TArray<TAtlasTestNode>;
  mVisible: TArray<Boolean>;
  mTexts: TAtlasTestRowTexts;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(ChangesUnit), DemoResults);
  Assert.AreEqual(1, mNodes[cAddiert].Changes[TAtlasTestChange.NewRed]);
  Assert.AreEqual(1, mNodes[cTeilt].Changes[TAtlasTestChange.Fixed]);
  Assert.AreEqual(1, mNodes[cEins].Changes[TAtlasTestChange.Fixed], 'jeder Fall teilt die Einteilung seines Tests');
  Assert.AreEqual(1, mNodes[cFixtureNode].Changes[TAtlasTestChange.NewRed], 'Fixture zählt ihre Tests');
  Assert.AreEqual(1, mNodes[cFixtureNode].Changes[TAtlasTestChange.Fixed], 'Fälle zählen nicht extra');
  Assert.AreEqual(1, mNodes[cUnitNode].Changes[TAtlasTestChange.NewRed]);
  Assert.AreEqual(0, mNodes[cSpaeter].Changes[TAtlasTestChange.NewRed]);
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.NewRed], '', 500);
  Assert.IsTrue(mVisible[cAddiert] and mVisible[cFixtureNode] and mVisible[cUnitNode], 'neu rot samt Weg');
  Assert.IsFalse(mVisible[cTeilt] or mVisible[cEins] or mVisible[cSpaeter]);
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.Fixed], '', 500);
  Assert.IsTrue(mVisible[cTeilt] and mVisible[cEins] and mVisible[cZwei], 'wieder grün mit seinen Fällen');
  Assert.IsFalse(mVisible[cAddiert]);
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.StillRed, TAtlasTestFilter.Changed], '', 500);
  Assert.IsFalse(mVisible[cUnitNode], 'nichts weiter rot und nichts geändert');
  mVisible := TAtlasTestExplorer.Visible(DemoNodes, [TAtlasTestFilter.NewRed], '', 500);
  Assert.IsFalse(mVisible[cUnitNode], 'ohne Vergleich ist nichts neu rot');
  mTexts := RowTexts;
  mTexts.Changes[TAtlasTestChange.NewRed] := '%s · neu rot';
  mTexts.Changes[TAtlasTestChange.Fixed] := '%s · wieder grün';
  Assert.AreEqual('Addiert · 12 ms · neu rot', TAtlasTestExplorer.RowText(mNodes[cAddiert], mTexts));
  Assert.AreEqual('Zwei · wieder grün', TAtlasTestExplorer.RowText(mNodes[cZwei], mTexts));
  Assert.AreEqual('TRechnerTests · 1/3 · 15 ms', TAtlasTestExplorer.RowText(mNodes[cFixtureNode], mTexts),
    'Fixture ohne Marke');
  mTexts.Changes[TAtlasTestChange.NewRed] := '';
  Assert.AreEqual('Addiert · 12 ms', TAtlasTestExplorer.RowText(mNodes[cAddiert], mTexts), 'ohne Text keine Marke');
end;

procedure TAtlasTestExplorerTests.FilterChangeMapsOnlyComparisonFilters;
var
  mChange: TAtlasTestChange;
  mFilter: TAtlasTestFilter;
  mFound: Integer;
begin
  mFound := 0;
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    if TAtlasTestFilterChange.Change(mFilter, mChange) then
    begin
      Inc(mFound);
    end;
  end;
  Assert.AreEqual(5, mFound, 'fünf Filter der Kopfzeile');
  Assert.IsTrue(TAtlasTestFilterChange.Change(TAtlasTestFilter.NewRed, mChange) and
    (mChange = TAtlasTestChange.NewRed));
  Assert.IsTrue(TAtlasTestFilterChange.Change(TAtlasTestFilter.StillGreen, mChange) and
    (mChange = TAtlasTestChange.StillGreen));
  Assert.IsTrue(TAtlasTestFilterChange.Change(TAtlasTestFilter.Changed, mChange) and
    (mChange = TAtlasTestChange.Changed));
  Assert.IsFalse(TAtlasTestFilterChange.Change(TAtlasTestFilter.Flaky, mChange), 'Wackelnde gehören nicht dazu');
  Assert.IsFalse(TAtlasTestFilterChange.Change(TAtlasTestFilter.Failed, mChange));
end;

procedure TAtlasTestExplorerTests.ChangeCountsCountTestsOnly;
var
  mNodes: TArray<TAtlasTestNode>;
  mCounts: TAtlasTestChangeCounts;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(ChangesUnit), DemoResults);
  mCounts := TAtlasTestExplorer.ChangeCounts(mNodes);
  Assert.AreEqual(1, mCounts[TAtlasTestChange.NewRed]);
  Assert.AreEqual(1, mCounts[TAtlasTestChange.Fixed], 'Teilt mit seinen zwei Fällen zählt einmal');
  Assert.AreEqual(0, mCounts[TAtlasTestChange.StillGreen]);
  mCounts := TAtlasTestExplorer.ChangeCounts(DemoNodes);
  Assert.AreEqual(0, mCounts[TAtlasTestChange.NewRed]);
end;

procedure TAtlasTestExplorerTests.ChangeDetailLine;
var
  mNodes: TArray<TAtlasTestNode>;
  mUnits: TArray<TAtlasTestUnitInput>;
  mEntry: TAtlasTestChangeEntry;
  mTexts: TAtlasTestChangeTexts;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(ChangesUnit);
  mNodes := TAtlasTestExplorer.Build(mUnits, DemoResults);
  Assert.IsTrue(TAtlasTestExplorer.ChangeOf(mNodes[cAddiert], mUnits, mEntry));
  Assert.IsTrue(mEntry.Change = TAtlasTestChange.NewRed);
  Assert.IsTrue(TAtlasTestExplorer.ChangeOf(mNodes[cZwei], mUnits, mEntry), 'Fall: Einteilung seines Tests');
  Assert.IsTrue(mEntry.Change = TAtlasTestChange.Fixed);
  Assert.IsFalse(TAtlasTestExplorer.ChangeOf(mNodes[cFixtureNode], mUnits, mEntry), 'Fixture hat keine');
  Assert.IsFalse(TAtlasTestExplorer.ChangeOf(mNodes[cSpaeter], mUnits, mEntry), 'ohne Einteilung');
  mTexts := Default(TAtlasTestChangeTexts);
  mTexts[TAtlasTestChange.NewRed] := 'Neu rot, war grün um %s';
  Assert.IsTrue(TAtlasTestExplorer.ChangeOf(mNodes[cAddiert], mUnits, mEntry));
  Assert.AreEqual('Neu rot, war grün um 11:02', TAtlasTestRunChanges.Line(mEntry, '11:02', mTexts));
  Assert.IsTrue(TAtlasTestExplorer.ChangeOf(mNodes[cTeilt], mUnits, mEntry));
  Assert.AreEqual('', TAtlasTestRunChanges.Line(mEntry, '11:02', mTexts), 'ohne Text keine Zeile');
end;

function HungOn(AKind: TAtlasTestRunningKind; const AName: string; ASeconds: Integer): TArray<TAtlasTestHung>;
begin
  Result := TArray<TAtlasTestHung>.Create(Default(TAtlasTestHung));
  Result[0].Running.Kind := AKind;
  Result[0].Running.Name := AName;
  Result[0].Seconds := ASeconds;
end;

procedure TAtlasTestExplorerTests.HungTestHasOwnState;
var
  mNodes: TArray<TAtlasTestNode>;
  mTexts: TAtlasTestRowTexts;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil)), DemoResults,
    HungOn(TAtlasTestRunningKind.Test, 'Demo.Tests.TRechnerTests.Addiert', 60));
  Assert.AreEqual(60, mNodes[cAddiert].HungSeconds);
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.Hung, TAtlasTestExplorer.StateOf(mNodes[cAddiert]),
    'eigener Stand, auch wenn ein älteres Ergebnis grün war');
  Assert.AreEqual(0, mNodes[cTeilt].HungSeconds);
  Assert.AreEqual(0, mNodes[cFixtureNode].HungSeconds, 'die Fixture hängt nicht, nur ihr Test');
  mTexts := RowTexts;
  mTexts.Hung := '%s · hängt seit %d s';
  Assert.AreEqual('Addiert · 12 ms · hängt seit 60 s', TAtlasTestExplorer.RowText(mNodes[cAddiert], mTexts));
  Assert.AreEqual('Teilt · 0/2 · 3 ms', TAtlasTestExplorer.RowText(mNodes[cTeilt], mTexts));
end;

procedure TAtlasTestExplorerTests.HungCaseAndFixtureAreMarked;
var
  mNodes: TArray<TAtlasTestNode>;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil)), DemoResults,
    HungOn(TAtlasTestRunningKind.Test, 'Demo.Tests.TRechnerTests.Teilt.Zwei', 45));
  Assert.AreEqual(45, mNodes[cZwei].HungSeconds, 'der Fall');
  Assert.AreEqual(0, mNodes[cEins].HungSeconds, 'anderer Fall');
  Assert.AreEqual(0, mNodes[cTeilt].HungSeconds, 'die Methode steht nur über ihre Fälle da');
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil)), DemoResults,
    HungOn(TAtlasTestRunningKind.FixtureSetup, 'Demo.Tests.TRechnerTests', 30));
  Assert.AreEqual(30, mNodes[cFixtureNode].HungSeconds, 'hängt das Setup, hängt die Fixture');
  Assert.AreEqual<TAtlasTestNodeState>(TAtlasTestNodeState.Hung, TAtlasTestExplorer.StateOf(mNodes[cFixtureNode]));
  Assert.AreEqual(0, mNodes[cAddiert].HungSeconds);
  Assert.AreEqual(0, mNodes[cUnitNode].HungSeconds);
end;

procedure TAtlasTestExplorerTests.HungShowsUnderFailedFilter;
var
  mNodes: TArray<TAtlasTestNode>;
  mVisible: TArray<Boolean>;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil)), DemoResults,
    HungOn(TAtlasTestRunningKind.Test, 'Demo.Tests.TRechnerTests.Addiert', 60));
  mVisible := TAtlasTestExplorer.Visible(mNodes, [TAtlasTestFilter.Failed], '', 500);
  Assert.IsTrue(mVisible[cAddiert], 'ein hängender Test gehört zu den Fehlschlägen, die man sucht');
  Assert.IsTrue(mVisible[cEins], 'fehlgeschlagener Fall weiter da');
end;

procedure TAtlasTestExplorerTests.NoHungMarkWithoutHang;
var
  mNodes: TArray<TAtlasTestNode>;
  mNode: TAtlasTestNode;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil)), DemoResults,
    HungOn(TAtlasTestRunningKind.Test, 'Anders.Tests.TAnders.Test', 60));
  for mNode in mNodes do
  begin
    Assert.AreEqual(0, mNode.HungSeconds, mNode.FullName);
  end;
end;

procedure TAtlasTestExplorerTests.FlakyDetailLines;
var
  mUnits: TArray<TAtlasTestUnitInput>;
  mNodes: TArray<TAtlasTestNode>;
  mFlaky: TAtlasFlakyTest;
  mTexts: TAtlasTestFlakyTexts;
  mLines: TArray<TAtlasTestStackLine>;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(FlakyUnit);
  mNodes := TAtlasTestExplorer.Build(mUnits, DemoResults);
  Assert.IsFalse(TAtlasTestExplorer.FlakyOf(mNodes[cAddiert], mUnits, mFlaky));
  Assert.IsTrue(TAtlasTestExplorer.FlakyOf(mNodes[cZwei], mUnits, mFlaky), 'Fall: Verlauf seines Tests');
  mTexts := Default(TAtlasTestFlakyTexts);
  mTexts.Summary := 'Wackelt: %s (%d von %d rot)';
  mTexts.Since := 'Rumpf unverändert seit %s';
  mTexts.Message := 'Letzte Fehlermeldung: %s';
  mTexts.PassedDot := '+';
  mTexts.FailedDot := '-';
  mLines := TAtlasTestExplorer.FlakyLines(mFlaky, '13.11.2026 09:00', mTexts);
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual('Wackelt: +-+- (2 von 4 rot)', mLines[0].Text);
  Assert.AreEqual('Rumpf unverändert seit 13.11.2026 09:00', mLines[1].Text);
  Assert.AreEqual('Letzte Fehlermeldung: Expected 2 but got 3', mLines[2].Text, 'nur die erste Zeile');
  Assert.AreEqual(-1, mLines[0].Line);
  Assert.AreEqual(2, Integer(Length(TAtlasTestExplorer.FlakyLines(mFlaky, '', mTexts))), 'ohne Zeitpunkt');
end;


{ TAtlasTestExplorerChoiceTests }

procedure TAtlasTestExplorerChoiceTests.ProjectKeepsChoiceThenActiveThenFirst;
var
  mProjects: TArray<string>;
begin
  mProjects := TArray<string>.Create('A.dproj', 'B.dproj');
  Assert.AreEqual('b.dproj', TAtlasTestExplorerChoice.Project('b.dproj', mProjects, 'A.dproj'), 'Wahl bleibt');
  Assert.AreEqual('B.dproj', TAtlasTestExplorerChoice.Project('Weg.dproj', mProjects, 'B.dproj'), 'aktives');
  Assert.AreEqual('A.dproj', TAtlasTestExplorerChoice.Project('', mProjects, 'Kein.dproj'), 'sonst das erste');
  Assert.AreEqual('', TAtlasTestExplorerChoice.Project('A.dproj', nil, 'A.dproj'), 'ohne Testprojekte');
end;

procedure TAtlasTestExplorerChoiceTests.StatusInOrder;
begin
  Assert.AreEqual<TAtlasTestExplorerStatus>(TAtlasTestExplorerStatus.Running,
    TAtlasTestExplorerChoice.Status(True, '', 0), 'Lauf geht vor');
  Assert.AreEqual<TAtlasTestExplorerStatus>(TAtlasTestExplorerStatus.NoProject,
    TAtlasTestExplorerChoice.Status(False, '', 3));
  Assert.AreEqual<TAtlasTestExplorerStatus>(TAtlasTestExplorerStatus.NoTests,
    TAtlasTestExplorerChoice.Status(False, 'A.dproj', 0));
  Assert.AreEqual<TAtlasTestExplorerStatus>(TAtlasTestExplorerStatus.Summary,
    TAtlasTestExplorerChoice.Status(False, 'A.dproj', 3));
end;

procedure TAtlasTestExplorerChoiceTests.StaleCountAndDetailName;
var
  mNodes: TArray<TAtlasTestNode>;
begin
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(
    TArray<string>.Create(TAtlasTestStamps.KeyOf('Demo.Tests', 'TRechnerTests', 'Addiert')))), DemoResults);
  Assert.AreEqual(1, TAtlasTestExplorerChoice.StaleCount(mNodes));
  Assert.AreEqual(0, TAtlasTestExplorerChoice.StaleCount(DemoNodes));
  Assert.AreEqual('', TAtlasTestExplorerChoice.DetailName(mNodes, cUnitNode), 'Testunit ohne Einzelheiten');
  Assert.AreEqual(mNodes[cAddiert].FullName, TAtlasTestExplorerChoice.DetailName(mNodes, cAddiert));
  Assert.AreEqual('', TAtlasTestExplorerChoice.DetailName(mNodes, Length(mNodes)));
  Assert.AreEqual('', TAtlasTestExplorerChoice.DetailName(mNodes, -1));
end;

procedure TAtlasTestExplorerChoiceTests.DebugSelectionOfOneAndMany;
var
  mUnits: TArray<TAtlasTestUnitInput>;
  mNodes: TArray<TAtlasTestNode>;
  mSelection: TAtlasTestSelection;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil));
  mNodes := TAtlasTestExplorer.Build(mUnits, nil);
  mSelection := TAtlasTestExplorerChoice.DebugSelection(mUnits, mNodes, TArray<Integer>.Create(cAddiert));
  Assert.AreEqual('Addiert', mSelection.Method);
  Assert.IsTrue(mSelection.BreakLine >= 0, 'ein Test: Haltepunkt am Anfang');
  Assert.AreEqual(1, Integer(Length(mSelection.Names)));
  mSelection := TAtlasTestExplorerChoice.DebugSelection(mUnits, mNodes, TArray<Integer>.Create(cAddiert, cEins));
  Assert.AreEqual(-1, mSelection.BreakLine, 'mehrere Tests: kein Haltepunkt');
  Assert.AreEqual(2, Integer(Length(mSelection.Names)));
  mSelection := TAtlasTestExplorerChoice.DebugSelection(mUnits, mNodes, TArray<Integer>.Create(cUnitNode));
  Assert.AreEqual('TRechnerTests', mSelection.Fixture, 'Testunit über ihre erste Fixture');
  Assert.AreEqual(-1, mSelection.BreakLine);
end;

procedure TAtlasTestExplorerChoiceTests.HungLineNamesFirstHungNode;
var
  mNodes: TArray<TAtlasTestNode>;
begin
  Assert.AreEqual('', TAtlasTestExplorerChoice.HungLine(DemoNodes, '%s hängt seit %d s'), 'nichts hängt');
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil)), DemoResults,
    HungOn(TAtlasTestRunningKind.Test, 'Demo.Tests.TRechnerTests.Teilt.Zwei', 45));
  Assert.AreEqual('TRechnerTests.Teilt.Zwei hängt seit 45 s',
    TAtlasTestExplorerChoice.HungLine(mNodes, '%s hängt seit %d s'));
  mNodes := TAtlasTestExplorer.Build(TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil)), DemoResults,
    HungOn(TAtlasTestRunningKind.Fixture, 'Demo.Tests.TRechnerTests', 5));
  Assert.AreEqual('TRechnerTests hängt seit 5 s', TAtlasTestExplorerChoice.HungLine(mNodes, '%s hängt seit %d s'));
end;

procedure TAtlasTestExplorerChoiceTests.SeriesSubjectAndShuffleNames;
var
  mUnits: TArray<TAtlasTestUnitInput>;
  mNodes: TArray<TAtlasTestNode>;
  mSubject: TAtlasTestSeriesSubject;
  mNames: TArray<string>;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(DemoUnit(nil));
  mNodes := TAtlasTestExplorer.Build(mUnits, nil);
  mSubject := TAtlasTestExplorerChoice.SubjectOf(mUnits[0].Found, mNodes[cEins]);
  Assert.AreEqual('Demo.Tests', mSubject.UnitName);
  Assert.AreEqual('TRechnerTests', mSubject.Fixture);
  Assert.AreEqual('Teilt', mSubject.Method);
  Assert.AreEqual('Eins', mSubject.CaseName);
  mSubject := TAtlasTestExplorerChoice.SubjectOf(mUnits[0].Found, mNodes[cUnitNode]);
  Assert.AreEqual('', mSubject.Fixture, 'ganze Testunit');
  // Je Test bzw. Fall ein Name: Teilt bringt beide Fälle, Spaeter ist ignoriert.
  mNames := TAtlasTestExplorerChoice.ShuffleNames(mUnits, mNodes, TArray<Integer>.Create(cAddiert, cTeilt));
  Assert.AreEqual(3, Integer(Length(mNames)));
end;

procedure TAtlasTestExplorerChoiceTests.BenchmarkNamesOfChosenNodes;
const
  cBenchUnit = 0;
  cBenchSlow = 2;
  cBenchFast = 3;
var
  mUnits: TArray<TAtlasTestUnitInput>;
  mNodes: TArray<TAtlasTestNode>;
  mNames: TArray<string>;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(Default(TAtlasTestUnitInput));
  mUnits[0].FileName := cFile;
  mUnits[0].Found := TDUnitXSource.Scan(TArray<string>.Create('unit Demo.Bench;', 'interface', 'type',
    '  [TestFixture]', '  TBench = class', '  public', '    [Test]', '    [Category(''Benchmark'')]',
    '    procedure Slow;', '    [Test]', '    procedure Fast;', '  end;', 'implementation', 'end.'));
  mNodes := TAtlasTestExplorer.Build(mUnits, nil);
  mNames := TAtlasTestExplorerChoice.BenchmarkNames(mUnits, mNodes, TArray<Integer>.Create(cBenchUnit), 'Benchmark');
  Assert.AreEqual(1, Integer(Length(mNames)), 'die Testunit bringt nur ihre Benchmarks');
  Assert.AreEqual('Demo.Bench.TBench.Slow', mNames[0]);
  mNames := TAtlasTestExplorerChoice.BenchmarkNames(mUnits, mNodes, TArray<Integer>.Create(cBenchSlow, cBenchUnit),
    'Benchmark');
  Assert.AreEqual(1, Integer(Length(mNames)), 'ein Name nicht doppelt');
  mNames := TAtlasTestExplorerChoice.BenchmarkNames(mUnits, mNodes, TArray<Integer>.Create(cBenchFast), 'Benchmark');
  Assert.AreEqual(0, Integer(Length(mNames)), 'ein Test ohne die Kategorie');
  mNames := TAtlasTestExplorerChoice.BenchmarkNames(mUnits, mNodes, TArray<Integer>.Create(cBenchUnit), 'Messung');
  Assert.AreEqual(0, Integer(Length(mNames)), 'andere Kategorie');
end;

procedure TAtlasTestExplorerChoiceTests.TraceStepsAreOnePerFixture;
const
  cUnitNode = 0;
  cBenchFast = 3;
  cBenchSlow = 2;
  cOtherRun = 5;
  cOtherFixture = 4;
var
  mUnits: TArray<TAtlasTestUnitInput>;
  mNodes: TArray<TAtlasTestNode>;
  mSteps: TArray<TAtlasTraceStep>;
  mGroups: TArray<TArray<string>>;
begin
  mUnits := TArray<TAtlasTestUnitInput>.Create(Default(TAtlasTestUnitInput));
  mUnits[0].FileName := cFile;
  mUnits[0].Found := TDUnitXSource.Scan(TArray<string>.Create('unit Demo.Bench;', 'interface', 'type',
    '  [TestFixture]', '  TBench = class', '  public', '    [Test]', '    procedure Slow;', '    [Test]',
    '    procedure Fast;', '  end;', '  [TestFixture]', '  TOther = class', '  public', '    [Test]',
    '    procedure Run;', '  end;', 'implementation', 'end.'));
  mNodes := TAtlasTestExplorer.Build(mUnits, nil);
  mSteps := TAtlasTestExplorerChoice.TraceSteps(mUnits, mNodes, TArray<Integer>.Create(cUnitNode), mGroups);
  Assert.AreEqual(2, Integer(Length(mSteps)), 'eine Testunit bringt alle ihre Fixtures');
  Assert.AreEqual('Demo.Bench.TBench', mSteps[0].Caption);
  Assert.AreEqual('Demo.Bench.TOther', mSteps[1].Caption);
  Assert.AreEqual(cFile, mSteps[0].FileName, 'Sprungziel ist die Datei der Testunit');
  mSteps := TAtlasTestExplorerChoice.TraceSteps(mUnits, mNodes, TArray<Integer>.Create(cBenchFast, cBenchSlow),
    mGroups);
  Assert.AreEqual(1, Integer(Length(mSteps)), 'zwei Tests einer Fixture sind ein Schritt');
  Assert.AreEqual(1, Integer(Length(mGroups)));
  mSteps := TAtlasTestExplorerChoice.TraceSteps(mUnits, mNodes, TArray<Integer>.Create(cOtherRun, cOtherFixture,
    cUnitNode), mGroups);
  Assert.AreEqual(2, Integer(Length(mSteps)), 'ohne doppelte');
  Assert.AreEqual('Demo.Bench.TOther', mSteps[0].Caption, 'in der Reihenfolge der Auswahl');
end;

{ TAtlasTestExplorerLayoutTests }

const
  cMinTree = 80;
  cMinDetails = 60;
  cWanted = 140;

procedure TAtlasTestExplorerLayoutTests.KeepsWantedHeightWithRoom;
begin
  Assert.AreEqual(cWanted, TAtlasTestExplorerLayout.DetailsHeight(500, cWanted, cMinTree, cMinDetails));
  Assert.AreEqual(cWanted, TAtlasTestExplorerLayout.DetailsHeight(cWanted + cMinTree, cWanted, cMinTree,
    cMinDetails), 'genau Platz für beide');
end;

procedure TAtlasTestExplorerLayoutTests.ShrinksToKeepTreeMinimum;
begin
  // Kleineres Fenster: Die Einzelheiten geben nach, der Baum behält seine Mindesthöhe.
  Assert.AreEqual(120, TAtlasTestExplorerLayout.DetailsHeight(200, cWanted, cMinTree, cMinDetails));
  // Wieder größer: zurück auf die gezogene Höhe.
  Assert.AreEqual(cWanted, TAtlasTestExplorerLayout.DetailsHeight(600, cWanted, cMinTree, cMinDetails));
end;

procedure TAtlasTestExplorerLayoutTests.NeverBelowDetailsMinimum;
begin
  Assert.AreEqual(cMinDetails, TAtlasTestExplorerLayout.DetailsHeight(500, 10, cMinTree, cMinDetails));
  Assert.AreEqual(cMinDetails, TAtlasTestExplorerLayout.DetailsHeight(cMinTree + cMinDetails, cWanted, cMinTree,
    cMinDetails));
end;

procedure TAtlasTestExplorerLayoutTests.SharesTooLittleSpaceByMinimums;
begin
  Assert.AreEqual(30, TAtlasTestExplorerLayout.DetailsHeight(70, cWanted, cMinTree, cMinDetails));
  Assert.AreEqual(0, TAtlasTestExplorerLayout.DetailsHeight(0, cWanted, cMinTree, cMinDetails));
  Assert.AreEqual(0, TAtlasTestExplorerLayout.DetailsHeight(-5, cWanted, cMinTree, cMinDetails));
end;

end.
