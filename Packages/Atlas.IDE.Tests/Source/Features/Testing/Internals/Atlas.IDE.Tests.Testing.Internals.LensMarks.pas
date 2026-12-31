/// <summary>Code Lens „Test ausführen“ und „Debuggen“ an Fixtures, Tests und Fällen: Stand der Marken.</summary>
/// <remarks>
/// Code Lens „Test ausführen“ und „Debuggen“ an [TestFixture], [Test] und
/// [TestCase] (#69, #585), Stand der Marken (IAtlasTestsLensModel; die Ansicht zeichnet sie):
/// - Erkennen: Der Takt der Ansicht meldet den oberen Editor. Nach einer Tipp-Pause
///   liest der Ablauf Fixtures und Tests der Unit mit Atlas.Text.DUnitX (lokal, ohne
///   Server; dieselbe Erkennung wie das MCP-Werkzeug run_tests und #154).
/// - Beschriften: hinter dem Ende der Attributzeile ([TestFixture], [Test];
///   ohne Attribut hinter der Deklaration) eine Marke „Test ausführen“ bzw.
///   „Tests der Klasse ausführen“, nach einem Lauf mit dem Stand (bestanden
///   grün, fehlgeschlagen in der Fehlerfarbe). Eine Marke über mehrere Tests
///   (Fixture, alle Fälle einer [TestCase]-Methode) gilt erst als bestanden,
///   wenn jeder ihrer Tests ein Ergebnis hat; lief erst ein Teil, steht dort
///   „1/4 bestanden“ in der Warnfarbe (gelb, TAtlasTestTally); während eines Laufs (auch im
///   Debugger) „Tests laufen …“. Wurde ein Test seit dem Lauf geändert
///   (tests.stale, #1770), zeigt die Marke den alten Stand grau und kursiv mit
///   „(veraltet)“; die Zählung nimmt veraltete Ergebnisse nicht als bestanden.
///   Mit tests.showDuration (#1772) folgt nach einem Lauf die Dauer („· 12 ms“,
///   an der Klassenmarke die Summe); liegt der langsamste Test der Marke über
///   tests.slowMs, steht „· langsam“ dahinter und die Marke ist gelb, auch wenn
///   er bestand (fehlgeschlagen bleibt rot, veraltet grau).
///   Bestanden mit Leck (tests.leaks, #1774): „· Leck: 40 Bytes“ und gelb wie
///   langsam (Atlas.IDE.Tests.Testing.Internals.Leaks).
///   Nach „N-mal ausführen“ bzw. „In zufälliger Reihenfolge ausführen“
///   (#1782, Atlas.IDE.Tests.Testing.Internals.SeriesRun) steht an der Marke der Serie ihr Ergebnis
///   („20× ausgeführt · 18 bestanden, 2 rot“, gemischt gelb), während der Serie
///   „Tests laufen … 7/20“, bis zum nächsten Lauf.
///   Wackelt ein Test bei unverändertem Rumpf (tests.flaky, #1773),
///   folgt „· wackelt (3 von 10 rot)“ und die Marke ist gelb; die
///   Klassenmarke nennt die Zahl ihrer wackelnden Tests.
///   Hat eine [TestCase]-Methode je Fall eine
///   eigene Zeile, steht an jedem [TestCase] „Fall ausführen“ und die Marke
///   der Methode (alle Fälle) an der Deklaration. Mit „Test debuggen“
///   (TestDebug, #585) folgt je Marke ein zweiter Knopf: „Debuggen“. An einer roten Marke folgt
///   „Debuggen bis zum Fehlschlag (Zeile N)“ (#2403): Haltepunkt an der Zeile des Fehlschlags statt an der ersten
///   Anweisung (bei veraltetem Ergebnis ohne Zeile). Ist der Test
///   mit erwartetem und erhaltenem Wert fehlgeschlagen (tests.compare, #1779),
///   folgt „Vergleichen“. An einem Test oder einer Fixture mit der Kategorie aus tests.benchmark.category
///   (#2622, Testing.Internals.BenchmarkRun) folgt „Benchmark messen“; nach der Messung steht an der Marke
///   „Median 2,12 s ±0,05“, während sie läuft „Benchmark läuft … 3/8“, bis zum nächsten Lauf.
/// - Klick: „Test ausführen“ startet den Test, den Fall bzw. alle
///   Tests der Fixture im Testprojekt der Unit (--run mit den Namen aus
///   Atlas.Text.DUnitX, [TestCase] je Fall); „Debuggen“ startet ihn im
///   Debugger (Testing.Internals.Debugger); „Debuggen bis zum Fehlschlag“ startet nur diesen Test bzw. Fall
///   (Atlas.IDE.Tests.Testing.Internals.FailureDebug); „Vergleichen“ zeigt erwartet und
///   erhalten (Atlas.IDE.Tests.Testing.Internals.CompareCommand über TAtlasTestCompareHooks), bei
///   Vergleichsdateien als „Abweichung · Vergleich“ (#1881). Strg+Klick tut nichts.
/// - Ändert sich der Stand der Läufe (TAtlasIdeTests.Version), lässt der
///   Takt den Editor neu zeichnen.
/// Abschaltbar über „Code Lens „Test ausführen““ (codeLens.tests, Schlüssel
/// gemeinsam mit #585) und über „Tests ausführen“ (TestRun); ohne sie
/// gibt es keine Marke und keinen Klick. Der Knopf „Debuggen“
/// zusätzlich über „Test debuggen“ (TestDebug). An einer Methode mit [TestCase]
/// folgt „4 Fälle · 1 rot · Tabelle“ (#1879, tests.testCaseTable); der Klick ruft
/// OnTable (TestCase-Tabelle, Atlas.IDE.Tests.Testing.Internals.CaseTableCommand). Anker für das Ausblenden am Element
/// (#628) ist Fixture.Methode[.Fall].</remarks>
unit Atlas.IDE.Tests.Testing.Internals.LensMarks;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Contract.Lens,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.FailureBreak,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Lens,
  Atlas.IDE.Tests.Testing.Internals.Flaky,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Debugger;

