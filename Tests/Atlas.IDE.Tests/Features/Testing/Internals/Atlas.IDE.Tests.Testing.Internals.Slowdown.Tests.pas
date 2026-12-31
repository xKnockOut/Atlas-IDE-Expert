unit Atlas.IDE.Tests.Testing.Internals.Slowdown.Tests;

// Tests der langsamer gewordenen Tests (#2398) ohne IDE: Dauer und Konfiguration im Verlauf (Format 2, Format 1 wird
// weiter gelesen), Median, Faktor und Mindestabstand, mindestens drei Läufe mit gleicher Prüfsumme und Konfiguration,
// die Verlaufsreihe und der Stand einer Unit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestSlowdownTests = class
  public
    [Test]
    procedure RememberKeepsDurationAndConfig;
    [Test]
    procedure DurationIsSumOfTheCases;
    [Test]
    procedure JsonWritesFormat2WithDurationAndConfig;
    [Test]
    procedure JsonReadsFormat1WithoutDuration;
    [Test]
    procedure JsonRejectsFormat3;
    [Test]
    procedure MedianOfOddEvenAndEmpty;
    [Test]
    procedure NeedsThreeRunsWithTheSameBody;
    [Test]
    procedure NeedsFactorAndMinimumDifference;
    [Test]
    procedure UsesTheMedianNotTheMean;
    [Test]
    procedure NewBodyStartsOver;
    [Test]
    procedure ConfigurationsAreNotMixed;
    [Test]
    procedure FailedRunsDoNotCount;
    [Test]
    procedure UnknownDurationsDoNotCount;
    [Test]
    procedure FasterIsNotSlower;
    [Test]
    procedure ZeroMedianCountsAsOneMillisecond;
    [Test]
    procedure FactorInTenths;
    [Test]
    procedure TrendKeepsDurationsOldestFirst;
    [Test]
    procedure SeriesScalesToTheLongest;
    [Test]
    procedure SeriesKeepsTheLastRuns;
    [Test]
    procedure FactorTextUsesTheSeparator;
    [Test]
    procedure SlowerInUnitFindsTheSlowedTest;
    [Test]
    procedure SlowerInUnitHonoursTheOptions;
    [Test]
    procedure SlowerInUnitIgnoresEditedBody;
    [Test]
    procedure UnitStateFindsSlowdownOfTest;
    [Test]
    procedure StateOfAsksForSlowdowns;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tests.Testing.Internals.Flaky,
  Atlas.IDE.Tests.Testing.Internals.Flaky.TestSupport,
  Atlas.IDE.Tests.Testing.Internals.Slowdown,
  Atlas.IDE.Tests.Testing.Contract.Slowdown,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults;

const
  cAddiert = 'rechner.tests.trechnertests.addiert';
  cSumme = 'rechner.tests.trechnertests.summe';
  cDebug = 'Debug|Win32';
  cRelease = 'Release|Win32';

/// <summary>Zeit in Sekunden wie im Bericht („0.012“), unabhängig vom Dezimaltrennzeichen.</summary>
function SecondsOf(AMs: Integer): string;
begin
  Result := Format('%d.%.3d', [AMs div 1000, AMs mod 1000]);
end;

/// <summary>Bericht eines Laufs: je Eintrag "Name=Ergebnis:Millisekunden" (Success, Failure, Ignored).</summary>
function Cases(const AResults: array of string): TArray<TTestCaseResult>;
var
  mXml, mItem, mName, mResult, mRest: string;
  mMs: Integer;
begin
  mXml := '<test-results><test-suite type="Assembly" name="R.exe"><results>' +
    '<test-suite type="TestFixture" name="TRechnerTests"><results>';
  for mItem in AResults do
  begin
    mName := Copy(mItem, 1, Pos('=', mItem) - 1);
    mRest := Copy(mItem, Pos('=', mItem) + 1, MaxInt);
    mResult := Copy(mRest, 1, Pos(':', mRest) - 1);
    mMs := StrToInt(Copy(mRest, Pos(':', mRest) + 1, MaxInt));
    mXml := mXml + '<test-case name="Rechner.Tests.TRechnerTests.' + mName + '" executed="True" result="' +
      mResult + '" time="' + SecondsOf(mMs) + '">';
    if mResult = 'Failure' then
    begin
      mXml := mXml + '<failure><message>Expected 4 but got 5</message></failure>';
    end;
    mXml := mXml + '</test-case>';
  end;
  mXml := mXml + '</results></test-suite></results></test-suite></test-results>';
  Result := TTestResults.Parse(mXml).Cases;
