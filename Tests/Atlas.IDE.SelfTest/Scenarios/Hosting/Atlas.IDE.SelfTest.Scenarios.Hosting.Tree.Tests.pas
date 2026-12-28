unit Atlas.IDE.SelfTest.Scenarios.Hosting.Tree.Tests;

// Tests für den Baum des Fensters „Atlas-Selbsttest“ (#3638): Bereiche und Szenarien, Filter, Ergebnis eines
// Bereichs, Auswahl, Zusammenfassung, Aufklappen bei sehr vielen Szenarien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestTreeTests = class
  public
    /// <summary>Bereiche in der Reihenfolge des ersten Szenarios, darunter ihre Szenarien; Zahl und Zeit je Bereich.
    /// </summary>
    [Test]
    procedure GroupsScenariosByAreaInOrder;
    /// <summary>Ein Fehlschlag färbt den Bereich; Reihenfolge der Ergebnisse eines Bereichs.</summary>
    [Test]
    procedure AreaTakesTheWorstOutcome;
    /// <summary>„Nur fehlgeschlagene“ zeigt Fehlschläge und ungültige Szenarien; Bereiche ohne Treffer fehlen.
    /// </summary>
    [Test]
    procedure OnlyFailedHidesTheRest;
    /// <summary>Die Suche trifft Kennung, Titel und Bereich ohne Groß- und Kleinschreibung.</summary>
    [Test]
    procedure SearchMatchesIdTitleAndArea;
    /// <summary>Auswahl: ein Szenario, ein Bereich (nur die gezeigten), eine ungültige Zeile.</summary>
    [Test]
    procedure SelectionOfRows;
    /// <summary>Fehlschläge und Zeile eines Szenarios.</summary>
    [Test]
    procedure FailedAndRowLookup;
    /// <summary>Zusammenfassung zählt alle Ergebnisse und addiert die Zeiten; fehlende Ergebnisse sind NotRun.</summary>
    [Test]
    procedure SummaryCountsOutcomes;
    /// <summary>Bei sehr vielen Szenarien sind nur Bereiche mit Fehlschlag oder Lauf aufgeklappt.</summary>
    [Test]
    procedure ManyScenariosCollapseHealthyAreas;
    /// <summary>Zeilentext: Bereich mit Anzahl, Szenario mit Kennung und Titel, ersatzweise Titel, Kennung oder
    /// Dateiname.</summary>
    [Test]
    procedure RowTextNamesAreaAndScenario;
    /// <summary>Die Zeit steht nur bei bestandenen und fehlgeschlagenen Szenarien.</summary>
    [Test]
    procedure TimeTextOnlyForFinishedScenarios;
    /// <summary>Knöpfe: ohne Szenarien nichts, mit Ergebnissen „Fehlgeschlagene“ und „Bericht“, mit Auswahl
    /// „Ausgewählte“; während eines Laufs nur „Anhalten“.</summary>
    [Test]
    procedure ButtonsFollowScenariosResultsSelectionAndRun;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree;

function Item(const AId, AArea: string): TAtlasScenario;
begin
  Result := Default(TAtlasScenario);
  Result.Id := AId;
  Result.Title := 'Title ' + AId;
  Result.Area := AArea;
end;

function Done(AOutcome: TAtlasScenarioOutcome; AMs: Integer): TAtlasScenarioResult;
begin
  Result := Default(TAtlasScenarioResult);
  Result.Outcome := AOutcome;
  Result.DurationMs := AMs;
end;

function Sample: TArray<TAtlasScenario>;
begin
  Result := TArray<TAtlasScenario>.Create(Item('A1', 'Completion'), Item('B1', 'Hover'), Item('A2', 'Completion'),
    Item('C1', 'Search'));
end;

function SampleResults: TArray<TAtlasScenarioResult>;
begin
  Result := TArray<TAtlasScenarioResult>.Create(Done(TAtlasScenarioOutcome.Passed, 10),
    Done(TAtlasScenarioOutcome.Failed, 20), Done(TAtlasScenarioOutcome.Passed, 30),
    Done(TAtlasScenarioOutcome.Manual, 0));
end;

{ TAtlasSelfTestTreeTests }