type
  /// <summary>Tabelle der Testmethode an ALine (0-basiert) von AFileName öffnen (#1879).</summary>
  TAtlasTestsLensTableProc = reference to procedure(const AFileName: string; ALine: Integer);

  TAtlasTestsLensMarks = class(TInterfacedObject, IAtlasTestsLensModel)
  private type
    /// <summary>Lebt, solange der Ablauf lebt; ein eingereihter Klick prüft es.</summary>
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
  private const
    cQuietMs = 400;
  private
    FTests: TAtlasIdeTests;
    FDebugger: TAtlasIdeTestDebugger;
    FCompare: TAtlasTestCompareHooks;
    FOnTable: TAtlasTestsLensTableProc;
    FRepaint: TProc;
    FAlive: TAlive;
    FAliveRef: IInterface;
    FFileName: string;
    FText: string;
    FChangedAt: UInt64;
    /// <summary>Stand, zu dem FMarks gehört.</summary>
    FScannedFile: string;
    FScannedText: string;
    FUnitName: string;
    /// <summary>Fixtures und Tests des gelesenen Stands, Abfragen und Stand der Tests: veraltet (#1770), wackelt
    /// (#1773).</summary>
    FFound: TDUnitXUnit;
    FQueries: TAtlasTestStateQueries;
    FState: TAtlasTestUnitState;
    FMarks: TArray<TAtlasTestLensMark>;
    /// <summary>Je Marke: Gehört ein Benchmark dazu (#2622)? Gilt für den gelesenen Stand; leer ohne Haken Measure.
    /// </summary>
    FBenchmarks: TArray<Boolean>;
    /// <summary>Plan für „Debuggen bis zum Fehlschlag“ (#2403) je Marke; Selection.Method leer = kein roter Test.
    /// </summary>
    FPlans: TArray<TAtlasFailureBreak>;
    FVersion: Integer;
    FShowing: Boolean;
    /// <summary>Fixtures und Tests des gemerkten Texts lesen und die Marken daraus bilden.</summary>
    procedure Scan;
    /// <summary>Veraltete (#1770) und wackelnde Tests (#1773) des gelesenen Stands neu bestimmen.</summary>
    procedure UpdateStale;
    /// <summary>FBenchmarks für die Marken FMarks bestimmen (Kategorie der atlas.json aus tests.benchmark.category).
    /// </summary>
    procedure FindBenchmarks(const AFound: TDUnitXUnit);
    /// <summary>Plan je Marke (FPlans) aus den Ergebnissen der Läufe; ALines: Zeilen der Unit.</summary>
    procedure UpdatePlans(const ALines: TArray<string>);
    /// <summary>Marken und gelesene Unit vergessen.</summary>
    procedure Clear;
    /// <summary>Beschriftung der Marke und Stand ihrer Tests (Farbe); AWarn: gelb (langsam oder Leck).</summary>
    function Caption(const AMark: TAtlasTestLensMark; out AStatus: TAtlasTestStatus; out AStale,
      AWarn: Boolean): string;
    /// <summary>„Debuggen“ (#585), an einer roten Marke „Debuggen bis zum Fehlschlag“ (#2403), an einer
    /// fehlgeschlagenen Marke (AFailed) „Vergleichen“ (#1779), an einer Methode mit [TestCase] „Tabelle“ (#1879) und
    /// an einer Marke mit Benchmarks (ABenchmark) „Benchmark messen“ (#2622).</summary>
    procedure AddButtons(AIndex: Integer; AFailed, ABenchmark: Boolean; var AItem: TAtlasTestLensItem);
  public
    /// <summary>ATests und ADebugger gehören dem Aufrufer und leben länger als dieser Ablauf; AQueries nennt die
    /// Tests mit veraltetem Ergebnis (#1770) und die wackelnden (#1773, je nil = keine), ACompare den Knopf
    /// „Vergleichen“ (#1779, leer = keiner), AOnTable den Knopf „Tabelle“ (#1879, nil = keiner); ARepaint lässt
    /// den oberen Editor neu zeichnen.</summary>
    constructor Create(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; const AQueries: TAtlasTestStateQueries;
      const ACompare: TAtlasTestCompareHooks; const AOnTable: TAtlasTestsLensTableProc; const ARepaint: TProc);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Tick(const AFileName, AText: string);
    /// <inheritdoc/>
    function Wanted: Boolean;
    /// <inheritdoc/>
    function Showing: Boolean;
    /// <inheritdoc/>
    function FileName: string;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function ItemAt(ALine: Integer; const ALineText: string): Integer;
    /// <inheritdoc/>
    function Item(AIndex: Integer): TAtlasTestLensItem;
    /// <inheritdoc/>
    procedure Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean; const AAt: TPoint);
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Settings.Access,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.Tests.Testing.Internals.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Slowdown,
  Atlas.IDE.Tests.Testing.Internals.RunChanges,
  Atlas.IDE.Tests.Testing.Internals.Explorer,
  Atlas.IDE.Tests.Testing.Internals.ExplorerChanges,
  Atlas.IDE.Tests.Testing.Internals.FailureDebug,
  Atlas.IDE.Tests.Testing.Internals.Texts;

