unit Atlas.Plugin.Problems.Internals.TypingHold.Tests;

// Neue Hinweise und Warnungen in der getippten Routine zurückhalten (#2573), die Entscheidung ohne VCL: neu oder
// bestehend, innerhalb oder außerhalb der Routine, Schweregrad, Ablauf der Zeit, Verlassen, Speichern, Wert 0, die
// Obergrenze und die Wege, die Routine zu bestimmen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Internals.TypingHold;

type
  [TestFixture]
  TAtlasTypingHoldTests = class
  private
    FHold: TAtlasTypingHold;
    FAsked: Integer;
    /// <summary>Tippen in Zeile ALine der Routine 10 bis 20 zur Zeit ANow, danach eine Anfrage.</summary>
    procedure Type_(ALine: Integer; ANow: UInt64);
    function Locate(ALine: Integer): TAtlasLineRange;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SettingsAreNormalized;
    [Test]
    procedure NothingIsHeldWhenOff;
    [Test]
    procedure NewHintInTheRoutineIsHeldBack;
    [Test]
    procedure ErrorsAreNeverHeldBack;
    [Test]
    procedure WarningsFollowTheSeverityChoice;
    [Test]
    procedure FindingsOutsideTheRoutineAreShown;
    [Test]
    procedure ExistingFindingsStayVisible;
    [Test]
    procedure EqualFindingOutsideDoesNotMakeTheNewOneOld;
    [Test]
    procedure OtherSourcesAndInactiveAreNeverHeld;
    [Test]
    procedure QuietPeriodEndsTheHold;
    [Test]
    procedure ReleaseAfterQuietPeriod;
    [Test]
    procedure ReleaseWhenTheCaretLeavesTheRoutine;
    [Test]
    procedure ReleaseOnSave;
    [Test]
    procedure TakeGivesTheFullReportAndRearmsOnlyOnEdit;
    [Test]
    procedure FindingThatResolvesIsNeverShown;
    [Test]
    procedure ChangedMessageWaitsAgainButNotBeyondTwice;
    [Test]
    procedure TypingInsideTheRoutineMovesItsEnd;
    [Test]
    procedure TypingOutsideAsksTheOutline;
    [Test]
    procedure UnknownRoutineMeansTheTypedLinesPlusOne;
    [Test]
    procedure UnknownRoutineKeepsTheRecentLines;
    [Test]
    procedure AnswerCountsForTheRoutineOfItsRequest;
    [Test]
    procedure LineRangeContainsAndUnites;
    [Test]
    procedure ForgetAndClearDropEverything;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.ProblemsTypingHold;

const
  cFile = 'C:\P\Unit1.pas';
  cMs = 2000;

function Problem(ALine: Integer; const ACode, AMessage: string;
  ASeverity: TAtlasProblemSeverity): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ALine;
  Result.EndLine := ALine;
  Result.EndCharacter := 4;
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Source := 'Atlas';
  Result.Message := AMessage;
end;

function Hint(ALine: Integer; const AMessage: string = 'mCount ist ungenutzt'): TAtlasProblem;
begin
  Result := Problem(ALine, 'unused-local', AMessage, TAtlasProblemSeverity.Hint);
end;

function Warn(ALine: Integer): TAtlasProblem;
begin
  Result := Problem(ALine, 'result-not-set', 'Result nicht gesetzt', TAtlasProblemSeverity.Warning);
end;

function Fail(ALine: Integer): TAtlasProblem;
begin
  Result := Problem(ALine, 'syntax', 'Fehler', TAtlasProblemSeverity.Error);
end;

function Lines(const AProblems: TArray<TAtlasProblem>): string;
var
  mProblem: TAtlasProblem;
begin
  Result := '';
  for mProblem in AProblems do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + IntToStr(mProblem.StartLine);
  end;
end;

{ TAtlasTypingHoldTests }

procedure TAtlasTypingHoldTests.Setup;
begin
  FHold := TAtlasTypingHold.Create;
  FHold.Configure(cMs, TAtlasTypingHoldSeverity.HintsAndWarnings);
  FAsked := 0;
