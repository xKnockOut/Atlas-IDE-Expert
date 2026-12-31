unit Atlas.IDE.Welcome.Page.Hosting.Flow.Tests;

// Tests der Lage der Bereiche auf der Fläche der Willkommensseite (#767): Spaltenbreite, Plätze, Ziel und
// Einfügelinie beim Ziehen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeFlowTests = class
  public
    [Test]
    procedure WideSectionStartsBelowBothColumns;
    [Test]
    procedure DropTargetAndInsertLine;
    [Test]
    procedure FitsColumnsToWidth;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Hosting.Flow;

function Cell(const AId: string; ASpan: Integer): TAtlasWelcomeCell;
begin
  Result := TAtlasWelcomeCell.Create(AId, ASpan);
end;

{ TAtlasWelcomeFlowTests }

const
  cClientWidth = 412;
  cGap = 12;
  cMinWidth = 120;

function FlowCells: TAtlasWelcomeCells;
begin
  // Links a und der zweispaltige w, rechts b.
  Result := [[Cell('a', 1), Cell('w', 2)], [Cell('b', 1)]];
end;

function FlowHeight(const AId: string): Integer;
begin
  if AId = 'a' then
  begin
    Result := 100;
  end
  else if AId = 'b' then
  begin
    Result := 50;
  end
  else
  begin
    Result := 40;
  end;
end;

function Placed: TArray<TAtlasWelcomePlaced>;
begin
  Result := TAtlasWelcomeFlow.Place(FlowCells, cClientWidth, cGap, cMinWidth,
    function(const AId: string; AWidth: Integer): Integer
    begin
      Result := FlowHeight(AId);
    end);
end;

{ TAtlasWelcomeFlowTests }

procedure TAtlasWelcomeFlowTests.WideSectionStartsBelowBothColumns;
var
  mItems: TArray<TAtlasWelcomePlaced>;
  mWide, mRight: TAtlasWelcomePlaced;
begin
  Assert.AreEqual(188, TAtlasWelcomeFlow.ColumnWidth(2, cClientWidth, cGap, cMinWidth));
  mItems := Placed;
  Assert.AreEqual(3, Integer(Length(mItems)));
  mRight := mItems[TAtlasWelcomeFlow.IndexOf(mItems, 'b')];
  Assert.AreEqual(212, mRight.Left);
  Assert.AreEqual(cGap, mRight.Top);
  mWide := mItems[TAtlasWelcomeFlow.IndexOf(mItems, 'w')];
  Assert.AreEqual(2, mWide.Span);
  Assert.AreEqual(cGap + 100 + cGap, mWide.Top, 'unter dem tieferen Ende beider Spalten');
  Assert.AreEqual(2 * 188 + cGap, mWide.Width);
  Assert.AreEqual(-1, TAtlasWelcomeFlow.IndexOf(mItems, 'x'));
  // Die Spalte mit dem höchsten Ende (ohne w): rechts.
  Assert.AreEqual(1, TAtlasWelcomeFlow.ShortestColumn(FlowCells, Copy(mItems, 0, 2), cGap));
end;

procedure TAtlasWelcomeFlowTests.DropTargetAndInsertLine;
var
  mItems: TArray<TAtlasWelcomePlaced>;
  mArea: TAtlasWelcomeArea;
  mDrop: TAtlasWelcomeDrop;
  mLine: TAtlasWelcomeInsertLine;
begin
  mItems := Placed;
  mArea := TAtlasWelcomeArea.Create(cClientWidth, cGap, cMinWidth);
  // Über der Mitte von b in der rechten Spalte: davor.
  mDrop := TAtlasWelcomeFlow.DropTarget(FlowCells, mItems, mArea, 250, 20, 'a');
  Assert.AreEqual(1, mDrop.Column);
  Assert.AreEqual('b', mDrop.Before);
  // Darunter: ans Ende.
  mDrop := TAtlasWelcomeFlow.DropTarget(FlowCells, mItems, mArea, 250, 200, 'a');
  Assert.AreEqual('', mDrop.Before);
  // Der gezogene Bereich selbst zählt nicht.
  mDrop := TAtlasWelcomeFlow.DropTarget(FlowCells, mItems, mArea, 20, 20, 'a');
  Assert.AreEqual(0, mDrop.Column);
  Assert.AreEqual('w', mDrop.Before);
  mLine := TAtlasWelcomeFlow.InsertLine(FlowCells, mItems, mArea, 1, 'b');
  Assert.AreEqual(212, mLine.Left);
  Assert.AreEqual(cGap - cGap div 2, mLine.Top);
  Assert.AreEqual(188, mLine.Width);
  mLine := TAtlasWelcomeFlow.InsertLine(FlowCells, mItems, mArea, 0, '');
  Assert.AreEqual(cGap + 100 + cGap + 40 + cGap div 2, mLine.Top, 'unter dem letzten Bereich');
end;

procedure TAtlasWelcomeFlowTests.FitsColumnsToWidth;
begin
  Assert.AreEqual(2, TAtlasWelcomeFlow.FitColumns(3, 300, cGap, cMinWidth));
  Assert.AreEqual(1, TAtlasWelcomeFlow.FitColumns(3, 100, cGap, cMinWidth));
  Assert.AreEqual(3, TAtlasWelcomeFlow.FitColumns(3, 1000, cGap, cMinWidth));
  Assert.AreEqual(0, TAtlasWelcomeFlow.ColumnAt(5, 2, cClientWidth, cGap, cMinWidth));
  Assert.AreEqual(1, TAtlasWelcomeFlow.ColumnAt(250, 2, cClientWidth, cGap, cMinWidth));
  Assert.AreEqual(1, TAtlasWelcomeFlow.ColumnAt(5000, 2, cClientWidth, cGap, cMinWidth));
  Assert.AreEqual(212, TAtlasWelcomeFlow.ColumnLeft(1, 2, cClientWidth, cGap, cMinWidth));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeFlowTests);

end.
