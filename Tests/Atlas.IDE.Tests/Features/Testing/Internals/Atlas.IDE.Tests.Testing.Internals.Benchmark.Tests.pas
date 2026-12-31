unit Atlas.IDE.Tests.Testing.Internals.Benchmark.Tests;

// Tests der Benchmark-Messung (#2622): Median, Streuung und Ausreißer gegen Rechnungen von Hand, Vergleich
// (Bereiche, Rangtest), Zahlen und Texte, Auswahl des Vergleichsstands und Ablage als JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBenchmarkTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MedianOfOddAndEvenCount;
    [Test]
    procedure FewRunsHaveNoOutliers;
    [Test]
    procedure OutlierIsDroppedAndNumbered;
    [Test]
    procedure SmallNoiseIsNoOutlier;
    [Test]
    procedure SpreadIsMeanDeviationFromMedian;
    [Test]
    procedure EmptyRunsAreNotValid;
    [Test]
    procedure RangesApartAreReliable;
    [Test]
    procedure RankTestMakesOverlappingRangesReliable;
    [Test]
    procedure ShiftedByHalfStepIsNotReliable;
    [Test]
    procedure TooFewRunsNeedApartRanges;
    [Test]
    procedure IdenticalRunsHaveNoDifference;
    [Test]
    procedure NormalTailsMatchTables;
    [Test]
    procedure NumbersFollowTheUnit;
    [Test]
    procedure MarkShowsMedianAndSpread;
    [Test]
    procedure ChangeTextNamesDirectionSpreadAndProof;
    [Test]
    procedure ShortCommitKeepsDirtyMark;
    [Test]
    procedure ViewListsNowAndBeforeWithNotes;
    [Test]
    procedure BaselineIsLastOtherCommit;
    [Test]
    procedure BaselineWithoutCommitIsLastMeasurement;
    [Test]
    procedure StoreKeepsNewestEntries;
    [Test]
    procedure StoreRoundTripsAsJson;
    [Test]
    procedure StoreRejectsForeignContent;
    [Test]
    procedure CategoryDefaultsToBenchmark;
    [Test]
    procedure TargetsOfWholeUnitAreTheBenchmarks;
    [Test]
    procedure TargetsOfFixtureWithoutCategoryAreItsBenchmarkTests;
    [Test]
    procedure TargetsOfSingleTestAndCase;
    [Test]
    procedure TargetsFollowTheConfiguredCategory;
    [Test]
    procedure NamesOfSelectionByNames;
    [Test]
    procedure AppliesToFixtureAndTest;
    [Test]
    procedure CategoryFromSettingsText;
    [Test]
    procedure CategoryFromNearestSettingsFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.Common.Testing.Settings,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Internals.Benchmark;

const
  cTolerance = 0.0001;

function Runs(const AValues: array of Int64): TArray<Int64>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result[mIndex] := AValues[mIndex];
  end;
end;

function Texts: TAtlasBenchmarkTexts;
begin
  Result := Default(TAtlasBenchmarkTexts);
  Result.Mark := 'Median %s ±%s';
  Result.MarkFixture := '%d Benchmarks gemessen';
  Result.MarkRunning := 'Benchmark läuft … %d/%d';
  Result.Faster := '%s schneller';
  Result.Slower := '%s langsamer';
  Result.Unchanged := 'unverändert';
  Result.ReliableApart := 'belastbar (Bereiche überlappen nicht)';
  Result.ReliableRank := 'belastbar (Rangtest)';
  Result.NotReliable := 'nicht belastbar';
  Result.SpreadLow := 'Streuung gering';
  Result.SpreadHigh := 'Streuung hoch';
  Result.BasisCommit := 'letzter Commit %s';
  Result.BasisLast := 'letzte Messung';
  Result.BasisNone := 'kein früherer Stand';
  Result.NoteNoVcs := 'Ohne Versionsverwaltung: Vergleich mit der letzten Messung.';
  Result.NoteOutlier := 'Ausreißer verworfen: Lauf %d (%s)';
  Result.NoteFailed := '%s: %d von %d Läufen fehlgeschlagen';
  Result.Title := '%s (%d Aufwärmlauf + %d Läufe)';
  Result.DecimalSeparator := ',';
end;

function Entry(const ACommit: string; const AValues: array of Int64): TAtlasBenchmarkEntry;
begin
  Result := Default(TAtlasBenchmarkEntry);
  Result.AtUtc := EncodeDate(2026, 12, 8) + EncodeTime(21, 30, 0, 0);
  Result.Commit := ACommit;
  Result.Runs := Runs(AValues);
end;