{ TAtlasTestsLensMarks }

constructor TAtlasTestsLensMarks.Create(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  const AQueries: TAtlasTestStateQueries; const ACompare: TAtlasTestCompareHooks;
  const AOnTable: TAtlasTestsLensTableProc; const ARepaint: TProc);
begin
  inherited Create;
  FTests := ATests;
  FDebugger := ADebugger;
  FQueries := AQueries;
  FCompare := ACompare;
  FOnTable := AOnTable;
  FRepaint := ARepaint;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  FVersion := -1;
end;

destructor TAtlasTestsLensMarks.Destroy;
begin
  FAlive.Alive := False;
  FAliveRef := nil;
  FCompare := Default(TAtlasTestCompareHooks);
  FQueries := Default(TAtlasTestStateQueries);
  FOnTable := nil;
  FRepaint := nil;
  inherited Destroy;
end;

procedure TAtlasTestsLensMarks.Tick(const AFileName, AText: string);
begin
  if not Wanted then
  begin
    Clear;
    Exit;
  end;
  if not SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    Exit;
  end;
  if not TPathKeys.Same(FFileName, AFileName) or (FText <> AText) then
  begin
    FFileName := AFileName;
    FText := AText;
    FChangedAt := TAtlasTicks.Now;
  end
  else if (TAtlasTicks.Since(FChangedAt) >= cQuietMs) and
    (not TPathKeys.Same(FScannedFile, FFileName) or (FScannedText <> FText)) then
  begin
    Scan;
  end;
  // Lauf begonnen oder beendet: Stand neu zeichnen.
  if FShowing and (FTests.Version <> FVersion) then
  begin
    FVersion := FTests.Version;
    UpdateStale;
    TAtlasCalls.Call(FRepaint);
  end;
