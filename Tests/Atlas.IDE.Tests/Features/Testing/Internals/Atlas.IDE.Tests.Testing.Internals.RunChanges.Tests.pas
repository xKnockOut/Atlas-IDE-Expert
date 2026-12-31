unit Atlas.IDE.Tests.Testing.Internals.RunChanges.Tests;

// Tests des Vergleichs zum letzten Lauf (#2404) ohne IDE: neu rot, wieder grün, weiter rot, unverändert grün, geändert,
// neu hinzugekommen und wackelig; erster Lauf, Teillauf, übersprungene Tests und der Stand je Testprojekt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.Flaky;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestRunChangesTests = class
  private
    FHistory: TAtlasTestHistory;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstRunHasNothingToCompare;
    [Test]
    procedure GreenThenRedIsNewRed;
    [Test]
    procedure RedThenGreenIsFixed;
    [Test]
    procedure RedThenRedIsStillRed;
    [Test]
    procedure GreenThenGreenIsStillGreen;
    [Test]
    procedure ChangedBodyIsChangedNotNewRed;
    [Test]
    procedure TestWithoutHistoryIsAdded;
    [Test]
    procedure PartialRunComparesOnlyTestsOfTheRun;
    [Test]
    procedure SkippedTestIsNotCompared;
    [Test]
    procedure WobblingTestIsFlakyNotFixed;
    [Test]
    procedure BeforeIsTheLastRunNotTheFirst;
    [Test]
    procedure BookKeepsLatestChangePerTest;
    [Test]
    procedure BookFindsEntryOfTest;
    [Test]
    procedure BookClearForgetsEverything;
    [Test]
    procedure ForUnitListsEntriesOfItsTestsOnly;
    [Test]
    procedure ForUnitOfOtherUnitIsEmpty;
    [Test]
    procedure LineFillsTimeIntoTextOfChange;
    [Test]
    procedure LineIsEmptyWithoutText;
    [Test]
    procedure TimeTextShowsOnlyTimeOnSameDay;
    [Test]
    procedure TimeTextAddsDateOnOtherDay;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Stale,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Internals.RunChanges;

const
  cBucht = 'konto.tests.tkontotests.bucht';
  cStorniert = 'konto.tests.tkontotests.storniert';

function Lines: TArray<string>;
begin
  Result := TArray<string>.Create(
    'unit Konto.Tests;',
    'interface',
    'type',
    '  [TestFixture]',
    '  TKontoTests = class',
    '  public',
    '    [Test]',
    '    procedure Bucht;',
    '    [Test]',
    '    procedure Storniert;',
    '  end;',
    'implementation',
    'procedure TKontoTests.Bucht;',
    'begin',
    '  Assert.AreEqual(5, Konto.Saldo);',
    'end;',
    'procedure TKontoTests.Storniert;',
    'begin',
    '  Assert.AreEqual(0, Konto.Saldo);',
    'end;',
    'end.');
end;

function BodyOfTest(AIndex: Integer): string;
var
  mText: TArray<string>;
begin
  mText := Lines;
  Result := TAtlasTestStamps.BodyOf(TDUnitXSource.Scan(mText), mText, 0, AIndex);
end;

/// <summary>Zeitpunkt eines Laufs AMinute Minuten nach 11:00 UTC.</summary>
function AtMinute(AMinute: Integer): TDateTime;
begin
  Result := IncMinute(EncodeDate(2026, 12, 9) + EncodeTime(11, 0, 0, 0), AMinute);
end;

function SameTime(AValue: TDateTime; AMinute: Integer): Boolean;
begin
  Result := Abs(AValue - AtMinute(AMinute)) < 1 / SecsPerDay;
end;

function Mark(AMinute: Integer; APassed: Boolean; const ABody: string): TAtlasTestRunMark;
begin
  Result := Default(TAtlasTestRunMark);
  Result.AtUtc := AtMinute(AMinute);
  Result.Passed := APassed;
  Result.Body := ABody;
end;