function Scanned: TDUnitXUnit;
begin
  Result := TDUnitXSource.Scan(TArray<string>.Create(
    'unit Demo.Tests;', 'interface', 'type',
    '  [TestFixture]', '  [Category(''Benchmark'')]', '  TBenchAll = class', '  public',
    '    [Test]', '    procedure A;', '    [Test]', '    procedure B;', '  end;',
    '  [TestFixture]', '  TMixed = class', '  public',
    '    [Test]', '    [Category(''Benchmark'')]', '    procedure Slow;',
    '    [Test]', '    procedure Fast;',
    '    [Test]', '    [Category(''Benchmark'')]', '    [Ignore(''später'')]', '    procedure Skipped;',
    '    [Test]', '    [Category(''Langsam, benchmark'')]', '    [TestCase(''One'', ''1'')]',
    '    [TestCase(''Two'', ''2'')]', '    procedure WithCases(AValue: Integer);', '  end;',
    'implementation', 'end.'));
end;

function Joined(const ANames: TArray<string>): string;
begin
  Result := string.Join(' | ', ANames);
end;

{ TAtlasBenchmarkTests }

procedure TAtlasBenchmarkTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-benchmark-' + IntToStr(Random(MaxInt)));
end;

procedure TAtlasBenchmarkTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TAtlasBenchmarkTests.MedianOfOddAndEvenCount;
var
  mStats: TAtlasBenchmarkStats;
begin
  mStats := TAtlasBenchmarkStats.Measure(Runs([3000, 1000, 2000]));
  Assert.AreEqual(2000.0, mStats.Median, cTolerance, 'ungerade Zahl: mittlerer Wert');
  Assert.AreEqual(Int64(1000), mStats.Min);
  Assert.AreEqual(Int64(3000), mStats.Max);
  mStats := TAtlasBenchmarkStats.Measure(Runs([4000, 1000, 3000, 2000]));
  Assert.AreEqual(2500.0, mStats.Median, cTolerance, 'gerade Zahl: Mittel der beiden mittleren');
  Assert.AreEqual(0, Integer(Length(mStats.Outliers)), 'Quartile 1,5 und 3,5: Rand 3,0, kein Ausreißer');
end;

procedure TAtlasBenchmarkTests.FewRunsHaveNoOutliers;
var
  mStats: TAtlasBenchmarkStats;
begin
  mStats := TAtlasBenchmarkStats.Measure(Runs([100, 100, 9000]));
  Assert.AreEqual(0, Integer(Length(mStats.Outliers)), 'unter vier Läufen wird nichts verworfen');
  Assert.AreEqual(3, Integer(Length(mStats.Kept)));
  Assert.AreEqual(Int64(9000), mStats.Max);
end;

procedure TAtlasBenchmarkTests.OutlierIsDroppedAndNumbered;
var
  mStats: TAtlasBenchmarkStats;
begin
  // Läufe in dieser Reihenfolge; sortiert 2050 2080 2100 2120 2140 2210 3900. Q1 2080, Q3 2210, Abstand 130,
  // Rand max(195, 106) = 195, obere Grenze 2405: Nur 3900 (Lauf 4) fällt heraus.
  mStats := TAtlasBenchmarkStats.Measure(Runs([2050, 2080, 2100, 3900, 2120, 2140, 2210]));
  Assert.AreEqual(1, Integer(Length(mStats.Outliers)));
  Assert.AreEqual(4, mStats.Outliers[0], 'Nummer des Laufs, ab 1');
  Assert.AreEqual(Int64(3900), mStats.OutlierMs(0));
  Assert.AreEqual(6, Integer(Length(mStats.Kept)));
  Assert.AreEqual(2110.0, mStats.Median, cTolerance, 'Mittel von 2100 und 2120');
  Assert.AreEqual(Int64(2050), mStats.Min);
  Assert.AreEqual(Int64(2210), mStats.Max);
  Assert.AreEqual(7, Integer(Length(mStats.Runs)), 'alle Läufe bleiben erhalten');
end;

procedure TAtlasBenchmarkTests.SmallNoiseIsNoOutlier;
var
  mStats: TAtlasBenchmarkStats;
begin
  // Quartilsabstand 0: Der Rand ist 5 % des Medians (5 ms): 104 liegt innerhalb von 100 + 5, 110 außerhalb.
  mStats := TAtlasBenchmarkStats.Measure(Runs([100, 100, 100, 100, 100, 104, 100]));
  Assert.AreEqual(0, Integer(Length(mStats.Outliers)));
  mStats := TAtlasBenchmarkStats.Measure(Runs([100, 100, 100, 100, 100, 110, 100]));
  Assert.AreEqual(1, Integer(Length(mStats.Outliers)));
  Assert.AreEqual(6, mStats.Outliers[0]);
end;

procedure TAtlasBenchmarkTests.SpreadIsMeanDeviationFromMedian;
var
  mStats: TAtlasBenchmarkStats;
