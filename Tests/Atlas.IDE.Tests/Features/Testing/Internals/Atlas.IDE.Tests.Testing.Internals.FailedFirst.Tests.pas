unit Atlas.IDE.Tests.Testing.Internals.FailedFirst.Tests;

// Tests der Aufteilung „Zuletzt rote Tests zuerst“ (#2401): Wann Atlas einen Lauf aller Tests in einen kurzen Lauf der
// zuletzt roten Tests und den Rest teilt, welche Namen die beiden Läufe bekommen (der Rest trifft alle übrigen Tests,
// keinen der zuerst gelaufenen) und wie die Ergebnisse beider Läufe zu einem Stand werden.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.FailedFirst;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestFailedFirstTests = class
  public
    [Test]
    procedure WantedNeedsSettingFailedTestsAndMeasuredDuration;
    [Test]
    procedure WantedStartsAtMinimumDuration;
    [Test]
    procedure NoSplitWhenOff;
    [Test]
    procedure NoSplitWithoutLastFailed;
    [Test]
    procedure NoSplitBelowMinimumDuration;
    [Test]
    procedure SplitsAtMinimumDuration;
    [Test]
    procedure NoSplitWhenFailedTestsAreGone;
    [Test]
    procedure NoSplitWhenEveryTestFailed;
    [Test]
    procedure SplitsIntoFailedAndRest;
    [Test]
    procedure FirstKeepsOnlyKnownNames;
    [Test]
    procedure RestExcludesOnlyFailedCase;
    [Test]
    procedure NoSplitWhenFirstListIsTooLongForCommandLine;
    [Test]
    procedure CombineAddsDurationsAndKeepsAllResults;
    [Test]
    procedure CombineIsInvalidWhenOneRunIsInvalid;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestSplitTests = class
  private
    FSplit: TAtlasTestSplit;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StartsOff;
    [Test]
    procedure StartBeginsFirstRunAndKeepsRest;
    [Test]
    procedure FirstDoneMovesToRest;
    [Test]
    procedure FinishEndsTheSplit;
    [Test]
    procedure WholeIsRunItselfOutsideRest;
    [Test]
    procedure WholeCombinesFirstRunInRest;
    [Test]
    procedure WholeFailuresAddFirstFailuresInRest;
    [Test]
    procedure WholeFailuresAreOwnOutsideRest;
    [Test]
    procedure RunWithoutFilterIsWholeRun;
    [Test]
    procedure RunWithFilterIsNoWholeRun;
    [Test]
    procedure FirstPartIsNoWholeRun;
    [Test]
    procedure RestIsWholeRunAlthoughFiltered;
    [Test]
    procedure UnreportedRunIsNoWholeRun;
    [Test]
    procedure CancelIsOnlyForTheRest;
    [Test]
    procedure FinishTakesCancelBack;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.TestResults,
  Atlas.Tests.DUnitXProject,
  Atlas.IDE.Tests.Testing.Internals.Run;

type
  TProj = TTestDUnitXProject;

function Names(const AValues: array of string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AValues) do
  begin
    Result := Result + [AValues[mIndex]];
  end;
end;

function Run(ADurationMs: Int64; const ANames: array of string; AOutcome: TTestOutcome): TTestRunResult;
var
  mCase: TTestCaseResult;
  mIndex: Integer;
begin
  Result := Default(TTestRunResult);
  Result.Valid := True;
  Result.Format := 'nunit3';
  Result.DurationMs := ADurationMs;
  for mIndex := 0 to High(ANames) do
  begin
    mCase := Default(TTestCaseResult);
    mCase.FullName := ANames[mIndex];
    mCase.Outcome := AOutcome;
    Result.Cases := Result.Cases + [mCase];
  end;
end;

procedure TAtlasTestFailedFirstTests.WantedNeedsSettingFailedTestsAndMeasuredDuration;
var
  mFailed: TArray<string>;
