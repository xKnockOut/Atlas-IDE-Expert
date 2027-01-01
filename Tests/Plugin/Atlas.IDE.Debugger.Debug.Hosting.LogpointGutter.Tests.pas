unit Atlas.IDE.Debugger.Debug.Hosting.LogpointGutter.Tests;

// Raute an Logpunkten in der Rinne (#583). Das Testprogramm läuft außerhalb der IDE: Eine Sitzung mit Haltepunkten
// gibt es nicht, geprüft werden Zuordnung, Zeichnung und das Verhalten ohne Markierung.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.Logpoints;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasLogpointGutterTests = class
  private
    FDebug: TAtlasDebugContext;
    FPart: TAtlasIdeLogpoints;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BelongsToDebuggerAndGutterColumn;
    [Test]
    procedure WithoutMarkNoTip;
    [Test]
    procedure IconIsDrawnInAccent;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Editor.GutterCanvas,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointGutter,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Composition;

const
  /// <summary>Kantenlänge des Symbols im Test (Pixel).</summary>
  cSize = 16;
  cWhite = TAtlasColor($FFFFFF);

{ TAtlasLogpointGutterTests }

procedure TAtlasLogpointGutterTests.Setup;
begin
  // Ohne laufende IDE: Das Teil ist angelegt, aber nicht gestartet.
  FDebug := TAtlasDebugContext.Create(Default(TAtlasDebugHost), NewDebugLogic);
  FPart := TAtlasIdeLogpoints.Create(FDebug);
end;

procedure TAtlasLogpointGutterTests.TearDown;
begin
  FreeAndNil(FPart);
  FreeAndNil(FDebug);
end;

procedure TAtlasLogpointGutterTests.BelongsToDebuggerAndGutterColumn;
var
  mLayer: IAtlasGutterLayer;
begin
  mLayer := TAtlasIdeLogpointGutter.Create(FPart);
  Assert.IsTrue(mLayer.Feature = TAtlasFeature.Debugger);
  Assert.IsTrue(mLayer.Element = TAtlasDrawnElement.GutterColumn);
end;

procedure TAtlasLogpointGutterTests.WithoutMarkNoTip;
var
  mLayer: IAtlasGutterLayer;
  mTitle, mText: string;
begin
  mLayer := TAtlasIdeLogpointGutter.Create(FPart);
  Assert.IsFalse(mLayer.MarkAt('C:\Kunden.pas', 4, '', False));
  mTitle := 'alt';
  mText := 'alt';
  Assert.IsFalse(mLayer.TipText('C:\Kunden.pas', 4, mTitle, mText));
  Assert.AreEqual('', mTitle);
  Assert.AreEqual('', mText);
end;

procedure TAtlasLogpointGutterTests.IconIsDrawnInAccent;
var
  mLayer: IAtlasGutterLayer;
  mBitmap: TBitmap;
  mCanvas: IAtlasGutterCanvas;
  mColors: TAtlasColors;
begin
  mLayer := TAtlasIdeLogpointGutter.Create(FPart);
  mColors := TAtlasColors.ForBackground(cWhite);
  mBitmap := TBitmap.Create;
  try
    mBitmap.PixelFormat := pf32bit;
    mBitmap.SetSize(cSize, cSize);
    mBitmap.Canvas.Brush.Color := clWhite;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, cSize, cSize));
    mCanvas := TAtlasGutterCanvas.Create(mBitmap.Canvas, TPoint.Create(0, 0));
    mLayer.PaintIcon(mCanvas, TRect.Create(0, 0, cSize, cSize));
    // Oben in der Mitte die Ecke der Raute; die Ecken des Felds bleiben frei.
    Assert.AreEqual(Integer(mColors.Accent), Integer(ColorToRGB(mBitmap.Canvas.Pixels[cSize div 2, 0])));
    Assert.AreEqual(Integer(clWhite), Integer(ColorToRGB(mBitmap.Canvas.Pixels[0, 0])));
  finally
    mBitmap.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLogpointGutterTests);

end.
