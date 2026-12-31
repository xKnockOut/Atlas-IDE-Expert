unit Atlas.IDE.Tests.Testing.Internals.Hang.Tests;

// Tests der Zeitgrenze je Test (#2397): Was läuft laut Seitendatei des Loggers (Test, Setup der Fixture, nur die
// Fixture), die Wache mit Grenze je Test und der Teilbericht aus den beendeten Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestHangTests = class
  public
    [Test]
    procedure NothingRunsWithoutLogger;
    [Test]
    procedure NothingRunsBetweenTests;
    [Test]
    procedure TestWithoutEndIsRunning;
    [Test]
    procedure TestNamesInnermostFixture;
    [Test]
    procedure OpenSetupOfFixtureIsRunning;
    [Test]
    procedure OpenTearDownOfFixtureOfFormat3IsRunning;
    [Test]
    procedure OnlyStartedFixtureIsRunning;
    [Test]
    procedure ClosedFixtureIsNotRunning;
    [Test]
    procedure PartialLineIsIgnored;
    [Test]
    procedure WatchStaysQuietBeforeLimit;
    [Test]
    procedure WatchReportsTestAfterLimit;
    [Test]
    procedure WatchRestartsWithNextTest;
    [Test]
    procedure WatchRestartsForSameNameStartedAgain;
    [Test]
    procedure WatchIsOffWithoutLimit;
    [Test]
    procedure WatchNamesFixtureWhenSetupHangs;
    [Test]
    procedure WatchResetsAfterTestEnded;
    [Test]
    procedure PartialListsFinishedTestsWithOutcome;
    [Test]
    procedure PartialLeavesOutRunningTest;
    [Test]
    procedure PartialSplitsCaseFromMethod;
    [Test]
    procedure PartialWithoutResultsCountsFinished;
    [Test]
    procedure PartialKeepsMessageAndStack;
    [Test]
    procedure PartialTakesDurationFromMarks;
    [Test]
    procedure HungTakesSecondsRounded;
    [Test]
    procedure HungAddedReplacesSameName;
    [Test]
    procedure HungAddedKeepsOthers;
    [Test]
    procedure HungTestStaysWithoutResult;
    [Test]
    procedure HungTestEndsWithResult;
    [Test]
    procedure HungCaseEndsWithOwnResultOnly;
    [Test]
    procedure HungFixtureEndsWithResultOfItsTests;
    /// <summary>Ein Bericht ohne Unit nennt nur die Methode: Auch dann hat der Test ein Ergebnis.</summary>
    [Test]
    procedure ResultWithoutUnitEndsHang;
    /// <summary>Lief die Methode ganz, gibt es den hängenden Fall nicht mehr (umbenannt).</summary>
    [Test]
    procedure RenamedHungCaseEndsWithWholeMethod;
    [Test]
    procedure HungRunCountsAsWrongEvenWithoutFailures;
    [Test]
    procedure SideTextKeepsCompleteLinesOnly;
    [Test]
    procedure SideTextSurvivesHalfWrittenCharacter;
    [Test]
    procedure SideTextOfEmptyFileIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Hang;

const
  cTab = #9;
  cFixture = 'Kunden.Tests.TKundenTests';
  cFirst = 'Kunden.Tests.TKundenTests.Laedt';
  cSecond = 'Kunden.Tests.TKundenTests.Speichert';
  cSecondS = 1000;

function Line(AMs: Integer; const AKind, AText: string): string;
begin
  Result := IntToStr(AMs) + cTab + AKind + cTab + AText + #10;
end;

function Head(const AFormat: string): string;
begin
  Result := Line(0, 'A', AFormat);
end;

procedure TAtlasTestHangTests.NothingRunsWithoutLogger;
begin
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.None, TAtlasTestHangs.Running('').Kind, 'leer');
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.None, TAtlasTestHangs.Running('irgendein Text').Kind,
    'ohne Zeilen des Loggers');
end;

procedure TAtlasTestHangTests.NothingRunsBetweenTests;
var
  mSide: string;
begin
  mSide := Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst) + Line(30, 'T-', '');
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.None, TAtlasTestHangs.Running(mSide).Kind);
end;

procedure TAtlasTestHangTests.TestWithoutEndIsRunning;
var
  mRunning: TAtlasTestRunning;
