unit Atlas.IDE.Tests.Testing.Internals.BenchmarkEval.Tests;

// Tests der Auswertung einer Benchmark-Serie (#2622): Vergleichsstand je Commit und ohne Versionsverwaltung,
// Speichern nur ohne Fehlschlag, Schlüssel ohne Groß-/Kleinschreibung, Text der Marke.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBenchmarkEvaluationTests = class
  public
    [Test]
    procedure KeyIgnoresCase;
    [Test]
    procedure FirstMeasurementHasNoBaselineAndIsStored;
    [Test]
    procedure WarmupRunIsNotMeasured;
    [Test]
    procedure OtherCommitIsTheBaseline;
    [Test]
    procedure SameCommitKeepsTheOlderCommitAsBaseline;
    [Test]
    procedure WithoutCommitTheLastMeasurementIsTheBaseline;
    [Test]
    procedure FailedRunsAreShownButNotStored;
    [Test]
    procedure TestsWithoutDurationAreSkipped;
    [Test]
    procedure MarkOfOneTestIsMedianAndSpread;
    [Test]
    procedure MarkOfSeveralTestsIsTheirCount;
    [Test]
    procedure AnyFailedLooksAtEveryItem;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Series,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Internals.Benchmark,
  Atlas.IDE.Tests.Testing.Internals.BenchmarkEval;

const
  cTest = 'Demo.Tests.TBench.Build';

function Texts: TAtlasBenchmarkTexts;
begin
  Result := Default(TAtlasBenchmarkTexts);
  Result.Mark := 'Median %s ±%s';
  Result.MarkFixture := '%d Benchmarks gemessen';
  Result.DecimalSeparator := ',';
end;

function RunOf(const AName: string; ADuration: Integer; AOutcome: TTestOutcome): TTestRunResult;
var
  mCase: TTestCaseResult;
begin
  mCase := Default(TTestCaseResult);
  mCase.FullName := AName;
  mCase.Outcome := AOutcome;
  mCase.DurationMs := ADuration;
  Result := Default(TTestRunResult);
  Result.Valid := True;
  Result.Cases := TArray<TTestCaseResult>.Create(mCase);
end;

/// <summary>Serie über ANames mit einem Aufwärmlauf (999 ms) und den Dauern ADurations; AFailedAt (0-basiert unter
/// den Läufen nach dem Aufwärmen, -1 keiner) schlägt fehl.</summary>
function SeriesOf(const AName: string; const ADurations: array of Integer; AFailedAt: Integer): TAtlasTestSeries;
var
  mIndex: Integer;
  mOutcome: TTestOutcome;
begin
  Result := TAtlasTestSeries.Benchmarking(TAtlasTestSeriesSubject.Make('Demo.Tests', 'TBench', '', ''),
    TArray<string>.Create(AName), 1, Length(ADurations));
  Result.Add(RunOf(AName, 999, TTestOutcome.Passed));
  for mIndex := 0 to High(ADurations) do
  begin
    mOutcome := TTestOutcome.Passed;
    if mIndex = AFailedAt then
    begin
      mOutcome := TTestOutcome.Failed;
    end;
    Result.Add(RunOf(AName, ADurations[mIndex], mOutcome));
  end;
end;