end;

procedure TAtlasTypingHoldTests.TearDown;
begin
  FreeAndNil(FHold);
end;

function TAtlasTypingHoldTests.Locate(ALine: Integer): TAtlasLineRange;
begin
  Inc(FAsked);
  Result := TAtlasLineRange.Create(10, 20);
end;

procedure TAtlasTypingHoldTests.Type_(ALine: Integer; ANow: UInt64);
begin
  FHold.Edited(cFile, ALine, ALine, 0, Locate, ANow);
  FHold.Pulled(cFile);
end;

procedure TAtlasTypingHoldTests.SettingsAreNormalized;
begin
  Assert.AreEqual(Ord(TAtlasTypingHoldSeverity.Hints), Ord(TAtlasTypingHoldSetting.Parse('hints')));
  Assert.AreEqual(Ord(TAtlasTypingHoldSeverity.HintsAndWarnings),
    Ord(TAtlasTypingHoldSetting.Parse(' HintsAndWarnings ')));
  Assert.AreEqual(Ord(TAtlasTypingHoldSeverity.HintsAndWarnings), Ord(TAtlasTypingHoldSetting.Parse('x')), 'Vorgabe');
  Assert.AreEqual('hints', TAtlasTypingHoldSetting.Normalize('HINTS'));
  Assert.AreEqual('hintsAndWarnings', TAtlasTypingHoldSetting.Normalize(''));
  Assert.AreEqual(0, TAtlasTypingHoldSetting.ClampMs(-5));
  Assert.AreEqual(30000, TAtlasTypingHoldSetting.ClampMs(99999));
  Assert.AreEqual(2000, TAtlasTypingHoldSetting.ClampMs(2000));
end;

procedure TAtlasTypingHoldTests.NothingIsHeldWhenOff;
begin
  FHold.Configure(0, TAtlasTypingHoldSeverity.HintsAndWarnings);
  Assert.IsFalse(FHold.Enabled);
  Type_(12, 1000);
  Assert.IsFalse(FHold.Active(cFile, 1000), 'Wert 0 schaltet ab');
  Assert.AreEqual('12', Lines(FHold.Filter(cFile, 't', 'r1', [Hint(12)], nil, 1000)));
  Assert.IsFalse(FHold.Holding(cFile));
  Assert.AreEqual(0, FAsked, 'die Gliederung wird nicht einmal gefragt');
end;

procedure TAtlasTypingHoldTests.NewHintInTheRoutineIsHeldBack;
var
  mShown: TArray<TAtlasProblem>;
begin
  Type_(12, 1000);
  Assert.IsTrue(FHold.Active(cFile, 1400));
  mShown := FHold.Filter(cFile, 'text', 'r1', [Hint(12), Hint(30, 'anderes')], nil, 1400);
  Assert.AreEqual('30', Lines(mShown), 'der neue Hinweis in der Routine fehlt, der außerhalb steht');
  Assert.IsTrue(FHold.Holding(cFile));
end;

procedure TAtlasTypingHoldTests.ErrorsAreNeverHeldBack;
begin
  Type_(12, 1000);
  Assert.AreEqual('12', Lines(FHold.Filter(cFile, 't', 'r1', [Fail(12)], nil, 1100)), 'Fehler kommen sofort');
  Assert.IsFalse(FHold.Holding(cFile));
end;

procedure TAtlasTypingHoldTests.WarningsFollowTheSeverityChoice;
begin
  Type_(12, 1000);
  Assert.AreEqual('', Lines(FHold.Filter(cFile, 't', 'r1', [Warn(12)], nil, 1100)), 'Hinweise und Warnungen');
  FHold.Drop(cFile);
  FHold.Configure(cMs, TAtlasTypingHoldSeverity.Hints);
  Type_(12, 1000);
  Assert.AreEqual('12', Lines(FHold.Filter(cFile, 't', 'r1', [Warn(12)], nil, 1100)), 'nur Hinweise: Warnung sofort');
  Assert.AreEqual('', Lines(FHold.Filter(cFile, 't', 'r2', [Hint(13)], nil, 1100)), 'Hinweise bleiben zurück');