/// <summary>Fall des Tests AMethod mit dem Ergebnis AOutcome.</summary>
function CaseOf(const AMethod: string; AOutcome: TTestOutcome): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := 'Konto.Tests';
  Result.Fixture := 'TKontoTests';
  Result.Method := AMethod;
  Result.FullName := 'Konto.Tests.TKontoTests.' + AMethod;
  Result.Outcome := AOutcome;
end;

function Compare(AHistory: TAtlasTestHistory; const ACases: TArray<TTestCaseResult>): TArray<TAtlasTestChangeEntry>;
var
  mText: TArray<string>;
begin
  mText := Lines;
  Result := TAtlasTestRunChanges.Compare(AHistory, TDUnitXSource.Scan(mText), mText, ACases);
end;

function Only(const AEntries: TArray<TAtlasTestChangeEntry>; const AKey: string): TAtlasTestChangeEntry;
var
  mEntry: TAtlasTestChangeEntry;
begin
  Result := Default(TAtlasTestChangeEntry);
  Result.Change := TAtlasTestChange.Added;
  Result.Key := '<fehlt>';
  for mEntry in AEntries do
  begin
    if mEntry.Key = AKey then
    begin
      Result := mEntry;
    end;
  end;
end;

procedure TAtlasTestRunChangesTests.Setup;
begin
  FHistory := TAtlasTestHistory.Create;
end;

procedure TAtlasTestRunChangesTests.TearDown;
begin
  FHistory.Free;
end;

procedure TAtlasTestRunChangesTests.FirstRunHasNothingToCompare;
begin
  Assert.AreEqual(0, Integer(Length(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Passed),
    CaseOf('Storniert', TTestOutcome.Failed)]))), 'ohne Verlauf gibt es nichts zu vergleichen');
end;

procedure TAtlasTestRunChangesTests.GreenThenRedIsNewRed;
var
  mEntry: TAtlasTestChangeEntry;
begin
  FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
  mEntry := Only(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Failed)]), cBucht);
  Assert.IsTrue(mEntry.Change = TAtlasTestChange.NewRed, 'neu rot');
  Assert.IsFalse(mEntry.Passed, 'jetzt rot');
  Assert.IsTrue(mEntry.BeforePassed, 'vorher grün');
  Assert.IsTrue(SameTime(mEntry.BeforeUtc, 0), 'war grün um 11:00');
end;

procedure TAtlasTestRunChangesTests.RedThenGreenIsFixed;
begin
  FHistory.Add(cBucht, Mark(0, False, BodyOfTest(0)));
  Assert.IsTrue(Only(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Passed)]), cBucht).Change =
    TAtlasTestChange.Fixed, 'wieder grün');
end;

procedure TAtlasTestRunChangesTests.RedThenRedIsStillRed;
begin
  FHistory.Add(cBucht, Mark(0, False, BodyOfTest(0)));
  Assert.IsTrue(Only(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Failed)]), cBucht).Change =
    TAtlasTestChange.StillRed, 'weiter rot');
end;

procedure TAtlasTestRunChangesTests.GreenThenGreenIsStillGreen;
begin
  FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
  Assert.IsTrue(Only(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Passed)]), cBucht).Change =
    TAtlasTestChange.StillGreen, 'unverändert grün');
end;

procedure TAtlasTestRunChangesTests.ChangedBodyIsChangedNotNewRed;
begin
  FHistory.Add(cBucht, Mark(0, True, 'alte-pruefsumme'));
  Assert.IsTrue(Only(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Failed)]), cBucht).Change =
    TAtlasTestChange.Changed, 'ein geänderter Rumpf heißt geändert, nicht neu rot');
end;

procedure TAtlasTestRunChangesTests.TestWithoutHistoryIsAdded;
var
  mEntry: TAtlasTestChangeEntry;
begin
  FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
  mEntry := Only(Compare(FHistory, [CaseOf('Storniert', TTestOutcome.Failed)]), cStorniert);
  Assert.IsTrue(mEntry.Change = TAtlasTestChange.Added, 'neu hinzugekommen');
  Assert.IsTrue(mEntry.BeforeUtc = 0, 'kein Lauf davor');
