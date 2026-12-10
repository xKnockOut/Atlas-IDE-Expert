unit Atlas.IDE.Tests.Testing.Explorer;

// Baummodell des Fensters „Atlas-Tests“ (#1776), ohne VCL und Open Tools API,
// auch unter FPC prüfbar:
// - Build: Testunits eines Testprojekts (Atlas.Text.DUnitX) und die
//   Ergebnisse der Läufe dieser Sitzung werden zu Knoten Testunit → Fixture →
//   Test → Fall, je Knoten der Stand über alle Tests darunter
//   (TAtlasTestTally aus Atlas.IDE.Tests.Testing.Run, mit veralteten Ergebnissen
//   #1770 und Dauer #1772). Tests mit [Ignore] stehen im Baum, zählen aber
//   nicht.
// - Visible: Filter (fehlgeschlagen, nicht gelaufen, veraltet, langsam,
//   wackelt #1773; mehrere gelten mit „oder“) und Suche im vollen Namen; ein Knoten ist
//   sichtbar, wenn er selbst passt oder ein Kind darunter, damit der Weg zu
//   jedem Treffer bleibt.
// - RunNames: Namen für --run einer Mehrfachauswahl; ein Knoten, dessen
//   Vorfahr mit ausgewählt ist, kommt nicht doppelt.
// - StackLines: Zeilen eines Stacktraces mit Datei und Zeile, wenn sie eine
//   Unit des Testprojekts nennen (Formate wie Atlas.IDE.Tests.Testing.AssertLine).
// - FlakyOf, FlakyLines: Verlauf eines wackelnden Tests (#1773,
//   Atlas.IDE.Tests.Testing.Flaky) in den Einzelheiten.
// Zeilen sind 0-basiert.

interface