begin
  mRunning := TAtlasTestHangs.Running(Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst) +
    Line(30, 'T-', '') + Line(31, 'T+', cSecond));
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.Test, mRunning.Kind);
  Assert.AreEqual(cSecond, mRunning.Name);
  Assert.AreEqual(cFixture, mRunning.Fixture);
  Assert.AreEqual<Int64>(31, mRunning.StartedMs, 'Zeit der Marke');
end;

procedure TAtlasTestHangTests.TestNamesInnermostFixture;
var
  mRunning: TAtlasTestRunning;
begin
  mRunning := TAtlasTestHangs.Running(Head('2') + Line(1, 'F+', 'Outer') + Line(2, 'F+', 'Outer.Inner') +
    Line(3, 'T+', 'Outer.Inner.Test') + Line(4, 'T-', '') + Line(5, 'F-', '') + Line(6, 'T+', 'Outer.Other'));
  Assert.AreEqual('Outer', mRunning.Fixture, 'die innere Fixture ist geschlossen');
end;

procedure TAtlasTestHangTests.OpenSetupOfFixtureIsRunning;
var
  mRunning: TAtlasTestRunning;
begin
  mRunning := TAtlasTestHangs.Running(Head('2') + Line(1, 'F+', cFixture) + Line(2, 'S+', ''));
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.FixtureSetup, mRunning.Kind);
  Assert.AreEqual(cFixture, mRunning.Name, 'die Fixture, nicht ein Test');
  Assert.AreEqual<Int64>(2, mRunning.StartedMs);
end;

procedure TAtlasTestHangTests.OpenTearDownOfFixtureOfFormat3IsRunning;
var
  mRunning: TAtlasTestRunning;
begin
  // Ab Format 3 hat TearDownFixture eigene Marken (G): Ein Hänger dort ist wie einer im Setup der Fixture.
  mRunning := TAtlasTestHangs.Running(Head('3') + Line(1, 'F+', cFixture) + Line(2, 'S+', '') + Line(3, 'S-', '') +
    Line(4, 'T+', cFirst) + Line(5, 'T-', '') + Line(6, 'G+', ''));
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.FixtureSetup, mRunning.Kind);
  Assert.AreEqual(cFixture, mRunning.Name);
  Assert.AreEqual<Int64>(6, mRunning.StartedMs);
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.None,
    TAtlasTestHangs.Running(Head('3') + Line(1, 'F+', cFixture) + Line(2, 'G+', '') + Line(3, 'G-', '') +
    Line(4, 'F-', '')).Kind, 'ein beendetes TearDown hängt nicht');
end;

procedure TAtlasTestHangTests.OnlyStartedFixtureIsRunning;
var
  mRunning: TAtlasTestRunning;
begin
  mRunning := TAtlasTestHangs.Running(Head('2') + Line(1, 'F+', cFixture));
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.Fixture, mRunning.Kind);
  Assert.AreEqual(cFixture, mRunning.Name);
end;

procedure TAtlasTestHangTests.ClosedFixtureIsNotRunning;
begin
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.None,
    TAtlasTestHangs.Running(Head('2') + Line(1, 'F+', cFixture) + Line(2, 'S+', '') + Line(3, 'S-', '') +
    Line(4, 'F-', '')).Kind);
end;

procedure TAtlasTestHangTests.PartialLineIsIgnored;
var
  mRunning: TAtlasTestRunning;
begin
  // Der Logger schreibt Zeile für Zeile; die letzte kann beim Lesen halb sein.
  mRunning := TAtlasTestHangs.Running(Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst) +
    '30' + cTab + 'T');
  Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.Test, mRunning.Kind);
  Assert.AreEqual(cFirst, mRunning.Name);
end;

procedure TAtlasTestHangTests.WatchStaysQuietBeforeLimit;
var
  mWatch: TAtlasTestWatch;
  mSide: string;
begin
  mSide := Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst);
  mWatch := TAtlasTestWatch.Create(60 * cSecondS);
  try
    Assert.IsFalse(mWatch.Update(mSide, 0), 'gerade gesehen');
    Assert.IsFalse(mWatch.Update(mSide, 59 * cSecondS + 999), 'knapp unter der Grenze');
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTestHangTests.WatchReportsTestAfterLimit;
var
  mWatch: TAtlasTestWatch;
  mSide: string;
