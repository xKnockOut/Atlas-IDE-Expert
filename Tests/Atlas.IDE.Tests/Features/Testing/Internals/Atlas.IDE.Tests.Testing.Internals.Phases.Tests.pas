unit Atlas.IDE.Tests.Testing.Internals.Phases.Tests;

// Tests der Zeiten von Setup, Test und TearDown (#2619): Lesen der Seitendatei im Format 3 (und die Formate 1 und 2
// ohne Aufteilung), Zuordnung zu Fixture und Test, Summen, der Hinweis, die Zeilen der Einzelheiten und die Spalten
// der Liste „Langsamste Tests“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestPhasesTests = class
  public
    [Test]
    procedure FormatOfTheHeader;
    [Test]
    procedure SetupTestAndTearDownPerTest;
    [Test]
    procedure TestTimeIsTheWindowWithoutSetupAndTearDown;
    [Test]
    procedure PhasesOutsideTheWindowAreNotSubtracted;
    [Test]
    procedure SetupBeginningBeforeTheWindowIsNotSubtracted;
    [Test]
    procedure FixtureSetupAndTearDownOfTheFixture;
    [Test]
    procedure TestBelongsToItsInnermostFixture;
    [Test]
    procedure LogMessagesAndResultsDoNotDisturbTheTimes;
    [Test]
    procedure InterleavedTestsKeepTheirOwnTimes;
    [Test]
    procedure CutOffFileKeepsClosedPhases;
    [Test]
    procedure FormatOneAndTwoHaveNoPhases;
    [Test]
    procedure MergedReplacesTestsOfTheNewRun;
    [Test]
    procedure SumOfAFixture;
    [Test]
    procedure SumOfATestWithItsCases;
    [Test]
    procedure HintWhenSetupIsMoreThanHalf;
    [Test]
    procedure HintWhenTearDownIsMoreThanHalf;
    [Test]
    procedure NoHintForExactlyHalf;
    [Test]
    procedure NoHintForASingleTest;
    [Test]
    procedure NoHintBelowTheMinimumTime;
    [Test]
    procedure LinesOfAFixtureWithHint;
    [Test]
    procedure LinesOfATest;
    [Test]
    procedure OldFormatSaysHowToUpdate;
    [Test]
    procedure NoSideFileNoLines;
    [Test]
    procedure RowsGetTheirPhases;
    [Test]
    procedure RowsWithoutPhasesStayAsTheyAre;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Phases,
  Atlas.IDE.Tests.Testing.Contract.Durations;

const
  cTab = #9;
  cFixture = 'Index.Tests.TIndexTests';
  cOuter = 'Index.Tests.TOuterTests';
  cFirst = 'Index.Tests.TIndexTests.Baut';
  cSecond = 'Index.Tests.TIndexTests.Sucht';
  cThird = 'Index.Tests.TIndexTests.Loescht';

function Line(AMs: Integer; const AKind, AText: string): string;
begin
  Result := IntToStr(AMs) + cTab + AKind + cTab + AText + #10;
end;

function Head(const AFormat: string): string;
begin
  Result := Line(0, 'A', AFormat);
end;

/// <summary>Ein Test mit Setup, Ausführung und TearDown: Fenster AStart..AEnd, Setup und TearDown liegen darin.
/// </summary>
function Test(const AName: string; AStart, ASetupMs, ATestMs, ATearDownMs: Integer): string;
var
  mAt: Integer;
begin
  mAt := AStart;
  Result := Line(mAt, 'T+', AName) + Line(mAt, 'U+', AName);
  Inc(mAt, ASetupMs);
  Result := Result + Line(mAt, 'U-', AName);
  Inc(mAt, ATestMs);
  Result := Result + Line(mAt, 'D+', AName);
  Inc(mAt, ATearDownMs);
  Result := Result + Line(mAt, 'D-', AName) + Line(mAt, 'T-', '');
end;