begin
  // Behalten 2050 2080 2100 2120 2140 2210, Median 2110: Abweichungen 60 30 10 10 30 100, Summe 240, Mittel 40.
  mStats := TAtlasBenchmarkStats.Measure(Runs([2050, 2080, 2100, 3900, 2120, 2140, 2210]));
  Assert.AreEqual(40.0, mStats.Spread, cTolerance);
  // 1000 2000 3000: Median 2000, Abweichungen 1000 0 1000, Mittel 666,67.
  mStats := TAtlasBenchmarkStats.Measure(Runs([1000, 2000, 3000]));
  Assert.AreEqual(2000.0 / 3.0, mStats.Spread, cTolerance);
end;

procedure TAtlasBenchmarkTests.EmptyRunsAreNotValid;
var
  mStats: TAtlasBenchmarkStats;
begin
  mStats := TAtlasBenchmarkStats.Measure(nil);
  Assert.IsFalse(mStats.Valid);
  Assert.AreEqual(0.0, mStats.Median, cTolerance);
  Assert.IsFalse(TAtlasBenchmarkComparison.Compare(mStats, mStats, TAtlasBenchmarkBasis.OtherCommit).Reliable);
end;

procedure TAtlasBenchmarkTests.RangesApartAreReliable;
var
  mBefore, mAfter: TAtlasBenchmarkStats;
  mResult: TAtlasBenchmarkComparison;
begin
  mBefore := TAtlasBenchmarkStats.Measure(Runs([1000, 1100, 1200, 1000, 1100, 1200, 1100]));
  mAfter := TAtlasBenchmarkStats.Measure(Runs([800, 850, 900, 800, 850, 900, 850]));
  mResult := TAtlasBenchmarkComparison.Compare(mBefore, mAfter, TAtlasBenchmarkBasis.OtherCommit);
  Assert.AreEqual((850.0 - 1100.0) / 1100.0 * 100.0, mResult.Percent, cTolerance, 'Median 850 gegen 1100');
  Assert.IsTrue(mResult.RangesApart, '900 liegt unter 1000');
  Assert.IsTrue(mResult.Reliable);
  Assert.IsTrue(TAtlasBenchmarkBasis.OtherCommit = mResult.Basis);
end;

procedure TAtlasBenchmarkTests.RankTestMakesOverlappingRangesReliable;
var
  mBefore, mAfter: TAtlasBenchmarkStats;
  mResult: TAtlasBenchmarkComparison;
begin
  // U = 3 bei 7 gegen 7 Werten ohne gleiche Werte: z = (21,5 − 0,5) / √61,25 = 2,683, zweiseitig 0,0073.
  mBefore := TAtlasBenchmarkStats.Measure(Runs([100, 200, 300, 400, 500, 600, 1000]));
  mAfter := TAtlasBenchmarkStats.Measure(Runs([700, 800, 900, 1100, 1200, 1300, 1400]));
  mResult := TAtlasBenchmarkComparison.Compare(mBefore, mAfter, TAtlasBenchmarkBasis.OtherCommit);
  Assert.IsFalse(mResult.RangesApart, '1000 liegt zwischen 700 und 1400');
  Assert.AreEqual(0.0073, mResult.PValue, 0.0005);
  Assert.IsTrue(mResult.Reliable);
end;

procedure TAtlasBenchmarkTests.ShiftedByHalfStepIsNotReliable;
var
  mBefore, mAfter: TAtlasBenchmarkStats;
  mResult: TAtlasBenchmarkComparison;
begin
  // Abwechselnd verschränkt: U = 21 von höchstens 49, z = (3,5 − 0,5) / 7,826 = 0,383, p = 0,70.
  mBefore := TAtlasBenchmarkStats.Measure(Runs([1000, 1100, 1200, 1300, 1400, 1500, 1600]));
  mAfter := TAtlasBenchmarkStats.Measure(Runs([1050, 1150, 1250, 1350, 1450, 1550, 1650]));
  mResult := TAtlasBenchmarkComparison.Compare(mBefore, mAfter, TAtlasBenchmarkBasis.LastMeasurement);
  Assert.AreEqual(0.70, mResult.PValue, 0.01);
  Assert.IsFalse(mResult.Reliable);
  Assert.IsTrue(mResult.Percent > 0, 'langsamer');
end;

procedure TAtlasBenchmarkTests.TooFewRunsNeedApartRanges;
var
  mResult: TAtlasBenchmarkComparison;
begin
  mResult := TAtlasBenchmarkComparison.Compare(TAtlasBenchmarkStats.Measure(Runs([10, 20, 30])),
    TAtlasBenchmarkStats.Measure(Runs([15, 25, 35])), TAtlasBenchmarkBasis.OtherCommit);
  Assert.AreEqual(1.0, mResult.PValue, cTolerance, 'unter vier Werten kein Rangtest');
  Assert.IsFalse(mResult.Reliable);
  mResult := TAtlasBenchmarkComparison.Compare(TAtlasBenchmarkStats.Measure(Runs([10, 11, 12])),
    TAtlasBenchmarkStats.Measure(Runs([20, 21, 22])), TAtlasBenchmarkBasis.OtherCommit);
  Assert.IsTrue(mResult.Reliable, 'getrennte Bereiche genügen auch bei drei Werten');