begin
  mSide := Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst);
  mWatch := TAtlasTestWatch.Create(60 * cSecondS);
  try
    mWatch.Update(mSide, 100);
    Assert.IsTrue(mWatch.Update(mSide, 100 + 60 * cSecondS), 'Grenze erreicht');
    Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.Test, mWatch.Hung.Kind);
    Assert.AreEqual(cFirst, mWatch.Hung.Name);
    Assert.AreEqual<Int64>(60 * cSecondS, mWatch.ElapsedMs);
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTestHangTests.WatchRestartsWithNextTest;
var
  mWatch: TAtlasTestWatch;
  mFirst, mSecond: string;
begin
  mFirst := Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst);
  mSecond := mFirst + Line(40, 'T-', '') + Line(41, 'T+', cSecond);
  mWatch := TAtlasTestWatch.Create(60 * cSecondS);
  try
    mWatch.Update(mFirst, 0);
    Assert.IsFalse(mWatch.Update(mSecond, 50 * cSecondS), 'der zweite Test beginnt jetzt');
    Assert.IsFalse(mWatch.Update(mSecond, 100 * cSecondS), 'erst 50 s beim zweiten Test');
    Assert.IsTrue(mWatch.Update(mSecond, 110 * cSecondS), '60 s beim zweiten Test');
    Assert.AreEqual(cSecond, mWatch.Hung.Name);
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTestHangTests.WatchRestartsForSameNameStartedAgain;
var
  mWatch: TAtlasTestWatch;
  mFirst, mAgain: string;
begin
  mFirst := Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst);
  mAgain := mFirst + Line(40, 'T-', '') + Line(41, 'T+', cFirst);
  mWatch := TAtlasTestWatch.Create(60 * cSecondS);
  try
    mWatch.Update(mFirst, 0);
    // Zwischen zwei Abfragen lief derselbe Test noch einmal (Wiederholung): die Marke hat eine neue Zeit.
    Assert.IsFalse(mWatch.Update(mAgain, 59 * cSecondS));
    Assert.IsFalse(mWatch.Update(mAgain, 61 * cSecondS), 'neu begonnen bei 59 s');
    Assert.IsTrue(mWatch.Update(mAgain, 119 * cSecondS));
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTestHangTests.WatchIsOffWithoutLimit;
var
  mWatch: TAtlasTestWatch;
  mSide: string;
begin
  mSide := Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst);
  mWatch := TAtlasTestWatch.Create(0);
  try
    mWatch.Update(mSide, 0);
    Assert.IsFalse(mWatch.Update(mSide, 100000 * cSecondS), '0 = aus');
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTestHangTests.WatchNamesFixtureWhenSetupHangs;
var
  mWatch: TAtlasTestWatch;
  mSide: string;
begin
  mSide := Head('2') + Line(1, 'F+', cFixture) + Line(2, 'S+', '');
  mWatch := TAtlasTestWatch.Create(10 * cSecondS);
  try
    mWatch.Update(mSide, 0);
    Assert.IsTrue(mWatch.Update(mSide, 10 * cSecondS));
    Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.FixtureSetup, mWatch.Hung.Kind);
    Assert.AreEqual(cFixture, mWatch.Hung.Name);
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTestHangTests.WatchResetsAfterTestEnded;
var
  mWatch: TAtlasTestWatch;
  mRunning, mBetween: string;
begin
  mRunning := Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst);
  mBetween := mRunning + Line(5, 'T-', '');
  mWatch := TAtlasTestWatch.Create(10 * cSecondS);
  try
    mWatch.Update(mRunning, 0);
    Assert.IsFalse(mWatch.Update(mBetween, 20 * cSecondS), 'der Test ist beendet, nichts läuft');
    Assert.AreEqual<TAtlasTestRunningKind>(TAtlasTestRunningKind.None, mWatch.Hung.Kind);
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTestHangTests.PartialListsFinishedTestsWithOutcome;
var
  mPartial: TAtlasTestPartial;
begin
  mPartial := TAtlasTestHangs.Partial(Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst) +
    Line(10, 'R', 'P') + Line(12, 'T-', '') + Line(13, 'T+', cSecond) + Line(20, 'R', 'F') +
    Line(21, 'RM', 'Expected 3 but got 4') + Line(22, 'T-', ''));
  Assert.IsTrue(mPartial.HasResults);
  Assert.IsTrue(mPartial.Run.Valid);
  Assert.AreEqual(2, Integer(Length(mPartial.Run.Cases)));
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Passed, mPartial.Run.Cases[0].Outcome);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Failed, mPartial.Run.Cases[1].Outcome);
  Assert.AreEqual('Kunden.Tests', mPartial.Run.Cases[0].UnitName);
  Assert.AreEqual('TKundenTests', mPartial.Run.Cases[0].Fixture);
  Assert.AreEqual('Laedt', mPartial.Run.Cases[0].Method);
  Assert.AreEqual(2, mPartial.Finished);