procedure TAtlasSelfTestTreeTests.GroupsScenariosByAreaInOrder;
var
  mRows: TArray<TAtlasSelfTestRow>;
begin
  mRows := TAtlasSelfTestTree.Build(Sample, SampleResults, False, '');
  Assert.AreEqual(7, Integer(Length(mRows)));
  Assert.AreEqual('Completion', mRows[0].Area);
  Assert.AreEqual(Ord(TAtlasSelfTestRowKind.Area), Ord(mRows[0].Kind));
  Assert.AreEqual(2, mRows[0].Count);
  Assert.AreEqual(40, mRows[0].DurationMs);
  Assert.AreEqual(0, mRows[0].Index, 'der Bereich zeigt auf sein erstes Szenario');
  Assert.AreEqual(0, mRows[1].Index);
  Assert.AreEqual(0, mRows[1].Parent);
  Assert.AreEqual(2, mRows[2].Index);
  Assert.AreEqual('Hover', mRows[3].Area);
  Assert.AreEqual(1, mRows[3].Index);
  Assert.AreEqual('Search', mRows[5].Area);
end;

procedure TAtlasSelfTestTreeTests.AreaTakesTheWorstOutcome;
var
  mRows: TArray<TAtlasSelfTestRow>;
begin
  mRows := TAtlasSelfTestTree.Build(Sample, SampleResults, False, '');
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRows[0].Outcome));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(mRows[3].Outcome));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Manual), Ord(mRows[5].Outcome));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(TAtlasSelfTestTree.AreaOutcome(
    TArray<TAtlasScenarioOutcome>.Create(TAtlasScenarioOutcome.Passed, TAtlasScenarioOutcome.Failed,
    TAtlasScenarioOutcome.Invalid))));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Invalid), Ord(TAtlasSelfTestTree.AreaOutcome(
    TArray<TAtlasScenarioOutcome>.Create(TAtlasScenarioOutcome.Running, TAtlasScenarioOutcome.Invalid))));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Running), Ord(TAtlasSelfTestTree.AreaOutcome(
    TArray<TAtlasScenarioOutcome>.Create(TAtlasScenarioOutcome.Passed, TAtlasScenarioOutcome.Running,
    TAtlasScenarioOutcome.NotRun))));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.NotRun), Ord(TAtlasSelfTestTree.AreaOutcome(
    TArray<TAtlasScenarioOutcome>.Create(TAtlasScenarioOutcome.Passed, TAtlasScenarioOutcome.NotRun))));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(TAtlasSelfTestTree.AreaOutcome(
    TArray<TAtlasScenarioOutcome>.Create(TAtlasScenarioOutcome.Manual, TAtlasScenarioOutcome.Passed))));
end;

procedure TAtlasSelfTestTreeTests.OnlyFailedHidesTheRest;
var
  mRows: TArray<TAtlasSelfTestRow>;
  mResults: TArray<TAtlasScenarioResult>;
begin
  mRows := TAtlasSelfTestTree.Build(Sample, SampleResults, True, '');
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('Hover', mRows[0].Area);
  Assert.AreEqual(1, mRows[1].Index);
  mResults := SampleResults;
  mResults[3].Outcome := TAtlasScenarioOutcome.Invalid;
  mRows := TAtlasSelfTestTree.Build(Sample, mResults, True, '');
  Assert.AreEqual(4, Integer(Length(mRows)), 'ungültige Szenarien gehören dazu');
  Assert.AreEqual(0, Integer(Length(TAtlasSelfTestTree.Build(Sample, nil, True, ''))), 'ohne Lauf gibt es keine');
end;

procedure TAtlasSelfTestTreeTests.SearchMatchesIdTitleAndArea;
begin
  Assert.AreEqual(2, Integer(Length(TAtlasSelfTestTree.Build(Sample, SampleResults, False, 'a2'))),
    'Kennung, ohne Groß- und Kleinschreibung: Bereich und Szenario');
  Assert.AreEqual(2, Integer(Length(TAtlasSelfTestTree.Build(Sample, SampleResults, False, 'title c1'))));
  Assert.AreEqual(2, Integer(Length(TAtlasSelfTestTree.Build(Sample, SampleResults, False, 'HOVER'))));
  Assert.AreEqual(0, Integer(Length(TAtlasSelfTestTree.Build(Sample, SampleResults, False, 'nothing'))));
  Assert.IsTrue(TAtlasSelfTestTree.Matches(Item('X', 'Y'), '   '), 'leerer Suchtext trifft alles');