end;

procedure TAtlasTestRunChangesTests.PartialRunComparesOnlyTestsOfTheRun;
var
  mEntries: TArray<TAtlasTestChangeEntry>;
begin
  FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
  FHistory.Add(cStorniert, Mark(0, True, BodyOfTest(1)));
  mEntries := Compare(FHistory, [CaseOf('Storniert', TTestOutcome.Passed)]);
  Assert.AreEqual(1, Integer(Length(mEntries)), 'nur der Test des Teillaufs');
  Assert.AreEqual(cStorniert, mEntries[0].Key);
end;

procedure TAtlasTestRunChangesTests.SkippedTestIsNotCompared;
begin
  FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
  Assert.AreEqual(0, Integer(Length(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Skipped)]))),
    'übersprungen zählt nicht');
end;

procedure TAtlasTestRunChangesTests.WobblingTestIsFlakyNotFixed;
begin
  // grün, rot und jetzt wieder grün mit demselben Rumpf: wackelt, also weder „neu rot“ noch „wieder grün“.
  FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
  FHistory.Add(cBucht, Mark(5, False, BodyOfTest(0)));
  Assert.IsTrue(Only(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Passed)]), cBucht).Change =
    TAtlasTestChange.Flaky, 'wackelig hat Vorrang');
end;

procedure TAtlasTestRunChangesTests.BeforeIsTheLastRunNotTheFirst;
var
  mEntry: TAtlasTestChangeEntry;
begin
  FHistory.Add(cBucht, Mark(0, False, BodyOfTest(0)));
  FHistory.Add(cBucht, Mark(7, False, BodyOfTest(0)));
  mEntry := Only(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Failed)]), cBucht);
  Assert.IsTrue(SameTime(mEntry.BeforeUtc, 7), 'der letzte Lauf davor');
end;

procedure TAtlasTestRunChangesTests.BookKeepsLatestChangePerTest;
var
  mBook: TAtlasTestChangeBook;
  mEntry: TAtlasTestChangeEntry;
begin
  mBook := TAtlasTestChangeBook.Create;
  try
    mEntry := Default(TAtlasTestChangeEntry);
    mEntry.Key := cBucht;
    mEntry.Change := TAtlasTestChange.NewRed;
    mBook.Apply([mEntry]);
    mEntry.Change := TAtlasTestChange.StillRed;
    mBook.Apply([mEntry]);
    Assert.AreEqual(1, Integer(mBook.Count), 'ein Eintrag je Test');
    Assert.IsTrue(mBook.Find(cBucht, mEntry) and (mEntry.Change = TAtlasTestChange.StillRed), 'der neueste gilt');
  finally
    mBook.Free;
  end;
end;

procedure TAtlasTestRunChangesTests.BookFindsEntryOfTest;
var
  mBook: TAtlasTestChangeBook;
  mEntry: TAtlasTestChangeEntry;
begin
  mBook := TAtlasTestChangeBook.Create;
  try
    Assert.IsFalse(mBook.Find(cBucht, mEntry), 'leer: nichts');
    FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
    mBook.Apply(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Failed)]));
    Assert.IsTrue(mBook.Find(cBucht, mEntry), 'gefunden');
    Assert.IsFalse(mBook.Find(cStorniert, mEntry), 'anderer Test: nichts');
  finally
    mBook.Free;
  end;
end;

procedure TAtlasTestRunChangesTests.BookClearForgetsEverything;
var
  mBook: TAtlasTestChangeBook;
begin
  mBook := TAtlasTestChangeBook.Create;
  try
    FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
    mBook.Apply(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Failed)]));
    mBook.Clear;
    Assert.AreEqual(0, Integer(mBook.Count));
  finally
    mBook.Free;
  end;
end;

