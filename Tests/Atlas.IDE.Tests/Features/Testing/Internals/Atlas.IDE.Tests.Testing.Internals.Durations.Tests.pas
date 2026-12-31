unit Atlas.IDE.Tests.Testing.Internals.Durations.Tests;

// Tests der Dauer an der Testlinse und der Liste der langsamsten Tests
// (#1772): Text der Marke, Grenze tests.slowMs, Sortierung und Grenze der
// Liste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestDurationsTests = class
  public
    [Test]
    procedure SlowOnlyAboveLimit;
    [Test]
    procedure CaptionWithDurationAndSlow;
    [Test]
    procedure CaptionWithoutDurationUnchanged;
    [Test]
    procedure RowsSlowestFirstWithMarks;
    [Test]
    procedure RowsCompareWithTheEarlierRuns;
    [Test]
    procedure RowsWithoutComparisonStayPlain;
    [Test]
    procedure RowsOfTestCasesAreNotCompared;
    [Test]
    procedure SlowerCountCountsTheMarkedRows;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Durations,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.IDE.Tests.Testing.Contract.Durations;

function Texts: TAtlasTestDurationTexts;
begin
  Result := Default(TAtlasTestDurationTexts);
  Result.Duration := '%s · %s';
  Result.Slow := '%s · langsam';
  Result.DecimalSeparator := ',';
end;

function CaseOf(const AName: string; ADurationMs: Int64): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.FullName := AName;
  Result.UnitName := 'Demo.Tests';
  Result.DurationMs := ADurationMs;
  Result.Outcome := TTestOutcome.Passed;
end;

{ TAtlasTestDurationsTests }

procedure TAtlasTestDurationsTests.SlowOnlyAboveLimit;
begin
  Assert.IsTrue(TAtlasTestDurations.IsSlow(800, 500), 'Sleep(800) bei 500 ms');
  Assert.IsFalse(TAtlasTestDurations.IsSlow(800, 1000), 'Sleep(800) bei 1000 ms');
  Assert.IsFalse(TAtlasTestDurations.IsSlow(500, 500), 'genau an der Grenze nicht');
  Assert.IsFalse(TAtlasTestDurations.IsSlow(5000, 0), 'ohne Grenze nie');
end;

procedure TAtlasTestDurationsTests.CaptionWithDurationAndSlow;
var
  mSlow: Boolean;
begin
  Assert.AreEqual('Test ausführen · bestanden · 12 ms',
    TAtlasTestDurations.Caption('Test ausführen · bestanden', 12, 12, 500, Texts, mSlow));
  Assert.IsFalse(mSlow);
  Assert.AreEqual('Tests der Klasse ausführen · bestanden · 1,2 s',
    TAtlasTestDurations.Caption('Tests der Klasse ausführen · bestanden', 1200, 400, 500, Texts, mSlow),
    'Klassenmarke: Summe, langsam nur über den langsamsten Test');
  Assert.IsFalse(mSlow);
  Assert.AreEqual('Test ausführen · bestanden · 800 ms · langsam',
    TAtlasTestDurations.Caption('Test ausführen · bestanden', 800, 800, 500, Texts, mSlow));
  Assert.IsTrue(mSlow);
end;

procedure TAtlasTestDurationsTests.CaptionWithoutDurationUnchanged;
var
  mSlow: Boolean;
begin
  Assert.AreEqual('Test ausführen', TAtlasTestDurations.Caption('Test ausführen', 0, 0, 500, Texts, mSlow));
  Assert.IsFalse(mSlow);
end;

procedure TAtlasTestDurationsTests.RowsSlowestFirstWithMarks;
var
  mRows: TArray<TAtlasTestSlowRow>;
begin
  mRows := TAtlasTestDurations.Rows([CaseOf('Demo.Tests.T.A', 20), CaseOf('Demo.Tests.T.B', 900),
    CaseOf('Demo.Tests.T.C', 0)], 500, ',', nil, '');
  Assert.AreEqual(2, Integer(Length(mRows)), 'ohne Dauer nicht in der Liste');
  Assert.AreEqual('Demo.Tests.T.B', mRows[0].Test);
  Assert.AreEqual('900 ms', mRows[0].DurationText);
  Assert.IsTrue(mRows[0].Slow);
  Assert.AreEqual('Demo.Tests', mRows[0].UnitName);
  Assert.AreEqual('Demo.Tests.T.A', mRows[1].Test);
  Assert.IsFalse(mRows[1].Slow);
end;