uses
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.Flaky,
  Atlas.IDE.Tests.Testing.Hang,
  Atlas.IDE.Tests.Testing.Debug,
  Atlas.IDE.Tests.Testing.Series,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
{$SCOPEDENUMS ON}
  /// <summary>Statuszeile des Fensters: Lauf im Gange, kein Testprojekt, keine Tests oder die Zahlen.</summary>
  TAtlasTestExplorerStatus = (Running, NoProject, NoTests, Summary);
  /// <summary>Ebene eines Knotens.</summary>
  TAtlasTestNodeKind = (TestUnit, Fixture, Test, TestCase);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Testunit des Testprojekts: Datei, erkannte Fixtures, die Schlüssel ihrer Tests mit
  /// veraltetem Ergebnis (TAtlasTestStamps.KeyOf, #1770) und ihre wackelnden Tests (#1773).</summary>
  TAtlasTestUnitInput = record
    FileName: string;
    Found: TDUnitXUnit;
    /// <summary>Zeilen der Datei, aus denen Found gelesen ist (#2403: Zielzeile des Fehlschlags).</summary>
    Lines: TArray<string>;
    StaleKeys: TArray<string>;
    Flaky: TArray<TAtlasFlakyTest>;
    /// <summary>Einteilung ihrer Tests nach dem letzten Lauf (#2404).</summary>
    Changes: TArray<TAtlasTestChangeEntry>;
    /// <summary>Ihre langsamer gewordenen Tests (#2398).</summary>
    Slowdowns: TArray<TAtlasTestTrend>;
  end;

  /// <summary>Eine Unit des Testprojekts für anklickbare Zeilen im Stacktrace.</summary>
  TAtlasTestUnitRef = record
    UnitName: string;
    FileName: string;
  end;

  TAtlasTestNode = record
    Kind: TAtlasTestNodeKind;
    /// <summary>Index des Elternknotens; -1 für eine Testunit.</summary>
    Parent: Integer;
    /// <summary>Unitname, Klassenname, Methode bzw. Fall.</summary>
    Caption: string;
    /// <summary>Voller Name wie in DUnitX (Unit[.Fixture[.Methode[.Fall]]]).</summary>
    FullName: string;
    /// <summary>Index in die Eingabe von Build und in Fixtures, Tests bzw. Cases; -1, wo es nicht gilt.</summary>
    UnitIndex: Integer;
    FixtureIndex: Integer;
    TestIndex: Integer;
    CaseIndex: Integer;
    FileName: string;
    /// <summary>Sprungziel: Methodenkopf im implementation-Teil, sonst die Deklaration; -1 ohne.</summary>
    Line: Integer;
    /// <summary>Test mit [Ignore] (bzw. eine Fixture, deren Tests alle ignoriert sind).</summary>
    Ignored: Boolean;
    Tally: TAtlasTestTally;
    /// <summary>Wackelnde Tests darunter (#1773); ein Fall zählt seinen Test.</summary>
    Flaky: Integer;
    /// <summary>Tests darunter je Einteilung nach dem letzten Lauf (#2404); ein Fall zählt seinen Test.</summary>
    Changes: TAtlasTestChangeCounts;
    /// <summary>Faktor in Zehnteln, um den der Test langsamer geworden ist (#2398, 31 = 3,1×); 0 = nicht; ein Fall
    /// zeigt die Marke seines Tests.</summary>
    SlowFactor10: Integer;
    /// <summary>Sekunden, die der Test (bzw. das Setup der Fixture) hing, als Atlas die Test-EXE beendete (#2397);
    /// 0 = hängt nicht.</summary>
    HungSeconds: Integer;
  end;

  /// <summary>Texte einer Zeile: Ignored und Flaky (je %s Name samt Zählern, '' = ohne Marke „wackelt“), Hung (%s Name
  /// samt Zählern, %d Sekunden; '' = ohne Marke „hängt“, #2397) und das Dezimaltrennzeichen der Dauer.</summary>
  TAtlasTestRowTexts = record
    Ignored: string;
    Flaky: string;
    Hung: string;
    /// <summary>Marke je Einteilung (#2404, %s Name samt Zählern; '' = ohne); nur an Test und Fall.</summary>
    Changes: TAtlasTestChangeTexts;
    /// <summary>Marke „langsamer geworden“ (#2398, %s Name samt Zählern, %s Faktor wie „3,1“); '' = ohne.</summary>
    Slower: string;
    DecimalSeparator: Char;
  end;

  /// <summary>Texte der Einzelheiten: Passed (%s Dauer), NotRun, Skipped/Message/Expected/Actual (je %s) und
  /// die Überschrift des Stacktraces.</summary>
  TAtlasTestDetailTexts = record
    Passed: string;
    NotRun: string;
    Skipped: string;
    Message: string;
    Expected: string;
    Actual: string;
    Stack: string;
    DecimalSeparator: Char;
  end;

  /// <summary>Texte des Verlaufs eines wackelnden Tests (#1773): Summary (%s Punktreihe, %d rot, %d Läufe),
  /// Since (%s Zeitpunkt), Message (%s letzte Fehlermeldung) und die Zeichen der Punktreihe.</summary>
  TAtlasTestFlakyTexts = record
    Summary: string;
    Since: string;
    Message: string;
    PassedDot: Char;
    FailedDot: Char;
  end;

  TAtlasTestExplorer = class
  public
    /// <summary>Text einer Zeile: Name, Zähler und Dauer (ohne Lauf nur Name und Zähler).</summary>
    class function RowText(const ANode: TAtlasTestNode; const ATexts: TAtlasTestRowTexts): string; static;
    /// <summary>Sichtbare Zeilen (AVisible aus Visible) in Baumreihenfolge.</summary>
    class function Rows(const ANodes: TArray<TAtlasTestNode>; const AVisible: TArray<Boolean>;
      const ATexts: TAtlasTestRowTexts): TArray<TAtlasTestRow>; static;
    /// <summary>Summe über alle Testunits: Tests, frisch bestanden, fehlgeschlagen, nicht gelaufen.</summary>
    class procedure Totals(const ANodes: TArray<TAtlasTestNode>; out ATotal, APassed, AFailed, ANotRun: Integer);
      static;
    /// <summary>Knoten aller Testunits AUnits (nach Unitname sortiert) mit dem Stand aus ACases.</summary>
    class function Build(const AUnits: TArray<TAtlasTestUnitInput>;
      const ACases: TArray<TTestCaseResult>): TArray<TAtlasTestNode>; overload; static;
    /// <summary>Wie Build, mit den Hängern AHung (#2397): Der Test, Fall bzw. die Fixture, die sie nennen, trägt
    /// HungSeconds und den Stand Hung.</summary>
    class function Build(const AUnits: TArray<TAtlasTestUnitInput>; const ACases: TArray<TTestCaseResult>;
      const AHung: TArray<TAtlasTestHung>): TArray<TAtlasTestNode>; overload; static;
    /// <summary>Farbe des Punkts eines Knotens.</summary>
    class function StateOf(const ANode: TAtlasTestNode): TAtlasTestNodeState; static;
    /// <summary>Zähler „bestanden/alle“ (veraltete zählen nicht als bestanden); '' ohne Tests.</summary>
    class function Counter(const ANode: TAtlasTestNode): string; static;
    /// <summary>Passt der Knoten selbst zu den Filtern AFilters (leer = alle) und zur Suche ASearch (Teil des
    /// vollen Namens, ohne Groß-/Kleinschreibung; '' = alle)? ASlowMs: Grenze für „langsam“.</summary>
    class function Matches(const ANode: TAtlasTestNode; AFilters: TAtlasTestFilters; const ASearch: string;
      ASlowMs: Integer): Boolean; static;
    /// <summary>Sichtbarkeit je Knoten: passt er selbst (Test bzw. Fall) oder ein Knoten darunter.</summary>
    class function Visible(const ANodes: TArray<TAtlasTestNode>; AFilters: TAtlasTestFilters; const ASearch: string;
      ASlowMs: Integer): TArray<Boolean>; static;
    /// <summary>Namen für --run der Knoten ASelected (Indizes in ANodes) ohne doppelte; ein Knoten unter einem
    /// ebenfalls gewählten zählt nicht.</summary>
    class function RunNames(const AUnits: TArray<TAtlasTestUnitInput>; const ANodes: TArray<TAtlasTestNode>;
      const ASelected: TArray<Integer>): TArray<string>; static;
    /// <summary>Ergebnisse des Knotens, Fehlschläge zuerst; leer ohne Lauf.</summary>
    class function ResultsOf(const ANode: TAtlasTestNode; const AUnits: TArray<TAtlasTestUnitInput>;
      const ACases: TArray<TTestCaseResult>): TArray<TTestCaseResult>; static;
    /// <summary>Zeilen von AStackTrace; nennt eine die Unit bzw. Datei eines Eintrags von AUnits mit Zeile, stehen
    /// Datei und Zeile (0-basiert) daran.</summary>
    class function StackLines(const AStackTrace: string;
      const AUnits: TArray<TAtlasTestUnitRef>): TArray<TAtlasTestStackLine>; static;
    /// <summary>Einzelheiten zum ersten Ergebnis von AResults (ResultsOf, Fehlschläge zuerst): Stand bzw. Meldung,
    /// erwartet und erhalten, Stacktrace mit Fundstellen in AUnits; ohne Ergebnis „noch nicht gelaufen“.</summary>
    class function DetailLines(const AResults: TArray<TTestCaseResult>; const AUnits: TArray<TAtlasTestUnitRef>;
      const ATexts: TAtlasTestDetailTexts): TArray<TAtlasTestStackLine>; static;
    /// <summary>Verlauf des Tests (bzw. des Tests eines Falls) ANode, wenn er wackelt (#1773); False sonst.
    /// </summary>
    class function FlakyOf(const ANode: TAtlasTestNode; const AUnits: TArray<TAtlasTestUnitInput>;
      out AFlaky: TAtlasFlakyTest): Boolean; static;
    /// <summary>Einteilung nach dem letzten Lauf (#2404) des Tests (bzw. des Tests eines Falls) ANode; False ohne.
    /// </summary>
    class function ChangeOf(const ANode: TAtlasTestNode; const AUnits: TArray<TAtlasTestUnitInput>;
      out AEntry: TAtlasTestChangeEntry): Boolean; static;
    /// <summary>Tests (keine Fälle) je Einteilung über alle ANodes.</summary>
    class function ChangeCounts(const ANodes: TArray<TAtlasTestNode>): TAtlasTestChangeCounts; static;
    /// <summary>Zeilen der Einzelheiten zu AFlaky: Punktreihe mit Zählern, seit wann der Rumpf unverändert ist
    /// (ASince, '' = ohne) und die letzte Fehlermeldung.</summary>
    class function FlakyLines(const AFlaky: TAtlasFlakyTest; const ASince: string;
      const ATexts: TAtlasTestFlakyTexts): TArray<TAtlasTestStackLine>; static;
  end;

  /// <summary>Auswahl im Fenster „Atlas-Tests“: Testprojekt, Statuszeile, Einzelheiten, Debuggen und Serien
  /// (#1782) der gewählten Knoten AChosen (Indizes in ANodes, nicht leer).</summary>
  TAtlasTestExplorerChoice = class
  public
    /// <summary>Gewähltes Testprojekt: ACurrent, solange es in AProjects steht; sonst das aktive AActive, wenn es
    /// ein Testprojekt ist, sonst das erste; '' ohne Testprojekte.</summary>
    class function Project(const ACurrent: string; const AProjects: TArray<string>;
      const AActive: string): string; static;
    /// <summary>Was die Statuszeile zeigt.</summary>
    class function Status(ABusy: Boolean; const AProject: string; ANodeCount: Integer): TAtlasTestExplorerStatus;
      static;
    /// <summary>Tests mit veraltetem Ergebnis (#1770) unter ANodes.</summary>
    class function StaleCount(const ANodes: TArray<TAtlasTestNode>): Integer; static;
    /// <summary>Voller Name des Knotens AIndex für Einzelheiten und Protokoll; '' ohne Knoten und für eine Testunit.
    /// </summary>
    class function DetailName(const ANodes: TArray<TAtlasTestNode>; AIndex: Integer): string; static;
    /// <summary>Auswahl zum Debuggen: benannt nach dem ersten Knoten (eine ganze Testunit über ihre erste Fixture),
    /// mit den Namen aller; mehrere Knoten oder eine Testunit ohne einmaligen Haltepunkt.</summary>
    class function DebugSelection(const AUnits: TArray<TAtlasTestUnitInput>; const ANodes: TArray<TAtlasTestNode>;
      const AChosen: TArray<Integer>): TAtlasTestSelection; static;
    /// <summary>Zeile für die Statuszeile zum ersten hängenden Knoten in ANodes: ATemplate mit %s (Fixture.Test.Fall
    /// ohne Unit) und %d (Sekunden); '' ohne Hänger (#2397).</summary>
    class function HungLine(const ANodes: TArray<TAtlasTestNode>; const ATemplate: string): string; static;
    /// <summary>Gegenstand einer Serie: der Knoten ANode in AUnit.</summary>
    class function SubjectOf(const AUnit: TDUnitXUnit; const ANode: TAtlasTestNode): TAtlasTestSeriesSubject; static;
    /// <summary>Namen für „In zufälliger Reihenfolge ausführen“: je Test bzw. Fall der gewählten Knoten ein Name.
    /// </summary>
    class function ShuffleNames(const AUnits: TArray<TAtlasTestUnitInput>; const ANodes: TArray<TAtlasTestNode>;
      const AChosen: TArray<Integer>): TArray<string>; static;
    /// <summary>Namen für „Benchmark messen“ (#2622): die Benchmarks mit der Kategorie ACategory unter den gewählten
    /// Knoten, ohne doppelte; leer ohne Benchmark.</summary>
    class function BenchmarkNames(const AUnits: TArray<TAtlasTestUnitInput>; const ANodes: TArray<TAtlasTestNode>;
      const AChosen: TArray<Integer>; const ACategory: string): TArray<string>; static;
    /// <summary>Schritte für „Mit Spurensuche ausführen“ (#2625): je Fixture einer (die Fixture eines gewählten
    /// Tests oder Falls, alle Fixtures einer gewählten Unit), ohne doppelte; AGroups sind die Namen für --run je
    /// Schritt.</summary>
    class function TraceSteps(const AUnits: TArray<TAtlasTestUnitInput>; const ANodes: TArray<TAtlasTestNode>;
      const AChosen: TArray<Integer>; out AGroups: TArray<TArray<string>>): TArray<TAtlasTraceStep>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.IDE.Tests.Testing.Benchmark,
  Atlas.IDE.Tests.Testing.Traces,
  Atlas.IDE.Tests.Testing.Durations,
  Atlas.IDE.Tests.Testing.Slowdown,
  Atlas.IDE.Tests.Testing.AssertLine,
  Atlas.IDE.Tests.Testing.Stale,
  Atlas.Text.DUnitX.CommandLine;