end;

procedure TAtlasTestsLensMarks.UpdateStale;
var
  mLines: TArray<string>;
begin
  FState := Default(TAtlasTestUnitState);
  FPlans := nil;
  if (Length(FMarks) > 0) and not FTests.Busy then
  begin
    mLines := TTextLines.SplitLines(FScannedText);
    FState := FQueries.StateOf(FFound, mLines);
    UpdatePlans(mLines);
  end;
end;

procedure TAtlasTestsLensMarks.UpdatePlans(const ALines: TArray<string>);
var
  mUnit: TAtlasTestUnitInput;
begin
  // Nur, wo der Knopf zu sehen ist.
  if not TAtlasTestDebug.LensDebugWanted(TAtlasSettings.Current) then
  begin
    Exit;
  end;
  mUnit := Default(TAtlasTestUnitInput);
  mUnit.FileName := FScannedFile;
  mUnit.Found := FFound;
  mUnit.Lines := ALines;
  mUnit.StaleKeys := FState.StaleKeys;
  FPlans := TAtlasTestFailureBreak.ForMarks(FTests.Report.Cases, FMarks, mUnit,
    TAtlasIdeTestFailureDebug.OwnUnits(FScannedFile));
end;

procedure TAtlasTestsLensMarks.Clear;
begin
  FMarks := nil;
  FUnitName := '';
  FFound := Default(TDUnitXUnit);
  FState := Default(TAtlasTestUnitState);
  FBenchmarks := nil;
  FPlans := nil;
  FScannedFile := '';
  FScannedText := '';
  if FShowing then
  begin
    FShowing := False;
    TAtlasCalls.Call(FRepaint);
  end;
end;

procedure TAtlasTestsLensMarks.Scan;
var
  mFound: TDUnitXUnit;
  mMarks: TArray<TAtlasTestLensMark>;
begin
  mFound := TDUnitXSource.Scan(TTextLines.SplitLines(FText));
  mMarks := TAtlasTestLens.Marks(mFound);
  FScannedFile := FFileName;
  FScannedText := FText;
  FUnitName := mFound.UnitName;
  FFound := mFound;
  if (Length(mMarks) = 0) and (Length(FMarks) = 0) then
  begin
    Exit;
  end;
  FMarks := mMarks;
  FindBenchmarks(mFound);
  UpdateStale;
  FShowing := Length(mMarks) > 0;
  FVersion := FTests.Version;
  TAtlasCalls.Call(FRepaint);
end;

procedure TAtlasTestsLensMarks.FindBenchmarks(const AFound: TDUnitXUnit);
var
  mCategory: string;
  mIndex: Integer;
begin
  FBenchmarks := nil;
  if not Assigned(FCompare.Measure) then
  begin
    Exit;
  end;
  mCategory := TAtlasBenchmarkTargets.CategoryOfFile(FFileName);
  SetLength(FBenchmarks, Length(FMarks));
  for mIndex := 0 to High(FMarks) do
  begin
    FBenchmarks[mIndex] := TAtlasBenchmarkTargets.AppliesTo(AFound, FMarks[mIndex].Selection.Fixture,
      FMarks[mIndex].Selection.Method, mCategory);
  end;
end;

function TAtlasTestsLensMarks.Wanted: Boolean;
begin
  Result := TAtlasTestDebug.LensWanted(TAtlasSettings.Current) and not TAtlasGuard.Disabled(TAtlasFeature.CodeLens);
end;

function TAtlasTestsLensMarks.Showing: Boolean;
begin
  Result := FShowing;
end;

function TAtlasTestsLensMarks.FileName: string;
begin
  Result := FScannedFile;
end;

function TAtlasTestsLensMarks.Count: Integer;
begin
  Result := Length(FMarks);
end;

function TAtlasTestsLensMarks.ItemAt(ALine: Integer; const ALineText: string): Integer;
var
  mIndex: Integer;
