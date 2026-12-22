/// Tests für die gezeichneten Marken der Rinne (#507, #898): Atlas.IDE.VersionControl.LineChanges.Hosting.MarkRows.
unit Atlas.IDE.VersionControl.LineChanges.Hosting.MarkRows.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LineChanges.Hosting.MarkRows;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineMarkRowsTests = class
  private
    FRows: TAtlasLineMarkRows;
    /// <summary>Marke der Editorzeile ARow (20 Pixel hoch) für die Änderung AChange.</summary>
    procedure Paint(ARow, AChange, ATopRow: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ClickFindsTheRow;
    [Test]
    procedure RemovedRowIsGone;
    [Test]
    procedure BlockSpansItsVisibleRows;
    [Test]
    procedure RowsFromBeforeScrollingDoNotCount;
  end;

implementation

uses
  System.SysUtils,
  System.Types;

const
  cHeight = 20;
  cTopRow = 100;
  cTextLeft = 57;

{ TAtlasLineMarkRowsTests }

procedure TAtlasLineMarkRowsTests.Setup;
begin
  FRows := TAtlasLineMarkRows.Create;
end;

procedure TAtlasLineMarkRowsTests.TearDown;
begin
  FreeAndNil(FRows);
end;

procedure TAtlasLineMarkRowsTests.Paint(ARow, AChange, ATopRow: Integer);
var
  mRow: TAtlasMarkRow;
begin
  mRow := Default(TAtlasMarkRow);
  mRow.FileName := 'Kasse.pas';
  mRow.Line := ARow - 1;
  mRow.Change := AChange;
  mRow.TopRow := ATopRow;
  mRow.Rect := TRect.Create(40, (ARow - ATopRow) * cHeight, 48, (ARow - ATopRow + 1) * cHeight);
  mRow.Code := TRect.Create(50, mRow.Rect.Top, 700, mRow.Rect.Bottom);
  mRow.TextLeft := cTextLeft;
  FRows.Put(ARow, mRow);
end;

procedure TAtlasLineMarkRowsTests.ClickFindsTheRow;
var
  mRow: TAtlasMarkRow;
begin
  Paint(cTopRow, 0, cTopRow);
  Paint(cTopRow + 2, 1, cTopRow);
  Assert.IsTrue(FRows.At(44, 2 * cHeight + 5, mRow));
  Assert.AreEqual(1, mRow.Change);
  Assert.IsFalse(FRows.At(44, cHeight + 5, mRow), 'Zeile ohne Marke');
  Assert.IsFalse(FRows.At(60, 5, mRow), 'neben der Marke');
end;

procedure TAtlasLineMarkRowsTests.RemovedRowIsGone;
var
  mRow: TAtlasMarkRow;
begin
  Paint(cTopRow, 0, cTopRow);
  FRows.Remove(cTopRow);
  Assert.IsFalse(FRows.At(44, 5, mRow));
  Paint(cTopRow, 0, cTopRow);
  FRows.Clear;
  Assert.IsFalse(FRows.At(44, 5, mRow));
end;

procedure TAtlasLineMarkRowsTests.BlockSpansItsVisibleRows;
var
  mBlock: TAtlasMarkBlock;
begin
  Paint(cTopRow + 5, 1, cTopRow);
  Paint(cTopRow + 3, 1, cTopRow);
  Paint(cTopRow + 4, 1, cTopRow);
  Paint(cTopRow + 8, 2, cTopRow);
  Assert.IsTrue(FRows.Block(1, cTopRow, mBlock));
  Assert.AreEqual(3 * cHeight, mBlock.Top);
  Assert.AreEqual(6 * cHeight, mBlock.Bottom);
  Assert.AreEqual(cHeight, mBlock.RowHeight);
  Assert.AreEqual(cTextLeft, mBlock.TextLeft);
  Assert.AreEqual(50, mBlock.CodeLeft);
  Assert.AreEqual(700, mBlock.CodeRight);
  Assert.IsFalse(FRows.Block(0, cTopRow, mBlock), 'nicht im Bild');
end;

procedure TAtlasLineMarkRowsTests.RowsFromBeforeScrollingDoNotCount;
var
  mBlock: TAtlasMarkBlock;
begin
  Paint(cTopRow + 5, 1, cTopRow);
  Assert.IsFalse(FRows.Block(1, cTopRow + 1, mBlock));
  Paint(cTopRow + 5, 1, cTopRow + 1);
  Assert.IsTrue(FRows.Block(1, cTopRow + 1, mBlock));
  Assert.AreEqual(4 * cHeight, mBlock.Top);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineMarkRowsTests);

end.