end;

function At(AMinute: Integer): TDateTime;
begin
  Result := IncMinute(EncodeDate(2026, 12, 9) + EncodeTime(9, 0, 0, 0), AMinute);
end;

/// <summary>Läufe von Addiert über ALines mit den Dauern ADurations (ms), alle grün, in der Konfiguration AConfig.
/// </summary>
procedure RunAddiert(AHistory: TAtlasTestHistory; const ADurations: array of Integer; const AConfig: string;
  AFirstMinute: Integer);
var
  mIndex: Integer;
  mLines: TArray<string>;
begin
  mLines := RechnerSource;
  for mIndex := 0 to High(ADurations) do
  begin
    AHistory.Remember(TDUnitXSource.Scan(mLines), mLines,
      Cases(['Addiert=Success:' + IntToStr(ADurations[mIndex])]), At(AFirstMinute + mIndex), AConfig);
  end;
end;

/// <summary>Ergebnis ohne Verlauf: nur die Folge der Marken mit gleichem Rumpf.</summary>
function Mark(ADurationMs: Int64; APassed: Boolean; const ABody, AConfig: string): TAtlasTestRunMark;
begin
  Result := Default(TAtlasTestRunMark);
  Result.DurationMs := ADurationMs;
  Result.Passed := APassed;
  Result.Body := ABody;
  Result.Config := AConfig;
end;

/// <summary>Grüne Marken mit den Dauern ADurations, gleicher Rumpf und gleiche Konfiguration.</summary>
function Marks(const ADurations: array of Int64): TArray<TAtlasTestRunMark>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ADurations));
  for mIndex := 0 to High(ADurations) do
  begin
    Result[mIndex] := Mark(ADurations[mIndex], True, 'a', cDebug);
  end;
end;

function DefaultOptions: TAtlasSlowdownOptions;
begin
  Result := Default(TAtlasSlowdownOptions);
  Result.Factor := 3;
  Result.MinMs := 50;
end;

function IsSlower(const AMarks: TArray<TAtlasTestRunMark>): Boolean;
var
  mTrend: TAtlasTestTrend;
begin
  Result := TAtlasTestSlowdowns.Compare(AMarks, DefaultOptions, mTrend) and mTrend.Slower;
end;

{ TAtlasTestSlowdownTests }

procedure TAtlasTestSlowdownTests.RememberKeepsDurationAndConfig;
var
  mHistory: TAtlasTestHistory;
  mMarks: TArray<TAtlasTestRunMark>;
begin
  mHistory := TAtlasTestHistory.Create;
  try
    RunAddiert(mHistory, [12], cDebug, 0);
    mMarks := mHistory.MarksOf(cAddiert);
    Assert.AreEqual(1, Integer(Length(mMarks)));
    Assert.AreEqual(Int64(12), mMarks[0].DurationMs);
    Assert.AreEqual(cDebug, mMarks[0].Config);
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasTestSlowdownTests.DurationIsSumOfTheCases;
var
  mHistory: TAtlasTestHistory;
  mLines: TArray<string>;
begin
  mHistory := TAtlasTestHistory.Create;
  try
    mLines := RechnerSource;
    mHistory.Remember(TDUnitXSource.Scan(mLines), mLines, Cases(['Summe.Klein=Success:15', 'Summe.Gross=Success:20']),
      At(0), cDebug);
    Assert.AreEqual(Int64(35), mHistory.MarksOf(cSumme)[0].DurationMs, 'alle Fälle der Methode zusammen');
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasTestSlowdownTests.JsonWritesFormat2WithDurationAndConfig;
var
  mHistory, mLoaded: TAtlasTestHistory;
  mJson: string;
  mMarks: TArray<TAtlasTestRunMark>;
