unit Atlas.ToolsApi.Theme.Style.Tests;

// Aussehen der Atlas-Fenster in der IDE (Atlas.ToolsApi.Theme.Style, #3536): Das Testprogramm läuft außerhalb der IDE
// (BorlandIDEServices = nil), also ohne IDE-Thema. Geprüft werden die Ersatzwege: Windows-Farben für Leisten, die
// Palette hell oder dunkel nach der Windows-Einstellung, die Vorgabehöhe der Editorschrift, das Überziehen eines
// Rechtecks und das Abtasten eines Pixels.

interface

uses
  DUnitX.TestFramework,
  Winapi.Windows,
  Vcl.Graphics;

type
  [TestFixture]
  TIdeStyleTests = class
  private
    FBitmap: TBitmap;
    procedure MakeBitmap(AColor: TColor);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ColorsAreTheLightOrTheDarkPalette;
    [Test]
    procedure ChromeColorsUseTheWindowsToolbarColors;
    [Test]
    procedure BarColorsFollowTheSwitch;
    [Test]
    procedure WindowColorsFallBackToColorsWithoutTheme;
    [Test]
    procedure WindowColorsIfFollowsTheSwitch;
    [Test]
    procedure BaseTextHeightIsTheDefaultWithoutIde;
    [Test]
    procedure BlendOfAnEmptyRectLeavesThePixels;
    [Test]
    procedure BlendWithFullAlphaPaintsTheColor;
    [Test]
    procedure SampleBackReadsThePixel;
    [Test]
    procedure SampleBackFallsBackToTheBrushOutsideTheBitmap;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Theme.Style;

const
  cSize = 4;

function Rgb(AColor: TColor): TAtlasColor;
begin
  Result := TAtlasColor(ColorToRGB(AColor));
end;

{ TIdeStyleTests }

procedure TIdeStyleTests.MakeBitmap(AColor: TColor);
begin
  FBitmap := TBitmap.Create;
  FBitmap.SetSize(cSize, cSize);
  FBitmap.Canvas.Brush.Color := AColor;
  FBitmap.Canvas.FillRect(Rect(0, 0, cSize, cSize));
end;

procedure TIdeStyleTests.TearDown;
begin
  FreeAndNil(FBitmap);
end;

procedure TIdeStyleTests.ColorsAreTheLightOrTheDarkPalette;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasIdeStyle.Colors;
  Assert.IsTrue((mColors.Surface = TAtlasColors.Light.Surface) or (mColors.Surface = TAtlasColors.Dark.Surface),
    'Fläche aus der Palette');
  if mColors.Surface = TAtlasColors.Dark.Surface then
  begin
    Assert.IsTrue(mColors.IsDark, 'IsDark passt zur dunklen Fläche');
  end
  else
  begin
    Assert.IsFalse(mColors.IsDark, 'IsDark passt zur hellen Fläche');
  end;
end;

procedure TIdeStyleTests.ChromeColorsUseTheWindowsToolbarColors;
var
  mColors, mExpected: TAtlasColors;
begin
  mColors := TAtlasIdeStyle.ChromeColors;
  mExpected := TAtlasColors.ForChrome(Rgb(clBtnFace), Rgb(clBtnText));
  Assert.AreEqual(Cardinal(mExpected.Surface), Cardinal(mColors.Surface));
  Assert.AreEqual(Cardinal(mExpected.Text), Cardinal(mColors.Text));
  Assert.AreEqual(Cardinal(Rgb(clBtnFace)), Cardinal(mColors.Surface), 'Fläche wie die Werkzeugleisten');
end;

procedure TIdeStyleTests.BarColorsFollowTheSwitch;
begin
  Assert.AreEqual(Cardinal(TAtlasIdeStyle.ChromeColors.Surface), Cardinal(TAtlasIdeStyle.BarColors(True).Surface));
  Assert.AreEqual(Cardinal(TAtlasIdeStyle.Colors.Surface), Cardinal(TAtlasIdeStyle.BarColors(False).Surface));
end;

procedure TIdeStyleTests.WindowColorsFallBackToColorsWithoutTheme;
begin
  Assert.AreEqual(Cardinal(TAtlasIdeStyle.Colors.Surface), Cardinal(TAtlasIdeStyle.WindowColors.Surface));
  Assert.AreEqual(Cardinal(TAtlasIdeStyle.Colors.Text), Cardinal(TAtlasIdeStyle.WindowColors.Text));
end;

procedure TIdeStyleTests.WindowColorsIfFollowsTheSwitch;
begin
  Assert.AreEqual(Cardinal(TAtlasIdeStyle.WindowColors.Surface),
    Cardinal(TAtlasIdeStyle.WindowColorsIf(True).Surface));
  Assert.AreEqual(Cardinal(TAtlasIdeStyle.Colors.Surface), Cardinal(TAtlasIdeStyle.WindowColorsIf(False).Surface));
end;

procedure TIdeStyleTests.BaseTextHeightIsTheDefaultWithoutIde;
const
  cDefaultHeight = 16;
begin
  Assert.AreEqual(cDefaultHeight, TAtlasIdeStyle.BaseTextHeight);
end;

procedure TIdeStyleTests.BlendOfAnEmptyRectLeavesThePixels;
begin
  MakeBitmap(clWhite);
  TAtlasIdeStyle.Blend(FBitmap.Canvas.Handle, Rect(1, 1, 1, 3), ColorToRGB(clBlack), High(Byte));
  TAtlasIdeStyle.Blend(FBitmap.Canvas.Handle, Rect(3, 3, 1, 1), ColorToRGB(clBlack), High(Byte));
  Assert.AreEqual(Integer(ColorToRGB(clWhite)), Integer(FBitmap.Canvas.Pixels[1, 1]));
  Assert.AreEqual(Integer(ColorToRGB(clWhite)), Integer(FBitmap.Canvas.Pixels[2, 2]));
end;

procedure TIdeStyleTests.BlendWithFullAlphaPaintsTheColor;
begin
  MakeBitmap(clWhite);
  TAtlasIdeStyle.Blend(FBitmap.Canvas.Handle, Rect(0, 0, 2, 2), ColorToRGB(clRed), High(Byte));
  Assert.AreEqual(Integer(ColorToRGB(clRed)), Integer(FBitmap.Canvas.Pixels[0, 0]), 'im Rechteck');
  Assert.AreEqual(Integer(ColorToRGB(clWhite)), Integer(FBitmap.Canvas.Pixels[3, 3]), 'außerhalb');
end;

procedure TIdeStyleTests.SampleBackReadsThePixel;
begin
  MakeBitmap(clWhite);
  FBitmap.Canvas.Pixels[1, 2] := clBlue;
  Assert.AreEqual(Cardinal(Rgb(clBlue)), Cardinal(TAtlasIdeStyle.SampleBack(FBitmap.Canvas, 1, 2)));
  Assert.AreEqual(Cardinal(Rgb(clWhite)), Cardinal(TAtlasIdeStyle.SampleBack(FBitmap.Canvas, 0, 0)));
end;

procedure TIdeStyleTests.SampleBackFallsBackToTheBrushOutsideTheBitmap;
begin
  MakeBitmap(clWhite);
  FBitmap.Canvas.Brush.Color := clLime;
  Assert.AreEqual(Cardinal(Rgb(clLime)), Cardinal(TAtlasIdeStyle.SampleBack(FBitmap.Canvas, 500, 500)));
end;

end.
