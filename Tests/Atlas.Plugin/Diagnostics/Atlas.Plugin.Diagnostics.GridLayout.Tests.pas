/// <summary>Tests für Atlas.Plugin.Diagnostics.GridLayout: Spaltenkanten mit beliebiger Restspalte, Zeilenwahl mit der
/// Tastatur und Bildlauf zur gewählten Zeile (#4016).</summary>
unit Atlas.Plugin.Diagnostics.GridLayout.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.Plugin')]
  TAtlasGridLayoutTests = class
  public
    [Test]
    procedure FirstColumnTakesTheRest;
    [Test]
    procedure MiddleColumnTakesTheRest;
    [Test]
    procedure NarrowTableShrinksTheFixedColumns;
    [Test]
    procedure ServerTabFitsTheStartSize;
    [Test]
    procedure UnknownFillColumnMeansTheFirst;
    [Test]
    procedure NoColumnsNoSpans;
    [Test]
    procedure ColumnUnderTheMouse;
    [Test]
    procedure LeastWidthHoldsAllMinimumWidths;
    [Test]
    procedure BoxFillsTheWidthBesideTheScrollBar;
    [Test]
    procedure TabsWrapIntoRows;
    [Test]
    procedure TabWiderThanTheBarKeepsItsRow;
    [Test]
    procedure ArrowsMoveByOneRow;
    [Test]
    procedure ArrowsStopAtTheEnds;
    [Test]
    procedure FirstKeySelectsTheFirstRow;
    [Test]
    procedure PageKeysMoveByOnePage;
    [Test]
    procedure HomeAndEndReachTheEnds;
    [Test]
    procedure EmptyTableHasNoRow;
    [Test]
    procedure VisibleRowKeepsTheScrollPosition;
    [Test]
    procedure HiddenRowScrollsIntoView;
    [Test]
    procedure FirstRowShowsTheHeader;
    [Test]
    procedure RowsInsideTheClipOnly;
    [Test]
    procedure WheelNotchMovesByItsLines;
    [Test]
    procedure WheelCollectsSmallSteps;
    [Test]
    procedure WheelByPagesOrNotAtAll;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.GridLayout;

const
  cRowHeight = 20;

/// <summary>Zeile nach der Bewegung AMove ab ARow in zehn Zeilen mit vier Zeilen je Seite.</summary>
function After(AMove: TAtlasGridMove; ARow: Integer): Integer;
begin
  Result := TAtlasGridLayout.RowAfter(AMove, ARow, 10, 4);
end;

procedure TAtlasGridLayoutTests.FirstColumnTakesTheRest;
var
  mSpans: TArray<TPoint>;
begin
  mSpans := TAtlasGridLayout.Spans(TArray<Integer>.Create(0, 100, 50), 500, 160, 40);
  Assert.AreEqual(0, mSpans[0].X);
  Assert.AreEqual(350, mSpans[0].Y);
  Assert.AreEqual(350, mSpans[1].X);
  Assert.AreEqual(450, mSpans[1].Y);
  Assert.AreEqual(500, mSpans[2].Y);
end;

procedure TAtlasGridLayoutTests.MiddleColumnTakesTheRest;
var
  mSpans: TArray<TPoint>;
begin
  mSpans := TAtlasGridLayout.Spans(TArray<Integer>.Create(90, 100, 0, 110), 600, 2, 160, 40);
  Assert.AreEqual(0, mSpans[0].X);
  Assert.AreEqual(90, mSpans[0].Y);
  Assert.AreEqual(190, mSpans[1].Y);
  Assert.AreEqual(490, mSpans[2].Y, 'Rest: 600 - 90 - 100 - 110');
  Assert.AreEqual(600, mSpans[3].Y);
end;

procedure TAtlasGridLayoutTests.NarrowTableShrinksTheFixedColumns;
var
  mSpans: TArray<TPoint>;
  mIndex: Integer;
