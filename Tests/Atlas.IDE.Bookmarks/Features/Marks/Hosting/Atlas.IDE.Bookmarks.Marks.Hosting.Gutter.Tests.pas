unit Atlas.IDE.Bookmarks.Marks.Hosting.Gutter.Tests;

// Tests für das Symbol der Lesezeichen in der Rinne; eine Fläche ohne VCL schreibt mit.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Style.Palette;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarksGutterTests = class
  private
    /// <summary>Was der Maler im Feld ALeft, ATop mit AWidth × AHeight auf Weiß zeichnet.</summary>
    function Painted(const AColors: TAtlasColors; ALeft, ATop, AWidth, AHeight: Integer): string;
  public
    [Test]
    procedure DrawsNotchedBandInWarnColor;
    [Test]
    procedure NarrowIconKeepsSmallestBand;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  Atlas.Plugin.Style.Color,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.Tests.GutterCanvasFake,
  Atlas.IDE.Bookmarks.Marks.Hosting.Gutter;

const
  cBack = $FFFFFF;

{ TAtlasBookmarksGutterTests }

function TAtlasBookmarksGutterTests.Painted(const AColors: TAtlasColors; ALeft, ATop, AWidth, AHeight: Integer): string;
var
  mFake: TGutterCanvasFake;
  mCanvas: IAtlasGutterCanvas;
begin
  mFake := TGutterCanvasFake.Create(cBack);
  mCanvas := mFake;
  TAtlasBookmarksGutterPainter.PaintIcon(mCanvas, TRect.Create(ALeft, ATop, ALeft + AWidth, ATop + AHeight), AColors,
    mCanvas.Back);
  Result := mFake.Calls;
end;

procedure TAtlasBookmarksGutterTests.DrawsNotchedBandInWarnColor;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.ForBackground(cBack);
  Assert.AreEqual(Format('area 11,20 20,20 20,36 15,32 11,36 %.6x %.6x',
    [TAtlasColorMath.Mix(mColors.Warn, cBack, 0.85), mColors.Warn]), Painted(mColors, 10, 20, 12, 16));
end;

procedure TAtlasBookmarksGutterTests.NarrowIconKeepsSmallestBand;
begin
  // Vier Pixel breit auch bei drei Pixeln Platz, Kerbe mindestens zwei.
  Assert.StartsWith('area 0,0 4,0 4,4 2,2 0,4 ', Painted(TAtlasColors.ForBackground(cBack), 0, 0, 3, 4));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBookmarksGutterTests);

end.