/// <summary>Reihenfolge der Testunits: nach Unitname, bei Gleichstand nach Datei (TArray.Sort ist nicht stabil).
/// </summary>
function SortedUnits(const AUnits: TArray<TAtlasTestUnitInput>): TArray<Integer>;
var
  mIndex: Integer;
  mUnits: TArray<TAtlasTestUnitInput>;
begin
  SetLength(Result, Length(AUnits));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := mIndex;
  end;
  mUnits := AUnits;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := CompareText(mUnits[ALeft].Found.UnitName, mUnits[ARight].Found.UnitName);
      if Result = 0 then
      begin
        Result := CompareText(mUnits[ALeft].FileName, mUnits[ARight].FileName);
      end;
      if Result = 0 then
      begin
        Result := ALeft - ARight;
      end;
    end));
end;

/// <summary>Summe zweier Stände (Knoten über mehreren Fixtures).</summary>
function Added(const ALeft, ARight: TAtlasTestTally): TAtlasTestTally;
begin
  Result := ALeft;
  Inc(Result.Total, ARight.Total);
  Inc(Result.Ran, ARight.Ran);
  Inc(Result.Passed, ARight.Passed);
  Inc(Result.Failed, ARight.Failed);
  Inc(Result.Stale, ARight.Stale);
  Inc(Result.StalePassed, ARight.StalePassed);
  Inc(Result.DurationMs, ARight.DurationMs);
  Result.SlowestMs := Max(Result.SlowestMs, ARight.SlowestMs);
  Inc(Result.Leaked, ARight.Leaked);
  Inc(Result.LeakBytes, ARight.LeakBytes);
end;

/// <summary>Index des Tests AMethod der Fixture AFixture in AInput.Flaky (#1773); -1, wenn er nicht wackelt.</summary>
function FlakyIndex(const AInput: TAtlasTestUnitInput; const AFixture, AMethod: string): Integer;
var
  mKey: string;
  mIndex: Integer;