/// <summary>Fixture mit zwei Tests: SetupFixture 200 ms, Setup 300 + 100 ms, Test 10 + 20 ms, TearDown 20 + 30 ms,
/// TearDownFixture 100 ms.</summary>
function TwoTests: string;
begin
  Result := Head('3') + Line(0, 'F+', cFixture) + Line(0, 'S+', '') + Line(200, 'S-', '') +
    Test(cFirst, 200, 300, 10, 20) + Test(cSecond, 540, 100, 20, 30) + Line(700, 'G+', '') + Line(800, 'G-', '') +
    Line(801, 'F-', '');
end;

function Texts: TAtlasTestPhaseTexts;
begin
  Result := Default(TAtlasTestPhaseTexts);
  Result.FixtureHeader := 'Zeiten (%d Tests)';
  Result.SetupFixture := 'SetupFixture %s';
  Result.Setup := 'Setup %s';
  Result.Test := 'Test %s';
  Result.TearDown := 'TearDown %s';
  Result.TearDownFixture := 'TearDownFixture %s';
  Result.TestLine := 'Zeiten: Setup %s, Test %s, TearDown %s';
  Result.SetupHint := 'Setup ist %d %% der Zeit, gehört nach [SetupFixture]';
  Result.TearDownHint := 'TearDown ist %d %% der Zeit, gehört nach [TearDownFixture]';
  Result.OldFormat := 'Vorlage aktualisieren';
  Result.DecimalSeparator := ',';
end;

function JoinedText(const ALines: TArray<string>): string;
begin
  Result := string.Join('|', ALines);
end;

/// <summary>Fixture mit AParts Tests, jeder mit den Zeiten aus ASetup, ATest und ATearDown (ms).</summary>
function Many(ACount, ASetup, ATest, ATearDown: Integer): string;
var
  mIndex, mAt: Integer;
begin
  Result := Head('3') + Line(0, 'F+', cFixture);
  mAt := 0;
  for mIndex := 1 to ACount do
  begin
    Result := Result + Test(cFixture + '.T' + IntToStr(mIndex), mAt, ASetup, ATest, ATearDown);
    Inc(mAt, ASetup + ATest + ATearDown + 1);
  end;
  Result := Result + Line(mAt, 'F-', '');
end;

{ TAtlasTestPhasesTests }

procedure TAtlasTestPhasesTests.FormatOfTheHeader;
begin
  Assert.AreEqual(3, TAtlasTestPhases.Parse(TwoTests).Format);
  Assert.IsTrue(TAtlasTestPhases.Parse(TwoTests).HasPhases);
  Assert.AreEqual(2, TAtlasTestPhases.Parse(Head('2')).Format);
  Assert.AreEqual(0, TAtlasTestPhases.Parse('').Format, 'ohne Seitendatei');
  Assert.IsFalse(TAtlasTestPhases.Parse('').HasPhases);
  Assert.AreEqual(1, TAtlasTestPhases.Parse(Head('?')).Format, 'ein Kopf ohne Zahl ist das alte Format');
end;

procedure TAtlasTestPhasesTests.SetupTestAndTearDownPerTest;
var
  mRun: TAtlasTestPhaseRun;
begin
  mRun := TAtlasTestPhases.Parse(TwoTests);
  Assert.AreEqual(2, Integer(Length(mRun.Tests)));
  Assert.AreEqual(cFirst, mRun.Tests[0].Name);
  Assert.AreEqual(Int64(300), mRun.Tests[0].SetupMs);
  Assert.AreEqual(Int64(10), mRun.Tests[0].TestMs);
  Assert.AreEqual(Int64(20), mRun.Tests[0].TearDownMs);
  Assert.AreEqual(Int64(100), mRun.Tests[1].SetupMs);
  Assert.AreEqual(Int64(20), mRun.Tests[1].TestMs);
  Assert.AreEqual(Int64(30), mRun.Tests[1].TearDownMs);
end;

procedure TAtlasTestPhasesTests.TestTimeIsTheWindowWithoutSetupAndTearDown;
var
  mRun: TAtlasTestPhaseRun;
