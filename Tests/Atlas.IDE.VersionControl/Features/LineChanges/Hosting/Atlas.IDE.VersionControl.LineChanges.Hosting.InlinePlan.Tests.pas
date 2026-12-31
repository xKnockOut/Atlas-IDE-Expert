/// Tests für die Rechnung des Inline-Diffs (#898): Atlas.IDE.VersionControl.LineChanges.Hosting.InlinePlan.
unit Atlas.IDE.VersionControl.LineChanges.Hosting.InlinePlan.Tests;

interface

uses
  System.Types,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LineChanges.Hosting.InlinePlan;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasInlineDiffPlanTests = class
  private
    function Room(ABlockTop, ABlockBottom, ARows: Integer): TAtlasInlineRoom;
    procedure CheckPlace(const AExpected: TRect; ARows: Integer; const APlace: TAtlasInlinePlace);
  public
    [Test]
    procedure OldLinesLikeInTheEditor;
    [Test]
    procedure MarksCountColumnsBehindTabs;
    [Test]
    procedure WindowEndsAboveTheBlock;
    [Test]
    procedure WindowBelowWithoutRoomAbove;
    [Test]
    procedure LinesDeletedAtTheEndStandBelow;
    [Test]
    procedure TooManyLinesAreCappedInTheBiggerRoom;
    [Test]
    procedure WindowStaysAboveTheLowerEdge;
    [Test]
    procedure AtMostTheLimitOfLines;
    [Test]
    procedure AddedBlockShowsOnlyTheHeader;
    [Test]
    procedure NarrowEditorWidensTheWindow;
    [Test]
    [TestCase('Down', '2,3,20,8,5')]
    [TestCase('End', '10,3,20,8,12')]
    [TestCase('Start', '1,-3,20,8,0')]
    [TestCase('AllVisible', '0,3,5,8,0')]
    procedure ScrollStaysInside(ATop, ADelta, ACount, AVisible, AExpected: Integer);
    [Test]
    procedure HeaderPutsTheCommandsToTheRight;
    [Test]
    procedure BaseGivesWayInANarrowHeader;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Words;

const
  cRow = 20;
  cHeader = 24;
  cLeft = 50;
  cRight = 800;
  cBottom = 600;

function RangeOf(ALine, AStart, AStop: Integer): TAtlasWordRange;
begin
  Result.Line := ALine;
  Result.Start := AStart;
  Result.Stop := AStop;
end;

/// <summary>Bereiche als Text ("4-9 12-14").</summary>
function SpansText(const ASpans: TArray<TPoint>): string;
var
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mTexts, Length(ASpans));
  for mIndex := 0 to High(ASpans) do
  begin
    mTexts[mIndex] := Format('%d-%d', [ASpans[mIndex].X, ASpans[mIndex].Y]);
  end;
  Result := string.Join(' ', mTexts);
end;

{ TAtlasInlineDiffPlanTests }

function TAtlasInlineDiffPlanTests.Room(ABlockTop, ABlockBottom, ARows: Integer): TAtlasInlineRoom;
begin
  Result.Area := TRect.Create(cLeft, 0, cRight, cBottom);
  Result.BlockTop := ABlockTop;
  Result.BlockBottom := ABlockBottom;
  Result.AtEnd := False;
  Result.RowHeight := cRow;
  Result.HeaderHeight := cHeader;
  Result.HeaderWidth := 400;
  Result.Rows := ARows;
end;

procedure TAtlasInlineDiffPlanTests.CheckPlace(const AExpected: TRect; ARows: Integer;
  const APlace: TAtlasInlinePlace);
begin
  Assert.AreEqual(ARows, APlace.Rows, 'Zeilen');
  Assert.AreEqual(Format('%d,%d,%d,%d', [AExpected.Left, AExpected.Top, AExpected.Right, AExpected.Bottom]),
    Format('%d,%d,%d,%d', [APlace.Bounds.Left, APlace.Bounds.Top, APlace.Bounds.Right, APlace.Bounds.Bottom]));
end;

procedure TAtlasInlineDiffPlanTests.OldLinesLikeInTheEditor;
var
  mLines: TArray<TAtlasInlineLine>;