begin
  // Text seit dem Lesen verschoben: keine Marke an einer Leerzeile.
  if Trim(ALineText) = '' then
  begin
    Exit(-1);
  end;
  for mIndex := 0 to High(FMarks) do
  begin
    if FMarks[mIndex].Line = ALine then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Dauer und „langsam“ an der Beschriftung ACaption (#1772, tests.showDuration, tests.slowMs);
/// fehlgeschlagen und veraltet ist nie langsam.</summary>
function DurationCaption(const ACaption: string; const ATally: TAtlasTestTally; AStatus: TAtlasTestStatus;
  out ASlow: Boolean): string;
var
  mTexts: TAtlasTestDurationTexts;
  mSlowMs: Integer;
begin
  ASlow := False;
  if not TAtlasSettings.Current.TestsShowDuration or (AStatus = TAtlasTestStatus.Unknown) then
  begin
    Exit(ACaption);
  end;
  mTexts := Default(TAtlasTestDurationTexts);
  mTexts.Duration := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsLensDuration);
  mTexts.Slow := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsLensSlow);
  mTexts.DecimalSeparator := FormatSettings.DecimalSeparator;
  mSlowMs := TAtlasTestLens.SlowLimit(AStatus, ATally.IsStale, TAtlasTestingSettings.Current.TestsSlowMs);
  Result := ATally.WithDuration(ACaption, mSlowMs, mTexts, ASlow);
end;

/// <summary>Ergebnis einer Serie an der Marke (#1782, Haken Series bzw. #2622, Haken BenchmarkMark): Beschriftung
/// und Stand (gemischt gelb wie Partial); False ohne Serie für diese Marke.</summary>
function SeriesCaption(const AMarkOf: TAtlasTestSeriesMarkFunc; const ASelection: TAtlasTestSelection;
  out ACaption: string; out AStatus: TAtlasTestStatus): Boolean;
var
  mMark: TAtlasTestSeriesMark;
begin
  AStatus := TAtlasTestStatus.Unknown;
  mMark := Default(TAtlasTestSeriesMark);
  Result := Assigned(AMarkOf) and AMarkOf(ASelection, mMark);
  ACaption := mMark.Caption;
  if Result then
  begin
    AStatus := TAtlasTestLens.SeriesStatus(mMark);
  end;
end;

/// <summary>„wackelt (3 von 10 rot)“ bzw. an der Klassenmarke „2 wackeln“ an ACaption (#1773); AWarn wird gelb.
/// Ohne wackelnden Test bleibt ACaption.</summary>
function FlakyCaption(const ACaption: string; const AState: TAtlasTestUnitState; const AUnitName: string;
  const ASelection: TAtlasTestSelection; var AWarn: Boolean): string;
var
  mCount, mFailed, mRuns: Integer;
begin
  Result := ACaption;
  mCount := AState.FlakyCount(AUnitName, ASelection.Fixture, ASelection.Method, mFailed, mRuns);
  if mCount = 0 then
  begin
    Exit;
  end;
  AWarn := True;
  if ASelection.Method <> '' then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensFlaky, [ACaption, mFailed, mRuns]);
  end
  else
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensFlakyFixture, [ACaption, mCount]);
  end;
end;

/// <summary>„neu rot, war grün um 11:02“ an ACaption der Marke eines Tests (#2404, tests.runChanges); ohne Einteilung
/// des Tests, an Fixture und Klasse bleibt ACaption.</summary>
function ChangeCaption(const ACaption: string; const AState: TAtlasTestUnitState; const AUnitName: string;
  const ASelection: TAtlasTestSelection): string;
var
  mEntry: TAtlasTestChangeEntry;
  mText: string;
begin
  Result := ACaption;
  if not TAtlasTestingSettings.Current.TestsRunChanges or
    not AState.ChangeOf(AUnitName, ASelection.Fixture, ASelection.Method, mEntry) then
  begin
    Exit;
  end;
  mText := TAtlasTestRunChanges.Line(mEntry, TAtlasTestRunChanges.TimeText(
    TTimeZone.Local.ToLocalTime(mEntry.BeforeUtc), Now), TAtlasIdeExplorerChanges.Descriptions);
  if mText <> '' then
  begin
    Result := ACaption + ' · ' + mText;
  end;
end;

/// <summary>„3,1× langsamer“ an ACaption der Marke eines Tests (#2398, tests.slowdown); ohne Verlangsamung des Tests,
/// an Fixture und Klasse bleibt ACaption. Die Marke bleibt, wie sie ist: „Langsamer“ ist kein Fehlschlag.</summary>
function SlowdownCaption(const ACaption: string; const AState: TAtlasTestUnitState; const AUnitName: string;
  const ASelection: TAtlasTestSelection): string;
var
  mTrend: TAtlasTestTrend;