procedure TAtlasTestRunChangesTests.ForUnitListsEntriesOfItsTestsOnly;
var
  mBook: TAtlasTestChangeBook;
  mEntries: TArray<TAtlasTestChangeEntry>;
  mOther: TAtlasTestChangeEntry;
begin
  mBook := TAtlasTestChangeBook.Create;
  try
    FHistory.Add(cBucht, Mark(0, True, BodyOfTest(0)));
    FHistory.Add(cStorniert, Mark(0, True, BodyOfTest(1)));
    mBook.Apply(Compare(FHistory, [CaseOf('Bucht', TTestOutcome.Failed), CaseOf('Storniert', TTestOutcome.Passed)]));
    mOther := Default(TAtlasTestChangeEntry);
    mOther.Key := 'andere.unit.tfixture.test';
    mBook.Apply([mOther]);
    mEntries := mBook.ForUnit(TDUnitXSource.Scan(Lines));
    Assert.AreEqual(2, Integer(Length(mEntries)), 'beide Tests der Unit, nicht der fremde Eintrag');
    Assert.AreEqual(cBucht, mEntries[0].Key, 'in der Reihenfolge der Unit');
    Assert.IsTrue(mEntries[0].Change = TAtlasTestChange.NewRed);
    Assert.IsTrue(mEntries[1].Change = TAtlasTestChange.StillGreen);
  finally
    mBook.Free;
  end;
end;

procedure TAtlasTestRunChangesTests.ForUnitOfOtherUnitIsEmpty;
var
  mBook: TAtlasTestChangeBook;
  mOther: TAtlasTestChangeEntry;
begin
  mBook := TAtlasTestChangeBook.Create;
  try
    mOther := Default(TAtlasTestChangeEntry);
    mOther.Key := 'andere.unit.tfixture.test';
    mBook.Apply([mOther]);
    Assert.AreEqual(0, Integer(Length(mBook.ForUnit(TDUnitXSource.Scan(Lines)))));
  finally
    mBook.Free;
  end;
end;

procedure TAtlasTestRunChangesTests.LineFillsTimeIntoTextOfChange;
var
  mEntry: TAtlasTestChangeEntry;
  mTexts: TAtlasTestChangeTexts;
begin
  mEntry := Default(TAtlasTestChangeEntry);
  mEntry.Change := TAtlasTestChange.NewRed;
  mTexts := Default(TAtlasTestChangeTexts);
  mTexts[TAtlasTestChange.NewRed] := 'Neu rot, war grün um %s';
  Assert.AreEqual('Neu rot, war grün um 11:02', TAtlasTestRunChanges.Line(mEntry, '11:02', mTexts));
end;

procedure TAtlasTestRunChangesTests.LineIsEmptyWithoutText;
var
  mEntry: TAtlasTestChangeEntry;
  mTexts: TAtlasTestChangeTexts;
begin
  mEntry := Default(TAtlasTestChangeEntry);
  mEntry.Change := TAtlasTestChange.Fixed;
  mTexts := Default(TAtlasTestChangeTexts);
  mTexts[TAtlasTestChange.NewRed] := 'Neu rot';
  Assert.AreEqual('', TAtlasTestRunChanges.Line(mEntry, '11:02', mTexts));
end;

procedure TAtlasTestRunChangesTests.TimeTextShowsOnlyTimeOnSameDay;
var
  mNow: TDateTime;
begin
  mNow := EncodeDate(2026, 12, 9) + EncodeTime(14, 30, 0, 0);
  Assert.AreEqual('11:02', TAtlasTestRunChanges.TimeText(EncodeDate(2026, 12, 9) + EncodeTime(11, 2, 0, 0), mNow));
end;

procedure TAtlasTestRunChangesTests.TimeTextAddsDateOnOtherDay;
var
  mText: string;
begin
  mText := TAtlasTestRunChanges.TimeText(EncodeDate(2026, 12, 8) + EncodeTime(17, 45, 0, 0),
    EncodeDate(2026, 12, 9) + EncodeTime(9, 0, 0, 0));
  Assert.AreEqual('08.12. 17:45', mText);
end;

end.
