unit Atlas.Plugin.Problems.PathTrace.Tests;

// Weg zu einem Datenflussbefund im Editor (#2574): Marken an den Zeilen der Schritte, Schrittfolge der Leiste
// („◀ Schritt n von m ▶“), Erscheinen und Verschwinden beim Bewegen der Schreibmarke.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Problems.PathTrace;

type
  [TestFixture]
  TAtlasPathTraceTests = class
  private
    FTrace: TAtlasPathTrace;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Marken: eine je Schritt der Datei, nummeriert ab 1, mit Bereich und Art; der erste Schritt ist der
    /// gezeigte.</summary>
    [Test]
    procedure MarksFollowTheStepsOfTheFile;
    [Test]
    procedure MarksOfOtherFilesAreLeftOut;
    [Test]
    procedure AStepInAnotherFileMarksThatFile;
    [Test]
    procedure MarksOnALineAreOnlyThoseOfThatLine;
    [Test]
    procedure AMultiLineStepRunsToTheEndOfItsFirstLine;
    [Test]
    procedure NoMarksWithoutAWay;
    /// <summary>Leiste: Weiter und Zurück laufen die Schritte ab, an den Enden hält sie an.</summary>
    [Test]
    procedure BarStepsThroughTheWayAndStopsAtTheEnds;
    [Test]
    procedure CurrentMarkMovesWithTheStep;
    [Test]
    procedure StepFileNameIsTheCheckedUnitOrTheNamedOne;
    [Test]
    procedure AWayWithOneStepIsNotShown;
    /// <summary>Schreibmarke: Auf einem Befund mit Weg erscheint er, auf einem ohne nicht.</summary>
    [Test]
    procedure CaretOnAFindingWithAWayShowsIt;
    [Test]
    procedure CaretOnAFindingWithoutAWayShowsNothing;
    [Test]
    procedure TheWayStaysOnTheFindingAndOnItsStepLines;
    [Test]
    procedure TheWayEndsWhenTheCaretLeaves;
    [Test]
    procedure EscapeHidesTheWayUntilTheCaretHasLeftTheFinding;
    [Test]
    procedure AnotherFindingWithAWayTakesOver;
    [Test]
    procedure APinnedWayStaysUntilItIsClosed;
    [Test]
    procedure WithTheSettingOffNothingAppearsAndAShownWayEnds;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Uris;

const
  cFile = 'C:\P\A.pas';

function Step(AKind: TAtlasProblemStepKind; ALine, AChar, AEndChar: Integer; const AMessage: string): TAtlasProblemStep;
begin
  Result := Default(TAtlasProblemStep);
  Result.Kind := AKind;
  Result.Line := ALine;
  Result.Character := AChar;
  Result.EndLine := ALine;
  Result.EndCharacter := AEndChar;
  Result.Message := AMessage;
end;

/// <summary>Befund in Zeile 14 mit dem Weg Bedingung (10) → Freigabe (11) → Schleife (12) → Zugriff (14).</summary>
function FindingWithPath(ALine: Integer = 14; const ACode: string = 'use-after-free'): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Code := ACode;
  Result.Message := 'L wurde freigegeben';
  Result.StartLine := ALine;
  Result.StartCharacter := 4;
  Result.EndLine := ALine;
  Result.EndCharacter := 12;
  Result.Path := [
    Step(TAtlasProblemStepKind.Condition, ALine - 4, 2, 20, 'Bedingung wahr'),
    Step(TAtlasProblemStepKind.Freeing, ALine - 3, 4, 12, 'L freigegeben'),
    Step(TAtlasProblemStepKind.Loop, ALine - 2, 2, 10, 'Schleife 0× durchlaufen'),
    Step(TAtlasProblemStepKind.Access, ALine, 4, 12, 'Zugriff')];
end;

{ TAtlasPathTraceTests }

procedure TAtlasPathTraceTests.Setup;
begin
  FTrace := TAtlasPathTrace.Create;
end;

procedure TAtlasPathTraceTests.TearDown;
begin
  FreeAndNil(FTrace);
end;

procedure TAtlasPathTraceTests.MarksFollowTheStepsOfTheFile;
var
  mMarks: TArray<TAtlasPathMark>;
begin
  FTrace.Start(cFile, FindingWithPath, False);
  mMarks := FTrace.Marks(cFile);
  Assert.AreEqual(4, Integer(Length(mMarks)));
  Assert.AreEqual(1, mMarks[0].Number);
  Assert.AreEqual(10, mMarks[0].Line);
  Assert.AreEqual(2, mMarks[0].Character);
  Assert.AreEqual(20, mMarks[0].EndCharacter);
  Assert.AreEqual<TAtlasProblemStepKind>(TAtlasProblemStepKind.Condition, mMarks[0].Kind);
  Assert.AreEqual('Bedingung wahr', mMarks[0].Message);
  Assert.IsTrue(mMarks[0].Current, 'beginnt beim ersten Schritt');
  Assert.IsFalse(mMarks[1].Current);
  Assert.AreEqual(4, mMarks[3].Number);
  Assert.AreEqual(14, mMarks[3].Line);
  Assert.AreEqual<TAtlasProblemStepKind>(TAtlasProblemStepKind.Access, mMarks[3].Kind);