begin
  // Tabelle „Je Version“ bei der kleinsten Breite des Reiters.
  mSpans := TAtlasGridLayout.Spans(TArray<Integer>.Create(0, 50, 70, 90, 100, 80, 100), 300, 0, 80, 36);
  Assert.AreEqual(80, mSpans[0].Y, 'Restspalte behält ihr Minimum');
  for mIndex := 1 to High(mSpans) do
  begin
    Assert.AreEqual(mSpans[mIndex - 1].Y, mSpans[mIndex].X, 'lückenlos');
    Assert.IsTrue(mSpans[mIndex].Y - mSpans[mIndex].X >= 36, 'Mindestbreite');
  end;
  Assert.IsTrue(mSpans[High(mSpans)].Y <= 300, 'endet am Rand: ' + IntToStr(mSpans[High(mSpans)].Y));
end;

procedure TAtlasGridLayoutTests.ServerTabFitsTheStartSize;
var
  mWidths: TArray<Integer>;
  mSpans: TArray<TPoint>;
  mIndex: Integer;
begin
  // Spalten des Reiters „Server“: 64 + 72 + 72 + 150 + 120 + 90 + 60 = 628 feste Pixel.
  mWidths := TArray<Integer>.Create(0, 64, 72, 72, 150, 120, 90, 60);
  mSpans := TAtlasGridLayout.Spans(mWidths, 600, 160, 40);
  Assert.AreEqual(160, mSpans[0].Y, 'Anfrage behält ihr Minimum');
  for mIndex := 1 to High(mSpans) do
  begin
    Assert.AreEqual(mSpans[mIndex - 1].Y, mSpans[mIndex].X, 'lückenlos');
    Assert.IsTrue(mSpans[mIndex].Y - mSpans[mIndex].X >= 40, 'Mindestbreite');
    Assert.IsTrue(mSpans[mIndex].Y - mSpans[mIndex].X <= mWidths[mIndex], 'höchstens die feste Breite');
  end;
  Assert.IsTrue(mSpans[High(mSpans)].Y <= 600, 'endet am Rand: ' + IntToStr(mSpans[High(mSpans)].Y));
end;

procedure TAtlasGridLayoutTests.UnknownFillColumnMeansTheFirst;
var
  mSpans: TArray<TPoint>;
begin
  mSpans := TAtlasGridLayout.Spans(TArray<Integer>.Create(0, 100), 300, 7, 50, 40);
  Assert.AreEqual(200, mSpans[0].Y);
end;

procedure TAtlasGridLayoutTests.NoColumnsNoSpans;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasGridLayout.Spans(nil, 300, 0, 50, 40))));
end;

procedure TAtlasGridLayoutTests.ColumnUnderTheMouse;
var
  mSpans: TArray<TPoint>;
begin
  mSpans := TAtlasGridLayout.Spans(TArray<Integer>.Create(0, 100, 50), 500, 160, 40);
  Assert.AreEqual(0, TAtlasGridLayout.ColumnAt(mSpans, 0));
  Assert.AreEqual(0, TAtlasGridLayout.ColumnAt(mSpans, 349));
  Assert.AreEqual(1, TAtlasGridLayout.ColumnAt(mSpans, 350), 'die linke Kante gehört zur Spalte');
  Assert.AreEqual(2, TAtlasGridLayout.ColumnAt(mSpans, 499));
  Assert.AreEqual(-1, TAtlasGridLayout.ColumnAt(mSpans, 500));
  Assert.AreEqual(-1, TAtlasGridLayout.ColumnAt(mSpans, -1));
  Assert.AreEqual(-1, TAtlasGridLayout.ColumnAt(nil, 0));
end;

procedure TAtlasGridLayoutTests.LeastWidthHoldsAllMinimumWidths;
var
  mSpans: TArray<TPoint>;