end;

procedure TAtlasTypingHoldTests.FindingsOutsideTheRoutineAreShown;
begin
  Type_(12, 1000);
  Assert.AreEqual('9,21', Lines(FHold.Filter(cFile, 't', 'r1', [Hint(9), Hint(21, 'b')], nil, 1100)),
    'Zeilen 9 und 21 liegen außerhalb von 10 bis 20');
  Assert.IsFalse(FHold.Holding(cFile));
end;

procedure TAtlasTypingHoldTests.ExistingFindingsStayVisible;
begin
  Type_(12, 1000);
  Assert.AreEqual('12', Lines(FHold.Filter(cFile, 't', 'r1', [Hint(12)], [Hint(11)], 1100)),
    'die Anzeige zeigt ihn schon (eine Zeile weiter oben, vor dem Einfügen)');
  Assert.IsFalse(FHold.Holding(cFile));
end;

procedure TAtlasTypingHoldTests.EqualFindingOutsideDoesNotMakeTheNewOneOld;
begin
  Type_(12, 1000);
  Assert.AreEqual('30', Lines(FHold.Filter(cFile, 't', 'r1', [Hint(30), Hint(12)], [Hint(30)], 1100)),
    'ein gleicher Befund außerhalb zählt nicht für den in der Routine');
end;

procedure TAtlasTypingHoldTests.OtherSourcesAndInactiveAreNeverHeld;
var
  mCompiler, mInactive: TAtlasProblem;
begin
  mCompiler := Hint(12);
  mCompiler.Source := 'dcc';
  mInactive := Hint(13, 'inaktiv');
  mInactive.Unnecessary := True;
  Type_(12, 1000);
  Assert.AreEqual('12,13', Lines(FHold.Filter(cFile, 't', 'r1', [mCompiler, mInactive], nil, 1100)));
  Assert.IsFalse(FHold.Holding(cFile));
end;

procedure TAtlasTypingHoldTests.QuietPeriodEndsTheHold;
begin
  Type_(12, 1000);
  Assert.IsTrue(FHold.Active(cFile, 1000 + cMs - 1));
  Assert.IsFalse(FHold.Active(cFile, 1000 + cMs), 'nach der Ruhezeit ist alles sichtbar');
  Assert.AreEqual('12', Lines(FHold.Filter(cFile, 't', 'r1', [Hint(12)], nil, 1000 + cMs)));
end;

procedure TAtlasTypingHoldTests.ReleaseAfterQuietPeriod;
begin
  Type_(12, 1000);
  FHold.Filter(cFile, 't', 'r1', [Hint(12)], nil, 1400);
  Assert.IsFalse(FHold.ReleaseDue(cFile, 12, True, 1000 + cMs - 1));
  Assert.IsTrue(FHold.ReleaseDue(cFile, 12, True, 1000 + cMs));
end;

procedure TAtlasTypingHoldTests.ReleaseWhenTheCaretLeavesTheRoutine;
begin
  Type_(12, 1000);
  FHold.Filter(cFile, 't', 'r1', [Hint(12)], nil, 1400);
  Assert.IsFalse(FHold.ReleaseDue(cFile, 20, True, 1500), 'letzte Zeile der Routine');
  Assert.IsFalse(FHold.ReleaseDue(cFile, -1, True, 1500), 'Schreibmarke unbekannt');
  Assert.IsTrue(FHold.ReleaseDue(cFile, 21, True, 1500), 'Zeile dahinter');
end;

procedure TAtlasTypingHoldTests.ReleaseOnSave;
begin
  Type_(12, 1000);
  FHold.Filter(cFile, 't', 'r1', [Hint(12)], nil, 1400);
  Assert.IsFalse(FHold.ReleaseDue(cFile, 12, True, 1500));
  Assert.IsTrue(FHold.ReleaseDue(cFile, 12, False, 1600), 'gespeichert');