begin
  Result := ACaption;
  if AState.SlowdownOf(AUnitName, ASelection.Fixture, ASelection.Method, mTrend) then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.SlowerMark, [ACaption,
      TAtlasTestSlowdowns.FactorText(mTrend.Factor10, FormatSettings.DecimalSeparator)]);
  end;
end;

function TAtlasTestsLensMarks.Caption(const AMark: TAtlasTestLensMark; out AStatus: TAtlasTestStatus;
  out AStale, AWarn: Boolean): string;
const
  cRunTexts: array[TAtlasTestLensKind] of TAtlasTestsTextId = (TAtlasTestsTextId.TestsLensRunFixture,
    TAtlasTestsTextId.TestsLensRunCase, TAtlasTestsTextId.TestsLensRun);
var
  mTally: TAtlasTestTally;
begin
  AStatus := TAtlasTestStatus.Unknown;
  AStale := False;
  AWarn := False;
  // Serie (#1782) bzw. Benchmark-Messung (#2622): während und nach ihr steht ihr Ergebnis an der Marke, bis zum
  // nächsten Lauf.
  if SeriesCaption(FCompare.Series, AMark.Selection, Result, AStatus) or
    SeriesCaption(FCompare.BenchmarkMark, AMark.Selection, Result, AStatus) then
  begin
    Exit;
  end;
  if FTests.Busy then
  begin
    Exit(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsLensRunning));
  end;
  Result := TAtlasTestsStrings.Text(cRunTexts[TAtlasTestLens.KindOf(AMark.Selection)]);
  // Nur der Stand der Tests dieser Marke: Ein einzelner Test macht die Fixture nicht „bestanden“.
  // Veraltete Ergebnisse (#1770) zählen nicht als bestanden; der alte Stand bleibt mit „(veraltet)“ sichtbar.
  mTally := FTests.Report.TallyOf(FUnitName, AMark.Selection.Fixture, AMark.Expected,
    TAtlasTestRun.StaleOf(FState.StaleKeys, FUnitName, AMark.Selection.Fixture));
  AStatus := mTally.Shown;
  AStale := mTally.IsStale;
  if AStatus = TAtlasTestStatus.Failed then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensFailed, [Result]);
  end
  else if AStatus = TAtlasTestStatus.Passed then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensPassed, [Result]);
  end
  else if AStatus = TAtlasTestStatus.Partial then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensPartial, [Result, mTally.FreshPassed, mTally.Total]);
  end;
  Result := DurationCaption(Result, mTally, AStatus, AWarn);
  if TAtlasTestLens.ShowsLeak(mTally.Leaked, AStatus) then
  begin
    // Bestanden mit Leck (#1774): gelb wie langsam.
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensLeak, [Result, mTally.LeakBytes]);
    AWarn := True;
  end;
  // Wackelt (#1773): gelb, auch wenn der letzte Lauf rot oder grün war.
  Result := FlakyCaption(Result, FState, FUnitName, AMark.Selection, AWarn);
  Result := ChangeCaption(Result, FState, FUnitName, AMark.Selection);
  Result := SlowdownCaption(Result, FState, FUnitName, AMark.Selection);
  if AStale then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensStale, [Result]);
  end;
end;

/// <summary>Beschriftung „4 Fälle · 1 rot · Tabelle“ der Marke einer Methode mit [TestCase] (#1879); '' an
/// Fixture, Fall oder Methode ohne Fälle.</summary>
function CasesCaption(ATests: TAtlasIdeTests; const AUnitName: string; const ASelection: TAtlasTestSelection;
  const AExpected: TArray<TAtlasTestKey>): string;
var
  mCases, mFailed: Integer;
begin
  Result := '';
  mCases := TAtlasTestLens.CaseCount(ASelection, AExpected);
  if mCases = 0 then
  begin
    Exit;
  end;
  Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensCases, [mCases]);
  mFailed := ATests.Report.TallyOf(AUnitName, ASelection.Fixture, AExpected, nil).Failed;
  if mFailed > 0 then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensCasesFailed, [Result, mFailed]);
  end;
  Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensTable, [Result]);
end;

/// <summary>Text des Knopfs „Vergleichen“ zu ASelection (Vergleichsdateien #1881 mit eigenem Text).</summary>
function CompareCaption(const AHooks: TAtlasTestCompareHooks; const ASelection: TAtlasTestSelection): string;
begin
  if Assigned(AHooks.Caption) then
  begin
    Result := AHooks.Caption(ASelection);
  end
  else
  begin
    Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsLensCompare);
  end;