end;

procedure TAtlasTestHangTests.PartialLeavesOutRunningTest;
var
  mPartial: TAtlasTestPartial;
begin
  mPartial := TAtlasTestHangs.Partial(Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst) +
    Line(10, 'R', 'P') + Line(12, 'T-', '') + Line(13, 'T+', cSecond));
  Assert.AreEqual(1, Integer(Length(mPartial.Run.Cases)), 'nur der beendete Test');
  Assert.AreEqual(1, mPartial.Finished);
end;

procedure TAtlasTestHangTests.PartialSplitsCaseFromMethod;
var
  mPartial: TAtlasTestPartial;
begin
  mPartial := TAtlasTestHangs.Partial(Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst + '.Fall1') +
    Line(10, 'R', 'P') + Line(12, 'T-', ''));
  Assert.AreEqual('Laedt', mPartial.Run.Cases[0].Method);
  Assert.AreEqual('Fall1', mPartial.Run.Cases[0].CaseName);
  Assert.AreEqual(cFirst + '.Fall1', mPartial.Run.Cases[0].FullName);
end;

procedure TAtlasTestHangTests.PartialWithoutResultsCountsFinished;
var
  mPartial: TAtlasTestPartial;
begin
  // Logger Format 1 (alte Vorlage): Die Namen der beendeten Tests stehen da, ihr Ergebnis nicht.
  mPartial := TAtlasTestHangs.Partial(Head('1') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst) +
    Line(12, 'T-', '') + Line(13, 'T+', cSecond));
  Assert.IsFalse(mPartial.HasResults);
  Assert.AreEqual(0, Integer(Length(mPartial.Run.Cases)));
  Assert.AreEqual(1, mPartial.Finished);
end;

procedure TAtlasTestHangTests.PartialKeepsMessageAndStack;
var
  mPartial: TAtlasTestPartial;