end;

procedure TAtlasBenchmarkTests.IdenticalRunsHaveNoDifference;
var
  mResult: TAtlasBenchmarkComparison;
  mSame: TArray<Int64>;
begin
  mSame := Runs([100, 100, 100, 100, 100, 100, 100]);
  mResult := TAtlasBenchmarkComparison.Compare(TAtlasBenchmarkStats.Measure(mSame),
    TAtlasBenchmarkStats.Measure(mSame), TAtlasBenchmarkBasis.OtherCommit);
  Assert.AreEqual(0.0, mResult.Percent, cTolerance);
  Assert.AreEqual(1.0, mResult.PValue, cTolerance, 'ohne Streuung keine Varianz');
  Assert.IsFalse(mResult.Reliable);
end;

procedure TAtlasBenchmarkTests.NormalTailsMatchTables;
begin
  Assert.AreEqual(1.0, TAtlasBenchmarkMath.TwoSidedNormal(0), 0.0001);
  Assert.AreEqual(0.0500, TAtlasBenchmarkMath.TwoSidedNormal(1.95996), 0.0001);
  Assert.AreEqual(0.0027, TAtlasBenchmarkMath.TwoSidedNormal(3.0), 0.0001);
end;

procedure TAtlasBenchmarkTests.NumbersFollowTheUnit;
begin
  Assert.IsTrue(TAtlasBenchmarkUnit.Seconds = TAtlasBenchmarkFormat.UnitOf(1000), 'ab einer Sekunde Sekunden');
  Assert.IsTrue(TAtlasBenchmarkUnit.Milliseconds = TAtlasBenchmarkFormat.UnitOf(999.9));
  Assert.AreEqual('2,12 s', TAtlasBenchmarkFormat.Duration(2120, TAtlasBenchmarkUnit.Seconds, ','));
  Assert.AreEqual('2,13', TAtlasBenchmarkFormat.Number(2125, TAtlasBenchmarkUnit.Seconds, ','), 'halbe aufwärts');
  Assert.AreEqual('0,05', TAtlasBenchmarkFormat.Number(50, TAtlasBenchmarkUnit.Seconds, ','), 'führende Null');
  Assert.AreEqual('85,0 ms', TAtlasBenchmarkFormat.Duration(85, TAtlasBenchmarkUnit.Milliseconds, ','));
  Assert.AreEqual('120 ms', TAtlasBenchmarkFormat.Duration(120, TAtlasBenchmarkUnit.Milliseconds, ','));
  Assert.AreEqual('2.12 s', TAtlasBenchmarkFormat.Duration(2120, TAtlasBenchmarkUnit.Seconds, '.'));
  Assert.AreEqual('12', TAtlasBenchmarkFormat.PercentNumber(-12.3, ','));
  Assert.AreEqual('0,4', TAtlasBenchmarkFormat.PercentNumber(0.4, ','));
end;

procedure TAtlasBenchmarkTests.MarkShowsMedianAndSpread;
var
  mStats: TAtlasBenchmarkStats;
begin
  mStats := TAtlasBenchmarkStats.Measure(Runs([2050, 2080, 2100, 3900, 2120, 2140, 2210]));
  Assert.AreEqual('Median 2,11 s ±0,04', TAtlasBenchmarkFormat.Mark(mStats, Texts));
  mStats := TAtlasBenchmarkStats.Measure(Runs([80, 85, 90, 85, 85, 90, 80]));
  Assert.AreEqual('Median 85,0 ms ±2,9', TAtlasBenchmarkFormat.Mark(mStats, Texts), 'Abweichungen 5 0 5 0 0 5 5: 20 / 7');
end;

procedure TAtlasBenchmarkTests.ChangeTextNamesDirectionSpreadAndProof;
var
  mBefore, mAfter: TAtlasBenchmarkStats;