begin
  mHistory := nil;
  mLoaded := nil;
  try
    mHistory := TAtlasTestHistory.Create;
    mLoaded := TAtlasTestHistory.Create;
    RunAddiert(mHistory, [12, 14], cDebug, 0);
    mJson := mHistory.ToJson('C:\Projekt\Tests\RechnerTests.dproj');
    Assert.IsTrue(Pos('"format":2', mJson) > 0, mJson);
    Assert.IsTrue(Pos('"ms":12', mJson) > 0, mJson);
    Assert.IsTrue(Pos('"config":"Debug|Win32"', mJson) > 0, mJson);
    Assert.IsTrue(mLoaded.LoadJson(mJson));
    mMarks := mLoaded.MarksOf(cAddiert);
    Assert.AreEqual(Int64(14), mMarks[1].DurationMs, 'Dauer übersteht einen Neustart');
    Assert.AreEqual(cDebug, mMarks[1].Config);
  finally
    mLoaded.Free;
    mHistory.Free;
  end;
end;

procedure TAtlasTestSlowdownTests.JsonReadsFormat1WithoutDuration;
var
  mHistory: TAtlasTestHistory;
  mMarks: TArray<TAtlasTestRunMark>;
begin
  mHistory := TAtlasTestHistory.Create;
  try
    Assert.IsTrue(mHistory.LoadJson('{"format":1,"tests":[{"test":"a.b.c","runs":[{"at":"2026-11-13T09:00:00Z",' +
      '"body":"x","passed":true}]}]}'), 'ältere Dateien werden weiter gelesen');
    mMarks := mHistory.MarksOf('a.b.c');
    Assert.AreEqual(1, Integer(Length(mMarks)));
    Assert.AreEqual(Int64(-1), mMarks[0].DurationMs, 'Dauer unbekannt');
    Assert.AreEqual('', mMarks[0].Config);
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasTestSlowdownTests.JsonRejectsFormat3;
var
  mHistory: TAtlasTestHistory;
begin
  mHistory := TAtlasTestHistory.Create;
  try
    Assert.IsFalse(mHistory.LoadJson('{"format":3,"tests":[]}'), 'neueres Format');
    Assert.IsTrue(mHistory.LoadJson('{"format":2,"tests":[]}'));
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasTestSlowdownTests.MedianOfOddEvenAndEmpty;
begin
  Assert.AreEqual(Int64(0), TAtlasTestSlowdowns.Median(nil));
  Assert.AreEqual(Int64(7), TAtlasTestSlowdowns.Median([7]));
  Assert.AreEqual(Int64(40), TAtlasTestSlowdowns.Median([900, 40, 10]), 'ungerade Zahl: der mittlere');
  Assert.AreEqual(Int64(25), TAtlasTestSlowdowns.Median([40, 10, 900, 10]), 'gerade Zahl: Mittel der beiden mittleren');
end;

procedure TAtlasTestSlowdownTests.NeedsThreeRunsWithTheSameBody;
begin
  Assert.IsFalse(IsSlower(Marks([40, 400])), 'zwei Läufe sind zu wenig');
  Assert.IsTrue(IsSlower(Marks([40, 40, 400])), 'drei Läufe: der letzte gegen den Median der beiden davor');
  Assert.IsFalse(IsSlower(nil), 'ohne Läufe');
end;

procedure TAtlasTestSlowdownTests.NeedsFactorAndMinimumDifference;
begin
  Assert.IsFalse(IsSlower(Marks([100, 100, 250])), 'Faktor 2,5 liegt unter 3');
  Assert.IsFalse(IsSlower(Marks([10, 10, 40])), 'Faktor 4, aber nur 30 ms mehr');
  Assert.IsTrue(IsSlower(Marks([10, 10, 60])), 'genau 50 ms mehr und Faktor 6');
  Assert.IsTrue(IsSlower(Marks([100, 100, 300])), 'genau Faktor 3');
