unit Atlas.IDE.Debugger.Debug.Hosting.ThreadsGutter.Tests;

// Zeichen der Threads in der Rinne (#852). Das Testprogramm läuft außerhalb der IDE: Eine Sitzung mit Threads gibt es
// nicht, geprüft werden Zuordnung, Zeichnung und das Verhalten ohne Marke.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasThreadsGutterTests = class
  public
    [Setup]
    procedure Setup;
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
  System.Types,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Editor.GutterMarks,
  Atlas.IDE.Debugger.Debug.Composition,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsGutter;

const
  /// <summary>Kantenlänge des Symbols im Test (Pixel).</summary>
  cSize = 16;
  cWhite = TAtlasColor($FFFFFF);

{ TAtlasThreadsGutterTests }

procedure TAtlasThreadsGutterTests.Setup;
begin
  UseDebugLogic;
end;

procedure TAtlasThreadsGutterTests.BelongsToDebuggerAndThreads;
var
  mLayer: IAtlasGutterLayer;
begin
  mLayer := TAtlasIdeDebugThreadsGutter.Create;
  Assert.IsTrue(mLayer.Feature = TAtlasFeature.Debugger);
  Assert.IsTrue(mLayer.Element = TAtlasDrawnElement.ThreadsInSource);
  Assert.IsFalse(mLayer.Wanted, 'Teil nicht gestartet');
end;

procedure TAtlasThreadsGutterTests.WithoutMarkNoTip;
var
  mLayer: IAtlasGutterLayer;
  mTitle, mText: string;
begin
  mLayer := TAtlasIdeDebugThreadsGutter.Create;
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
  mColors: TAtlasColors;
begin
  mLayer := TAtlasIdeDebugThreadsGutter.Create;
  mColors := TAtlasColors.ForBackground(cWhite);
  mBitmap := TBitmap.Create;
  try
    mBitmap.PixelFormat := pf32bit;
    mBitmap.SetSize(cSize, cSize);
    mBitmap.Canvas.Brush.Color := clWhite;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, cSize, cSize));
    mLayer.PaintIcon(mBitmap.Canvas, TRect.Create(0, 0, cSize, cSize), mColors, cWhite);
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