begin
  mBefore := TAtlasBenchmarkStats.Measure(Runs([1000, 1100, 1200, 1000, 1100, 1200, 1100]));
  mAfter := TAtlasBenchmarkStats.Measure(Runs([800, 850, 900, 800, 850, 900, 850]));
  Assert.AreEqual('23 % schneller · Streuung gering · belastbar (Bereiche überlappen nicht)',
    TAtlasBenchmarkFormat.ChangeText(mAfter, TAtlasBenchmarkComparison.Compare(mBefore, mAfter,
    TAtlasBenchmarkBasis.OtherCommit), Texts));
  Assert.AreEqual('29 % langsamer · belastbar (Bereiche überlappen nicht)',
    TAtlasBenchmarkFormat.ChangeText(mBefore, TAtlasBenchmarkComparison.Compare(mAfter, mBefore,
    TAtlasBenchmarkBasis.OtherCommit), Texts), '1100 gegen 850: plus 29,4 %; Streuung 57 von 1100 sind 5,2 %, weder gering noch hoch');
  mAfter := TAtlasBenchmarkStats.Measure(Runs([1000, 1100, 1200, 1000, 1100, 1200, 1100]));
  Assert.AreEqual('unverändert · nicht belastbar',
    TAtlasBenchmarkFormat.ChangeText(mAfter, TAtlasBenchmarkComparison.Compare(mBefore, mAfter,
    TAtlasBenchmarkBasis.OtherCommit), Texts), 'gleiche Messung');
  mAfter := TAtlasBenchmarkStats.Measure(Runs([1000, 1500, 800, 1300, 1100, 900, 1200]));
  Assert.AreEqual('unverändert · Streuung hoch · nicht belastbar',
    TAtlasBenchmarkFormat.ChangeText(mAfter, TAtlasBenchmarkComparison.Compare(mAfter, mAfter,
    TAtlasBenchmarkBasis.OtherCommit), Texts), 'Abweichung 186 von 1100 sind 16,9 %');
  Assert.AreEqual('kein früherer Stand', TAtlasBenchmarkFormat.ChangeText(mAfter,
    TAtlasBenchmarkComparison.Compare(mBefore, mAfter, TAtlasBenchmarkBasis.None), Texts));
end;

procedure TAtlasBenchmarkTests.ShortCommitKeepsDirtyMark;
begin
  Assert.AreEqual('3fa81c2', TAtlasBenchmarkReports.ShortCommit('3fa81c2d9e0b4a5c6d7e8f90a1b2c3d4e5f60718'));
  Assert.AreEqual('3fa81c2*', TAtlasBenchmarkReports.ShortCommit('3fa81c2d9e0b4a5c6d7e8f90a1b2c3d4e5f60718*'));
  Assert.AreEqual('1234', TAtlasBenchmarkReports.ShortCommit('1234'), 'SVN: Revisionsnummer');
  Assert.AreEqual('', TAtlasBenchmarkReports.ShortCommit(''));
end;

procedure TAtlasBenchmarkTests.ViewListsNowAndBeforeWithNotes;
var
  mItem: TAtlasBenchmarkItem;
  mView: TAtlasBenchmarkView;
begin
  mItem := Default(TAtlasBenchmarkItem);
  mItem.Test := 'Demo.Tests.TBench.Build';
  mItem.Stats := TAtlasBenchmarkStats.Measure(Runs([2050, 2080, 2100, 3900, 2120, 2140, 2210]));
  mItem.HasBefore := True;
  mItem.BeforeCommit := '3fa81c2d9e0b4a5c6d7e8f90a1b2c3d4e5f60718';
  mItem.Before := TAtlasBenchmarkStats.Measure(Runs([2300, 2410, 2620, 2400, 2450, 2380, 2410]));
  mItem.Comparison := TAtlasBenchmarkComparison.Compare(mItem.Before, mItem.Stats, TAtlasBenchmarkBasis.OtherCommit);
  mItem.Failed := 1;
  mView := TAtlasBenchmarkReports.ViewOf('TBench.Build', 1, 7, [mItem], Texts);
  Assert.AreEqual('TBench.Build (1 Aufwärmlauf + 7 Läufe)', mView.Title);
  Assert.AreEqual(2, Integer(Length(mView.Rows)));
  Assert.AreEqual('Demo.Tests.TBench.Build', mView.Rows[0].Caption);
  Assert.AreEqual('2,11 s', mView.Rows[0].Median);
  Assert.AreEqual('±0,04', mView.Rows[0].Spread);
  Assert.AreEqual('2,05 … 2,21', mView.Rows[0].Range);
  Assert.AreEqual('6 / 7', mView.Rows[0].Runs, 'ein Ausreißer');
  Assert.IsFalse(mView.Rows[0].Before);
  Assert.IsTrue(mView.Rows[1].Before);
  Assert.AreEqual('letzter Commit 3fa81c2', mView.Rows[1].Caption);
  Assert.AreEqual('2,41 s', mView.Rows[1].Median);
  Assert.IsTrue(Pos('schneller', mView.Rows[0].Change) > 0);
  Assert.AreEqual(2, Integer(Length(mView.Notes)));
  Assert.AreEqual('Ausreißer verworfen: Lauf 4 (3,90 s)', mView.Notes[0]);
  Assert.AreEqual('Demo.Tests.TBench.Build: 1 von 7 Läufen fehlgeschlagen', mView.Notes[1]);
end;