begin
  mPartial := TAtlasTestHangs.Partial(Head('2') + Line(1, 'F+', cFixture) + Line(2, 'T+', cFirst) +
    Line(10, 'R', 'E') + Line(10, 'RM', 'EAccessViolation: Zugriff') + Line(10, 'RM', 'zweite Zeile') +
    Line(10, 'RS', 'Kunden.Tests.pas(42)') + Line(12, 'T-', ''));
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Error, mPartial.Run.Cases[0].Outcome);
  Assert.AreEqual('EAccessViolation: Zugriff' + #10 + 'zweite Zeile', mPartial.Run.Cases[0].Message);
  Assert.AreEqual('Kunden.Tests.pas(42)', mPartial.Run.Cases[0].StackTrace);
end;

function HungTest(const AName: string; ASeconds: Integer): TAtlasTestHung;
begin
  Result := Default(TAtlasTestHung);
  Result.Running.Kind := TAtlasTestRunningKind.Test;
  Result.Running.Name := AName;
  Result.Seconds := ASeconds;
end;

function CaseOf(const AUnit, AFixture, AMethod, ACase: string): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := AUnit;
  Result.Fixture := AFixture;
  Result.Method := AMethod;
  Result.CaseName := ACase;
  Result.FullName := AUnit + '.' + AFixture + '.' + AMethod;
  if ACase <> '' then
  begin
    Result.FullName := Result.FullName + '.' + ACase;
  end;
end;

procedure TAtlasTestHangTests.PartialTakesDurationFromMarks;
var
  mPartial: TAtlasTestPartial;
begin
  mPartial := TAtlasTestHangs.Partial(Head('2') + Line(1, 'F+', cFixture) + Line(100, 'T+', cFirst) +
    Line(110, 'R', 'P') + Line(350, 'T-', '') + Line(351, 'T+', cSecond) + Line(360, 'R', 'I') +
    Line(361, 'T-', ''));
  Assert.AreEqual<Int64>(250, mPartial.Run.Cases[0].DurationMs);
  Assert.AreEqual<TTestOutcome>(TTestOutcome.Skipped, mPartial.Run.Cases[1].Outcome, 'ignoriert = übersprungen');
  Assert.AreEqual<Int64>(260, mPartial.Run.DurationMs, 'Summe der Tests');
end;

procedure TAtlasTestHangTests.HungTakesSecondsRounded;
var
  mRunning: TAtlasTestRunning;
begin
  mRunning := Default(TAtlasTestRunning);
  mRunning.Kind := TAtlasTestRunningKind.Test;
  mRunning.Name := cFirst;
  Assert.AreEqual(60, TAtlasTestHangs.HungOf(mRunning, 60000).Seconds);
  Assert.AreEqual(60, TAtlasTestHangs.HungOf(mRunning, 60400).Seconds, 'abgerundet');
  Assert.AreEqual(61, TAtlasTestHangs.HungOf(mRunning, 60600).Seconds, 'aufgerundet');
  Assert.AreEqual(1, TAtlasTestHangs.HungOf(mRunning, 10).Seconds, 'mindestens eine Sekunde');
  Assert.AreEqual(cFirst, TAtlasTestHangs.HungOf(mRunning, 60000).Running.Name);
end;

procedure TAtlasTestHangTests.HungAddedReplacesSameName;
var
  mList: TArray<TAtlasTestHung>;
begin
  mList := TAtlasTestHangs.Added([HungTest(cFirst, 60)], HungTest(cFirst, 90));
  Assert.AreEqual(1, Integer(Length(mList)));
  Assert.AreEqual(90, mList[0].Seconds, 'neuer Stand ersetzt den alten');
  mList := TAtlasTestHangs.Added([HungTest(AnsiUpperCase(cFirst), 60)], HungTest(cFirst, 90));
  Assert.AreEqual(1, Integer(Length(mList)), 'Groß-/Kleinschreibung zählt nicht');
end;

procedure TAtlasTestHangTests.HungAddedKeepsOthers;
var
  mList: TArray<TAtlasTestHung>;
begin
  mList := TAtlasTestHangs.Added([HungTest(cFirst, 60)], HungTest(cSecond, 61));
  Assert.AreEqual(2, Integer(Length(mList)));
  Assert.AreEqual(cFirst, mList[0].Running.Name, 'Reihenfolge der Meldung');
  Assert.AreEqual(cSecond, mList[1].Running.Name);
end;

procedure TAtlasTestHangTests.HungTestStaysWithoutResult;
var
  mList: TArray<TAtlasTestHung>;
begin
  // Der Rest-Lauf ohne den hängenden Test lässt die Marke stehen.
  mList := TAtlasTestHangs.StillHung([HungTest(cFirst, 60)],
    [CaseOf('Kunden.Tests', 'TKundenTests', 'Speichert', '')]);
  Assert.AreEqual(1, Integer(Length(mList)));
end;

procedure TAtlasTestHangTests.HungTestEndsWithResult;
var
  mList: TArray<TAtlasTestHung>;
begin
  mList := TAtlasTestHangs.StillHung([HungTest(cFirst, 60), HungTest(cSecond, 60)],
    [CaseOf('Kunden.Tests', 'TKundenTests', 'Laedt', '')]);
  Assert.AreEqual(1, Integer(Length(mList)));
  Assert.AreEqual(cSecond, mList[0].Running.Name);
end;

procedure TAtlasTestHangTests.HungCaseEndsWithOwnResultOnly;
var
  mList: TArray<TAtlasTestHung>;
begin
  mList := TAtlasTestHangs.StillHung([HungTest(cFirst + '.Fall2', 60)],
    [CaseOf('Kunden.Tests', 'TKundenTests', 'Laedt', 'Fall1')]);
  Assert.AreEqual(1, Integer(Length(mList)), 'ein anderer Fall derselben Methode beendet es nicht');
  mList := TAtlasTestHangs.StillHung([HungTest(cFirst + '.Fall2', 60)],
    [CaseOf('Kunden.Tests', 'TKundenTests', 'Laedt', 'Fall2')]);
  Assert.AreEqual(0, Integer(Length(mList)));
end;

procedure TAtlasTestHangTests.SideTextKeepsCompleteLinesOnly;
begin
  Assert.AreEqual('1' + cTab + 'A' + cTab + '2' + #10, TAtlasTestHangs.SideText(TEncoding.UTF8.GetBytes(
    '1' + cTab + 'A' + cTab + '2' + #10 + '5' + cTab + 'T+' + cTab + 'Kunden.Te')));
  Assert.AreEqual('a' + #10 + 'b' + #10, TAtlasTestHangs.SideText(TEncoding.UTF8.GetBytes('a' + #10 + 'b' + #10)));
end;

procedure TAtlasTestHangTests.SideTextSurvivesHalfWrittenCharacter;
var
  mBytes: TBytes;
begin
  // Das Zeichen „ä“ (zwei Bytes) ist halb geschrieben: Delphi würde beim Entschlüsseln eine Ausnahme werfen.
  mBytes := TEncoding.UTF8.GetBytes('ok' + #10 + 'ä');
  SetLength(mBytes, Length(mBytes) - 1);
  Assert.AreEqual('ok' + #10, TAtlasTestHangs.SideText(mBytes));
end;

procedure TAtlasTestHangTests.SideTextOfEmptyFileIsEmpty;
begin
  Assert.AreEqual('', TAtlasTestHangs.SideText(nil));
  Assert.AreEqual('', TAtlasTestHangs.SideText(TEncoding.UTF8.GetBytes('nur eine halbe Zeile')));
end;

procedure TAtlasTestHangTests.HungRunCountsAsWrongEvenWithoutFailures;
var
  mRun: TTestRunResult;
begin
  // Das Fenster „Atlas-Tests“ öffnet sich auch dann (#2467), wenn alle Tests des Teilberichts grün sind.
  mRun := Default(TTestRunResult);
  mRun.Valid := True;
  Assert.IsTrue(TAtlasTestRun.WentWrong(TAtlasTestFinish.Hung, mRun));
end;

procedure TAtlasTestHangTests.HungFixtureEndsWithResultOfItsTests;
var
  mHung: TAtlasTestHung;
  mList: TArray<TAtlasTestHung>;
begin
  mHung := Default(TAtlasTestHung);
  mHung.Running.Kind := TAtlasTestRunningKind.FixtureSetup;
  mHung.Running.Name := cFixture;
  mHung.Seconds := 60;
  mList := TAtlasTestHangs.StillHung([mHung], [CaseOf('Andere.Tests', 'TAndere', 'Test', '')]);
  Assert.AreEqual(1, Integer(Length(mList)), 'Ergebnis einer anderen Fixture');
  mList := TAtlasTestHangs.StillHung([mHung], [CaseOf('Kunden.Tests', 'TKundenTests', 'Speichert', '')]);
  Assert.AreEqual(0, Integer(Length(mList)), 'Ein Test der Fixture lief: Setup hängt nicht mehr');
end;

function RelativeCase(const AFixture, AMethod, ACase: string): TTestCaseResult;
begin
  Result := CaseOf('', AFixture, AMethod, ACase);
  Result.FullName := AMethod;
end;

/// <summary>Hänger im Fall ACase des Tests TKundenTests.Laedt, mit seiner Fixture wie aus der Seitendatei.</summary>
function HungCase(const ACase: string): TAtlasTestHung;
begin
  Result := HungTest(cFirst + ACase, 60);
  Result.Running.Fixture := cFixture;
end;

procedure TAtlasTestHangTests.ResultWithoutUnitEndsHang;
var
  mHung: TAtlasTestHung;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTestHangs.StillHung([HungCase('')],
    [RelativeCase('TKundenTests', 'Laedt', '')]))));
  Assert.AreEqual(1, Integer(Length(TAtlasTestHangs.StillHung([HungCase('')],
    [RelativeCase('TAndere', 'Laedt', '')]))), 'gleiche Methode einer anderen Fixture');
  Assert.AreEqual(1, Integer(Length(TAtlasTestHangs.StillHung([HungCase('.Fall2')],
    [RelativeCase('TKundenTests', 'Laedt', 'Fall1')]))), 'anderer Fall');
  mHung := HungTest(cFixture, 60);
  mHung.Running.Kind := TAtlasTestRunningKind.FixtureSetup;
  Assert.AreEqual(0, Integer(Length(TAtlasTestHangs.StillHung([mHung],
    [RelativeCase('TKundenTests', 'Speichert', '')]))), 'Setup der Fixture');
end;

procedure TAtlasTestHangTests.RenamedHungCaseEndsWithWholeMethod;
var
  mCases: TArray<TTestCaseResult>;
begin
  mCases := [CaseOf('Kunden.Tests', 'TKundenTests', 'Laedt', 'Fall1')];
  Assert.AreEqual(1, Integer(Length(TAtlasTestHangs.StillHung([HungCase('.Fall2')], mCases, nil))));
  Assert.AreEqual(0, Integer(Length(TAtlasTestHangs.StillHung([HungCase('.Fall2')], mCases,
    TArray<string>.Create('Kunden.Tests.TKundenTests.Laedt')))));
end;

end.
