unit Atlas.Tests.Benchmark.Tests;

// Tests für die Zeitmessung der Benchmarks (#3551): schnellster Lauf zählt, die Messung endet beim ersten Lauf in der
// Grenze, und nur wenn jeder Lauf die Grenze verfehlt, gilt sie als verfehlt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTestBenchmarkTests = class
  public
    [Test]
    procedure TakeKeepsTheFastestRun;
    [Test]
    procedure TakeReportsTheFirstRunWithinTheBudget;
    [Test]
    procedure BudgetIsInclusive;
    [Test]
    procedure WithoutRunsNothingIsWithinTheBudget;
    [Test]
    procedure MeasureStopsAtTheFirstRunWithinTheBudget;
    [Test]
    procedure MeasureUsesAllRunsWhenEveryRunMissesTheBudget;
    [Test]
    procedure SlowStartRunsDoNotFailTheBudget;
    [Test]
    procedure MeasureNeedsAtLeastOneRun;
    [Test]
    procedure DescribeNamesWhatRunsAndLimit;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Tests.Benchmark;

const
  // Eine negative Grenze hält kein Lauf ein.
  cUnreachableBudgetMs = -1;
  cSlowRunMs = 40;
  cBudgetMs = 15;

procedure TTestBenchmarkTests.TakeKeepsTheFastestRun;
var
  mBench: TTestBenchmark;
begin
  mBench := Default(TTestBenchmark);
  Assert.IsFalse(mBench.Take(30, 5));
  Assert.IsFalse(mBench.Take(12, 5));
  Assert.IsFalse(mBench.Take(20, 5));
  Assert.AreEqual(12.0, mBench.BestMs, 0.0001);
  Assert.AreEqual(3, mBench.Runs);
end;

procedure TTestBenchmarkTests.TakeReportsTheFirstRunWithinTheBudget;
var
  mBench: TTestBenchmark;
begin
  mBench := Default(TTestBenchmark);
  Assert.IsFalse(mBench.Take(19, 16), 'ein gedehnter Lauf über der Grenze');
  Assert.IsFalse(mBench.Take(17, 16));
  Assert.IsTrue(mBench.Take(15, 16), 'ein Lauf in der Grenze genügt');
  Assert.IsTrue(mBench.Take(30, 16), 'ein späterer langsamer Lauf nimmt den schnellsten nicht zurück');
  Assert.AreEqual(15.0, mBench.BestMs, 0.0001);
end;

procedure TTestBenchmarkTests.BudgetIsInclusive;
var
  mBench: TTestBenchmark;
begin
  mBench := Default(TTestBenchmark);
  Assert.IsTrue(mBench.Take(16, 16), 'genau die Grenze gilt als eingehalten');
  Assert.IsTrue(mBench.Within(16));
  Assert.IsFalse(mBench.Within(15.9));
end;

procedure TTestBenchmarkTests.WithoutRunsNothingIsWithinTheBudget;
var
  mBench: TTestBenchmark;
begin
  mBench := Default(TTestBenchmark);
  Assert.IsFalse(mBench.Within(1000), 'ohne Lauf kein Beleg');
  Assert.AreEqual(0, mBench.Runs);
end;

procedure TTestBenchmarkTests.MeasureStopsAtTheFirstRunWithinTheBudget;
var
  mBench: TTestBenchmark;
  mCalls: Integer;
begin
  mCalls := 0;
  mBench := TTestBenchmark.Measure(cSlowRunMs * 100, TTestBenchmark.cMaxRuns,
    procedure
    begin
      Inc(mCalls);
    end);
  Assert.AreEqual(1, mCalls, 'ein Lauf in der Grenze beendet die Messung');
  Assert.AreEqual(1, mBench.Runs);
  Assert.IsTrue(mBench.Within(cSlowRunMs * 100));
end;

procedure TTestBenchmarkTests.MeasureUsesAllRunsWhenEveryRunMissesTheBudget;
const
  cRuns = 3;
var
  mBench: TTestBenchmark;
  mCalls: Integer;
begin
  mCalls := 0;
  mBench := TTestBenchmark.Measure(cUnreachableBudgetMs, cRuns,
    procedure
    begin
      Inc(mCalls);
    end);
  Assert.AreEqual(cRuns, mCalls);
  Assert.AreEqual(cRuns, mBench.Runs);
  Assert.IsFalse(mBench.Within(cUnreachableBudgetMs));
end;

procedure TTestBenchmarkTests.SlowStartRunsDoNotFailTheBudget;
const
  cSlowRuns = 2;
  cRuns = 10;
var
  mBench: TTestBenchmark;
  mCalls: Integer;
begin
  // Wie ein Lauf unter Last: Die ersten Läufe dehnt der Scheduler, danach läuft der Prüfling in der Grenze.
  mCalls := 0;
  mBench := TTestBenchmark.Measure(cBudgetMs, cRuns,
    procedure
    begin
      Inc(mCalls);
      if mCalls <= cSlowRuns then
      begin
        TThread.Sleep(cSlowRunMs);
      end;
    end);
  Assert.IsTrue(mBench.Within(cBudgetMs), mBench.Describe('Lauf nach langsamem Start', cBudgetMs));
  Assert.AreEqual(cSlowRuns + 1, mBench.Runs, 'endet mit dem ersten Lauf in der Grenze');
end;

procedure TTestBenchmarkTests.MeasureNeedsAtLeastOneRun;
var
  mCalls: Integer;
begin
  mCalls := 0;
  Assert.WillRaise(
    procedure
    begin
      TTestBenchmark.Measure(cBudgetMs, 0,
        procedure
        begin
          Inc(mCalls);
        end);
    end, EArgumentOutOfRangeException);
  Assert.AreEqual(0, mCalls, 'ohne erlaubten Lauf wird nichts ausgeführt');
end;

procedure TTestBenchmarkTests.DescribeNamesWhatRunsAndLimit;
var
  mBench: TTestBenchmark;
  mText: string;
begin
  mBench := Default(TTestBenchmark);
  Assert.IsFalse(mBench.Take(19, 16));
  Assert.IsFalse(mBench.Take(17.5, 16));
  mText := mBench.Describe('Ordnen mit Rest', 16);
  Assert.Contains(mText, 'Ordnen mit Rest');
  Assert.Contains(mText, '2 Läufen');
  Assert.Contains(mText, '16');
  Assert.Contains(mText, '17');
end;

initialization
  TDUnitX.RegisterTestFixture(TTestBenchmarkTests);

end.