begin
  mKey := TAtlasTestStamps.KeyOf(AInput.Found.UnitName, AFixture, AMethod);
  for mIndex := 0 to High(AInput.Flaky) do
  begin
    if AInput.Flaky[mIndex].Key = mKey then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Index des Tests AMethod der Fixture AFixture in AInput.Changes (#2404); -1 ohne Einteilung.</summary>
function ChangeIndex(const AInput: TAtlasTestUnitInput; const AFixture, AMethod: string): Integer;
var
  mKey: string;
begin
  mKey := TAtlasTestStamps.KeyOf(AInput.Found.UnitName, AFixture, AMethod);
  for Result := 0 to High(AInput.Changes) do
  begin
    if AInput.Changes[Result].Key = mKey then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

/// <summary>Faktor in Zehnteln, um den der Test AMethod der Fixture AFixture langsamer geworden ist (#2398); 0 ohne.
/// </summary>
function SlowFactorOf(const AInput: TAtlasTestUnitInput; const AFixture, AMethod: string): Integer;
var
  mKey: string;
  mTrend: TAtlasTestTrend;
begin
  mKey := TAtlasTestStamps.KeyOf(AInput.Found.UnitName, AFixture, AMethod);
  Result := 0;
  for mTrend in AInput.Slowdowns do
  begin
    if mTrend.Key = mKey then
    begin
      Result := mTrend.Factor10;
    end;
  end;
end;

/// <summary>Neuer Knoten mit Index und Elternteil.</summary>
function NewNode(AKind: TAtlasTestNodeKind; AParent, AUnitIndex: Integer; const AFileName: string): TAtlasTestNode;
begin
  Result := Default(TAtlasTestNode);
  Result.Kind := AKind;
  Result.Parent := AParent;
  Result.UnitIndex := AUnitIndex;
  Result.FixtureIndex := -1;
  Result.TestIndex := -1;
  Result.CaseIndex := -1;
  Result.FileName := AFileName;
  Result.Line := -1;
end;

/// <summary>Ergebnisse einer Fixture aus ACases (Vorauswahl, damit TallyOf nicht alle Ergebnisse je Test
/// durchsucht).</summary>
function FixtureCases(const ACases: TArray<TTestCaseResult>; const AUnitName,
  AFixture: string): TArray<TTestCaseResult>;
begin
  Result := TAtlasTestRun.ResultsOf(ACases, AUnitName, AFixture, '', '');
end;

/// <summary>Wackeln (#1773), Veränderung zum letzten Lauf (#2404) und Verlangsamung (#2398) des Tests AMethod auf ANode
/// vermerken.</summary>
procedure MarkHistory(var ANode: TAtlasTestNode; const AInput: TAtlasTestUnitInput; const AFixture,
  AMethod: string);
var
  mChange: Integer;
begin
  if FlakyIndex(AInput, AFixture, AMethod) >= 0 then
  begin
    ANode.Flaky := 1;
  end;
  mChange := ChangeIndex(AInput, AFixture, AMethod);
  if mChange >= 0 then
  begin
    ANode.Changes[AInput.Changes[mChange].Change] := 1;
  end;
  ANode.SlowFactor10 := SlowFactorOf(AInput, AFixture, AMethod);
end;

/// <summary>Knoten der Tests und Fälle von Fixture AFixtureIndex anhängen.</summary>
procedure AddTests(var ANodes: TArray<TAtlasTestNode>; const AInput: TAtlasTestUnitInput; AUnitIndex,
  AFixtureIndex, AFixtureNode: Integer; const ACases: TArray<TTestCaseResult>);
var
  mFound: TDUnitXUnit;
  mFixture: TDUnitXFixture;
  mTest: TDUnitXTest;
  mStale: TAtlasTestStaleFunc;
  mNode: TAtlasTestNode;
  mTestIndex, mCaseIndex, mTestNode: Integer;
begin
  mFound := AInput.Found;
  mFixture := mFound.Fixtures[AFixtureIndex];
  mStale := TAtlasTestRun.StaleOf(AInput.StaleKeys, mFound.UnitName, mFixture.Name);
  for mTestIndex := 0 to High(mFixture.Tests) do
  begin
    mTest := mFixture.Tests[mTestIndex];
    mNode := NewNode(TAtlasTestNodeKind.Test, AFixtureNode, AUnitIndex, AInput.FileName);
    mNode.Caption := mTest.Method;
    mNode.FullName := TDUnitXCommandLine.TestName(mFound.UnitName, mFixture.Name, mTest.Method);
    mNode.FixtureIndex := AFixtureIndex;
    mNode.TestIndex := mTestIndex;
    mNode.Line := mFound.LineOf(mFixture.Name, mTest.Method);
    mNode.Ignored := mTest.Ignored;
    mNode.Tally := TAtlasTestRun.TallyOf(ACases, mFound.UnitName, mFixture.Name,
      TAtlasTestRun.Expected(mFound, AFixtureIndex, mTestIndex, -1), mStale);
    MarkHistory(mNode, AInput, mFixture.Name, mTest.Method);
    mTestNode := Length(ANodes);
    ANodes := ANodes + [mNode];
    if mTest.Ignored then
    begin
      // Mit [Ignore] führt DUnitX den Test als einen ohne Fälle.
      Continue;
    end;
    for mCaseIndex := 0 to High(mTest.Cases) do
    begin
      mNode := NewNode(TAtlasTestNodeKind.TestCase, mTestNode, AUnitIndex, AInput.FileName);
      mNode.Caption := mTest.Cases[mCaseIndex];
      mNode.FullName := TDUnitXCommandLine.CaseName(mFound.UnitName, mFixture.Name, mTest.Method,
        mTest.Cases[mCaseIndex]);
      mNode.FixtureIndex := AFixtureIndex;
      mNode.TestIndex := mTestIndex;
      mNode.CaseIndex := mCaseIndex;
      mNode.Line := -1;
      if mCaseIndex <= High(mTest.CaseLines) then
      begin
        mNode.Line := mTest.CaseLines[mCaseIndex];
      end;
      mNode.Tally := TAtlasTestRun.TallyOf(ACases, mFound.UnitName, mFixture.Name,
        TAtlasTestRun.Expected(mFound, AFixtureIndex, mTestIndex, mCaseIndex), mStale);
      // Der Verlauf gilt je Methode: Jeder Fall eines wackelnden Tests wackelt mit.
      mNode.Flaky := ANodes[mTestNode].Flaky;
      mNode.Changes := ANodes[mTestNode].Changes;
      mNode.SlowFactor10 := ANodes[mTestNode].SlowFactor10;
      ANodes := ANodes + [mNode];
    end;
  end;
end;

/// <summary>Wackelnde Tests unter der Fixture AFixtureNode (Fälle zählen nicht extra).</summary>
function FlakyCount(const ANodes: TArray<TAtlasTestNode>; AFixtureNode: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := AFixtureNode + 1 to High(ANodes) do
  begin
    if (ANodes[mIndex].Kind = TAtlasTestNodeKind.Test) and (ANodes[mIndex].Parent = AFixtureNode) then
    begin
      Inc(Result, ANodes[mIndex].Flaky);
    end;
  end;
end;

/// <summary>Summe der Zähler ALeft und ARight.</summary>
function SumChanges(const ALeft, ARight: TAtlasTestChangeCounts): TAtlasTestChangeCounts;
var
  mChange: TAtlasTestChange;
begin
  for mChange := Low(TAtlasTestChange) to High(TAtlasTestChange) do
  begin
    Result[mChange] := ALeft[mChange] + ARight[mChange];
  end;
end;

/// <summary>Einteilungen der Tests unter der Fixture AFixtureNode (Fälle zählen nicht extra).</summary>
function ChangesUnder(const ANodes: TArray<TAtlasTestNode>; AFixtureNode: Integer): TAtlasTestChangeCounts;
var
  mIndex: Integer;
  mChange: TAtlasTestChange;
begin
  Result := Default(TAtlasTestChangeCounts);
  for mIndex := AFixtureNode + 1 to High(ANodes) do
  begin
    if (ANodes[mIndex].Kind = TAtlasTestNodeKind.Test) and (ANodes[mIndex].Parent = AFixtureNode) then
    begin
      for mChange := Low(TAtlasTestChange) to High(TAtlasTestChange) do
      begin
        Inc(Result[mChange], ANodes[mIndex].Changes[mChange]);
      end;
    end;
  end;
end;

/// <summary>Knoten einer Testunit mit Fixtures, Tests und Fällen anhängen.</summary>
procedure AddUnit(var ANodes: TArray<TAtlasTestNode>; const AInput: TAtlasTestUnitInput; AUnitIndex: Integer;
  const ACases: TArray<TTestCaseResult>);
var
  mFound: TDUnitXUnit;
  mNode: TAtlasTestNode;
  mUnitNode, mFixtureNode, mFixtureIndex: Integer;
  mCases: TArray<TTestCaseResult>;
begin
  mFound := AInput.Found;
  mNode := NewNode(TAtlasTestNodeKind.TestUnit, -1, AUnitIndex, AInput.FileName);
  mNode.Caption := mFound.UnitName;
  if mNode.Caption = '' then
  begin
    mNode.Caption := ChangeFileExt(ExtractFileName(AInput.FileName), '');
  end;
  mNode.FullName := mFound.UnitName;
  mNode.Line := 0;
  mUnitNode := Length(ANodes);
  ANodes := ANodes + [mNode];
  for mFixtureIndex := 0 to High(mFound.Fixtures) do
  begin
    mCases := FixtureCases(ACases, mFound.UnitName, mFound.Fixtures[mFixtureIndex].Name);
    mNode := NewNode(TAtlasTestNodeKind.Fixture, mUnitNode, AUnitIndex, AInput.FileName);
    mNode.Caption := mFound.Fixtures[mFixtureIndex].Name;
    mNode.FullName := TDUnitXCommandLine.TestName(mFound.UnitName, mNode.Caption, '');
    mNode.FixtureIndex := mFixtureIndex;
    mNode.Line := mFound.Fixtures[mFixtureIndex].Line;
    mNode.Tally := TAtlasTestRun.TallyOf(mCases, mFound.UnitName, mNode.Caption,
      TAtlasTestRun.Expected(mFound, mFixtureIndex, -1, -1),
      TAtlasTestRun.StaleOf(AInput.StaleKeys, mFound.UnitName, mNode.Caption));
    mNode.Ignored := (Length(mFound.Fixtures[mFixtureIndex].Tests) > 0) and (mNode.Tally.Total = 0);
    ANodes[mUnitNode].Tally := Added(ANodes[mUnitNode].Tally, mNode.Tally);
    mFixtureNode := Length(ANodes);
    ANodes := ANodes + [mNode];
    AddTests(ANodes, AInput, AUnitIndex, mFixtureIndex, mFixtureNode, mCases);
    ANodes[mFixtureNode].Flaky := FlakyCount(ANodes, mFixtureNode);
    Inc(ANodes[mUnitNode].Flaky, ANodes[mFixtureNode].Flaky);
    ANodes[mFixtureNode].Changes := ChangesUnder(ANodes, mFixtureNode);
    ANodes[mUnitNode].Changes := SumChanges(ANodes[mUnitNode].Changes, ANodes[mFixtureNode].Changes);
  end;
end;

{ TAtlasTestExplorer }

/// <summary>AText mit der Marke der Einteilung (#2404) an einem Test oder Fall; ohne Einteilung oder Text unverändert.
/// </summary>
function ChangeMark(const ANode: TAtlasTestNode; const AText: string; const ATexts: TAtlasTestRowTexts): string;
var
  mChange: TAtlasTestChange;
begin
  Result := AText;
  if not (ANode.Kind in [TAtlasTestNodeKind.Test, TAtlasTestNodeKind.TestCase]) then
  begin
    Exit;
  end;
  for mChange := Low(TAtlasTestChange) to High(TAtlasTestChange) do
  begin
    if (ANode.Changes[mChange] > 0) and (ATexts.Changes[mChange] <> '') then
    begin
      Result := Format(ATexts.Changes[mChange], [AText]);
    end;
  end;
end;

class function TAtlasTestExplorer.RowText(const ANode: TAtlasTestNode; const ATexts: TAtlasTestRowTexts): string;
var
  mCounter: string;
begin
  Result := ANode.Caption;
  if ANode.Ignored then
  begin
    Exit(Format(ATexts.Ignored, [Result]));
  end;
  mCounter := Counter(ANode);
  // Ein Test ohne Fälle bzw. ein Fall zählt nur sich selbst: „1/1“ sagt nichts, der Punkt zeigt den Stand.
  if (mCounter <> '') and ((ANode.Kind in [TAtlasTestNodeKind.TestUnit, TAtlasTestNodeKind.Fixture]) or
    (ANode.Tally.Total > 1)) then
  begin
    Result := Result + ' · ' + mCounter;
  end;
  if ANode.Tally.DurationMs > 0 then
  begin
    Result := Result + ' · ' + TTestResults.DurationText(ANode.Tally.DurationMs, ATexts.DecimalSeparator);
  end;
  // Wackelt (#1773): an Test und Fall; Fixture und Unit zeigen es über den Filter.
  if (ANode.Flaky > 0) and (ATexts.Flaky <> '') and
    (ANode.Kind in [TAtlasTestNodeKind.Test, TAtlasTestNodeKind.TestCase]) then
  begin
    Result := Format(ATexts.Flaky, [Result]);
  end;
  Result := ChangeMark(ANode, Result, ATexts);
  // Langsamer geworden (#2398): an Test und Fall.
  if (ANode.SlowFactor10 > 0) and (ATexts.Slower <> '') then
  begin
    Result := Format(ATexts.Slower, [Result, TAtlasTestSlowdowns.FactorText(ANode.SlowFactor10,
      ATexts.DecimalSeparator)]);
  end;
  // Hängt (#2397): Die Zeitgrenze je Test ist überschritten.
  if (ANode.HungSeconds > 0) and (ATexts.Hung <> '') then
  begin
    Result := Format(ATexts.Hung, [Result, ANode.HungSeconds]);
  end;
end;

class function TAtlasTestExplorer.Rows(const ANodes: TArray<TAtlasTestNode>; const AVisible: TArray<Boolean>;
  const ATexts: TAtlasTestRowTexts): TArray<TAtlasTestRow>;
var
  mRowOf: TArray<Integer>;
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(mRowOf, Length(ANodes));
  SetLength(Result, Length(ANodes));
  mCount := 0;
  for mIndex := 0 to High(ANodes) do
  begin
    mRowOf[mIndex] := -1;
    if (mIndex > High(AVisible)) or not AVisible[mIndex] then
    begin
      Continue;
    end;
    mRowOf[mIndex] := mCount;
    Result[mCount].Node := mIndex;
    Result[mCount].Parent := -1;
    if ANodes[mIndex].Parent >= 0 then
    begin
      Result[mCount].Parent := mRowOf[ANodes[mIndex].Parent];
    end;
    Result[mCount].Text := RowText(ANodes[mIndex], ATexts);
    Result[mCount].State := StateOf(ANodes[mIndex]);
    Inc(mCount);
  end;
  SetLength(Result, mCount);
end;

class procedure TAtlasTestExplorer.Totals(const ANodes: TArray<TAtlasTestNode>; out ATotal, APassed, AFailed,
  ANotRun: Integer);
var
  mNode: TAtlasTestNode;
begin
  ATotal := 0;
  APassed := 0;
  AFailed := 0;
  ANotRun := 0;
  for mNode in ANodes do
  begin
    if mNode.Kind = TAtlasTestNodeKind.TestUnit then
    begin
      Inc(ATotal, mNode.Tally.Total);
      Inc(APassed, mNode.Tally.FreshPassed);
      Inc(AFailed, mNode.Tally.Failed);
      Inc(ANotRun, mNode.Tally.Total - mNode.Tally.Ran);
    end;
  end;
end;

class function TAtlasTestExplorer.Build(const AUnits: TArray<TAtlasTestUnitInput>;
  const ACases: TArray<TTestCaseResult>): TArray<TAtlasTestNode>;
begin
  Result := Build(AUnits, ACases, nil);
end;

/// <summary>Sekunden, die der Knoten ANode hing (#2397): ein Test oder Fall, dessen voller Name der Hänger nennt, bzw.
/// eine Fixture, in deren Setup oder TearDown es hing; 0 sonst.</summary>
function HungSecondsOf(const ANode: TAtlasTestNode; const AHung: TArray<TAtlasTestHung>): Integer;
var
  mHung: TAtlasTestHung;
begin
  Result := 0;
  for mHung in AHung do
  begin
    if not SameText(mHung.Running.Name, ANode.FullName) then
    begin
      Continue;
    end;
    if ((mHung.Running.Kind = TAtlasTestRunningKind.Test) and
      (ANode.Kind in [TAtlasTestNodeKind.Test, TAtlasTestNodeKind.TestCase])) or
      ((mHung.Running.Kind in [TAtlasTestRunningKind.Fixture, TAtlasTestRunningKind.FixtureSetup]) and
      (ANode.Kind = TAtlasTestNodeKind.Fixture)) then
    begin
      Result := mHung.Seconds;
    end;
  end;
end;

class function TAtlasTestExplorer.Build(const AUnits: TArray<TAtlasTestUnitInput>;
  const ACases: TArray<TTestCaseResult>; const AHung: TArray<TAtlasTestHung>): TArray<TAtlasTestNode>;
var
  mUnitIndex, mIndex: Integer;
begin
  Result := nil;
  for mUnitIndex in SortedUnits(AUnits) do
  begin
    if Length(AUnits[mUnitIndex].Found.Fixtures) > 0 then
    begin
      AddUnit(Result, AUnits[mUnitIndex], mUnitIndex, ACases);
    end;
  end;
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].HungSeconds := HungSecondsOf(Result[mIndex], AHung);
  end;
end;

class function TAtlasTestExplorer.StateOf(const ANode: TAtlasTestNode): TAtlasTestNodeState;
begin
  if ANode.HungSeconds > 0 then
  begin
    // Ein Hänger ist weder grün noch rot: Der Test hat kein Ergebnis, die Testanwendung wurde beendet.
    Exit(TAtlasTestNodeState.Hung);
  end;
  case ANode.Tally.Shown of
    TAtlasTestStatus.Failed:
      Result := TAtlasTestNodeState.Failed;
    TAtlasTestStatus.Passed:
      begin
        Result := TAtlasTestNodeState.Passed;
        if ANode.Tally.IsStale then
        begin
          Result := TAtlasTestNodeState.Stale;
        end;
      end;
    TAtlasTestStatus.Partial:
      Result := TAtlasTestNodeState.Partial;
  else
    Result := TAtlasTestNodeState.NotRun;
  end;
end;

class function TAtlasTestExplorer.Counter(const ANode: TAtlasTestNode): string;
begin
  Result := '';
  if ANode.Tally.Total > 0 then
  begin
    Result := Format('%d/%d', [ANode.Tally.FreshPassed, ANode.Tally.Total]);
  end;
end;

/// <summary>Passt der Knoten zu einem der Filter nach dem letzten Lauf (#2404) in AFilters?</summary>
function MatchesChange(const ANode: TAtlasTestNode; AFilters: TAtlasTestFilters): Boolean;
var
  mFilter: TAtlasTestFilter;
  mChange: TAtlasTestChange;
begin
  Result := False;
  for mFilter in AFilters do
  begin
    if TAtlasTestFilterChange.Change(mFilter, mChange) and (ANode.Changes[mChange] > 0) then
    begin
      Result := True;
    end;
  end;
end;

class function TAtlasTestExplorer.Matches(const ANode: TAtlasTestNode; AFilters: TAtlasTestFilters;
  const ASearch: string; ASlowMs: Integer): Boolean;
var
  mTally: TAtlasTestTally;
begin
  if (ASearch <> '') and (Pos(AnsiLowerCase(ASearch), AnsiLowerCase(ANode.FullName)) = 0) then
  begin
    Exit(False);
  end;
  if AFilters = [] then
  begin
    Exit(True);
  end;
  mTally := ANode.Tally;
  // Ein Hänger gehört zu den Fehlschlägen, die man sucht (#2397).
  Result := ((TAtlasTestFilter.Failed in AFilters) and ((mTally.Failed > 0) or (ANode.HungSeconds > 0))) or
    ((TAtlasTestFilter.NotRun in AFilters) and (mTally.Ran < mTally.Total)) or
    ((TAtlasTestFilter.Stale in AFilters) and mTally.IsStale) or
    ((TAtlasTestFilter.Slow in AFilters) and TAtlasTestDurations.IsSlow(mTally.SlowestMs, ASlowMs)) or
    ((TAtlasTestFilter.Flaky in AFilters) and (ANode.Flaky > 0)) or MatchesChange(ANode, AFilters);
end;

/// <summary>Ein Blatt: Test ohne Fälle (bzw. ignoriert) oder ein Fall. Nur Blätter entscheiden über Filter;
/// innere Knoten folgen ihren Kindern.</summary>
function IsLeaf(const ANodes: TArray<TAtlasTestNode>; AIndex: Integer): Boolean;
begin
  Result := (AIndex = High(ANodes)) or (ANodes[AIndex + 1].Parent <> AIndex);
end;

class function TAtlasTestExplorer.Visible(const ANodes: TArray<TAtlasTestNode>; AFilters: TAtlasTestFilters;
  const ASearch: string; ASlowMs: Integer): TArray<Boolean>;
var
  mIndex, mParent: Integer;
begin
  // Erst leeren: Delphi übergibt Result als Variable des Aufrufers; SetLength auf gleiche Länge behielte die
  // Werte eines früheren Aufrufs (mVisible := Visible(…) zweimal hintereinander).
  Result := nil;
  SetLength(Result, Length(ANodes));
  // Kinder stehen hinter ihrem Elternknoten: rückwärts trägt jeder sichtbare Knoten die Sichtbarkeit nach oben.
  for mIndex := High(ANodes) downto 0 do
  begin
    if IsLeaf(ANodes, mIndex) and Matches(ANodes[mIndex], AFilters, ASearch, ASlowMs) then
    begin
      Result[mIndex] := True;
    end;
    if Result[mIndex] then
    begin
      mParent := ANodes[mIndex].Parent;
      if mParent >= 0 then
      begin
        Result[mParent] := True;
      end;
    end;
  end;
end;

/// <summary>Ist ein Vorfahr von AIndex unter den gewählten?</summary>
function AncestorSelected(const ANodes: TArray<TAtlasTestNode>; const ASelected: TArray<Integer>;
  AIndex: Integer): Boolean;
var
  mParent, mChosen: Integer;
begin
  Result := False;
  mParent := ANodes[AIndex].Parent;
  while mParent >= 0 do
  begin
    for mChosen in ASelected do
    begin
      if mChosen = mParent then
      begin
        Exit(True);
      end;
    end;
    mParent := ANodes[mParent].Parent;
  end;
end;

/// <summary>ANames um AMore ergänzen, ohne doppelte (ohne Groß-/Kleinschreibung).</summary>
procedure AddNames(var ANames: TArray<string>; const AMore: TArray<string>);
var
  mName, mKnown: string;
  mFound: Boolean;
begin
  for mName in AMore do
  begin
    mFound := False;
    for mKnown in ANames do
    begin
      mFound := mFound or SameText(mKnown, mName);
    end;
    if not mFound then
    begin
      ANames := ANames + [mName];
    end;
  end;
end;

class function TAtlasTestExplorer.RunNames(const AUnits: TArray<TAtlasTestUnitInput>;
  const ANodes: TArray<TAtlasTestNode>; const ASelected: TArray<Integer>): TArray<string>;
var
  mIndex, mFixture: Integer;
  mNode: TAtlasTestNode;
  mFound: TDUnitXUnit;
begin
  Result := nil;
  for mIndex in ASelected do
  begin
    if (mIndex < 0) or (mIndex > High(ANodes)) or AncestorSelected(ANodes, ASelected, mIndex) then
    begin
      Continue;
    end;
    mNode := ANodes[mIndex];
    if (mNode.UnitIndex < 0) or (mNode.UnitIndex > High(AUnits)) then
    begin
      Continue;
    end;
    mFound := AUnits[mNode.UnitIndex].Found;
    if mNode.Kind = TAtlasTestNodeKind.TestUnit then
    begin
      for mFixture := 0 to High(mFound.Fixtures) do
      begin
        AddNames(Result, TDUnitXCommandLine.RunNames(mFound, mFixture, -1, -1));
      end;
    end
    else
    begin
      AddNames(Result, TDUnitXCommandLine.RunNames(mFound, mNode.FixtureIndex, mNode.TestIndex, mNode.CaseIndex));
    end;
  end;
end;

class function TAtlasTestExplorer.ResultsOf(const ANode: TAtlasTestNode; const AUnits: TArray<TAtlasTestUnitInput>;
  const ACases: TArray<TTestCaseResult>): TArray<TTestCaseResult>;
var
  mFound: TDUnitXUnit;
  mFixture, mMethod, mCase: string;
  mAll: TArray<TTestCaseResult>;
  mItem: TTestCaseResult;
  mRest: TArray<TTestCaseResult>;
begin
  Result := nil;
  if (ANode.Kind = TAtlasTestNodeKind.TestUnit) or (ANode.UnitIndex < 0) or (ANode.UnitIndex > High(AUnits)) then
  begin
    Exit;
  end;
  mFound := AUnits[ANode.UnitIndex].Found;
  mFixture := mFound.Fixtures[ANode.FixtureIndex].Name;
  mMethod := '';
  mCase := '';
  if ANode.TestIndex >= 0 then
  begin
    mMethod := mFound.Fixtures[ANode.FixtureIndex].Tests[ANode.TestIndex].Method;
  end;
  if ANode.CaseIndex >= 0 then
  begin
    mCase := mFound.Fixtures[ANode.FixtureIndex].Tests[ANode.TestIndex].Cases[ANode.CaseIndex];
  end;
  mAll := TAtlasTestRun.ResultsOf(ACases, mFound.UnitName, mFixture, mMethod, mCase);
  mRest := nil;
  for mItem in mAll do
  begin
    if mItem.IsFailure then
    begin
      Result := Result + [mItem];
    end
    else
    begin
      mRest := mRest + [mItem];
    end;
  end;
  Result := Result + mRest;
end;

class function TAtlasTestExplorer.StackLines(const AStackTrace: string;
  const AUnits: TArray<TAtlasTestUnitRef>): TArray<TAtlasTestStackLine>;
var
  mEntry: string;
  mLine: TAtlasTestStackLine;
  mUnit: TAtlasTestUnitRef;
  mFound, mLongest: Integer;
begin
  Result := nil;
  for mEntry in AStackTrace.Split([#10]) do
  begin
    mLine := Default(TAtlasTestStackLine);
    mLine.Text := TrimRight(mEntry);
    mLine.Line := -1;
    if Trim(mLine.Text) = '' then
    begin
      Continue;
    end;
    mLongest := -1;
    for mUnit in AUnits do
    begin
      // „Rechner“ steht auch in „Rechner.Tests 42“: der längste passende Unitname gilt.
      mFound := TAtlasAssertLine.FromStackTrace(mLine.Text, mUnit.UnitName, mUnit.FileName, MaxInt);
      if (mFound >= 0) and (Length(mUnit.UnitName) > mLongest) then
      begin
        mLongest := Length(mUnit.UnitName);
        mLine.FileName := mUnit.FileName;
        mLine.Line := mFound;
      end;
    end;
    Result := Result + [mLine];
  end;
end;

/// <summary>Mehrzeilige Meldungen: nur die erste Zeile, der Rest steht im Stacktrace bzw. im Bericht.</summary>
function FirstLine(const AMessage: string): string;
begin
  Result := Trim(AMessage);
  if Pos(#10, Result) > 0 then
  begin
    Result := TrimRight(Copy(Result, 1, Pos(#10, Result) - 1));
  end;
end;

/// <summary>Zeile ohne Fundstelle.</summary>
function TextLine(const AText: string): TAtlasTestStackLine;
begin
  Result := Default(TAtlasTestStackLine);
  Result.Text := AText;
  Result.Line := -1;
end;

class function TAtlasTestExplorer.DetailLines(const AResults: TArray<TTestCaseResult>;
  const AUnits: TArray<TAtlasTestUnitRef>; const ATexts: TAtlasTestDetailTexts): TArray<TAtlasTestStackLine>;
var
  mFirst: TTestCaseResult;
  mMessage: string;
begin
  if Length(AResults) = 0 then
  begin
    Result := [TextLine(ATexts.NotRun)];
    Exit;
  end;
  mFirst := AResults[0];
  if mFirst.Outcome = TTestOutcome.Passed then
  begin
    Result := [TextLine(Format(ATexts.Passed, [TTestResults.DurationText(mFirst.DurationMs,
      ATexts.DecimalSeparator)]))];
    Exit;
  end;
  mMessage := FirstLine(mFirst.Message);
  if mFirst.Outcome = TTestOutcome.Skipped then
  begin
    Result := [TextLine(Format(ATexts.Skipped, [mMessage]))];
    Exit;
  end;
  Result := [TextLine(Format(ATexts.Message, [mMessage]))];
  if mFirst.HasValues then
  begin
    Result := Result + [TextLine(Format(ATexts.Expected, [mFirst.Expected])),
      TextLine(Format(ATexts.Actual, [mFirst.Actual]))];
  end;
  if Trim(mFirst.StackTrace) <> '' then
  begin
    Result := Result + [TextLine(ATexts.Stack)] + StackLines(mFirst.StackTrace, AUnits);
  end;
end;

class function TAtlasTestExplorer.FlakyOf(const ANode: TAtlasTestNode; const AUnits: TArray<TAtlasTestUnitInput>;
  out AFlaky: TAtlasFlakyTest): Boolean;
var
  mFound: TDUnitXUnit;
  mIndex: Integer;
begin
  AFlaky := Default(TAtlasFlakyTest);
  if (ANode.Flaky = 0) or (ANode.TestIndex < 0) or (ANode.UnitIndex < 0) or (ANode.UnitIndex > High(AUnits)) then
  begin
    Exit(False);
  end;
  mFound := AUnits[ANode.UnitIndex].Found;
  mIndex := FlakyIndex(AUnits[ANode.UnitIndex], mFound.Fixtures[ANode.FixtureIndex].Name,
    mFound.Fixtures[ANode.FixtureIndex].Tests[ANode.TestIndex].Method);
  Result := mIndex >= 0;
  if Result then
  begin
    AFlaky := AUnits[ANode.UnitIndex].Flaky[mIndex];
  end;
end;

class function TAtlasTestExplorer.ChangeOf(const ANode: TAtlasTestNode; const AUnits: TArray<TAtlasTestUnitInput>;
  out AEntry: TAtlasTestChangeEntry): Boolean;
var
  mFound: TDUnitXUnit;
  mIndex: Integer;
begin
  AEntry := Default(TAtlasTestChangeEntry);
  if (ANode.TestIndex < 0) or (ANode.UnitIndex < 0) or (ANode.UnitIndex > High(AUnits)) then
  begin
    Exit(False);
  end;
  mFound := AUnits[ANode.UnitIndex].Found;
  mIndex := ChangeIndex(AUnits[ANode.UnitIndex], mFound.Fixtures[ANode.FixtureIndex].Name,
    mFound.Fixtures[ANode.FixtureIndex].Tests[ANode.TestIndex].Method);
  Result := mIndex >= 0;
  if Result then
  begin
    AEntry := AUnits[ANode.UnitIndex].Changes[mIndex];
  end;
end;

class function TAtlasTestExplorer.ChangeCounts(const ANodes: TArray<TAtlasTestNode>): TAtlasTestChangeCounts;
var
  mNode: TAtlasTestNode;
  mChange: TAtlasTestChange;
begin
  Result := Default(TAtlasTestChangeCounts);
  for mNode in ANodes do
  begin
    if mNode.Kind = TAtlasTestNodeKind.Test then
    begin
      for mChange := Low(TAtlasTestChange) to High(TAtlasTestChange) do
      begin
        Inc(Result[mChange], mNode.Changes[mChange]);
      end;
    end;
  end;
end;

class function TAtlasTestExplorer.FlakyLines(const AFlaky: TAtlasFlakyTest; const ASince: string;
  const ATexts: TAtlasTestFlakyTexts): TArray<TAtlasTestStackLine>;
begin
  Result := [TextLine(Format(ATexts.Summary, [TAtlasTestHistory.Dots(AFlaky.Results, ATexts.PassedDot,
    ATexts.FailedDot), AFlaky.Failed, AFlaky.Runs]))];
  if ASince <> '' then
  begin
    Result := Result + [TextLine(Format(ATexts.Since, [ASince]))];
  end;
  if AFlaky.LastMessage <> '' then
  begin
    Result := Result + [TextLine(Format(ATexts.Message, [FirstLine(AFlaky.LastMessage)]))];
  end;
end;

{ TAtlasTestExplorerChoice }

class function TAtlasTestExplorerChoice.Project(const ACurrent: string; const AProjects: TArray<string>;
  const AActive: string): string;
begin
  if (ACurrent <> '') and (IndexText(ACurrent, AProjects) >= 0) then
  begin
    Exit(ACurrent);
  end;
  // Vorwahl: das aktive Testprojekt, sonst das erste.
  Result := '';
  if (AActive <> '') and (IndexText(AActive, AProjects) >= 0) then
  begin
    Result := AActive;
  end
  else if Length(AProjects) > 0 then
  begin
    Result := AProjects[0];
  end;
end;

class function TAtlasTestExplorerChoice.Status(ABusy: Boolean; const AProject: string;
  ANodeCount: Integer): TAtlasTestExplorerStatus;
begin
  if ABusy then
  begin
    Result := TAtlasTestExplorerStatus.Running;
  end
  else if AProject = '' then
  begin
    Result := TAtlasTestExplorerStatus.NoProject;
  end
  else if ANodeCount = 0 then
  begin
    Result := TAtlasTestExplorerStatus.NoTests;
  end
  else
  begin
    Result := TAtlasTestExplorerStatus.Summary;
  end;
end;

class function TAtlasTestExplorerChoice.StaleCount(const ANodes: TArray<TAtlasTestNode>): Integer;
var
  mNode: TAtlasTestNode;
begin
  Result := 0;
  for mNode in ANodes do
  begin
    if (mNode.Kind = TAtlasTestNodeKind.Test) and
      (TAtlasTestExplorer.StateOf(mNode) = TAtlasTestNodeState.Stale) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasTestExplorerChoice.DetailName(const ANodes: TArray<TAtlasTestNode>; AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex <= High(ANodes)) and (ANodes[AIndex].Kind <> TAtlasTestNodeKind.TestUnit) then
  begin
    Result := ANodes[AIndex].FullName;
  end;
end;

class function TAtlasTestExplorerChoice.DebugSelection(const AUnits: TArray<TAtlasTestUnitInput>;
  const ANodes: TArray<TAtlasTestNode>; const AChosen: TArray<Integer>): TAtlasTestSelection;
var
  mNode: TAtlasTestNode;
begin
  mNode := ANodes[AChosen[0]];
  // Eine ganze Testunit: über ihre erste Fixture benennen, die Namen decken alle ab.
  Result := TAtlasTestDebug.Selection(AUnits[mNode.UnitIndex].Found, Max(mNode.FixtureIndex, 0), mNode.TestIndex,
    mNode.CaseIndex);
  Result.Names := TAtlasTestExplorer.RunNames(AUnits, ANodes, AChosen);
  if (Length(AChosen) > 1) or (mNode.Kind = TAtlasTestNodeKind.TestUnit) then
  begin
    // Mehrere Tests: kein einmaliger Haltepunkt am Anfang eines davon.
    Result.BreakLine := -1;
  end;
end;

class function TAtlasTestExplorerChoice.HungLine(const ANodes: TArray<TAtlasTestNode>;
  const ATemplate: string): string;
var
  mIndex, mParent: Integer;
  mCaption: string;
begin
  Result := '';
  for mIndex := 0 to High(ANodes) do
  begin
    if ANodes[mIndex].HungSeconds <= 0 then
    begin
      Continue;
    end;
    // Fixture.Test.Fall: die Namen der Knoten bis zur Testunit, ohne sie.
    mCaption := ANodes[mIndex].Caption;
    mParent := ANodes[mIndex].Parent;
    while (mParent >= 0) and (ANodes[mParent].Kind <> TAtlasTestNodeKind.TestUnit) do
    begin
      mCaption := ANodes[mParent].Caption + '.' + mCaption;
      mParent := ANodes[mParent].Parent;
    end;
    Exit(Format(ATemplate, [mCaption, ANodes[mIndex].HungSeconds]));
  end;
end;

class function TAtlasTestExplorerChoice.SubjectOf(const AUnit: TDUnitXUnit;
  const ANode: TAtlasTestNode): TAtlasTestSeriesSubject;
var
  mFixture: TDUnitXFixture;
begin
  Result := TAtlasTestSeriesSubject.Make(AUnit.UnitName, '', '', '');
  if (ANode.FixtureIndex < 0) or (ANode.FixtureIndex > High(AUnit.Fixtures)) then
  begin
    Exit;
  end;
  mFixture := AUnit.Fixtures[ANode.FixtureIndex];
  Result.Fixture := mFixture.Name;
  if (ANode.TestIndex >= 0) and (ANode.TestIndex <= High(mFixture.Tests)) then
  begin
    Result.Method := mFixture.Tests[ANode.TestIndex].Method;
    if (ANode.CaseIndex >= 0) and (ANode.CaseIndex <= High(mFixture.Tests[ANode.TestIndex].Cases)) then
    begin
      Result.CaseName := mFixture.Tests[ANode.TestIndex].Cases[ANode.CaseIndex];
    end;
  end;
end;

class function TAtlasTestExplorerChoice.ShuffleNames(const AUnits: TArray<TAtlasTestUnitInput>;
  const ANodes: TArray<TAtlasTestNode>; const AChosen: TArray<Integer>): TArray<string>;
var
  mIndex: Integer;
  mNode: TAtlasTestNode;
begin
  Result := nil;
  for mIndex in AChosen do
  begin
    mNode := ANodes[mIndex];
    Result := Result + TAtlasTestShuffle.SingleNames(AUnits[mNode.UnitIndex].Found, mNode.FixtureIndex,
      mNode.TestIndex, mNode.CaseIndex);
  end;
end;

class function TAtlasTestExplorerChoice.BenchmarkNames(const AUnits: TArray<TAtlasTestUnitInput>;
  const ANodes: TArray<TAtlasTestNode>; const AChosen: TArray<Integer>; const ACategory: string): TArray<string>;
var
  mIndex: Integer;
  mNode: TAtlasTestNode;
  mName: string;
begin
  Result := nil;
  for mIndex in AChosen do
  begin
    mNode := ANodes[mIndex];
    for mName in TAtlasBenchmarkTargets.Names(AUnits[mNode.UnitIndex].Found, mNode.FixtureIndex, mNode.TestIndex,
      mNode.CaseIndex, ACategory) do
    begin
      // Ein Knoten unter einem ebenfalls gewählten zählt nicht doppelt.
      if IndexText(mName, Result) < 0 then
      begin
        Result := Result + [mName];
      end;
    end;
  end;
end;

class function TAtlasTestExplorerChoice.TraceSteps(const AUnits: TArray<TAtlasTestUnitInput>;
  const ANodes: TArray<TAtlasTestNode>; const AChosen: TArray<Integer>;
  out AGroups: TArray<TArray<string>>): TArray<TAtlasTraceStep>;
var
  mIndex: Integer;
  mNode: TAtlasTestNode;
begin
  Result := nil;
  AGroups := nil;
  for mIndex in AChosen do
  begin
    mNode := ANodes[mIndex];
    TAtlasTraceTargets.Add(AUnits[mNode.UnitIndex].Found, AUnits[mNode.UnitIndex].FileName, mNode.FixtureIndex,
      Result, AGroups);
  end;
end;

{ TAtlasTestExplorerLayout }

end.
