unit Atlas.Vcl.Controls.PaintSurface.Tests;

// Zeichenfläche: meldet sich beim Thema an und wieder ab, füllt mit Fill vor OnPaint, OnPaint läuft wie beim TPaintBox.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPaintSurfaceTests = class
  private
    FPainted: Integer;
    procedure SurfacePaint(Sender: TObject);
  public
    [Test]
    procedure SubscribesWhileAlive;
    [Test]
    procedure FillBeforeOnPaint;
  end;

implementation

uses
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.PaintSurface;

{ TAtlasPaintSurfaceTests }

procedure TAtlasPaintSurfaceTests.SurfacePaint(Sender: TObject);
begin
  Inc(FPainted);
end;

procedure TAtlasPaintSurfaceTests.SubscribesWhileAlive;
var
  mSurface: TAtlasPaintSurface;
  mKey: TObject;
begin
  mSurface := TAtlasPaintSurface.Create(nil);
  mKey := mSurface;
  try
    Assert.IsTrue(TAtlasUiTheme.Subscribed(mKey), 'angemeldet');
  finally
    mSurface.Free;
  end;
  Assert.IsFalse(TAtlasUiTheme.Subscribed(mKey), 'abgemeldet');
end;

procedure TAtlasPaintSurfaceTests.FillBeforeOnPaint;
var
  mForm: TForm;
  mSurface: TAtlasPaintSurface;
  mBitmap: TBitmap;
begin
  FPainted := 0;
  mForm := TForm.CreateNew(nil);
  mBitmap := TBitmap.Create;
  try
    mForm.Color := clRed;
    mForm.HandleNeeded;
    mForm.ClientWidth := 100;
    mForm.ClientHeight := 100;
    mSurface := TAtlasPaintSurface.Create(mForm);
    mSurface.SetBounds(0, 0, 40, 40);
    mSurface.Parent := mForm;
    mSurface.OnPaint := SurfacePaint;
    mSurface.Fill := True;
    mBitmap.SetSize(100, 100);
    mForm.PaintTo(mBitmap.Canvas, 0, 0);
    Assert.IsTrue(FPainted > 0, 'OnPaint lief');
    Assert.AreEqual(Integer(ColorToRGB(mSurface.SurfaceColor)), Integer(mBitmap.Canvas.Pixels[20, 20]), 'gefüllt');
  finally
    mBitmap.Free;
    mForm.Free;
  end;
end;

end.
