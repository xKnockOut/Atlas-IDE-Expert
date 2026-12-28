unit Atlas.Vcl.Controls.StatusDot.Tests;

// Statuspunkt: Lage um eine Mitte und im Quadrat, Farben aus dem Signal, Steuerelement in 96 dpi skaliert.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasStatusDotTests = class
  public
    [Test]
    procedure AroundCenterIsSymmetric;
    [Test]
    procedure InSquareStartsAtCorner;
    [Test]
    procedure PaintUsesFillAndRing;
    [Test]
    procedure ViewScalesSizeAndRepaintsOnKind;
  end;

implementation

uses
  System.Types,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.StatusDot;

{ TAtlasStatusDotTests }

procedure TAtlasStatusDotTests.AroundCenterIsSymmetric;
var
  mRect: TRect;
begin
  mRect := TAtlasStatusDot.AroundCenter(Point(10, 20), 4);
  Assert.AreEqual(6, mRect.Left);
  Assert.AreEqual(16, mRect.Top);
  Assert.AreEqual(15, mRect.Right);
  Assert.AreEqual(25, mRect.Bottom);
end;

procedure TAtlasStatusDotTests.InSquareStartsAtCorner;
var
  mRect: TRect;
begin
  mRect := TAtlasStatusDot.InSquare(3, 5, 8);
  Assert.AreEqual(3, mRect.Left);
  Assert.AreEqual(5, mRect.Top);
  Assert.AreEqual(11, mRect.Right);
  Assert.AreEqual(13, mRect.Bottom);
end;

procedure TAtlasStatusDotTests.PaintUsesFillAndRing;
var
  mBitmap: TBitmap;
  mSignal: TAtlasSignal;
begin
  mSignal := TAtlasSignals.Light.Get(TAtlasSignalKind.Error);
  mBitmap := TBitmap.Create;
  try
    mBitmap.SetSize(20, 20);
    mBitmap.Canvas.Brush.Color := clWhite;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, 20, 20));
    TAtlasStatusDot.Paint(mBitmap.Canvas, TAtlasStatusDot.AroundCenter(Point(10, 10), 6), mSignal);
    Assert.AreEqual(Integer(TColor(mSignal.Fill)), Integer(mBitmap.Canvas.Pixels[10, 10]), 'Füllung');
    Assert.AreEqual(Integer(TColor(mSignal.Ring)), Integer(mBitmap.Canvas.Pixels[4, 10]), 'Rand');
    Assert.AreEqual(Integer(clWhite), Integer(mBitmap.Canvas.Pixels[0, 0]), 'außerhalb');
  finally
    mBitmap.Free;
  end;
end;

procedure TAtlasStatusDotTests.ViewScalesSizeAndRepaintsOnKind;
var
  mForm: TForm;
  mDot: TAtlasStatusDotView;
begin
  mForm := TForm.CreateNew(nil);
  try
    mDot := TAtlasStatusDotView.Create(mForm);
    mDot.Parent := mForm;
    Assert.AreEqual(mDot.ScaleValue(TAtlasStatusDotView.cSize), mDot.Width);
    Assert.AreEqual(mDot.ScaleValue(TAtlasStatusDotView.cSize), mDot.Height);
    Assert.IsTrue(mDot.Kind = TAtlasSignalKind.Idle, 'Vorgabe ohne Aussage');
    mDot.Kind := TAtlasSignalKind.Ok;
    Assert.IsTrue(mDot.Kind = TAtlasSignalKind.Ok);
  finally
    mForm.Free;
  end;
end;

end.