begin
  mFailed := Names(['Kunden.Tests.TKundenTests.Laedt']);
  Assert.IsTrue(TAtlasTestFailedFirst.Wanted(True, mFailed, TAtlasTestFailedFirst.cMinTotalMs));
  Assert.IsFalse(TAtlasTestFailedFirst.Wanted(False, mFailed, TAtlasTestFailedFirst.cMinTotalMs), 'Funktion aus');
  Assert.IsFalse(TAtlasTestFailedFirst.Wanted(True, nil, TAtlasTestFailedFirst.cMinTotalMs), 'nichts war rot');
  Assert.IsFalse(TAtlasTestFailedFirst.Wanted(True, mFailed, 0), 'Dauer unbekannt');
end;

procedure TAtlasTestFailedFirstTests.WantedStartsAtMinimumDuration;
var
  mFailed: TArray<string>;
begin
  mFailed := Names(['Kunden.Tests.TKundenTests.Laedt']);
  Assert.IsFalse(TAtlasTestFailedFirst.Wanted(True, mFailed, TAtlasTestFailedFirst.cMinTotalMs - 1));
  Assert.IsTrue(TAtlasTestFailedFirst.Wanted(True, mFailed, TAtlasTestFailedFirst.cMinTotalMs));
end;

procedure TAtlasTestFailedFirstTests.NoSplitWhenOff;
begin
  Assert.IsFalse(TAtlasTestFailedFirst.Plan(False, Names(['Kunden.Tests.TKundenTests.Laedt']),
    TAtlasTestFailedFirst.cMinTotalMs, TProj.Small).Split);
end;

procedure TAtlasTestFailedFirstTests.NoSplitWithoutLastFailed;
begin
  Assert.IsFalse(TAtlasTestFailedFirst.Plan(True, nil, TAtlasTestFailedFirst.cMinTotalMs, TProj.Small).Split);
end;

procedure TAtlasTestFailedFirstTests.NoSplitBelowMinimumDuration;
begin
  Assert.IsFalse(TAtlasTestFailedFirst.Plan(True, Names(['Kunden.Tests.TKundenTests.Laedt']),
    TAtlasTestFailedFirst.cMinTotalMs - 1, TProj.Small).Split, 'unter der Schwelle ein einziger Lauf');
  Assert.IsFalse(TAtlasTestFailedFirst.Plan(True, Names(['Kunden.Tests.TKundenTests.Laedt']), 0,
    TProj.Small).Split, 'ohne gemessene Dauer ein einziger Lauf');
end;

procedure TAtlasTestFailedFirstTests.SplitsAtMinimumDuration;
begin
  Assert.IsTrue(TAtlasTestFailedFirst.Plan(True, Names(['Kunden.Tests.TKundenTests.Laedt']),
    TAtlasTestFailedFirst.cMinTotalMs, TProj.Small).Split);
end;

procedure TAtlasTestFailedFirstTests.NoSplitWhenFailedTestsAreGone;
begin
  // Der Test wurde umbenannt oder gelöscht: --run mit seinem Namen liefe nichts.
  Assert.IsFalse(TAtlasTestFailedFirst.Plan(True, Names(['Kunden.Tests.TKundenTests.GibtEsNichtMehr']),
    TAtlasTestFailedFirst.cMinTotalMs, TProj.Small).Split);
end;

procedure TAtlasTestFailedFirstTests.NoSplitWhenEveryTestFailed;
var
  mUnits: TArray<TDUnitXUnit>;
begin
  mUnits := [TProj.NewUnit('A.Tests', [TProj.Fixture('TA', ['T1', 'T2'])])];
  Assert.IsFalse(TAtlasTestFailedFirst.Plan(True, Names(['A.Tests.TA.T1', 'A.Tests.TA.T2']),
    TAtlasTestFailedFirst.cMinTotalMs, mUnits).Split, 'nichts bliebe für den Rest');
end;

procedure TAtlasTestFailedFirstTests.SplitsIntoFailedAndRest;
var
  mPlan: TAtlasTestFailedFirstPlan;
  mFailed: TArray<string>;