procedure TAtlasBenchmarkTests.BaselineIsLastOtherCommit;
var
  mStore: TAtlasBenchmarkStore;
  mEntry: TAtlasBenchmarkEntry;
  mBasis: TAtlasBenchmarkBasis;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    mStore.Add('t', Entry('aaa', [10]));
    mStore.Add('t', Entry('bbb', [20]));
    mStore.Add('t', Entry('', [25]));
    mStore.Add('t', Entry('bbb', [30]));
    Assert.IsTrue(mStore.BaselineOf('t', 'bbb', mEntry, mBasis));
    Assert.AreEqual(Int64(10), mEntry.Runs[0], 'der letzte andere Commit, nicht der unbekannte');
    Assert.IsTrue(TAtlasBenchmarkBasis.OtherCommit = mBasis);
    Assert.IsTrue(mStore.BaselineOf('t', 'ccc', mEntry, mBasis));
    Assert.AreEqual(Int64(30), mEntry.Runs[0], 'der jüngste, der nicht ccc ist');
    Assert.IsFalse(mStore.BaselineOf('anders', 'ccc', mEntry, mBasis));
    Assert.IsTrue(TAtlasBenchmarkBasis.None = mBasis);
    mStore.Clear;
    mStore.Add('t', Entry('bbb', [20]));
    Assert.IsFalse(mStore.BaselineOf('t', 'bbb', mEntry, mBasis), 'derselbe Commit ist kein Vergleichsstand');
    Assert.IsTrue(mStore.BaselineOf('t', 'bbb*', mEntry, mBasis), 'ungespeicherte Änderungen sind ein eigener Stand');
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkTests.BaselineWithoutCommitIsLastMeasurement;
var
  mStore: TAtlasBenchmarkStore;
  mEntry: TAtlasBenchmarkEntry;
  mBasis: TAtlasBenchmarkBasis;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    mStore.Add('t', Entry('', [10]));
    mStore.Add('t', Entry('', [20]));
    Assert.IsTrue(mStore.BaselineOf('t', '', mEntry, mBasis));
    Assert.AreEqual(Int64(20), mEntry.Runs[0]);
    Assert.IsTrue(TAtlasBenchmarkBasis.LastMeasurement = mBasis);
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkTests.StoreKeepsNewestEntries;
var
  mStore: TAtlasBenchmarkStore;
  mEntries: TArray<TAtlasBenchmarkEntry>;
  mIndex: Integer;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    for mIndex := 1 to TAtlasBenchmarkStore.cMaxEntries + 5 do
    begin
      mStore.Add('t', Entry('c' + IntToStr(mIndex), [mIndex]));
    end;
    mEntries := mStore.EntriesOf('t');
    Assert.AreEqual(TAtlasBenchmarkStore.cMaxEntries, Integer(Length(mEntries)));
    Assert.AreEqual(Int64(6), mEntries[0].Runs[0], 'die ältesten fünf sind weg');
    Assert.AreEqual(Int64(TAtlasBenchmarkStore.cMaxEntries + 5), mEntries[High(mEntries)].Runs[0]);
  finally
    mEntries := nil;
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkTests.StoreRoundTripsAsJson;
var
  mStore, mLoaded: TAtlasBenchmarkStore;
  mJson: string;
  mEntries: TArray<TAtlasBenchmarkEntry>;
begin
  mStore := TAtlasBenchmarkStore.Create;
  mLoaded := TAtlasBenchmarkStore.Create;
  try
    mStore.Add('demo.tests.tbench.zwei', Entry('3fa81c2*', [2410, 2300]));
    mStore.Add('demo.tests.tbench.eins', Entry('', [85]));
    mStore.Add('demo.tests.tbench.eins', Entry('abc', [90, 95, 100]));
    mJson := mStore.ToJson('C:\Demo\Demo.Tests.dproj');
    Assert.IsTrue(Pos('"format":1', mJson) > 0, mJson);
    Assert.IsTrue(Pos('demo.tests.tbench.eins', mJson) < Pos('demo.tests.tbench.zwei', mJson), 'nach Schlüssel');
    Assert.IsTrue(mLoaded.LoadJson(mJson));
    Assert.AreEqual(2, Integer(mLoaded.Count));
    mEntries := mLoaded.EntriesOf('demo.tests.tbench.eins');
    Assert.AreEqual(2, Integer(Length(mEntries)));
    Assert.AreEqual('', mEntries[0].Commit);
    Assert.AreEqual('abc', mEntries[1].Commit);
    Assert.AreEqual(3, Integer(Length(mEntries[1].Runs)));
    Assert.AreEqual(Int64(100), mEntries[1].Runs[2]);
    Assert.AreEqual('3fa81c2*', mLoaded.EntriesOf('demo.tests.tbench.zwei')[0].Commit);
    Assert.AreEqual(Double(mStore.EntriesOf('demo.tests.tbench.zwei')[0].AtUtc),
      Double(mLoaded.EntriesOf('demo.tests.tbench.zwei')[0].AtUtc), 1 / 86400);
  finally
    mEntries := nil;
    mLoaded.Free;
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkTests.StoreRejectsForeignContent;
var
  mStore: TAtlasBenchmarkStore;