end;

procedure TAtlasSelfTestTreeTests.SelectionOfRows;
var
  mRows: TArray<TAtlasSelfTestRow>;
  mSelection: TArray<Integer>;
begin
  mRows := TAtlasSelfTestTree.Build(Sample, SampleResults, False, '');
  mSelection := TAtlasSelfTestTree.ScenariosOf(mRows, 1);
  Assert.AreEqual(1, Integer(Length(mSelection)));
  Assert.AreEqual(0, mSelection[0]);
  mSelection := TAtlasSelfTestTree.ScenariosOf(mRows, 0);
  Assert.AreEqual(2, Integer(Length(mSelection)));
  Assert.AreEqual(0, mSelection[0]);
  Assert.AreEqual(2, mSelection[1]);
  Assert.AreEqual(0, Integer(Length(TAtlasSelfTestTree.ScenariosOf(mRows, -1))));
  Assert.AreEqual(0, Integer(Length(TAtlasSelfTestTree.ScenariosOf(mRows, 99))));
end;

procedure TAtlasSelfTestTreeTests.FailedAndRowLookup;
var
  mRows: TArray<TAtlasSelfTestRow>;
  mFailed: TArray<Integer>;
begin
  mFailed := TAtlasSelfTestTree.FailedOf(SampleResults);
  Assert.AreEqual(1, Integer(Length(mFailed)));
  Assert.AreEqual(1, mFailed[0]);
  mRows := TAtlasSelfTestTree.Build(Sample, SampleResults, False, '');
  Assert.AreEqual(4, TAtlasSelfTestTree.RowOf(mRows, 1));
  Assert.AreEqual(-1, TAtlasSelfTestTree.RowOf(mRows, 99));
end;

procedure TAtlasSelfTestTreeTests.SummaryCountsOutcomes;
var
  mSummary: TAtlasSelfTestSummary;
begin
  mSummary := TAtlasSelfTestTree.Summarize(Sample, SampleResults);
  Assert.AreEqual(4, mSummary.Total);
  Assert.AreEqual(2, mSummary.Passed);
  Assert.AreEqual(1, mSummary.Failed);
  Assert.AreEqual(1, mSummary.Manual);
  Assert.AreEqual(0, mSummary.NotRun);
  Assert.AreEqual(60, Integer(mSummary.TotalMs));
  mSummary := TAtlasSelfTestTree.Summarize(Sample, nil);
  Assert.AreEqual(4, mSummary.NotRun);
  Assert.AreEqual(0, Integer(mSummary.TotalMs));
end;

procedure TAtlasSelfTestTreeTests.ManyScenariosCollapseHealthyAreas;
var
  mScenarios: TArray<TAtlasScenario>;
  mResults: TArray<TAtlasScenarioResult>;
  mRows: TArray<TAtlasSelfTestRow>;
  mIndex: Integer;
begin
  SetLength(mScenarios, TAtlasSelfTestTree.cManyScenarios + 2);
  SetLength(mResults, Length(mScenarios));
  for mIndex := 0 to High(mScenarios) do
  begin
    mScenarios[mIndex] := Item('S' + IntToStr(mIndex), 'Area' + IntToStr(mIndex mod 2));
    mResults[mIndex] := Done(TAtlasScenarioOutcome.Passed, 1);
  end;
  mRows := TAtlasSelfTestTree.Build(mScenarios, mResults, False, '');
  Assert.IsFalse(mRows[0].Expanded);
  mResults[1].Outcome := TAtlasScenarioOutcome.Failed;
  mRows := TAtlasSelfTestTree.Build(mScenarios, mResults, False, '');
  Assert.IsFalse(mRows[0].Expanded, 'Area0 ist gesund');
  Assert.IsTrue(mRows[TAtlasSelfTestTree.RowOf(mRows, 1) - 1].Expanded, 'Area1 hat einen Fehlschlag');
  mRows := TAtlasSelfTestTree.Build(Sample, SampleResults, False, '');
  Assert.IsTrue(mRows[0].Expanded, 'wenige Szenarien: alles aufgeklappt');