begin
  // Fenster T+ bis T-: 330 ms; darin Setup 300 und TearDown 20.
  mRun := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) + Test(cFirst, 0, 300, 10, 20) +
    Line(400, 'F-', ''));
  Assert.AreEqual(Int64(10), mRun.Tests[0].TestMs);
  Assert.AreEqual(Int64(330), mRun.Tests[0].SetupMs + mRun.Tests[0].TestMs + mRun.Tests[0].TearDownMs);
end;

procedure TAtlasTestPhasesTests.PhasesOutsideTheWindowAreNotSubtracted;
var
  mRun: TAtlasTestPhaseRun;
begin
  // DUnitX meldet Setup vor dem Beginn des Tests: Die 300 ms liegen nicht im Fenster (50 ms) und werden nicht
  // davon abgezogen.
  mRun := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) + Line(0, 'U+', cFirst) + Line(300, 'U-', cFirst) +
    Line(300, 'T+', cFirst) + Line(350, 'T-', '') + Line(350, 'F-', ''));
  Assert.AreEqual(Int64(300), mRun.Tests[0].SetupMs);
  Assert.AreEqual(Int64(50), mRun.Tests[0].TestMs);
end;

procedure TAtlasTestPhasesTests.SetupBeginningBeforeTheWindowIsNotSubtracted;
var
  mRun: TAtlasTestPhaseRun;
begin
  // Setup 0 bis 300 ms, Fenster des Tests 100 bis 350 ms: Das Setup ragt hinein, beginnt aber davor.
  mRun := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) + Line(0, 'U+', cFirst) + Line(100, 'T+', cFirst) +
    Line(300, 'U-', cFirst) + Line(350, 'T-', '') + Line(351, 'F-', ''));
  Assert.AreEqual(Int64(300), mRun.Tests[0].SetupMs);
  Assert.AreEqual(Int64(250), mRun.Tests[0].TestMs);
end;

procedure TAtlasTestPhasesTests.FixtureSetupAndTearDownOfTheFixture;
var
  mRun: TAtlasTestPhaseRun;
begin
  mRun := TAtlasTestPhases.Parse(TwoTests);
  Assert.AreEqual(1, Integer(Length(mRun.Fixtures)));
  Assert.AreEqual(cFixture, mRun.Fixtures[0].Name);
  Assert.AreEqual(Int64(200), mRun.Fixtures[0].SetupFixtureMs);
  Assert.AreEqual(Int64(100), mRun.Fixtures[0].TearDownFixtureMs);
end;

procedure TAtlasTestPhasesTests.TestBelongsToItsInnermostFixture;
var
  mRun: TAtlasTestPhaseRun;
begin
  mRun := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cOuter) + Line(1, 'F+', cFixture) +
    Test(cFirst, 2, 5, 5, 5) + Line(30, 'F-', '') + Line(31, 'G+', '') + Line(41, 'G-', '') + Line(42, 'F-', ''));
  Assert.AreEqual(cFixture, mRun.Tests[0].Fixture);
  Assert.AreEqual(Int64(10), TAtlasTestPhases.OfFixture(mRun, cOuter).TearDownFixtureMs, 'nach der inneren Fixture');
  Assert.AreEqual(0, TAtlasTestPhases.OfFixture(mRun, cOuter).Tests);
end;

procedure TAtlasTestPhasesTests.LogMessagesAndResultsDoNotDisturbTheTimes;
var
  mRun: TAtlasTestPhaseRun;
begin
  mRun := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) + Line(1, 'T+', cFirst) +
    Line(1, 'U+', cFirst) + Line(2, 'I', 'Setup meldet') + Line(3, 'W', 'und warnt' + #9 + 'mit Tab') +
    Line(101, 'U-', cFirst) + Line(102, 'E', 'Test meldet') + Line(110, 'D+', cFirst) + Line(111, 'I', 'räumt auf') +
    Line(130, 'D-', cFirst) + Line(131, 'R', 'F') + Line(131, 'RM', 'Expected 3') + Line(131, 'RS', 'Unit.pas(4)') +
    Line(131, 'T-', '') + Line(140, 'F-', ''));
  Assert.AreEqual(Int64(100), mRun.Tests[0].SetupMs);
  Assert.AreEqual(Int64(20), mRun.Tests[0].TearDownMs);
  Assert.AreEqual(Int64(10), mRun.Tests[0].TestMs);