end;

procedure TAtlasTestSlowdownTests.UsesTheMedianNotTheMean;
begin
  Assert.IsTrue(IsSlower(Marks([40, 40, 40, 1000, 400])), 'ein Ausreißer davor verschiebt den Median nicht');
  Assert.IsFalse(IsSlower(Marks([100, 100, 1000, 1000, 250])), 'Median 550');
end;

procedure TAtlasTestSlowdownTests.NewBodyStartsOver;
var
  mMarks: TArray<TAtlasTestRunMark>;
begin
  mMarks := Marks([40, 40, 40, 400]);
  mMarks[3].Body := 'b';
  Assert.IsFalse(IsSlower(mMarks), 'geänderter Rumpf: ein Lauf mit der neuen Prüfsumme');
  mMarks := Marks([40, 40, 40, 400]);
  mMarks[0].Body := 'b';
  Assert.IsTrue(IsSlower(mMarks), 'zwei ältere Läufe mit gleichem Rumpf genügen');
  mMarks[1].Body := 'b';
  Assert.IsFalse(IsSlower(mMarks), 'nur noch ein Lauf davor');
end;

procedure TAtlasTestSlowdownTests.ConfigurationsAreNotMixed;
var
  mMarks: TArray<TAtlasTestRunMark>;
begin
  mMarks := Marks([40, 40, 400]);
  mMarks[2].Config := cRelease;
  Assert.IsFalse(IsSlower(mMarks), 'Debug- und Release-Läufe werden nicht verglichen');
  mMarks := Marks([40, 40, 400]);
  mMarks[0].Config := cRelease;
  Assert.IsFalse(IsSlower(mMarks), 'nur ein Lauf in der Konfiguration von jetzt davor');
end;

procedure TAtlasTestSlowdownTests.FailedRunsDoNotCount;
var
  mMarks: TArray<TAtlasTestRunMark>;
  mTrend: TAtlasTestTrend;
begin
  mMarks := Marks([40, 40, 40, 900]);
  mMarks[3].Passed := False;
  Assert.IsFalse(TAtlasTestSlowdowns.Compare(mMarks, DefaultOptions, mTrend), 'zuletzt rot: keine Aussage');
  mMarks := Marks([40, 900, 40, 400]);
  mMarks[1].Passed := False;
  Assert.IsTrue(TAtlasTestSlowdowns.Compare(mMarks, DefaultOptions, mTrend));
  Assert.IsTrue(mTrend.Slower, 'der rote Lauf zählt nicht zum Median');
  Assert.AreEqual(Int64(40), mTrend.MedianMs);
  Assert.AreEqual(2, mTrend.Before);
end;

procedure TAtlasTestSlowdownTests.UnknownDurationsDoNotCount;
var
  mMarks: TArray<TAtlasTestRunMark>;
  mTrend: TAtlasTestTrend;
begin
  Assert.IsFalse(TAtlasTestSlowdowns.Compare(Marks([-1, -1, -1, 400]), DefaultOptions, mTrend),
    'ohne bekannte Dauern davor gibt es nichts zu vergleichen');
  mMarks := Marks([-1, 40, 40, 400]);
  Assert.IsTrue(TAtlasTestSlowdowns.Compare(mMarks, DefaultOptions, mTrend));
  Assert.AreEqual(2, mTrend.Before, 'nur Läufe mit bekannter Dauer');
  Assert.IsFalse(TAtlasTestSlowdowns.Compare(Marks([40, 40, 40, -1]), DefaultOptions, mTrend),
    'letzte Dauer unbekannt');
end;

procedure TAtlasTestSlowdownTests.FasterIsNotSlower;
var
  mTrend: TAtlasTestTrend;
begin
  Assert.IsTrue(TAtlasTestSlowdowns.Compare(Marks([400, 400, 400, 40]), DefaultOptions, mTrend), 'Vergleich vorhanden');
  Assert.IsFalse(mTrend.Slower);
  Assert.AreEqual(Int64(400), mTrend.MedianMs);
end;