begin
  mStore := TAtlasBenchmarkStore.Create;
  try
    Assert.IsFalse(mStore.LoadJson(''), 'leer');
    Assert.IsFalse(mStore.LoadJson('kein json'));
    Assert.IsFalse(mStore.LoadJson('{"format": 2, "tests": []}'), 'anderes Format');
    Assert.AreEqual(0, Integer(mStore.Count));
    Assert.IsTrue(mStore.LoadJson('{"format": 1, "tests": [{"test": "A", "entries": [{"runs": []}, ' +
      '{"commit": "x", "runs": [5, -3, 7]}]}, {"test": "", "entries": [{"runs": [1]}]}, {"entries": [{"runs": [1]}]}]}'));
    Assert.AreEqual(1, Integer(mStore.Count), 'ohne Namen oder Läufe fällt der Eintrag weg');
    Assert.AreEqual(2, Integer(Length(mStore.EntriesOf('a')[0].Runs)), 'negative Dauern fallen weg');
  finally
    mStore.Free;
  end;
end;

procedure TAtlasBenchmarkTests.CategoryDefaultsToBenchmark;
begin
  Assert.AreEqual(TTestsSettings.cDefaultBenchmarkCategory, TAtlasBenchmarkTargets.cDefaultCategory,
    'dieselbe Vorgabe wie der Parser der atlas.json');
  Assert.AreEqual('Benchmark', TAtlasBenchmarkTargets.CategoryOf(''));
  Assert.AreEqual('Benchmark', TAtlasBenchmarkTargets.CategoryOf('   '));
  Assert.AreEqual('Messung', TAtlasBenchmarkTargets.CategoryOf(' Messung '));
end;

procedure TAtlasBenchmarkTests.TargetsOfWholeUnitAreTheBenchmarks;
begin
  Assert.AreEqual('Demo.Tests.TBenchAll.A | Demo.Tests.TBenchAll.B | Demo.Tests.TMixed.Slow | ' +
    'Demo.Tests.TMixed.WithCases.One | Demo.Tests.TMixed.WithCases.Two',
    Joined(TAtlasBenchmarkTargets.Names(Scanned, -1, -1, -1, 'Benchmark')),
    'Kategorie an der Fixture oder am Test (ohne Groß-/Kleinschreibung); Fast und der ignorierte fehlen');
end;

procedure TAtlasBenchmarkTests.TargetsOfFixtureWithoutCategoryAreItsBenchmarkTests;
begin
  Assert.AreEqual('Demo.Tests.TMixed.Slow | Demo.Tests.TMixed.WithCases.One | Demo.Tests.TMixed.WithCases.Two',
    Joined(TAtlasBenchmarkTargets.Names(Scanned, 1, -1, -1, 'Benchmark')));
  Assert.AreEqual(2, Integer(Length(TAtlasBenchmarkTargets.Names(Scanned, 0, -1, -1, 'Benchmark'))));
end;

procedure TAtlasBenchmarkTests.TargetsOfSingleTestAndCase;
begin
  Assert.AreEqual('Demo.Tests.TMixed.Slow', Joined(TAtlasBenchmarkTargets.Names(Scanned, 1, 0, -1, 'Benchmark')));
  Assert.AreEqual(0, Integer(Length(TAtlasBenchmarkTargets.Names(Scanned, 1, 1, -1, 'Benchmark'))),
    'Fast trägt die Kategorie nicht');
  Assert.AreEqual('Demo.Tests.TMixed.WithCases.Two',
    Joined(TAtlasBenchmarkTargets.Names(Scanned, 1, 3, 1, 'Benchmark')), 'nur der zweite Fall');
  Assert.AreEqual(0, Integer(Length(TAtlasBenchmarkTargets.Names(Scanned, 5, -1, -1, 'Benchmark'))),
    'ungültige Fixture');
  Assert.AreEqual(0, Integer(Length(TAtlasBenchmarkTargets.Names(Scanned, 1, 9, -1, 'Benchmark'))),
    'ungültiger Test');
end;

procedure TAtlasBenchmarkTests.TargetsFollowTheConfiguredCategory;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasBenchmarkTargets.Names(Scanned, -1, -1, -1, 'Messung'))));
  Assert.AreEqual('Demo.Tests.TMixed.WithCases.One | Demo.Tests.TMixed.WithCases.Two',
    Joined(TAtlasBenchmarkTargets.Names(Scanned, -1, -1, -1, 'Langsam')));
end;