end;

procedure TAtlasTestPhasesTests.InterleavedTestsKeepTheirOwnTimes;
var
  mRun: TAtlasTestPhaseRun;
begin
  // Läuft ein Test in einem eigenen Thread, überlappen sich die Marken: Der Name im Text ordnet sie zu.
  mRun := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) + Line(0, 'T+', cFirst) + Line(1, 'U+', cFirst) +
    Line(2, 'U+', cSecond) + Line(12, 'U-', cSecond) + Line(41, 'U-', cFirst) + Line(50, 'T-', '') + Line(51, 'F-', ''));
  Assert.AreEqual(Int64(40), mRun.Tests[mRun.TestIndex(cFirst)].SetupMs);
  Assert.AreEqual(Int64(10), mRun.Tests[mRun.TestIndex(cSecond)].SetupMs);
end;

procedure TAtlasTestPhasesTests.CutOffFileKeepsClosedPhases;
var
  mRun: TAtlasTestPhaseRun;
begin
  // Ein Test hing: Setup ist zu Ende, TearDown und Ende des Tests fehlen.
  mRun := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) + Line(1, 'T+', cFirst) + Line(1, 'U+', cFirst) +
    Line(51, 'U-', cFirst) + Line(52, 'D+', cFirst));
  Assert.AreEqual(Int64(50), mRun.Tests[0].SetupMs);
  Assert.AreEqual(Int64(0), mRun.Tests[0].TearDownMs, 'ein offenes TearDown zählt nicht');
  Assert.AreEqual(Int64(0), mRun.Tests[0].TestMs);
end;

procedure TAtlasTestPhasesTests.FormatOneAndTwoHaveNoPhases;
var
  mRun: TAtlasTestPhaseRun;
begin
  mRun := TAtlasTestPhases.Parse(Head('2') + Line(0, 'F+', cFixture) + Line(1, 'S+', '') + Line(50, 'S-', '') +
    Line(51, 'T+', cFirst) + Line(60, 'T-', '') + Line(61, 'S+', '') + Line(90, 'S-', '') + Line(91, 'F-', ''));
  Assert.IsFalse(mRun.HasPhases);
  Assert.AreEqual(0, Integer(Length(mRun.Tests)), 'S+/S- gelten dort für SetupFixture und TearDownFixture');
  Assert.AreEqual(0, Integer(Length(mRun.Fixtures)));
end;

procedure TAtlasTestPhasesTests.MergedReplacesTestsOfTheNewRun;
var
  mOld, mNew, mRun: TAtlasTestPhaseRun;
begin
  mOld := TAtlasTestPhases.Parse(TwoTests);
  mNew := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) + Test(cSecond, 0, 7, 8, 9) +
    Test(cThird, 30, 1, 1, 1) + Line(60, 'F-', ''));
  mRun := TAtlasTestPhases.Merged(mOld, mNew);
  Assert.AreEqual(3, Integer(Length(mRun.Tests)));
  Assert.AreEqual(Int64(300), mRun.Tests[mRun.TestIndex(cFirst)].SetupMs, 'der alte Test bleibt');
  Assert.AreEqual(Int64(7), mRun.Tests[mRun.TestIndex(cSecond)].SetupMs, 'der neue ersetzt den alten');
  Assert.AreEqual(3, mRun.Format);
  Assert.AreEqual(Int64(100), mRun.Fixtures[mRun.FixtureIndex(cFixture)].TearDownFixtureMs, 'ohne eigenen Wert bleibt der alte');
end;

procedure TAtlasTestPhasesTests.SumOfAFixture;
var
  mSum: TAtlasTestPhaseSum;