procedure TAtlasTestSlowdownTests.ZeroMedianCountsAsOneMillisecond;
var
  mTrend: TAtlasTestTrend;
begin
  Assert.IsTrue(TAtlasTestSlowdowns.Compare(Marks([0, 0, 80]), DefaultOptions, mTrend));
  Assert.IsTrue(mTrend.Slower, 'von 0 auf 80 ms ist langsamer');
  Assert.AreEqual(800, mTrend.Factor10, 'gegen 1 ms gerechnet');
  Assert.IsFalse(IsSlower(Marks([0, 0, 40])), 'unter dem Mindestabstand');
end;

procedure TAtlasTestSlowdownTests.FactorInTenths;
var
  mTrend: TAtlasTestTrend;
begin
  Assert.IsTrue(TAtlasTestSlowdowns.Compare(Marks([131, 131, 131, 412]), DefaultOptions, mTrend));
  Assert.AreEqual(31, mTrend.Factor10, '412 ms gegen 131 ms: 3,1×');
  Assert.IsTrue(TAtlasTestSlowdowns.Compare(Marks([28, 28, 96]), DefaultOptions, mTrend));
  Assert.AreEqual(34, mTrend.Factor10, '96 ms gegen 28 ms: 3,4×');
  Assert.IsTrue(mTrend.Slower);
end;

procedure TAtlasTestSlowdownTests.TrendKeepsDurationsOldestFirst;
var
  mTrend: TAtlasTestTrend;
begin
  Assert.IsTrue(TAtlasTestSlowdowns.Compare(Marks([10, 20, 30, 400]), DefaultOptions, mTrend));
  Assert.AreEqual(4, Integer(Length(mTrend.Durations)));
  Assert.AreEqual(Int64(10), mTrend.Durations[0]);
  Assert.AreEqual(Int64(400), mTrend.Durations[3], 'der letzte Lauf zuletzt');
  Assert.AreEqual(Int64(400), mTrend.DurationMs);
  Assert.AreEqual(Int64(20), mTrend.MedianMs);
end;