end;

procedure TAtlasSelfTestTreeTests.RowTextNamesAreaAndScenario;
var
  mScenarios: TArray<TAtlasScenario>;
  mRows: TArray<TAtlasSelfTestRow>;
  mRow: TAtlasSelfTestRow;
begin
  mRows := TAtlasSelfTestTree.Build(Sample, nil, False, '');
  Assert.AreEqual('Completion (2)', TAtlasSelfTestTree.RowText(mRows[0], Sample));
  Assert.AreEqual('A1 Title A1', TAtlasSelfTestTree.RowText(mRows[1], Sample));
  mScenarios := TArray<TAtlasScenario>.Create(Item('X', 'Area'));
  mScenarios[0].Id := '';
  mRow := Default(TAtlasSelfTestRow);
  mRow.Kind := TAtlasSelfTestRowKind.Scenario;
  Assert.AreEqual('Title X', TAtlasSelfTestTree.RowText(mRow, mScenarios), 'ohne Kennung der Titel');
  mScenarios[0].Title := '';
  mScenarios[0].Id := 'X1';
  Assert.AreEqual('X1', TAtlasSelfTestTree.RowText(mRow, mScenarios), 'ohne Titel die Kennung');
  mScenarios[0].Id := '';
  mScenarios[0].SourceFile := 'C:\Tests\Ide\Scenarios\smoke.json';
  Assert.AreEqual('smoke.json', TAtlasSelfTestTree.RowText(mRow, mScenarios), 'ohne beides der Dateiname');
  mRow.Index := 7;
  Assert.AreEqual('', TAtlasSelfTestTree.RowText(mRow, mScenarios), 'Zeile ohne Szenario');
end;

procedure TAtlasSelfTestTreeTests.TimeTextOnlyForFinishedScenarios;
var
  mRows: TArray<TAtlasSelfTestRow>;
begin
  mRows := TAtlasSelfTestTree.Build(Sample, SampleResults, False, '');
  Assert.AreEqual('40 ms', TAtlasSelfTestTree.TimeText(mRows[0]), 'Bereich Completion: Summe');
  Assert.AreEqual('10 ms', TAtlasSelfTestTree.TimeText(mRows[1]));
  Assert.AreEqual('20 ms', TAtlasSelfTestTree.TimeText(mRows[3]), 'Fehlschlag zeigt die Zeit');
  Assert.AreEqual('', TAtlasSelfTestTree.TimeText(mRows[5]), 'Handschritt ohne Zeit');
  mRows := TAtlasSelfTestTree.Build(Sample, nil, False, '');
  Assert.AreEqual('', TAtlasSelfTestTree.TimeText(mRows[1]), 'nicht gelaufen');
end;

procedure TAtlasSelfTestTreeTests.ButtonsFollowScenariosResultsSelectionAndRun;
var
  mButtons: TAtlasSelfTestButtons;
begin
  mButtons := TAtlasSelfTestTree.Buttons(0, nil, 0, False);
  Assert.IsFalse(mButtons.RunAll);
  Assert.IsFalse(mButtons.RunFailed);
  Assert.IsFalse(mButtons.RunSelected);
  Assert.IsFalse(mButtons.SaveReport);
  Assert.IsFalse(mButtons.Stop);
  mButtons := TAtlasSelfTestTree.Buttons(4, nil, 0, False);
  Assert.IsTrue(mButtons.RunAll);
  Assert.IsFalse(mButtons.SaveReport, 'ohne Ergebnis kein Bericht');
  mButtons := TAtlasSelfTestTree.Buttons(4, SampleResults, 2, False);
  Assert.IsTrue(mButtons.RunFailed, 'ein Fehlschlag ist da');
  Assert.IsTrue(mButtons.RunSelected);
  Assert.IsTrue(mButtons.SaveReport);
  mButtons := TAtlasSelfTestTree.Buttons(4, SampleResults, 2, True);
  Assert.IsFalse(mButtons.RunAll);
  Assert.IsFalse(mButtons.RunFailed);
  Assert.IsFalse(mButtons.RunSelected);
  Assert.IsFalse(mButtons.SaveReport);
  Assert.IsTrue(mButtons.Stop);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestTreeTests);

end.