begin
  Assert.AreEqual(160 + 40 + 30, TAtlasGridLayout.LeastWidth(TArray<Integer>.Create(0, 100, 30), 0, 160, 40));
  Assert.AreEqual(40 + 160 + 40, TAtlasGridLayout.LeastWidth(TArray<Integer>.Create(90, 0, 110), 1, 160, 40));
  // Bei dieser Breite ragt nichts über den Rand, darunter schon.
  mSpans := TAtlasGridLayout.Spans(TArray<Integer>.Create(90, 0, 110), 240, 1, 160, 40);
  Assert.AreEqual(240, mSpans[2].Y);
  mSpans := TAtlasGridLayout.Spans(TArray<Integer>.Create(90, 0, 110), 230, 1, 160, 40);
  Assert.AreEqual(240, mSpans[2].Y);
end;

procedure TAtlasGridLayoutTests.BoxFillsTheWidthBesideTheScrollBar;
begin
  Assert.AreEqual(500, TAtlasGridLayout.BoxWidth(500, 200, 80, 300, 17));
  Assert.AreEqual(483, TAtlasGridLayout.BoxWidth(500, 200, 620, 300, 17), 'der senkrechte Rollbalken nimmt Platz');
  Assert.AreEqual(300, TAtlasGridLayout.BoxWidth(250, 200, 80, 300, 17), 'schmaler rollt es waagerecht');
  Assert.AreEqual(300, TAtlasGridLayout.BoxWidth(310, 200, 620, 300, 17));
end;

procedure TAtlasGridLayoutTests.TabsWrapIntoRows;
var
  mRects: TArray<TRect>;
begin
  mRects := TAtlasTabLayout.Rects(TArray<Integer>.Create(100, 80, 120, 60), 300, 26);
  Assert.AreEqual(4, Integer(Length(mRects)));
  Assert.IsTrue(mRects[0] = TRect.Create(0, 0, 100, 26));
  Assert.IsTrue(mRects[2] = TRect.Create(180, 0, 300, 26), 'passt genau');
  Assert.IsTrue(mRects[3] = TRect.Create(0, 26, 60, 52), 'zweite Zeile');
  mRects := TAtlasTabLayout.Rects(TArray<Integer>.Create(100, 80, 120, 60), 360, 26);
  Assert.AreEqual(26, mRects[3].Bottom, 'breit genug: eine Zeile');
  Assert.AreEqual(0, Integer(Length(TAtlasTabLayout.Rects(nil, 300, 26))));
end;

procedure TAtlasGridLayoutTests.TabWiderThanTheBarKeepsItsRow;
var
  mRects: TArray<TRect>;
begin
  mRects := TAtlasTabLayout.Rects(TArray<Integer>.Create(200, 50), 120, 26);
  Assert.IsTrue(mRects[0] = TRect.Create(0, 0, 200, 26), 'nicht über einer leeren Zeile');
  Assert.IsTrue(mRects[1] = TRect.Create(0, 26, 50, 52));
end;

procedure TAtlasGridLayoutTests.ArrowsMoveByOneRow;
begin
  Assert.AreEqual(4, After(TAtlasGridMove.Down, 3));
  Assert.AreEqual(2, After(TAtlasGridMove.Up, 3));
end;

procedure TAtlasGridLayoutTests.ArrowsStopAtTheEnds;
begin
  Assert.AreEqual(9, After(TAtlasGridMove.Down, 9));
  Assert.AreEqual(0, After(TAtlasGridMove.Up, 0));
end;

procedure TAtlasGridLayoutTests.FirstKeySelectsTheFirstRow;
begin
  Assert.AreEqual(0, After(TAtlasGridMove.Down, -1));
  Assert.AreEqual(0, After(TAtlasGridMove.Up, -1));
end;

procedure TAtlasGridLayoutTests.PageKeysMoveByOnePage;
begin
  Assert.AreEqual(5, After(TAtlasGridMove.PageDown, 1));
  Assert.AreEqual(9, After(TAtlasGridMove.PageDown, 8));
  Assert.AreEqual(4, After(TAtlasGridMove.PageUp, 8));
  Assert.AreEqual(0, After(TAtlasGridMove.PageUp, 2));
end;

procedure TAtlasGridLayoutTests.HomeAndEndReachTheEnds;
begin
  Assert.AreEqual(0, After(TAtlasGridMove.First, 7));
  Assert.AreEqual(9, After(TAtlasGridMove.Last, 2));