/// <summary>Vergleich: Median 131 ms, letzter Lauf 412 ms (3,1×), langsamer; für Tests, deren Name auf „Slow“ endet,
/// sonst Median gleich Dauer (nicht langsamer).</summary>
function TrendOf(const ACase: TTestCaseResult; out ATrend: TAtlasTestTrend): Boolean;
begin
  ATrend := Default(TAtlasTestTrend);
  Result := True;
  ATrend.DurationMs := ACase.DurationMs;
  ATrend.MedianMs := 131;
  ATrend.Durations := [131, 131, 131, ACase.DurationMs];
  if ACase.Method = 'Slow' then
  begin
    ATrend.Factor10 := 31;
    ATrend.Slower := True;
  end
  else
  begin
    ATrend.MedianMs := ACase.DurationMs;
    ATrend.Factor10 := 10;
  end;
end;

function Method(const AName, AMethod: string; ADurationMs: Int64): TTestCaseResult;
begin
  Result := CaseOf(AName, ADurationMs);
  Result.Fixture := 'T';
  Result.Method := AMethod;
end;

procedure TAtlasTestDurationsTests.RowsCompareWithTheEarlierRuns;
var
  mRows: TArray<TAtlasTestSlowRow>;
begin
  mRows := TAtlasTestDurations.Rows([Method('Demo.Tests.T.Slow', 'Slow', 412), Method('Demo.Tests.T.Same', 'Same', 90)],
    500, ',', TrendOf, '%s× langsamer');
  Assert.AreEqual('131 ms', mRows[0].BeforeText, 'Median der Läufe davor');
  Assert.IsTrue(mRows[0].Slower);
  Assert.AreEqual('3,1× langsamer', mRows[0].SlowerText);
  Assert.AreEqual(#$2583#$2583#$2583#$2588, mRows[0].Series, 'Verlaufsreihe');
  Assert.AreEqual('90 ms', mRows[1].BeforeText, 'auch ohne Verlangsamung steht der Median da');
  Assert.IsFalse(mRows[1].Slower);
  Assert.AreEqual('', mRows[1].SlowerText);
end;

procedure TAtlasTestDurationsTests.RowsWithoutComparisonStayPlain;
var
  mRows: TArray<TAtlasTestSlowRow>;
  mNone: TAtlasTestTrendOf;
begin
  mNone :=
    function(const ACase: TTestCaseResult; out ATrend: TAtlasTestTrend): Boolean
    begin
      ATrend := Default(TAtlasTestTrend);
      Result := False;
    end;
  mRows := TAtlasTestDurations.Rows([Method('Demo.Tests.T.A', 'A', 20)], 500, ',', mNone, '%s× langsamer');
  Assert.AreEqual('', mRows[0].BeforeText);
  Assert.AreEqual('', mRows[0].Series);
  Assert.IsFalse(mRows[0].Slower);
  mRows := TAtlasTestDurations.Rows([Method('Demo.Tests.T.A', 'A', 20)], 500, ',', nil, '');
  Assert.AreEqual('', mRows[0].BeforeText, 'ohne Abfrage kein Vergleich');
end;

procedure TAtlasTestDurationsTests.RowsOfTestCasesAreNotCompared;
var
  mRows: TArray<TAtlasTestSlowRow>;
  mCase: TTestCaseResult;
begin
  // Der Verlauf gilt je Methode: ein einzelner Fall hätte die Dauer aller Fälle als Vergleich.
  mCase := Method('Demo.Tests.T.Slow.Klein', 'Slow', 412);
  mCase.CaseName := 'Klein';
  mRows := TAtlasTestDurations.Rows([mCase], 500, ',', TrendOf, '%s× langsamer');
  Assert.AreEqual('', mRows[0].BeforeText);
  Assert.IsFalse(mRows[0].Slower);
end;

procedure TAtlasTestDurationsTests.SlowerCountCountsTheMarkedRows;
var
  mRows: TArray<TAtlasTestSlowRow>;
begin
  mRows := TAtlasTestDurations.Rows([Method('Demo.Tests.T.Slow', 'Slow', 412), Method('Demo.Tests.T.Same', 'Same', 90),
    Method('Demo.Tests.T.Slow2', 'Slow', 300)], 500, ',', TrendOf, '%s× langsamer');
  Assert.AreEqual(2, TAtlasTestDurations.SlowerCount(mRows));
  Assert.IsTrue(mRows[0].Slower, 'Slow, 412 ms');
  Assert.IsTrue(mRows[1].Slower, 'Slow2, 300 ms');
  Assert.IsFalse(mRows[2].Slower, 'Same, 90 ms');
  Assert.AreEqual(0, TAtlasTestDurations.SlowerCount(nil));
end;

end.