end;

procedure TAtlasTypingHoldTests.TakeGivesTheFullReportAndRearmsOnlyOnEdit;
var
  mText, mId: string;
  mProblems: TArray<TAtlasProblem>;
begin
  Type_(12, 1000);
  FHold.Filter(cFile, 'der Text', 'r7', [Hint(12), Hint(30, 'b')], nil, 1400);
  Assert.IsTrue(FHold.Take(cFile, mText, mId, mProblems));
  Assert.AreEqual('der Text', mText);
  Assert.AreEqual('r7', mId);
  Assert.AreEqual('12,30', Lines(mProblems), 'die ganze Antwort');
  Assert.IsFalse(FHold.Holding(cFile));
  Assert.IsFalse(FHold.Take(cFile, mText, mId, mProblems), 'nur einmal');
  Assert.IsFalse(FHold.Active(cFile, 1500), 'ohne neue Änderung nicht wieder');
  Type_(13, 1600);
  Assert.IsTrue(FHold.Active(cFile, 1700), 'die nächste Änderung hält wieder zurück');
end;

procedure TAtlasTypingHoldTests.FindingThatResolvesIsNeverShown;
var
  mText, mId: string;
  mProblems: TArray<TAtlasProblem>;
begin
  Type_(12, 1000);
  FHold.Filter(cFile, 't', 'r1', [Hint(12)], nil, 1300);
  Assert.IsTrue(FHold.Holding(cFile));
  Type_(13, 1500);
  Assert.AreEqual('', Lines(FHold.Filter(cFile, 't', 'r2', nil, nil, 1900)), 'die Variable wird benutzt');
  Assert.IsFalse(FHold.Holding(cFile), 'nichts mehr zurückgehalten');
  Assert.IsFalse(FHold.Take(cFile, mText, mId, mProblems), 'und nichts, was später erschiene');
end;

procedure TAtlasTypingHoldTests.ChangedMessageWaitsAgainButNotBeyondTwice;
begin
  Type_(12, 1000);
  FHold.Filter(cFile, 't', 'r1', [Hint(12, 'mA ist ungenutzt')], nil, 1400);
  Type_(12, 2500);
  Assert.AreEqual('', Lines(FHold.Filter(cFile, 't', 'r2', [Hint(12, 'mAb ist ungenutzt')], nil, 2900)),
    'andere Meldung: gilt als neu und wartet erneut');
  Type_(12, 4000);
  Assert.IsFalse(FHold.ReleaseDue(cFile, 12, True, 1400 + 2 * cMs - 1), 'es wird weitergetippt');
  Assert.IsTrue(FHold.ReleaseDue(cFile, 12, True, 1400 + 2 * cMs), 'spätestens nach der zweiten Wartezeit');
  Assert.IsFalse(FHold.Active(cFile, 1400 + 2 * cMs), 'auch eine Antwort jetzt wird nicht mehr zurückgehalten');
  Assert.AreEqual('12', Lines(FHold.Filter(cFile, 't', 'r3', [Hint(12, 'mAbc ist ungenutzt')], nil, 1400 + 2 * cMs)));
end;

procedure TAtlasTypingHoldTests.TypingInsideTheRoutineMovesItsEnd;
begin
  Type_(12, 1000);
  Assert.AreEqual(1, FAsked);
  FHold.Edited(cFile, 14, 15, 2, Locate, 1100);
  Assert.AreEqual(1, FAsked, 'innerhalb des bekannten Bereichs fragt niemand die Gliederung');
  Assert.IsTrue(FHold.RangeOf(cFile).Known);
  Assert.AreEqual(10, FHold.RangeOf(cFile).First);
  Assert.AreEqual(22, FHold.RangeOf(cFile).Last, 'zwei Zeilen mehr');
  FHold.Edited(cFile, 11, 11, -30, Locate, 1200);
  Assert.AreEqual(10, FHold.RangeOf(cFile).Last, 'nie vor dem Anfang');
