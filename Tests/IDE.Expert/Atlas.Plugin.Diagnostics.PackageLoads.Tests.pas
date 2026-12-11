unit Atlas.Plugin.Diagnostics.PackageLoads.Tests;

// Ladezeit je Package (#516): Kosten aus den Ladezeitpunkten, Schätzung vor Atlas, Rangfolge und die Werte der letzten
// fünf Starts mit Ausreißern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPackageLoadsTests = class
  public
    [Test]
    procedure MeasuredCostIsTheTimeToTheNextLoad;
    [Test]
    procedure LastPackageCostsUntilTheEnd;
    [Test]
    procedure BackwardsTimeCountsAsZero;
    [Test]
    procedure EstimateSplitsBySizeAndMarksIt;
    [Test]
    procedure EstimateKeepsOnlyPackages;
    [Test]
    procedure EstimateWithoutSizeOrTimeIsEmpty;
    [Test]
    procedure SlowestPackageComesFirst;
    [Test]
    procedure TiesGoByName;
    [Test]
    procedure BuildMixesMeasuredAndEstimatedAndRanks;
    [Test]
    procedure BuildDoesNotEstimateWhatWasMeasured;
    [Test]
    procedure BuildWithoutEventsIsNotMeasured;
  end;

  [TestFixture]
  TAtlasPackageLoadHistoryTests = class
  public
    [Test]
    procedure KeepsTheLastFiveStarts;
    [Test]
    procedure TextRoundTrips;
    [Test]
    procedure BrokenLinesAreSkipped;
    [Test]
    procedure EstimatedValuesAreNotKept;
    [Test]
    procedure TypicalIsTheMedian;
    [Test]
    procedure SlowStartIsAnOutlier;
    [Test]
    procedure SmallDifferenceIsNoOutlier;
    [Test]
    procedure NoEarlierStartMeansNoJudgement;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.PackageLoads;

function Event(const AName: string; AAtMs: Int64): TAtlasPackageLoadEvent;
begin
  Result.Name := AName;
  Result.AtMs := AAtMs;
end;

function Module(const AName: string; ASize: Int64; AIsPackage: Boolean): TAtlasEarlierModule;
begin
  Result.Name := AName;
  Result.Size := ASize;
  Result.IsPackage := AIsPackage;
end;

function Row(const AName: string; AMs: Int64): TAtlasPackageLoad;
begin
  Result := Default(TAtlasPackageLoad);
  Result.Name := AName;
  Result.Ms := AMs;
  Result.Typical := -1;
end;

{ TAtlasPackageLoadsTests }

procedure TAtlasPackageLoadsTests.MeasuredCostIsTheTimeToTheNextLoad;
var
  mRows: TArray<TAtlasPackageLoad>;
begin
  mRows := TAtlasPackageLoads.Measured(TArray<TAtlasPackageLoadEvent>.Create(Event('a.bpl', 100),
    Event('b.bpl', 160), Event('c.bpl', 700)), 720);
  Assert.AreEqual(3, Integer(Length(mRows)));
  Assert.AreEqual(Int64(60), mRows[0].Ms);
  Assert.AreEqual(Int64(540), mRows[1].Ms);
  Assert.IsFalse(mRows[1].Estimated);
end;

procedure TAtlasPackageLoadsTests.LastPackageCostsUntilTheEnd;
var
  mRows: TArray<TAtlasPackageLoad>;
begin
  mRows := TAtlasPackageLoads.Measured(TArray<TAtlasPackageLoadEvent>.Create(Event('a.bpl', 100)), 350);
  Assert.AreEqual(Int64(250), mRows[0].Ms);
end;

procedure TAtlasPackageLoadsTests.BackwardsTimeCountsAsZero;
var
  mRows: TArray<TAtlasPackageLoad>;
begin
  mRows := TAtlasPackageLoads.Measured(TArray<TAtlasPackageLoadEvent>.Create(Event('a.bpl', 100),
    Event('b.bpl', 90)), 80);
  Assert.AreEqual(Int64(0), mRows[0].Ms);
  Assert.AreEqual(Int64(0), mRows[1].Ms);
end;

procedure TAtlasPackageLoadsTests.EstimateSplitsBySizeAndMarksIt;
var
  mRows: TArray<TAtlasPackageLoad>;
begin
  mRows := TAtlasPackageLoads.Estimated(TArray<TAtlasEarlierModule>.Create(Module('rtl.bpl', 3000, True),
    Module('vcl.bpl', 1000, True)), 1000);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(Int64(750), mRows[0].Ms);
  Assert.AreEqual(Int64(250), mRows[1].Ms);
  Assert.IsTrue(mRows[0].Estimated);
