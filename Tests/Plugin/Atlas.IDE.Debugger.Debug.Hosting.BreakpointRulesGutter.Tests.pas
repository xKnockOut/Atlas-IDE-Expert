unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointRulesGutter.Tests;

// Haken an Haltepunkten mit Aufrufer-Bedingung in der Rinne (#2548). Das Testprogramm läuft außerhalb der IDE: Eine
// Sitzung mit Haltepunkten gibt es nicht, geprüft werden Zuordnung, Zeichnung und das Verhalten ohne Markierung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasBreakpointRulesGutterTests = class
  public
    [Test]
    procedure BelongsToDebuggerAndGutterColumn;
    [Test]
    procedure WithoutMarkNoTip;
    [Test]
    procedure IconIsDrawnInAccent;
  end;

implementation

uses
  System.Types,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRulesGutter;

const
  /// <summary>Kantenlänge des Symbols im Test (Pixel).</summary>
  cSize = 16;
  cWhite = TAtlasColor($FFFFFF);

{ TAtlasBreakpointRulesGutterTests }

procedure TAtlasBreakpointRulesGutterTests.BelongsToDebuggerAndGutterColumn;
var
  mLayer: IAtlasGutterLayer;
begin
  mLayer := TAtlasIdeBreakpointRulesGutter.Create;
  Assert.IsTrue(mLayer.Feature = TAtlasFeature.Debugger);
  Assert.IsTrue(mLayer.Element = TAtlasDrawnElement.GutterColumn);
end;

procedure TAtlasBreakpointRulesGutterTests.WithoutMarkNoTip;
var
  mLayer: IAtlasGutterLayer;
  mTitle, mText: string;
begin
  mLayer := TAtlasIdeBreakpointRulesGutter.Create;
  Assert.IsFalse(mLayer.MarkAt('C:\Kunden.pas', 4, '', False));
  mTitle := 'alt';
  mText := 'alt';
  Assert.IsFalse(mLayer.TipText('C:\Kunden.pas', 4, mTitle, mText));
  Assert.AreEqual('', mTitle);
  Assert.AreEqual('', mText);
end;

procedure TAtlasBreakpointRulesGutterTests.IconIsDrawnInAccent;
var
  mLayer: IAtlasGutterLayer;
  mBitmap: TBitmap;
  mColors: TAtlasColors;
begin
  mLayer := TAtlasIdeBreakpointRulesGutter.Create;
  mColors := TAtlasColors.ForBackground(cWhite);
  mBitmap := TBitmap.Create;
  try
    mBitmap.PixelFormat := pf32bit;
    mBitmap.SetSize(cSize, cSize);
    mBitmap.Canvas.Brush.Color := clWhite;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, cSize, cSize));
    mLayer.PaintIcon(mBitmap.Canvas, TRect.Create(0, 0, cSize, cSize), mColors, cWhite);
    // Senkrechter Strich bei einem Viertel der Breite, darüber hinaus bleibt die obere rechte Ecke frei.
    Assert.AreEqual(Integer(mColors.Accent), Integer(ColorToRGB(mBitmap.Canvas.Pixels[4, 2])));
    Assert.AreEqual(Integer(clWhite), Integer(ColorToRGB(mBitmap.Canvas.Pixels[cSize - 1, 0])));
  finally
    mBitmap.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakpointRulesGutterTests);

end.