end;

procedure TAtlasPathTraceTests.MarksOfOtherFilesAreLeftOut;
begin
  FTrace.Start(cFile, FindingWithPath, False);
  Assert.AreEqual(0, Integer(Length(FTrace.Marks('C:\P\B.pas'))));
end;

procedure TAtlasPathTraceTests.AStepInAnotherFileMarksThatFile;
var
  mProblem: TAtlasProblem;
begin
  mProblem := FindingWithPath;
  mProblem.Path[1].Uri := TLspUris.FromPath('C:\P\B.pas');
  FTrace.Start(cFile, mProblem, False);
  Assert.AreEqual(3, Integer(Length(FTrace.Marks(cFile))));
  Assert.AreEqual(1, Integer(Length(FTrace.Marks('C:\P\B.pas'))));
  Assert.AreEqual(2, FTrace.Marks('c:\p\b.pas')[0].Number, 'Datei ohne Groß-/Kleinschreibung verglichen');
end;

procedure TAtlasPathTraceTests.MarksOnALineAreOnlyThoseOfThatLine;
var
  mMarks: TArray<TAtlasPathMark>;
begin
  FTrace.Start(cFile, FindingWithPath, False);
  mMarks := FTrace.MarksOnLine(cFile, 12);
  Assert.AreEqual(1, Integer(Length(mMarks)));
  Assert.AreEqual(3, mMarks[0].Number);
  Assert.AreEqual(0, Integer(Length(FTrace.MarksOnLine(cFile, 13))));
end;

procedure TAtlasPathTraceTests.AMultiLineStepRunsToTheEndOfItsFirstLine;
var
  mProblem: TAtlasProblem;
begin
  mProblem := FindingWithPath;
  mProblem.Path[0].EndLine := 12;
  mProblem.Path[0].EndCharacter := 5;
  FTrace.Start(cFile, mProblem, False);
  Assert.AreEqual(High(Integer), FTrace.Marks(cFile)[0].EndCharacter);
end;

procedure TAtlasPathTraceTests.NoMarksWithoutAWay;
begin
  Assert.AreEqual(0, Integer(Length(FTrace.Marks(cFile))));
  Assert.IsFalse(FTrace.Active);
  Assert.AreEqual(0, Integer(FTrace.Count));
  Assert.IsFalse(FTrace.Next);
  Assert.IsFalse(FTrace.Previous);
  FTrace.Start(cFile, FindingWithPath, False);
  FTrace.Stop;
  Assert.AreEqual(0, Integer(Length(FTrace.Marks(cFile))));
end;

procedure TAtlasPathTraceTests.BarStepsThroughTheWayAndStopsAtTheEnds;
begin
  FTrace.Start(cFile, FindingWithPath, False);
  Assert.AreEqual(4, Integer(FTrace.Count));
  Assert.AreEqual(0, FTrace.Step);
  Assert.IsFalse(FTrace.CanPrevious, 'am Anfang kein Zurück');
  Assert.IsTrue(FTrace.CanNext);
  Assert.IsFalse(FTrace.Previous);
  Assert.IsTrue(FTrace.Next);
  Assert.IsTrue(FTrace.Next);
  Assert.IsTrue(FTrace.Next);
  Assert.AreEqual(3, FTrace.Step);
  Assert.IsFalse(FTrace.CanNext, 'am Ende kein Weiter');
  Assert.IsFalse(FTrace.Next);
  Assert.AreEqual(3, FTrace.Step);
  Assert.IsTrue(FTrace.Previous);
  Assert.AreEqual(2, FTrace.Step);
  Assert.AreEqual('Schleife 0× durchlaufen', FTrace.Current.Message);
end;

procedure TAtlasPathTraceTests.CurrentMarkMovesWithTheStep;
var
  mMarks: TArray<TAtlasPathMark>;
begin
  FTrace.Start(cFile, FindingWithPath, False);
  FTrace.Next;
  mMarks := FTrace.Marks(cFile);
  Assert.IsFalse(mMarks[0].Current);
  Assert.IsTrue(mMarks[1].Current);
  Assert.IsFalse(mMarks[2].Current);
end;

procedure TAtlasPathTraceTests.StepFileNameIsTheCheckedUnitOrTheNamedOne;
var
  mProblem: TAtlasProblem;
