unit Atlas.IDE.Debugger.Debug.Hosting.ThreadsGutter.Tests;

// Zeichen der Threads in der Rinne (#852). Das Testprogramm läuft außerhalb der IDE: Eine Sitzung mit Threads gibt es
// nicht, geprüft werden Zuordnung, Zeichnung und das Verhalten ohne Marke.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsInSource;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasThreadsGutterTests = class
  private
    FDebug: TAtlasDebugContext;
    FPart: TAtlasIdeDebugThreadsInSource;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Teil des Debuggers, eigenes Element der Rinne.</summary>
    [Test]
    procedure BelongsToDebuggerAndThreads;
    /// <summary>Ohne Marke weder Zeichen noch Tipp, Links oder Sprung.</summary>
    [Test]
    procedure WithoutMarkNoTip;
    /// <summary>Plakette im Akzent, solange nicht alle Threads eingefroren sind.</summary>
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
  Atlas.IDE.Debugger.Debug.Composition,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsGutter,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

const
  /// <summary>Kantenlänge des Symbols im Test (Pixel).</summary>
  cSize = 16;
  cWhite = TAtlasColor($FFFFFF);

{ TAtlasThreadsGutterTests }

procedure TAtlasThreadsGutterTests.Setup;
begin
  // Ohne laufende IDE: Das Teil ist angelegt, aber nicht gestartet.
  FDebug := TAtlasDebugContext.Create(Default(TAtlasDebugHost), NewDebugLogic);
  FPart := TAtlasIdeDebugThreadsInSource.Create(FDebug);
end;

procedure TAtlasThreadsGutterTests.TearDown;
begin
  FreeAndNil(FPart);
  FreeAndNil(FDebug);
end;

procedure TAtlasThreadsGutterTests.BelongsToDebuggerAndThreads;
var
  mLayer: IAtlasGutterLayer;
begin
  mLayer := TAtlasIdeDebugThreadsGutter.Create(FDebug, FPart);
  Assert.IsTrue(mLayer.Feature = TAtlasFeature.Debugger);
  Assert.IsTrue(mLayer.Element = TAtlasDrawnElement.ThreadsInSource);
  Assert.IsFalse(mLayer.Wanted, 'Teil nicht gestartet');
end;

procedure TAtlasThreadsGutterTests.WithoutMarkNoTip;
var
  mLayer: IAtlasGutterLayer;
  mTitle, mText: string;
begin
  mLayer := TAtlasIdeDebugThreadsGutter.Create(FDebug, FPart);
  Assert.IsFalse(mLayer.HasMarks('C:\Kunden.pas'));
  Assert.IsFalse(mLayer.MarkAt('C:\Kunden.pas', 4, '', False));
  mTitle := 'alt';
  mText := 'alt';
  Assert.IsFalse(mLayer.TipText('C:\Kunden.pas', 4, mTitle, mText));
  Assert.AreEqual('', mTitle);
  Assert.AreEqual('', mText);
  Assert.AreEqual(Integer(0), Integer(Length(mLayer.TipLinks('C:\Kunden.pas', 4))));
  mLayer.OpenLink('C:\Kunden.pas', 4, 0);
end;

procedure TAtlasThreadsGutterTests.IconIsDrawnInAccent;
var
  mLayer: IAtlasGutterLayer;
  mBitmap: TBitmap;
  mCanvas: IAtlasGutterCanvas;
  mColors: TAtlasColors;
begin
  mLayer := TAtlasIdeDebugThreadsGutter.Create(FDebug, FPart);
  mColors := TAtlasColors.ForBackground(cWhite);
  mBitmap := TBitmap.Create;
  try
    mBitmap.PixelFormat := pf32bit;
    mBitmap.SetSize(cSize, cSize);
    mBitmap.Canvas.Brush.Color := clWhite;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, cSize, cSize));
    mCanvas := TAtlasGutterCanvas.Create(mBitmap.Canvas, TPoint.Create(0, 0));
    mLayer.PaintIcon(mCanvas, TRect.Create(0, 0, cSize, cSize));
    // Links neben der Zahl die Fläche der Plakette; die runde Ecke bleibt frei.
    Assert.AreEqual(Integer(mColors.Accent), Integer(ColorToRGB(mBitmap.Canvas.Pixels[2, cSize div 2])));
    Assert.AreEqual(Integer(clWhite), Integer(ColorToRGB(mBitmap.Canvas.Pixels[0, 0])));
  finally
    mBitmap.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasThreadsGutterTests);

end.