procedure TAtlasBenchmarkTests.NamesOfSelectionByNames;
begin
  Assert.AreEqual('Demo.Tests.TMixed.Slow | Demo.Tests.TMixed.WithCases.One | Demo.Tests.TMixed.WithCases.Two',
    Joined(TAtlasBenchmarkTargets.NamesOf(Scanned, 'TMixed', '', '', 'Benchmark')),
    'Fixture: nur ihre Benchmarks, ohne [Ignore]');
  Assert.AreEqual('Demo.Tests.TMixed.Slow', Joined(TAtlasBenchmarkTargets.NamesOf(Scanned, 'tmixed', 'SLOW', '',
    'Benchmark')), 'Test, ohne Groß-/Kleinschreibung');
  Assert.AreEqual('Demo.Tests.TMixed.WithCases.Two', Joined(TAtlasBenchmarkTargets.NamesOf(Scanned, 'TMixed',
    'WithCases', 'two', 'Benchmark')), 'ein Fall');
  Assert.AreEqual(0, Integer(Length(TAtlasBenchmarkTargets.NamesOf(Scanned, 'TMixed', 'WithCases', 'Drei',
    'Benchmark'))), 'unbekannter Fall');
  Assert.AreEqual(0, Integer(Length(TAtlasBenchmarkTargets.NamesOf(Scanned, 'TUnknown', '', '', 'Benchmark'))),
    'unbekannte Fixture');
  Assert.AreEqual(0, Integer(Length(TAtlasBenchmarkTargets.NamesOf(Scanned, 'TMixed', 'Fast', '', 'Benchmark'))),
    'Test ohne die Kategorie');
end;

procedure TAtlasBenchmarkTests.AppliesToFixtureAndTest;
var
  mUnit: TDUnitXUnit;
begin
  mUnit := Scanned;
  Assert.IsTrue(TAtlasBenchmarkTargets.AppliesTo(mUnit, 'TBenchAll', '', 'Benchmark'), 'Fixture mit der Kategorie');
  Assert.IsTrue(TAtlasBenchmarkTargets.AppliesTo(mUnit, 'TBenchAll', 'A', 'Benchmark'), 'Test erbt die Kategorie');
  Assert.IsTrue(TAtlasBenchmarkTargets.AppliesTo(mUnit, 'TMixed', '', 'Benchmark'), 'ein Test der Fixture genügt');
  Assert.IsTrue(TAtlasBenchmarkTargets.AppliesTo(mUnit, 'tmixed', 'slow', 'BENCHMARK'), 'ohne Groß-/Kleinschreibung');
  Assert.IsFalse(TAtlasBenchmarkTargets.AppliesTo(mUnit, 'TMixed', 'Fast', 'Benchmark'));
  Assert.IsFalse(TAtlasBenchmarkTargets.AppliesTo(mUnit, 'TMixed', 'Skipped', 'Benchmark'), 'mit [Ignore]');
  Assert.IsFalse(TAtlasBenchmarkTargets.AppliesTo(mUnit, 'TMixed', '', 'Messung'));
  Assert.IsFalse(TAtlasBenchmarkTargets.AppliesTo(mUnit, 'TUnknown', '', 'Benchmark'));
end;

procedure TAtlasBenchmarkTests.CategoryFromSettingsText;
begin
  Assert.AreEqual('Benchmark', TAtlasBenchmarkTargets.CategoryOfSettings(''), 'kein JSON');
  Assert.AreEqual('Benchmark', TAtlasBenchmarkTargets.CategoryOfSettings('{"tests": {"affected": true}}'));
  Assert.AreEqual('Benchmark', TAtlasBenchmarkTargets.CategoryOfSettings('{"tests": {"benchmark": {"category": " "}}}'),
    'leer gilt als nicht gesetzt');
  Assert.AreEqual('Benchmark', TAtlasBenchmarkTargets.CategoryOfSettings('{"tests": {"benchmark": 3}}'));
  Assert.AreEqual('Messung', TAtlasBenchmarkTargets.CategoryOfSettings(
    '{"tests": {"benchmark": {"category": " Messung "}}}'));
end;

procedure TAtlasBenchmarkTests.CategoryFromNearestSettingsFile;
var
  mUnit: string;
begin
  ForceDirectories(TPath.Combine(FFolder, 'Sub' + PathDelim + 'Tief'));
  mUnit := TPath.Combine(FFolder, 'Sub' + PathDelim + 'Tief' + PathDelim + 'Demo.Tests.pas');
  TFile.WriteAllText(mUnit, 'unit Demo.Tests;', TEncoding.UTF8);
  Assert.AreEqual('Benchmark', TAtlasBenchmarkTargets.CategoryOfFile(mUnit), 'ohne atlas.json die Vorgabe');
  TFile.WriteAllText(TPath.Combine(FFolder, 'atlas.json'), '{"tests": {"benchmark": {"category": "Aussen"}}}',
    TEncoding.UTF8);
  Assert.AreEqual('Aussen', TAtlasBenchmarkTargets.CategoryOfFile(mUnit), 'aufwärts gesucht');
  TFile.WriteAllText(TPath.Combine(FFolder, 'Sub' + PathDelim + 'atlas.json'),
    '{"tests": {"benchmark": {"category": "Innen"}}}', TEncoding.UTF8);
  Assert.AreEqual('Innen', TAtlasBenchmarkTargets.CategoryOfFile(mUnit), 'die nächste gilt');
  Assert.AreEqual('Innen', TAtlasBenchmarkTargets.CategoryOfFile(ExtractFileDir(mUnit)), 'auch ein Ordner');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBenchmarkTests);

end.