begin
  mProblem := FindingWithPath;
  mProblem.Path[2].Uri := TLspUris.FromPath('C:\P\B.pas');
  FTrace.Start(cFile, mProblem, False);
  Assert.AreEqual(cFile, FTrace.StepFileName(0));
  Assert.IsTrue(SameText('C:\P\B.pas', FTrace.StepFileName(2)));
  Assert.AreEqual('', FTrace.StepFileName(4));
  Assert.AreEqual('', FTrace.StepFileName(-1));
end;

procedure TAtlasPathTraceTests.AWayWithOneStepIsNotShown;
var
  mProblem: TAtlasProblem;
begin
  mProblem := FindingWithPath;
  SetLength(mProblem.Path, 1);
  Assert.IsFalse(TAtlasPathTrace.HasPath(mProblem));
  FTrace.Start(cFile, mProblem, True);
  Assert.IsFalse(FTrace.Active);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 14, [mProblem], True));
end;

procedure TAtlasPathTraceTests.CaretOnAFindingWithAWayShowsIt;
begin
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Started, FTrace.Follow(cFile, 14, [FindingWithPath], True));
  Assert.IsTrue(FTrace.Active);
  Assert.IsFalse(FTrace.Pinned);
  Assert.AreEqual(4, Integer(FTrace.Count));
  Assert.AreEqual(4, Integer(Length(FTrace.Marks(cFile))));
end;

procedure TAtlasPathTraceTests.CaretOnAFindingWithoutAWayShowsNothing;
var
  mProblem: TAtlasProblem;
begin
  mProblem := FindingWithPath;
  mProblem.Path := nil;
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 14, [mProblem], True));
  Assert.IsFalse(FTrace.Active);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 3, nil, True));
end;

procedure TAtlasPathTraceTests.TheWayStaysOnTheFindingAndOnItsStepLines;
begin
  FTrace.Follow(cFile, 14, [FindingWithPath], True);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 14, [FindingWithPath], True),
    'noch auf dem Befund');
  // Die Leiste springt zu einem Schritt; dort liegt kein Befund, aber die Zeile gehört zum Weg.
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 11, nil, True),
    'auf einer Schrittzeile');
  Assert.IsTrue(FTrace.Active);
end;

procedure TAtlasPathTraceTests.TheWayEndsWhenTheCaretLeaves;
begin
  FTrace.Follow(cFile, 14, [FindingWithPath], True);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Ended, FTrace.Follow(cFile, 30, nil, True));
  Assert.IsFalse(FTrace.Active);
  Assert.AreEqual(0, Integer(Length(FTrace.Marks(cFile))));
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 30, nil, True));
  // Zurück auf den Befund: erscheint neu.
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Started, FTrace.Follow(cFile, 14, [FindingWithPath], True));
end;

procedure TAtlasPathTraceTests.EscapeHidesTheWayUntilTheCaretHasLeftTheFinding;
begin
  FTrace.Follow(cFile, 14, [FindingWithPath], True);
  FTrace.Stop;
  Assert.IsFalse(FTrace.Active);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 14, [FindingWithPath], True),
    'auf demselben Befund bleibt er aus');
  Assert.IsFalse(FTrace.Active);
  FTrace.Follow(cFile, 30, nil, True);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Started, FTrace.Follow(cFile, 14, [FindingWithPath], True),
    'nach dem Verlassen erscheint er wieder');
end;

procedure TAtlasPathTraceTests.AnotherFindingWithAWayTakesOver;
var
  mOther: TAtlasProblem;
begin
  FTrace.Follow(cFile, 14, [FindingWithPath], True);
  mOther := FindingWithPath(40, 'uninitialized');
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Started, FTrace.Follow(cFile, 40, [mOther], True));
  Assert.AreEqual('uninitialized', FTrace.Problem.Code);
  Assert.AreEqual(0, FTrace.Step, 'beginnt beim ersten Schritt');
end;

procedure TAtlasPathTraceTests.APinnedWayStaysUntilItIsClosed;
begin
  FTrace.Start(cFile, FindingWithPath, True);
  Assert.IsTrue(FTrace.Pinned);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 99, nil, True));
  Assert.IsTrue(FTrace.Active);
  FTrace.Stop;
  Assert.IsFalse(FTrace.Active);
  Assert.IsFalse(FTrace.Pinned);
end;

procedure TAtlasPathTraceTests.WithTheSettingOffNothingAppearsAndAShownWayEnds;
begin
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Unchanged, FTrace.Follow(cFile, 14, [FindingWithPath], False));
  Assert.IsFalse(FTrace.Active);
  FTrace.Follow(cFile, 14, [FindingWithPath], True);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Ended, FTrace.Follow(cFile, 14, [FindingWithPath], False));
  FTrace.Start(cFile, FindingWithPath, True);
  Assert.AreEqual<TAtlasPathFollow>(TAtlasPathFollow.Ended, FTrace.Follow(cFile, 14, [FindingWithPath], False),
    'auch ein angehefteter');
end;

end.