begin
  mFailed := Names(['Kunden.Tests.TKundenTests.Speichert', 'Rechnung.Tests.TRechnungTests.Steuer']);
  mPlan := TAtlasTestFailedFirst.Plan(True, mFailed, TAtlasTestFailedFirst.cMinTotalMs, TProj.Small);
  Assert.IsTrue(mPlan.Split);
  Assert.AreEqual('Kunden.Tests.TKundenTests.Speichert,Rechnung.Tests.TRechnungTests.Steuer',
    string.Join(',', mPlan.First));
  // Der Rest trifft jeden anderen Test und keinen der roten.
  Assert.AreEqual('', TProj.RestMismatches(TProj.Small, mPlan.Rest, mFailed, []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestFailedFirstTests.FirstKeepsOnlyKnownNames;
var
  mPlan: TAtlasTestFailedFirstPlan;
begin
  mPlan := TAtlasTestFailedFirst.Plan(True, Names(['Zahlung.Tests.TZahlungTests.Bucht', 'Alt.Tests.TAlt.Weg']),
    TAtlasTestFailedFirst.cMinTotalMs, TProj.Small);
  Assert.IsTrue(mPlan.Split);
  Assert.AreEqual('Zahlung.Tests.TZahlungTests.Bucht', string.Join(',', mPlan.First));
  Assert.AreEqual('', TProj.RestMismatches(TProj.Small, mPlan.Rest, ['Zahlung.Tests.TZahlungTests.Bucht'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestFailedFirstTests.RestExcludesOnlyFailedCase;
var
  mUnits: TArray<TDUnitXUnit>;
  mPlan: TAtlasTestFailedFirstPlan;
begin
  mUnits := [TProj.NewUnit('Zins.Tests', [TProj.WithCases(TProj.Fixture('TZinsTests', ['Rechnet', 'Rundet']),
    'Rechnet', ['Fall1', 'Fall2', 'Fall3'])])];
  mPlan := TAtlasTestFailedFirst.Plan(True, Names(['Zins.Tests.TZinsTests.Rechnet.Fall2']),
    TAtlasTestFailedFirst.cMinTotalMs, mUnits);
  Assert.IsTrue(mPlan.Split);
  Assert.AreEqual('', TProj.RestMismatches(mUnits, mPlan.Rest, ['Zins.Tests.TZinsTests.Rechnet.Fall2'], []),
    'Abweichungen von der Erwartung');
end;

procedure TAtlasTestFailedFirstTests.NoSplitWhenFirstListIsTooLongForCommandLine;
var
  mUnits: TArray<TDUnitXUnit>;
  mMethods, mFailed: TArray<string>;
  mIndex: Integer;
begin
  // Passt --run nicht in die Befehlszeile, liefe der erste Lauf alle Tests (TDUnitXCommandLine.Arguments).
  mMethods := nil;
  mFailed := nil;
  for mIndex := 1 to 1200 do
  begin
    mMethods := mMethods + ['Methode_mit_einem_recht_langen_Namen_' + IntToStr(mIndex)];
    mFailed := mFailed + ['Lang.Tests.TLangTests.Methode_mit_einem_recht_langen_Namen_' + IntToStr(mIndex)];
  end;
  mUnits := [TProj.NewUnit('Lang.Tests', [TProj.Fixture('TLangTests', mMethods)]),
    TProj.NewUnit('Kurz.Tests', [TProj.Fixture('TKurzTests', ['Ein'])])];
  Assert.IsTrue(Length(string.Join(',', mFailed)) > TDUnitXCommandLine.cMaxRunLength, 'Voraussetzung des Tests');
  Assert.IsFalse(TAtlasTestFailedFirst.Plan(True, mFailed, TAtlasTestFailedFirst.cMinTotalMs, mUnits).Split);
end;

procedure TAtlasTestFailedFirstTests.CombineAddsDurationsAndKeepsAllResults;
var
  mCombined: TTestRunResult;
begin
  mCombined := TAtlasTestFailedFirst.Combine(Run(1500, ['A.T1', 'A.T2'], TTestOutcome.Passed),
    Run(40000, ['A.T3', 'A.T4', 'A.T5'], TTestOutcome.Failed));
  Assert.IsTrue(mCombined.Valid);
  Assert.AreEqual(Int64(41500), mCombined.DurationMs);
  Assert.AreEqual(5, Integer(Length(mCombined.Cases)));
  Assert.AreEqual(2, mCombined.Count(TTestOutcome.Passed));
  Assert.AreEqual(3, mCombined.Count(TTestOutcome.Failed));
end;

procedure TAtlasTestFailedFirstTests.CombineIsInvalidWhenOneRunIsInvalid;
var
  mInvalid: TTestRunResult;
begin
  mInvalid := Default(TTestRunResult);
  Assert.IsFalse(TAtlasTestFailedFirst.Combine(Run(1, ['A.T1'], TTestOutcome.Passed), mInvalid).Valid);
  Assert.IsFalse(TAtlasTestFailedFirst.Combine(mInvalid, Run(1, ['A.T1'], TTestOutcome.Passed)).Valid);
end;

function FailureOf(const AName: string): TAtlasTestFailure;
begin
  Result := Default(TAtlasTestFailure);
  Result.Test.FullName := AName;
  Result.Test.Outcome := TTestOutcome.Failed;
  Result.Line := -1;
end;

procedure TAtlasTestSplitTests.Setup;
begin
  FSplit := TAtlasTestSplit.Create;
end;

procedure TAtlasTestSplitTests.TearDown;
begin
  FreeAndNil(FSplit);
end;

procedure TAtlasTestSplitTests.StartsOff;
begin
  Assert.AreEqual(Ord(TAtlasTestSplitStage.Off), Ord(FSplit.Stage));
  Assert.AreEqual(0, Integer(Length(FSplit.RestNames)));
end;

procedure TAtlasTestSplitTests.StartBeginsFirstRunAndKeepsRest;
begin
  FSplit.Start(Names(['Kunden', 'Rechnung']));
  Assert.AreEqual(Ord(TAtlasTestSplitStage.First), Ord(FSplit.Stage));
  Assert.AreEqual(2, Integer(Length(FSplit.RestNames)));
  Assert.AreEqual('Rechnung', FSplit.RestNames[1]);
end;

procedure TAtlasTestSplitTests.FirstDoneMovesToRest;
begin
  FSplit.Start(Names(['Kunden']));
  FSplit.FirstDone(Run(1500, ['A.T1'], TTestOutcome.Failed), [FailureOf('A.T1')]);
  Assert.AreEqual(Ord(TAtlasTestSplitStage.Rest), Ord(FSplit.Stage));
  Assert.AreEqual('Kunden', FSplit.RestNames[0], 'der Rest bleibt bekannt');
end;

procedure TAtlasTestSplitTests.FinishEndsTheSplit;
begin
  FSplit.Start(Names(['Kunden']));
  FSplit.FirstDone(Run(1500, ['A.T1'], TTestOutcome.Failed), nil);
  FSplit.Finish;
  Assert.AreEqual(Ord(TAtlasTestSplitStage.Off), Ord(FSplit.Stage));
  Assert.AreEqual(0, Integer(Length(FSplit.RestNames)));
  Assert.AreEqual(0, Integer(Length(FSplit.Whole(Run(10, [], TTestOutcome.Passed)).Cases)), 'der erste Lauf ist vergessen');
end;

procedure TAtlasTestSplitTests.WholeIsRunItselfOutsideRest;
var
  mWhole: TTestRunResult;
begin
  mWhole := FSplit.Whole(Run(900, ['A.T1', 'A.T2'], TTestOutcome.Passed));
  Assert.AreEqual(Int64(900), mWhole.DurationMs);
  Assert.AreEqual(2, Integer(Length(mWhole.Cases)));
  FSplit.Start(Names(['Kunden']));
  Assert.AreEqual(Int64(900), FSplit.Whole(Run(900, ['A.T1'], TTestOutcome.Passed)).DurationMs, 'im ersten Teil');
end;

procedure TAtlasTestSplitTests.WholeCombinesFirstRunInRest;
var
  mWhole: TTestRunResult;
begin
  FSplit.Start(Names(['Kunden']));
  FSplit.FirstDone(Run(1500, ['A.T1'], TTestOutcome.Failed), nil);
  mWhole := FSplit.Whole(Run(40000, ['A.T2', 'A.T3'], TTestOutcome.Passed));
  Assert.AreEqual(Int64(41500), mWhole.DurationMs);
  Assert.AreEqual(3, Integer(Length(mWhole.Cases)));
  Assert.AreEqual(1, mWhole.Count(TTestOutcome.Failed));
end;

procedure TAtlasTestSplitTests.WholeFailuresAddFirstFailuresInRest;
var
  mFailures: TArray<TAtlasTestFailure>;
begin
  FSplit.Start(Names(['Kunden']));
  FSplit.FirstDone(Run(1500, ['A.T1'], TTestOutcome.Failed), [FailureOf('A.T1')]);
  mFailures := FSplit.WholeFailures([FailureOf('A.T9')]);
  Assert.AreEqual(2, Integer(Length(mFailures)));
  Assert.AreEqual('A.T1', mFailures[0].Test.FullName, 'die des ersten Laufs zuerst');
  Assert.AreEqual('A.T9', mFailures[1].Test.FullName);
end;

procedure TAtlasTestSplitTests.WholeFailuresAreOwnOutsideRest;
var
  mFailures: TArray<TAtlasTestFailure>;
begin
  mFailures := FSplit.WholeFailures([FailureOf('A.T9')]);
  Assert.AreEqual(1, Integer(Length(mFailures)));
  FSplit.Start(Names(['Kunden']));
  Assert.AreEqual(1, Integer(Length(FSplit.WholeFailures([FailureOf('A.T9')]))), 'im ersten Teil');
end;

procedure TAtlasTestSplitTests.RunWithoutFilterIsWholeRun;
begin
  Assert.IsTrue(FSplit.IsWholeRun(nil, True));
end;

procedure TAtlasTestSplitTests.RunWithFilterIsNoWholeRun;
begin
  Assert.IsFalse(FSplit.IsWholeRun(Names(['Kunden.Tests.TKundenTests.Laedt']), True));
end;

procedure TAtlasTestSplitTests.FirstPartIsNoWholeRun;
begin
  FSplit.Start(Names(['Kunden']));
  Assert.IsFalse(FSplit.IsWholeRun(Names(['Kunden.Tests.TKundenTests.Laedt']), True));
  Assert.IsFalse(FSplit.IsWholeRun(nil, True), 'auch ohne Filter, solange nur der erste Teil lief');
end;

procedure TAtlasTestSplitTests.RestIsWholeRunAlthoughFiltered;
begin
  FSplit.Start(Names(['Kunden']));
  FSplit.FirstDone(Run(1500, ['A.T1'], TTestOutcome.Failed), nil);
  Assert.IsTrue(FSplit.IsWholeRun(Names(['Kunden']), True), 'der Rest vollendet den ganzen Lauf');
end;

procedure TAtlasTestSplitTests.UnreportedRunIsNoWholeRun;
begin
  Assert.IsFalse(FSplit.IsWholeRun(nil, False), 'Hänger, Abbruch oder kein Bericht');
  FSplit.Start(Names(['Kunden']));
  FSplit.FirstDone(Run(1500, ['A.T1'], TTestOutcome.Failed), nil);
  Assert.IsFalse(FSplit.IsWholeRun(Names(['Kunden']), False));
end;

procedure TAtlasTestSplitTests.CancelIsOnlyForTheRest;
begin
  FSplit.Cancel;
  Assert.IsFalse(FSplit.Cancelled, 'ohne Aufteilung gibt es nichts abzubrechen');
  FSplit.Start(Names(['Kunden']));
  FSplit.Cancel;
  Assert.IsFalse(FSplit.Cancelled, 'der erste Teil ist kurz und läuft zu Ende');
  FSplit.FirstDone(Run(1500, ['A.T1'], TTestOutcome.Failed), nil);
  FSplit.Cancel;
  Assert.IsTrue(FSplit.Cancelled);
end;

procedure TAtlasTestSplitTests.FinishTakesCancelBack;
begin
  FSplit.Start(Names(['Kunden']));
  FSplit.FirstDone(Run(1500, ['A.T1'], TTestOutcome.Failed), nil);
  FSplit.Cancel;
  FSplit.Finish;
  Assert.IsFalse(FSplit.Cancelled);
end;

end.