end;

procedure TAtlasTestsLensMarks.AddButtons(AIndex: Integer; AFailed, ABenchmark: Boolean;
  var AItem: TAtlasTestLensItem);
var
  mMark: TAtlasTestLensMark;
begin
  // Nicht während eines Laufs.
  if FTests.Busy then
  begin
    Exit;
  end;
  mMark := FMarks[AIndex];
  if TAtlasTestDebug.LensDebugWanted(TAtlasSettings.Current) then
  begin
    AItem.Pills[TAtlasTestLensButton.Debug].Caption := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsLensDebug);
    // Rot (#2403): bis zur Zeile des Fehlschlags, bei veraltetem Ergebnis an die erste Anweisung.
    if (AIndex <= High(FPlans)) and (FPlans[AIndex].Selection.Method <> '') then
    begin
      AItem.Pills[TAtlasTestLensButton.DebugFailure].Caption := TAtlasTestFailureBreak.Caption(FPlans[AIndex]);
    end;
  end;
  // „Vergleichen“ nur, wenn der Test der Marke erwartet und erhalten hat.
  if AFailed and Assigned(FCompare.CanCompare) and FCompare.CanCompare(mMark.Selection) then
  begin
    AItem.Pills[TAtlasTestLensButton.Compare].Caption := CompareCaption(FCompare, mMark.Selection);
  end;
  // „Tabelle“ (#1879) an einer Methode mit [TestCase].
  if Assigned(FOnTable) and TAtlasTestingSettings.Current.TestsCaseTable then
  begin
    AItem.Pills[TAtlasTestLensButton.Table].Caption := CasesCaption(FTests, FUnitName, mMark.Selection,
      mMark.Expected);
  end;
  // „Benchmark messen“ (#2622) an Test oder Fixture mit der Kategorie aus tests.benchmark.category.
  if ABenchmark then
  begin
    AItem.Pills[TAtlasTestLensButton.Benchmark].Caption := TAtlasTestsStrings.Text(TAtlasTestsTextId.BenchmarkLens);
  end;
end;

function TAtlasTestsLensMarks.Item(AIndex: Integer): TAtlasTestLensItem;
var
  mStatus: TAtlasTestStatus;
  mStale, mWarn: Boolean;
  mButton: TAtlasTestLensButton;
begin
  Result := Default(TAtlasTestLensItem);
  for mButton := Low(TAtlasTestLensButton) to High(TAtlasTestLensButton) do
  begin
    Result.Pills[mButton].Tone := TAtlasTestLensTone.Accent;
  end;
  if (AIndex < 0) or (AIndex > High(FMarks)) then
  begin
    Exit;
  end;
  Result.Line := FMarks[AIndex].Line;
  Result.Anchor := FMarks[AIndex].Selection.Caption;
  Result.Pills[TAtlasTestLensButton.Run].Caption := Caption(FMarks[AIndex], mStatus, mStale, mWarn);
  // Langsam (#1772) oder Leck (#1774) gelb, auch wenn bestanden; Caption meldet es nie für Fehlschläge.
  Result.Pills[TAtlasTestLensButton.Run].Tone := TAtlasTestLens.Tone(TAtlasTestLensTone.Accent, mStatus, mWarn,
    mStale);
  // Veraltet (#1770): alter Stand grau und kursiv.
  Result.Italic := mStale;
  // „Debuggen“ (#585) und „Vergleichen“ (#1779, nur fehlgeschlagen und nicht veraltet) rechts daneben.
  AddButtons(AIndex, TAtlasTestLens.Comparable(mStatus, mStale), (AIndex <= High(FBenchmarks)) and
    FBenchmarks[AIndex], Result);
end;

/// <summary>Aktion mit AHook für die Auswahl ASelection; ohne Haken nichts.</summary>
function SelectionAction(const AHook: TAtlasTestSelectionAction; const ASelection: TAtlasTestSelection): TProc;
begin
  Result :=
    procedure
    begin
      if Assigned(AHook) then
      begin
        AHook(ASelection);
      end;
    end;
end;