procedure TAtlasTestSlowdownTests.SeriesScalesToTheLongest;
begin
  Assert.AreEqual(#$2583#$2583#$2583#$2588, TAtlasTestSlowdowns.Series([100, 100, 100, 400]));
  Assert.AreEqual(#$2581#$2581, TAtlasTestSlowdowns.Series([0, 0]), 'nur Nullen: der niedrigste Balken');
  Assert.AreEqual('', TAtlasTestSlowdowns.Series(nil));
end;

procedure TAtlasTestSlowdownTests.SeriesKeepsTheLastRuns;
var
  mText: string;
begin
  mText := TAtlasTestSlowdowns.Series([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
  Assert.AreEqual(TAtlasTestSlowdowns.cSeriesLength, Length(mText), 'höchstens so viele Balken');
  Assert.AreEqual(#$2588, mText[Length(mText)], 'der letzte Lauf bleibt');
end;

procedure TAtlasTestSlowdownTests.FactorTextUsesTheSeparator;
begin
  Assert.AreEqual('3,1', TAtlasTestSlowdowns.FactorText(31, ','));
  Assert.AreEqual('3.0', TAtlasTestSlowdowns.FactorText(30, '.'));
  Assert.AreEqual('12.5', TAtlasTestSlowdowns.FactorText(125, '.'));
end;

procedure TAtlasTestSlowdownTests.SlowerInUnitFindsTheSlowedTest;
var
  mHistory: TAtlasTestHistory;
  mLines: TArray<string>;
  mFound: TArray<TAtlasTestTrend>;
begin
  mHistory := TAtlasTestHistory.Create;
  try
    mLines := RechnerSource;
    RunAddiert(mHistory, [10, 12, 11, 400], cDebug, 0);
    mFound := TAtlasTestSlowdowns.SlowerIn(mHistory, TDUnitXSource.Scan(mLines), mLines, DefaultOptions);
    Assert.AreEqual(1, Integer(Length(mFound)));
    Assert.AreEqual(cAddiert, mFound[0].Key);
    Assert.IsTrue(mFound[0].Slower);
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasTestSlowdownTests.SlowerInUnitHonoursTheOptions;
var
  mHistory: TAtlasTestHistory;
  mLines: TArray<string>;
  mOptions: TAtlasSlowdownOptions;
begin
  mHistory := TAtlasTestHistory.Create;
  try
    mLines := RechnerSource;
    RunAddiert(mHistory, [100, 100, 100, 250], cDebug, 0);
    Assert.AreEqual(0, Integer(Length(TAtlasTestSlowdowns.SlowerIn(mHistory, TDUnitXSource.Scan(mLines), mLines,
      DefaultOptions))), 'Faktor 2,5 bei Schwelle 3');
    mOptions := DefaultOptions;
    mOptions.Factor := 2;
    Assert.AreEqual(1, Integer(Length(TAtlasTestSlowdowns.SlowerIn(mHistory, TDUnitXSource.Scan(mLines), mLines,
      mOptions))), 'Schwelle 2');
    mOptions.MinMs := 200;
    Assert.AreEqual(0, Integer(Length(TAtlasTestSlowdowns.SlowerIn(mHistory, TDUnitXSource.Scan(mLines), mLines,
      mOptions))), 'Mindestabstand 200 ms');
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasTestSlowdownTests.SlowerInUnitIgnoresEditedBody;
var
  mHistory: TAtlasTestHistory;
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mHistory := TAtlasTestHistory.Create;
  try
    RunAddiert(mHistory, [10, 12, 11, 400], cDebug, 0);
    mLines := RechnerSource;
    for mIndex := 0 to High(mLines) do
    begin
      if mLines[mIndex] = '  Assert.AreEqual(4, Add(2, 2));' then
      begin
        mLines[mIndex] := '  Assert.AreEqual(5, Add(2, 3));';
      end;
    end;
    Assert.AreEqual(0, Integer(Length(TAtlasTestSlowdowns.SlowerIn(mHistory, TDUnitXSource.Scan(mLines), mLines,
      DefaultOptions))), 'der Rumpf wurde seit dem Lauf geändert: kein Vergleich');
  finally
    mHistory.Free;
  end;
end;

function SlowedTrend(const AKey: string): TAtlasTestTrend;
begin
  Result := Default(TAtlasTestTrend);
  Result.Key := AKey;
  Result.Slower := True;
  Result.Factor10 := 31;
end;

procedure TAtlasTestSlowdownTests.UnitStateFindsSlowdownOfTest;
var
  mState: TAtlasTestUnitState;
  mTrend: TAtlasTestTrend;
begin
  mState := Default(TAtlasTestUnitState);
  mState.Slowdowns := [SlowedTrend(cAddiert)];
  Assert.IsTrue(mState.SlowdownOf('Rechner.Tests', 'TRechnerTests', 'Addiert', mTrend));
  Assert.AreEqual(31, mTrend.Factor10);
  Assert.IsFalse(mState.SlowdownOf('Rechner.Tests', 'TRechnerTests', 'Summe', mTrend), 'anderer Test');
  Assert.IsFalse(mState.SlowdownOf('Rechner.Tests', 'TRechnerTests', '', mTrend), 'Fixture ohne Test');
end;

procedure TAtlasTestSlowdownTests.StateOfAsksForSlowdowns;
var
  mQueries: TAtlasTestStateQueries;
  mState: TAtlasTestUnitState;
  mUnit: TDUnitXUnit;
begin
  mQueries := Default(TAtlasTestStateQueries);
  mQueries.Slowdowns :=
    function(const AUnit: TDUnitXUnit; const ALines: TArray<string>): TArray<TAtlasTestTrend>
    begin
      Result := [SlowedTrend('x.y.z')];
    end;
  mUnit := Default(TDUnitXUnit);
  mState := mQueries.StateOf(mUnit, nil);
  Assert.AreEqual(1, Integer(Length(mState.Slowdowns)));
  Assert.AreEqual('x.y.z', mState.Slowdowns[0].Key);
end;

end.