begin
  mSum := TAtlasTestPhases.OfFixture(TAtlasTestPhases.Parse(TwoTests), cFixture);
  Assert.AreEqual(2, mSum.Tests);
  Assert.AreEqual(Int64(200), mSum.SetupFixtureMs);
  Assert.AreEqual(Int64(400), mSum.SetupMs);
  Assert.AreEqual(Int64(30), mSum.TestMs);
  Assert.AreEqual(Int64(50), mSum.TearDownMs);
  Assert.AreEqual(Int64(100), mSum.TearDownFixtureMs);
  Assert.AreEqual(Int64(780), mSum.TotalMs);
  Assert.AreEqual(0, TAtlasTestPhases.OfFixture(TAtlasTestPhases.Parse(TwoTests), 'Gibt.Es.Nicht').Tests);
end;

procedure TAtlasTestPhasesTests.SumOfATestWithItsCases;
var
  mRun: TAtlasTestPhaseRun;
  mSum: TAtlasTestPhaseSum;
begin
  mRun := TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) + Test(cFirst + '.Klein', 0, 10, 1, 1) +
    Test(cFirst + '(1,2)', 20, 20, 2, 2) + Test(cFirst + 'er', 50, 99, 9, 9) + Line(100, 'F-', ''));
  mSum := TAtlasTestPhases.OfTest(mRun, cFirst);
  Assert.AreEqual(2, mSum.Tests, 'Fälle „.Name“ und „(…)“, nicht der Test mit dem längeren Namen');
  Assert.AreEqual(Int64(30), mSum.SetupMs);
  Assert.AreEqual(Int64(3), mSum.TestMs);
  Assert.AreEqual(1, TAtlasTestPhases.OfTest(mRun, cFirst + '.Klein').Tests, 'ein Fall allein');
end;

procedure TAtlasTestPhasesTests.HintWhenSetupIsMoreThanHalf;
var
  mSum: TAtlasTestPhaseSum;
begin
  // 4 Tests: Setup 4 x 200 = 800 ms von 800 + 4 x (10 + 10) = 880 ms: 91 %.
  mSum := TAtlasTestPhases.OfFixture(TAtlasTestPhases.Parse(Many(4, 200, 10, 10)), cFixture);
  Assert.AreEqual('Setup ist 91 % der Zeit, gehört nach [SetupFixture]', TAtlasTestPhases.Hint(mSum, Texts));
end;

procedure TAtlasTestPhasesTests.HintWhenTearDownIsMoreThanHalf;
var
  mSum: TAtlasTestPhaseSum;
begin
  mSum := TAtlasTestPhases.OfFixture(TAtlasTestPhases.Parse(Many(3, 10, 10, 300)), cFixture);
  Assert.AreEqual('TearDown ist 94 % der Zeit, gehört nach [TearDownFixture]', TAtlasTestPhases.Hint(mSum, Texts));
end;

procedure TAtlasTestPhasesTests.NoHintForExactlyHalf;
var
  mSum: TAtlasTestPhaseSum;
begin
  // Setup 200 von 400 ms: genau die Hälfte ist nicht „mehr als die Hälfte“.
  mSum := TAtlasTestPhases.OfFixture(TAtlasTestPhases.Parse(Many(2, 100, 50, 50)), cFixture);
  Assert.AreEqual('', TAtlasTestPhases.Hint(mSum, Texts));
end;

procedure TAtlasTestPhasesTests.NoHintForASingleTest;
var
  mSum: TAtlasTestPhaseSum;
begin
  mSum := TAtlasTestPhases.OfFixture(TAtlasTestPhases.Parse(Many(1, 900, 10, 10)), cFixture);
  Assert.AreEqual('', TAtlasTestPhases.Hint(mSum, Texts), 'Setup einmal ist kein Setup je Test');
end;

procedure TAtlasTestPhasesTests.NoHintBelowTheMinimumTime;
var
  mSum: TAtlasTestPhaseSum;