function Stable(AMedian: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  SetLength(Result, 5);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := AMedian + (mIndex - 2) * 10;
  end;
end;

function SeriesAround(const AName: string; AMedian: Integer): TAtlasTestSeries;
begin
  Result := SeriesOf(AName, Stable(AMedian), -1);
end;

{ TAtlasBenchmarkEvaluationTests }

procedure TAtlasBenchmarkEvaluationTests.KeyIgnoresCase;
begin
  Assert.AreEqual('demo.tests.tbench.build', TAtlasBenchmarkEvaluation.KeyOf('Demo.Tests.TBench.Build'));
end;

procedure TAtlasBenchmarkEvaluationTests.FirstMeasurementHasNoBaselineAndIsStored;
var
  mStore: TAtlasBenchmarkStore;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    mItems := TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 2000), 'aaa111', Now, mStore, mAdded);
    Assert.AreEqual(1, Integer(Length(mItems)));
    Assert.AreEqual(cTest, mItems[0].Test);
    Assert.IsFalse(mItems[0].HasBefore, 'kein früherer Stand');
    Assert.IsTrue(mItems[0].Comparison.Basis = TAtlasBenchmarkBasis.None);
    Assert.AreEqual(2000.0, mItems[0].Stats.Median, 0.0001);
    Assert.IsTrue(mAdded);
    Assert.AreEqual(1, Integer(Length(mStore.EntriesOf('demo.tests.tbench.build'))));
    Assert.AreEqual('aaa111', mStore.EntriesOf('demo.tests.tbench.build')[0].Commit);
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkEvaluationTests.WarmupRunIsNotMeasured;
var
  mStore: TAtlasBenchmarkStore;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    mItems := TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 2000), '', Now, mStore, mAdded);
    Assert.AreEqual(5, Integer(Length(mItems[0].Stats.Runs)), 'fünf Läufe ohne den Aufwärmlauf mit 999 ms');
    Assert.AreEqual(5, Integer(Length(mStore.EntriesOf('demo.tests.tbench.build')[0].Runs)));
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkEvaluationTests.OtherCommitIsTheBaseline;
var
  mStore: TAtlasBenchmarkStore;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 2000), 'aaa111', Now, mStore, mAdded);
    mItems := TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 1000), 'bbb222', Now, mStore, mAdded);
    Assert.IsTrue(mItems[0].HasBefore);
    Assert.AreEqual('aaa111', mItems[0].BeforeCommit);
    Assert.IsTrue(mItems[0].Comparison.Basis = TAtlasBenchmarkBasis.OtherCommit);
    Assert.AreEqual(-50.0, mItems[0].Comparison.Percent, 0.0001, 'halb so lang');
    Assert.IsTrue(mItems[0].Comparison.Reliable, 'die Bereiche überlappen nicht');
    Assert.AreEqual(2, Integer(Length(mStore.EntriesOf('demo.tests.tbench.build'))));
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkEvaluationTests.SameCommitKeepsTheOlderCommitAsBaseline;
var
  mStore: TAtlasBenchmarkStore;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 2000), 'aaa111', Now, mStore, mAdded);
    TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 1000), 'bbb222', Now, mStore, mAdded);
    // Noch einmal am selben Commit: verglichen wird weiter mit aaa111, nicht mit der Messung davor.
    mItems := TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 1100), 'bbb222', Now, mStore, mAdded);
    Assert.AreEqual('aaa111', mItems[0].BeforeCommit);
    Assert.AreEqual(3, Integer(Length(mStore.EntriesOf('demo.tests.tbench.build'))));
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkEvaluationTests.WithoutCommitTheLastMeasurementIsTheBaseline;
var
  mStore: TAtlasBenchmarkStore;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 2000), '', Now, mStore, mAdded);
    mItems := TAtlasBenchmarkEvaluation.Evaluate(SeriesAround(cTest, 2400), '', Now, mStore, mAdded);
    Assert.IsTrue(mItems[0].HasBefore);
    Assert.IsTrue(mItems[0].Comparison.Basis = TAtlasBenchmarkBasis.LastMeasurement);
    Assert.AreEqual(20.0, mItems[0].Comparison.Percent, 0.0001);
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkEvaluationTests.FailedRunsAreShownButNotStored;
var
  mStore: TAtlasBenchmarkStore;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    mItems := TAtlasBenchmarkEvaluation.Evaluate(SeriesOf(cTest, [100, 110, 120, 130], 2), 'aaa111', Now, mStore,
      mAdded);
    Assert.AreEqual(1, Integer(Length(mItems)));
    Assert.AreEqual(1, mItems[0].Failed);
    Assert.IsFalse(mAdded, 'ein roter Lauf misst etwas anderes');
    Assert.AreEqual(0, Integer(mStore.Count));
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkEvaluationTests.TestsWithoutDurationAreSkipped;
var
  mStore: TAtlasBenchmarkStore;
  mSeries: TAtlasTestSeries;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    // Nur der Aufwärmlauf ist gelaufen: keine Dauer nach dem Aufwärmen.
    mSeries := TAtlasTestSeries.Benchmarking(TAtlasTestSeriesSubject.Make('Demo.Tests', 'TBench', '', ''),
      TArray<string>.Create(cTest), 1, 3);
    mSeries.Add(RunOf(cTest, 999, TTestOutcome.Passed));
    mItems := TAtlasBenchmarkEvaluation.Evaluate(mSeries, 'aaa111', Now, mStore, mAdded);
    Assert.AreEqual(0, Integer(Length(mItems)));
    Assert.IsFalse(mAdded);
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkEvaluationTests.MarkOfOneTestIsMedianAndSpread;
var
  mStore: TAtlasBenchmarkStore;
  mItems: TArray<TAtlasBenchmarkItem>;
  mAdded: Boolean;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    mItems := TAtlasBenchmarkEvaluation.Evaluate(SeriesOf(cTest, [2100, 2110, 2120, 2130, 2140], -1), '', Now,
      mStore, mAdded);
    Assert.AreEqual('Median 2,12 s ±0,01', TAtlasBenchmarkEvaluation.MarkText(mItems, Texts));
    Assert.AreEqual('', TAtlasBenchmarkEvaluation.MarkText(nil, Texts), 'ohne Messung keine Marke');
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkEvaluationTests.MarkOfSeveralTestsIsTheirCount;
var
  mItems: TArray<TAtlasBenchmarkItem>;
begin
  SetLength(mItems, 3);
  Assert.AreEqual('3 Benchmarks gemessen', TAtlasBenchmarkEvaluation.MarkText(mItems, Texts));
end;

procedure TAtlasBenchmarkEvaluationTests.AnyFailedLooksAtEveryItem;
var
  mItems: TArray<TAtlasBenchmarkItem>;
begin
  SetLength(mItems, 2);
  Assert.IsFalse(TAtlasBenchmarkEvaluation.AnyFailed(mItems));
  mItems[1].Failed := 1;
  Assert.IsTrue(TAtlasBenchmarkEvaluation.AnyFailed(mItems));
  Assert.IsFalse(TAtlasBenchmarkEvaluation.AnyFailed(nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBenchmarkEvaluationTests);

end.