end;

procedure TAtlasPackageLoadsTests.EstimateKeepsOnlyPackages;
var
  mRows: TArray<TAtlasPackageLoad>;
begin
  mRows := TAtlasPackageLoads.Estimated(TArray<TAtlasEarlierModule>.Create(Module('bds.exe', 3000, False),
    Module('vcl.bpl', 1000, True)), 400);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('vcl.bpl', mRows[0].Name);
  Assert.AreEqual(Int64(100), mRows[0].Ms);
end;

procedure TAtlasPackageLoadsTests.EstimateWithoutSizeOrTimeIsEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasPackageLoads.Estimated(
    TArray<TAtlasEarlierModule>.Create(Module('a.bpl', 0, True)), 100))));
  Assert.AreEqual(0, Integer(Length(TAtlasPackageLoads.Estimated(
    TArray<TAtlasEarlierModule>.Create(Module('a.bpl', 10, True)), 0))));
end;

procedure TAtlasPackageLoadsTests.SlowestPackageComesFirst;
var
  mRows: TArray<TAtlasPackageLoad>;
begin
  mRows := TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 10), Row('slow.bpl', 500), Row('b.bpl', 40));
  TAtlasPackageLoads.Rank(mRows);
  Assert.AreEqual('slow.bpl', mRows[0].Name);
  Assert.AreEqual('b.bpl', mRows[1].Name);
  Assert.AreEqual(Int64(550), TAtlasPackageLoads.Total(mRows));
end;

procedure TAtlasPackageLoadsTests.TiesGoByName;
var
  mRows: TArray<TAtlasPackageLoad>;
begin
  mRows := TArray<TAtlasPackageLoad>.Create(Row('b.bpl', 10), Row('a.bpl', 10));
  TAtlasPackageLoads.Rank(mRows);
  Assert.AreEqual('a.bpl', mRows[0].Name);
end;

procedure TAtlasPackageLoadsTests.BuildMixesMeasuredAndEstimatedAndRanks;
var
  mResult: TAtlasPackageLoadResult;
  mHistory: TAtlasPackageLoadHistory;
begin
  mHistory := Default(TAtlasPackageLoadHistory);
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('test.bpl', 20)));
  mResult := TAtlasPackageLoads.Build(TArray<TAtlasPackageLoadEvent>.Create(Event('test.bpl', 100),
    Event('other.bpl', 620)), 640, TArray<TAtlasEarlierModule>.Create(Module('rtl.bpl', 100, True)), 200, mHistory);
  Assert.IsTrue(mResult.Measured);
  Assert.AreEqual(3, Integer(Length(mResult.Rows)));
  Assert.AreEqual('test.bpl', mResult.Rows[0].Name, 'das verzögerte Package steht oben');
  Assert.IsTrue(mResult.Rows[0].Outlier);
  Assert.AreEqual(Int64(740), mResult.TotalMs);
  Assert.AreEqual(1, mResult.Starts);
end;

procedure TAtlasPackageLoadsTests.BuildDoesNotEstimateWhatWasMeasured;
var
  mResult: TAtlasPackageLoadResult;
begin
  mResult := TAtlasPackageLoads.Build(TArray<TAtlasPackageLoadEvent>.Create(Event('A.bpl', 100)), 150,
    TArray<TAtlasEarlierModule>.Create(Module('a.bpl', 100, True)), 200, Default(TAtlasPackageLoadHistory));
  Assert.AreEqual(1, Integer(Length(mResult.Rows)));
  Assert.IsFalse(mResult.Rows[0].Estimated);
end;

procedure TAtlasPackageLoadsTests.BuildWithoutEventsIsNotMeasured;
var
  mResult: TAtlasPackageLoadResult;
begin
  mResult := TAtlasPackageLoads.Build(nil, 150, TArray<TAtlasEarlierModule>.Create(Module('a.bpl', 100, True)),
    200, Default(TAtlasPackageLoadHistory));
  Assert.IsFalse(mResult.Measured);
  Assert.AreEqual(1, Integer(Length(mResult.Rows)));
  Assert.IsTrue(mResult.Rows[0].Estimated);
end;

{ TAtlasPackageLoadHistoryTests }

procedure TAtlasPackageLoadHistoryTests.KeepsTheLastFiveStarts;
var
  mHistory: TAtlasPackageLoadHistory;
  mIndex: Integer;
