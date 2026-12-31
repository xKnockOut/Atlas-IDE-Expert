unit Atlas.ToolsApi.Editor.GutterCanvas.Tests;

// Tests für die Zeichenfläche der Rinne auf einem Bild der VCL.

interface

uses
  DUnitX.TestFramework,
  Vcl.Graphics;

type
  [TestFixture]
  TAtlasGutterCanvasTests = class
  private
    FBitmap: TBitmap;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Grund kommt vom Pixel innen neben der Ecke.</summary>
    [Test]
    procedure BackIsReadBesideCorner;
    [Test]
    procedure BarFillsRectWithoutBorder;
    /// <summary>Halb gefüllt ist die linke Hälfte, hohl bleibt die Mitte frei.</summary>
    [Test]
    procedure CircleFillsLeftHalfOrNothing;
    /// <summary>Die Fläche gehört dem Editor: Stift, Pinsel und Schrift gelten danach wie vorher.</summary>
    [Test]
    procedure RestoresPenBrushAndFont;
  end;

implementation

uses
  System.Types,
  System.UITypes,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.ToolsApi.Editor.GutterCanvas;

const
  cSize = 40;
  cInk = $0000FF;

{ TAtlasGutterCanvasTests }

procedure TAtlasGutterCanvasTests.Setup;
begin
  FBitmap := TBitmap.Create;
  FBitmap.PixelFormat := pf32bit;
  FBitmap.SetSize(cSize, cSize);
  FBitmap.Canvas.Brush.Color := clWhite;
  FBitmap.Canvas.FillRect(TRect.Create(0, 0, cSize, cSize));
end;

procedure TAtlasGutterCanvasTests.TearDown;
begin
  FBitmap.Free;
  FBitmap := nil;
end;

procedure TAtlasGutterCanvasTests.BackIsReadBesideCorner;
var
  mCanvas: IAtlasGutterCanvas;
begin
  FBitmap.Canvas.Pixels[11, 21] := $123456;
  mCanvas := TAtlasGutterCanvas.Create(FBitmap.Canvas, TPoint.Create(10, 20));
  Assert.IsTrue(mCanvas.Back = $123456);
end;

procedure TAtlasGutterCanvasTests.BarFillsRectWithoutBorder;
var
  mCanvas: IAtlasGutterCanvas;
begin
  mCanvas := TAtlasGutterCanvas.Create(FBitmap.Canvas, TPoint.Create(0, 0));
  mCanvas.Bar(TRect.Create(10, 10, 14, 30), cInk);
  Assert.IsTrue(FBitmap.Canvas.Pixels[10, 10] = cInk);
  Assert.IsTrue(FBitmap.Canvas.Pixels[13, 29] = cInk);
  Assert.IsTrue(FBitmap.Canvas.Pixels[14, 20] = clWhite);
  Assert.IsTrue(FBitmap.Canvas.Pixels[12, 30] = clWhite);
end;

procedure TAtlasGutterCanvasTests.CircleFillsLeftHalfOrNothing;
var
  mCanvas: IAtlasGutterCanvas;
begin
  mCanvas := TAtlasGutterCanvas.Create(FBitmap.Canvas, TPoint.Create(0, 0));
  mCanvas.Circle(TRect.Create(0, 0, 20, 20), cInk, TAtlasGutterFill.LeftHalf);
  Assert.IsTrue(FBitmap.Canvas.Pixels[5, 10] = cInk);
  Assert.IsTrue(FBitmap.Canvas.Pixels[15, 10] = clWhite);
  mCanvas.Circle(TRect.Create(20, 20, 40, 40), cInk, TAtlasGutterFill.Hollow);
  Assert.IsTrue(FBitmap.Canvas.Pixels[30, 30] = clWhite);
  Assert.IsTrue(FBitmap.Canvas.Pixels[25, 30] = clWhite);
end;

procedure TAtlasGutterCanvasTests.RestoresPenBrushAndFont;
var
  mCanvas: IAtlasGutterCanvas;
begin
  FBitmap.Canvas.Pen.Color := clGreen;
  FBitmap.Canvas.Pen.Width := 3;
  FBitmap.Canvas.Brush.Color := clYellow;
  FBitmap.Canvas.Font.Color := clNavy;
  FBitmap.Canvas.Font.Style := [];
  mCanvas := TAtlasGutterCanvas.Create(FBitmap.Canvas, TPoint.Create(0, 0));
  mCanvas.Circle(TRect.Create(0, 0, 20, 20), cInk, TAtlasGutterFill.Hollow);
  mCanvas.Caption(TRect.Create(0, 0, 20, 20), '7', 10, cInk);
  Assert.IsTrue(FBitmap.Canvas.Pen.Color = clGreen);
  Assert.AreEqual(3, FBitmap.Canvas.Pen.Width);
  Assert.IsTrue(FBitmap.Canvas.Brush.Color = clYellow);
  Assert.IsTrue(FBitmap.Canvas.Brush.Style = bsSolid);
  Assert.IsTrue(FBitmap.Canvas.Font.Color = clNavy);
  Assert.IsTrue(FBitmap.Canvas.Font.Style = []);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGutterCanvasTests);

end.