end;

procedure TAtlasGridLayoutTests.EmptyTableHasNoRow;
begin
  Assert.AreEqual(-1, TAtlasGridLayout.RowAfter(TAtlasGridMove.Down, -1, 0, 4));
  Assert.AreEqual(-1, TAtlasGridLayout.RowAfter(TAtlasGridMove.First, -1, 0, 4));
end;

procedure TAtlasGridLayoutTests.VisibleRowKeepsTheScrollPosition;
begin
  // Zeile 3 liegt bei 80 bis 100, gezeigt wird 40 bis 140.
  Assert.AreEqual(40, TAtlasGridLayout.ScrollTo(3, cRowHeight, 40, 100));
end;

procedure TAtlasGridLayoutTests.HiddenRowScrollsIntoView;
begin
  Assert.AreEqual(100, TAtlasGridLayout.ScrollTo(8, cRowHeight, 0, 100), 'nach unten: Zeile endet am unteren Rand');
  Assert.AreEqual(60, TAtlasGridLayout.ScrollTo(2, cRowHeight, 120, 100), 'nach oben: Zeile beginnt am oberen Rand');
end;

procedure TAtlasGridLayoutTests.FirstRowShowsTheHeader;
begin
  Assert.AreEqual(0, TAtlasGridLayout.ScrollTo(0, cRowHeight, 120, 100));
end;

procedure TAtlasGridLayoutTests.RowsInsideTheClipOnly;
var
  mRows: TPoint;
begin
  // Kopfzeile 0 bis 20, Zeile 0 bei 20 bis 40.
  mRows := TAtlasGridLayout.RowsIn(45, 85, cRowHeight, 1000);
  Assert.AreEqual(1, mRows.X, 'angeschnittene Zeile oben');
  Assert.AreEqual(3, mRows.Y, 'angeschnittene Zeile unten');
  mRows := TAtlasGridLayout.RowsIn(0, 5000, cRowHeight, 3);
  Assert.AreEqual(0, mRows.X);
  Assert.AreEqual(2, mRows.Y, 'nie mehr als vorhanden');
end;

procedure TAtlasGridLayoutTests.WheelNotchMovesByItsLines;
var
  mRest: Integer;
begin
  mRest := 0;
  Assert.AreEqual(3 * cRowHeight, TAtlasGridLayout.WheelPixels(mRest, -120, 3, cRowHeight, 100), 'nach unten');
  Assert.AreEqual(-6 * cRowHeight, TAtlasGridLayout.WheelPixels(mRest, 240, 3, cRowHeight, 100), 'nach oben');
  Assert.AreEqual(0, mRest);
end;

procedure TAtlasGridLayoutTests.WheelCollectsSmallSteps;
var
  mIndex, mRest, mSum: Integer;
begin
  mRest := 0;
  mSum := 0;
  for mIndex := 1 to 120 do
  begin
    Inc(mSum, TAtlasGridLayout.WheelPixels(mRest, -1, 3, cRowHeight, 100));
  end;
  Assert.AreEqual(3 * cRowHeight, mSum, 'viele kleine Schritte wie eine Raste');
  TAtlasGridLayout.WheelPixels(mRest, -1, 3, cRowHeight, 100);
  Assert.AreEqual(-3 * cRowHeight, TAtlasGridLayout.WheelPixels(mRest, 120, 3, cRowHeight, 100),
    'andere Richtung: ohne den alten Rest');
end;

procedure TAtlasGridLayoutTests.WheelByPagesOrNotAtAll;
var
  mRest: Integer;
begin
  mRest := 0;
  Assert.AreEqual(100, TAtlasGridLayout.WheelPixels(mRest, -120, -1, cRowHeight, 100), 'WHEEL_PAGESCROLL: eine Seite');
  Assert.AreEqual(0, TAtlasGridLayout.WheelPixels(mRest, -120, 0, cRowHeight, 100), 'in Windows abgeschaltet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGridLayoutTests);

end.