/// <summary>Aktion mit AHook für die Datei AFileName und die Auswahl ASelection; ohne Haken nichts.</summary>
function FileAction(const AHook: TAtlasTestFileAction; const AFileName: string;
  const ASelection: TAtlasTestSelection): TProc;
begin
  Result :=
    procedure
    begin
      if Assigned(AHook) then
      begin
        AHook(AFileName, ASelection);
      end;
    end;
end;

/// <summary>Handlung des Knopfs AButton an der Marke AMark: ausführen, debuggen, vergleichen, Tabelle öffnen oder
/// Benchmark messen (#2622, Haken Measure von AHooks).</summary>
function ClickAction(AButton: TAtlasTestLensButton; ADebugger: TAtlasIdeTestDebugger;
  const AHooks: TAtlasTestCompareHooks; const AOnTable: TAtlasTestsLensTableProc; const AFileName: string;
  const AMark: TAtlasTestLensMark): TProc;
var
  mSelection: TAtlasTestSelection;
  mLine: Integer;
  mFileName: string;
  mDebugger: TAtlasIdeTestDebugger;
  mOnTable: TAtlasTestsLensTableProc;
begin
  // Nur Kopien einfangen, keine Parameter.
  mSelection := AMark.Selection;
  mLine := AMark.Line;
  mFileName := AFileName;
  mDebugger := ADebugger;
  mOnTable := AOnTable;
  case AButton of
    TAtlasTestLensButton.Debug:
      Result :=
        procedure
        begin
          mDebugger.Debug(mFileName, mSelection);
        end;
    TAtlasTestLensButton.Compare:
      Result := SelectionAction(AHooks.Show, mSelection);
    TAtlasTestLensButton.Table:
      Result :=
        procedure
        begin
          if Assigned(mOnTable) then
          begin
            mOnTable(mFileName, mLine);
          end;
        end;
    TAtlasTestLensButton.Benchmark:
      Result := FileAction(AHooks.Measure, mFileName, mSelection);
  else
    Result :=
      procedure
      begin
        mDebugger.Run(mFileName, mSelection);
      end;
  end;
end;

/// <summary>Handlung des Knopfs „Debuggen bis zum Fehlschlag“ (#2403): APlan in der Testunit AFileName starten.
/// Nur Kopien einfangen, keine Parameter.</summary>
function FailureAction(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; const AFileName: string;
  const APlan: TAtlasFailureBreak): TProc;
var
  mTests: TAtlasIdeTests;
  mDebugger: TAtlasIdeTestDebugger;
  mFileName: string;
  mPlan: TAtlasFailureBreak;
begin
  mTests := ATests;
  mDebugger := ADebugger;
  mFileName := AFileName;
  mPlan := APlan;
  Result :=
    procedure
    begin
      TAtlasIdeTestFailureDebug.Start(mTests, mDebugger, mFileName, mPlan);
    end;
end;

/// <summary>AAction nach dem Mausereignis, solange AAlive lebt; eigene Routine, damit die Referenz nur ihre
/// Parameter einfängt.</summary>
procedure QueueAction(const AAlive: IInterface; const AAction: TProc);
var
  mKeep: IInterface;
  mAction: TProc;
begin
  mKeep := AAlive;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.CodeLens,
    procedure
    begin
      if (mKeep = nil) or not TAtlasTestsLensMarks.TAlive(mKeep as TObject).Alive then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.Build, mAction);
    end);
end;

procedure TAtlasTestsLensMarks.Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean;
  const AAt: TPoint);
begin
  if AList or (FUnitName = '') or (AIndex < 0) or (AIndex > High(FMarks)) or not Wanted then
  begin
    Exit;
  end;
  // Erst nach dem Mausereignis: der Editor setzt sonst den Cursor danach; die Tabelle ist modal. Der Ablauf lebt
  // kürzer als Läufer, Debugger-Teil, Vergleich und Tabelle: Lebt er noch, leben auch sie.
  if AButton = TAtlasTestLensButton.DebugFailure then
  begin
    if (AIndex <= High(FPlans)) and (FPlans[AIndex].Selection.Method <> '') then
    begin
      QueueAction(FAliveRef, FailureAction(FTests, FDebugger, FScannedFile, FPlans[AIndex]));
    end;
    Exit;
  end;
  QueueAction(FAliveRef, ClickAction(AButton, FDebugger, FCompare, FOnTable, FScannedFile, FMarks[AIndex]));
end;

end.