begin
  mHistory := Default(TAtlasPackageLoadHistory);
  for mIndex := 1 to 7 do
  begin
    mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', mIndex * 10)));
  end;
  Assert.AreEqual(5, Integer(mHistory.Count));
  // 30, 40, 50, 60, 70 bleiben.
  Assert.AreEqual(Int64(50), mHistory.Typical('a.bpl'));
end;

procedure TAtlasPackageLoadHistoryTests.TextRoundTrips;
var
  mHistory, mBack: TAtlasPackageLoadHistory;
begin
  mHistory := Default(TAtlasPackageLoadHistory);
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 10), Row('b.bpl', 20)));
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 30)));
  mBack := TAtlasPackageLoadHistory.Parse(mHistory.Text);
  Assert.AreEqual(2, Integer(mBack.Count));
  Assert.AreEqual(Int64(20), mBack.Typical('a.bpl'));
  Assert.AreEqual(Int64(20), mBack.Typical('b.bpl'));
end;

procedure TAtlasPackageLoadHistoryTests.BrokenLinesAreSkipped;
var
  mHistory: TAtlasPackageLoadHistory;
begin
  mHistory := TAtlasPackageLoadHistory.Parse('murks' + sLineBreak + 'a.bpl=x' + sLineBreak + 'a.bpl=-3' +
    sLineBreak + sLineBreak + 'a.bpl=12;b.bpl' + sLineBreak);
  Assert.AreEqual(1, Integer(mHistory.Count));
  Assert.AreEqual(Int64(12), mHistory.Typical('a.bpl'));
  Assert.AreEqual(Int64(-1), mHistory.Typical('b.bpl'));
end;

procedure TAtlasPackageLoadHistoryTests.EstimatedValuesAreNotKept;
var
  mHistory: TAtlasPackageLoadHistory;
  mEstimated: TAtlasPackageLoad;
begin
  mHistory := Default(TAtlasPackageLoadHistory);
  mEstimated := Row('rtl.bpl', 90);
  mEstimated.Estimated := True;
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(mEstimated));
  Assert.AreEqual(0, Integer(mHistory.Count));
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(mEstimated, Row('a.bpl', 5)));
  Assert.AreEqual(Int64(-1), mHistory.Typical('rtl.bpl'));
  Assert.AreEqual(Int64(5), mHistory.Typical('a.bpl'));
end;

procedure TAtlasPackageLoadHistoryTests.TypicalIsTheMedian;
var
  mHistory: TAtlasPackageLoadHistory;
begin
  mHistory := Default(TAtlasPackageLoadHistory);
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 10)));
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 1000)));
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 20)));
  Assert.AreEqual(Int64(20), mHistory.Typical('a.bpl'));
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 30)));
  Assert.AreEqual(Int64(25), mHistory.Typical('A.BPL'));
end;

procedure TAtlasPackageLoadHistoryTests.SlowStartIsAnOutlier;
var
  mHistory: TAtlasPackageLoadHistory;
  mRows: TArray<TAtlasPackageLoad>;
begin
  mHistory := Default(TAtlasPackageLoadHistory);
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 100)));
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 120)));
  mRows := TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 700), Row('b.bpl', 700));
  mHistory.Judge(mRows);
  Assert.IsTrue(mRows[0].Outlier);
  Assert.AreEqual(Int64(110), mRows[0].Typical);
  Assert.IsFalse(mRows[1].Outlier, 'ohne frühere Werte kein Urteil');
end;

procedure TAtlasPackageLoadHistoryTests.SmallDifferenceIsNoOutlier;
var
  mHistory: TAtlasPackageLoadHistory;
  mRows: TArray<TAtlasPackageLoad>;
begin
  mHistory := Default(TAtlasPackageLoadHistory);
  mHistory.Add(TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 10)));
  mRows := TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 40));
  mHistory.Judge(mRows);
  Assert.IsFalse(mRows[0].Outlier, 'vierfach, aber nur 30 ms mehr');
end;

procedure TAtlasPackageLoadHistoryTests.NoEarlierStartMeansNoJudgement;
var
  mHistory: TAtlasPackageLoadHistory;
  mRows: TArray<TAtlasPackageLoad>;
begin
  mHistory := Default(TAtlasPackageLoadHistory);
  mRows := TArray<TAtlasPackageLoad>.Create(Row('a.bpl', 900));
  mHistory.Judge(mRows);
  Assert.AreEqual(Int64(-1), mRows[0].Typical);
  Assert.IsFalse(mRows[0].Outlier);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageLoadsTests);
  TDUnitX.RegisterTestFixture(TAtlasPackageLoadHistoryTests);

end.