begin
  mLines := TAtlasInlineDiffPlan.Lines([#9'Alpha := 1;', ''], [RangeOf(0, 1, 6), RangeOf(0, 10, 11)], 4);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual('    Alpha := 1;', mLines[0].Text);
  Assert.AreEqual('4-9 13-14', SpansText(mLines[0].Marks));
  Assert.AreEqual('', mLines[1].Text);
  Assert.AreEqual('', SpansText(mLines[1].Marks));
end;

procedure TAtlasInlineDiffPlanTests.MarksCountColumnsBehindTabs;
begin
  // Ein Tab mitten in der Zeile reicht bis zur nächsten Tabstelle.
  Assert.AreEqual('8-10', SpansText(TAtlasInlineDiffPlan.Spans('ab'#9'cd'#9'ef', [RangeOf(3, 6, 8), RangeOf(4, 0, 1)],
    3, 4)));
end;

procedure TAtlasInlineDiffPlanTests.WindowEndsAboveTheBlock;
begin
  CheckPlace(TRect.Create(cLeft, 300 - cHeader - 3 * cRow, cRight, 300), 3,
    TAtlasInlineDiffPlan.Place(Room(300, 340, 3)));
end;

procedure TAtlasInlineDiffPlanTests.WindowBelowWithoutRoomAbove;
begin
  CheckPlace(TRect.Create(cLeft, 80, cRight, 80 + cHeader + 3 * cRow), 3,
    TAtlasInlineDiffPlan.Place(Room(40, 80, 3)));
end;

procedure TAtlasInlineDiffPlanTests.LinesDeletedAtTheEndStandBelow;
var
  mRoom: TAtlasInlineRoom;
begin
  mRoom := Room(300, 320, 3);
  mRoom.AtEnd := True;
  Assert.AreEqual(320, TAtlasInlineDiffPlan.Place(mRoom).Bounds.Top);
  // Ohne Platz darunter doch darüber.
  mRoom := Room(560, 580, 3);
  mRoom.AtEnd := True;
  Assert.AreEqual(560, TAtlasInlineDiffPlan.Place(mRoom).Bounds.Bottom);
end;

procedure TAtlasInlineDiffPlanTests.TooManyLinesAreCappedInTheBiggerRoom;
begin
  // Oben 200, unten 100 Pixel: acht Zeilen passen über den Block.
  CheckPlace(TRect.Create(cLeft, 200 - cHeader - 8 * cRow, cRight, 200), 8,
    TAtlasInlineDiffPlan.Place(Room(200, 500, 12)));
  // Ohne jeden Platz bleibt eine Zeile, vom oberen Rand an.
  CheckPlace(TRect.Create(cLeft, 0, cRight, cHeader + cRow), 1, TAtlasInlineDiffPlan.Place(Room(0, cBottom, 12)));
end;

procedure TAtlasInlineDiffPlanTests.WindowStaysAboveTheLowerEdge;
begin
  // Der Block beginnt unter dem Rand (die unterste Zeile ist nur angeschnitten).
  Assert.AreEqual(cBottom, TAtlasInlineDiffPlan.Place(Room(cBottom + 40, cBottom + 60, 2)).Bounds.Bottom);
end;

procedure TAtlasInlineDiffPlanTests.AtMostTheLimitOfLines;
begin
  Assert.AreEqual(TAtlasInlineDiffPlan.cMaxRows, TAtlasInlineDiffPlan.Place(Room(590, 600, 5000)).Rows);
end;

procedure TAtlasInlineDiffPlanTests.AddedBlockShowsOnlyTheHeader;
begin
  CheckPlace(TRect.Create(cLeft, 300 - cHeader, cRight, 300), 0, TAtlasInlineDiffPlan.Place(Room(300, 340, 0)));
end;

procedure TAtlasInlineDiffPlanTests.NarrowEditorWidensTheWindow;
var
  mRoom: TAtlasInlineRoom;
begin
  mRoom := Room(300, 340, 0);
  mRoom.Area.Right := cLeft + 200;
  Assert.AreEqual(400, TAtlasInlineDiffPlan.Place(mRoom).Bounds.Width);
end;

procedure TAtlasInlineDiffPlanTests.ScrollStaysInside(ATop, ADelta, ACount, AVisible, AExpected: Integer);
begin
  Assert.AreEqual(AExpected, TAtlasInlineDiffPlan.Scrolled(ATop, ADelta, ACount, AVisible));
end;

procedure TAtlasInlineDiffPlanTests.HeaderPutsTheCommandsToTheRight;
begin
  // Titel, Basis, zwei Befehle; Rand und Abstand 10.
  Assert.AreEqual('10-60 70-170 380-430 440-490', SpansText(TAtlasInlineDiffPlan.Header([50, 100, 50, 50], 500, 10)));
end;

procedure TAtlasInlineDiffPlanTests.BaseGivesWayInANarrowHeader;
begin
  Assert.AreEqual('10-60 70-120 130-180 190-240', SpansText(TAtlasInlineDiffPlan.Header([50, 100, 50, 50], 250, 10)));
  Assert.AreEqual('10-60 60-60 70-120 130-180', SpansText(TAtlasInlineDiffPlan.Header([50, 100, 50, 50], 190, 10)));
  Assert.AreEqual(190, TAtlasInlineDiffPlan.HeaderWidth([50, 100, 50, 50], 10), 'ohne die Basis');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInlineDiffPlanTests);

end.