begin
  // 4 Tests, Setup 90 % der Zeit, aber insgesamt 20 ms.
  mSum := TAtlasTestPhases.OfFixture(TAtlasTestPhases.Parse(Many(4, 4, 0, 1)), cFixture);
  Assert.IsTrue(mSum.TotalMs < TAtlasTestPhases.cHintMinMs);
  Assert.AreEqual('', TAtlasTestPhases.Hint(mSum, Texts));
end;

procedure TAtlasTestPhasesTests.LinesOfAFixtureWithHint;
var
  mText: string;
begin
  mText := JoinedText(TAtlasTestPhases.Lines(TAtlasTestPhases.Parse(Many(4, 200, 10, 10)), cFixture, True, Texts));
  Assert.AreEqual('Zeiten (4 Tests)|SetupFixture 0 ms|Setup 800 ms|Test 40 ms|TearDown 40 ms|TearDownFixture 0 ms|' +
    'Setup ist 91 % der Zeit, gehört nach [SetupFixture]', mText);
end;

procedure TAtlasTestPhasesTests.LinesOfATest;
begin
  Assert.AreEqual('Zeiten: Setup 1,2 s, Test 10 ms, TearDown 0 ms',
    JoinedText(TAtlasTestPhases.Lines(TAtlasTestPhases.Parse(Head('3') + Line(0, 'F+', cFixture) +
    Test(cFirst, 0, 1200, 10, 0) + Line(2000, 'F-', '')), cFirst, False, Texts)));
  Assert.AreEqual('', JoinedText(TAtlasTestPhases.Lines(TAtlasTestPhases.Parse(TwoTests), cThird, False, Texts)),
    'ein Test, der nicht gelaufen ist, hat keine Zeiten');
end;

procedure TAtlasTestPhasesTests.OldFormatSaysHowToUpdate;
begin
  Assert.AreEqual('Vorlage aktualisieren', JoinedText(TAtlasTestPhases.Lines(TAtlasTestPhases.Parse(Head('1') +
    Line(0, 'F+', cFixture) + Line(1, 'T+', cFirst) + Line(2, 'T-', '')), cFirst, False, Texts)));
  Assert.AreEqual('Vorlage aktualisieren', JoinedText(TAtlasTestPhases.Lines(TAtlasTestPhases.Parse(Head('2')),
    cFixture, True, Texts)));
end;

procedure TAtlasTestPhasesTests.NoSideFileNoLines;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTestPhases.Lines(TAtlasTestPhases.Parse(''), cFixture, True, Texts))));
end;

procedure TAtlasTestPhasesTests.RowsGetTheirPhases;
var
  mRows: TArray<TAtlasTestSlowRow>;
begin
  SetLength(mRows, 3);
  mRows[0].Test := cFirst;
  mRows[1].Test := cSecond;
  mRows[2].Test := cThird;
  Assert.IsTrue(TAtlasTestPhases.AddTo(mRows, TAtlasTestPhases.Parse(TwoTests), ','));
  Assert.AreEqual('300 ms', mRows[0].SetupText);
  Assert.AreEqual('10 ms', mRows[0].TestText);
  Assert.AreEqual('20 ms', mRows[0].TearDownText);
  Assert.AreEqual('100 ms', mRows[1].SetupText);
  Assert.AreEqual('', mRows[2].SetupText, 'ohne Zeiten bleibt die Zelle leer');
  Assert.AreEqual('', mRows[2].TestText);
end;

procedure TAtlasTestPhasesTests.RowsWithoutPhasesStayAsTheyAre;
var
  mRows: TArray<TAtlasTestSlowRow>;
begin
  SetLength(mRows, 1);
  mRows[0].Test := cFirst;
  Assert.IsFalse(TAtlasTestPhases.AddTo(mRows, TAtlasTestPhases.Parse(Head('2')), ','), 'Format 2');
  Assert.IsFalse(TAtlasTestPhases.AddTo(mRows, TAtlasTestPhases.Parse(''), ','), 'ohne Seitendatei');
  Assert.AreEqual('', mRows[0].SetupText);
end;

end.
