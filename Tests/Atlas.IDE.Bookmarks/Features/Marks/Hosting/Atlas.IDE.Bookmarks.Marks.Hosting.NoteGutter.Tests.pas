unit Atlas.IDE.Bookmarks.Marks.Hosting.NoteGutter.Tests;

// Tests für das Symbol der Notizen in der Rinne; eine Fläche ohne VCL schreibt mit.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Style.Palette;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNotesGutterTests = class
  private
    /// <summary>Was der Maler im Feld ALeft, ATop mit AWidth × AHeight auf Weiß zeichnet.</summary>
    function Painted(const AColors: TAtlasColors; ALeft, ATop, AWidth, AHeight: Integer): string;
  public
    [Test]
    procedure DrawsSheetWithFoldAndTwoTextLines;
    [Test]
    procedure SmallIconHasNoTextLines;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  Atlas.Plugin.Style.Color,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.Tests.GutterCanvasFake,
  Atlas.IDE.Bookmarks.Marks.Hosting.NoteGutter;

const
  cBack = $FFFFFF;

{ TAtlasNotesGutterTests }

function TAtlasNotesGutterTests.Painted(const AColors: TAtlasColors; ALeft, ATop, AWidth, AHeight: Integer): string;
var
  mFake: TGutterCanvasFake;
  mCanvas: IAtlasGutterCanvas;
begin
  mFake := TGutterCanvasFake.Create(cBack);
  mCanvas := mFake;
  TAtlasNotesGutterPainter.PaintIcon(mCanvas, TRect.Create(ALeft, ATop, ALeft + AWidth, ATop + AHeight), AColors,
    mCanvas.Back);
  Result := mFake.Calls;
end;

procedure TAtlasNotesGutterTests.DrawsSheetWithFoldAndTwoTextLines;
var
  mColors: TAtlasColors;
  mLine: string;
begin
  mColors := TAtlasColors.ForBackground(cBack);
  mLine := Format('%.6x', [TAtlasColorMath.Mix(mColors.Accent, cBack, 0.9)]);
  Assert.AreEqual(string.Join(#10, TArray<string>.Create(
    Format('area 10,20 18,20 22,24 22,36 10,36 %.6x %s',
      [TAtlasColorMath.Mix(mColors.Accent, cBack, 0.25), mLine]),
    'lines 18,20 18,24 22,24 ' + mLine,
    'lines 12,27 21,27 ' + mLine,
    'lines 12,31 21,31 ' + mLine)), Painted(mColors, 10, 20, 12, 16));
end;

procedure TAtlasNotesGutterTests.SmallIconHasNoTextLines;
begin
  Assert.AreEqual(2, Integer(Length(Painted(TAtlasColors.ForBackground(cBack), 0, 0, 4, 4).Split([#10]))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotesGutterTests);

end.