end;

procedure TAtlasTypingHoldTests.TypingOutsideAsksTheOutline;
begin
  Type_(12, 1000);
  FHold.Edited(cFile, 40, 40, 0, Locate, 1100);
  Assert.AreEqual(2, FAsked, 'Zeile 40 liegt nicht in 10 bis 20');
end;

procedure TAtlasTypingHoldTests.UnknownRoutineMeansTheTypedLinesPlusOne;
begin
  FHold.Edited(cFile, 40, 41, 0, nil, 1000);
  FHold.Pulled(cFile);
  Assert.AreEqual(39, FHold.RangeOf(cFile).First);
  Assert.AreEqual(42, FHold.RangeOf(cFile).Last);
  Assert.AreEqual('38,43', Lines(FHold.Filter(cFile, 't', 'r1', [Hint(38, 'a'), Hint(39), Hint(42, 'c'), Hint(43, 'd')],
    nil, 1100)), 'was außerhalb von ±1 liegt, ist sofort sichtbar');
end;

procedure TAtlasTypingHoldTests.UnknownRoutineKeepsTheRecentLines;
begin
  FHold.Edited(cFile, 40, 40, 0, nil, 1000);
  FHold.Edited(cFile, 45, 45, 0, nil, 1500);
  Assert.AreEqual(39, FHold.RangeOf(cFile).First, 'eine neue Routine: die zuletzt getippten Zeilen gehören dazu');
  Assert.AreEqual(46, FHold.RangeOf(cFile).Last);
  FHold.Edited(cFile, 80, 80, 0, nil, 1500 + cMs);
  Assert.AreEqual(79, FHold.RangeOf(cFile).First, 'nach der Ruhezeit beginnt der Bereich neu');
  Assert.AreEqual(81, FHold.RangeOf(cFile).Last);
end;

procedure TAtlasTypingHoldTests.AnswerCountsForTheRoutineOfItsRequest;
begin
  Type_(12, 1000);
  // Danach wird anderswo weitergetippt, die Antwort gehört noch zur Routine der Anfrage.
  FHold.Edited(cFile, 40, 40, 0, nil, 1100);
  Assert.AreEqual('', Lines(FHold.Filter(cFile, 't', 'r1', [Hint(12)], nil, 1200)));
  Assert.IsTrue(FHold.Holding(cFile));
end;

procedure TAtlasTypingHoldTests.LineRangeContainsAndUnites;
var
  mRange: TAtlasLineRange;
begin
  Assert.IsFalse(TAtlasLineRange.Unknown.Contains(0), 'unbekannt enthält nichts');
  mRange := TAtlasLineRange.Create(3, 5);
  Assert.IsTrue(mRange.Contains(3) and mRange.Contains(5));
  Assert.IsFalse(mRange.Contains(2) or mRange.Contains(6));
  Assert.AreEqual(3, mRange.Union(TAtlasLineRange.Unknown).First);
  Assert.AreEqual(8, TAtlasLineRange.Unknown.Union(TAtlasLineRange.Create(8, 9)).First);
  Assert.AreEqual(9, mRange.Union(TAtlasLineRange.Create(8, 9)).Last);
  Assert.IsFalse(TAtlasLineRange.Unknown.Union(TAtlasLineRange.Unknown).Known);
end;

procedure TAtlasTypingHoldTests.ForgetAndClearDropEverything;
begin
  Type_(12, 1000);
  FHold.Filter(cFile, 't', 'r1', [Hint(12)], nil, 1100);
  Assert.AreEqual(1, Integer(Length(FHold.HeldFiles)));
  FHold.Forget(cFile);
  Assert.AreEqual(0, Integer(Length(FHold.HeldFiles)));
  Type_(12, 1200);
  FHold.Clear;
  Assert.IsFalse(FHold.Active(cFile, 1300));
  Assert.IsFalse(FHold.RangeOf(cFile).Known);
end;

end.
