/// <summary>Schicht der Rekursionssymbole (#623) ohne IDE: Zuordnung, Verhalten ohne Antwort, Zeichnung.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, ohne Editoransicht wird nichts abgerufen. Lesen und Texte der
/// Rekursionen prüft Atlas.IDE.Editor.Gutter.Hosting.RecursionMarks.Tests.</remarks>
unit Atlas.IDE.Editor.Gutter.Hosting.Recursion.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.ToolsApi.Editor.Contract.GutterLayer;

type
  /// <summary>Die Schicht ohne laufenden Server.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasRecursionGutterTests = class
  private
    FLayer: IAtlasGutterLayer;
  public
    /// <summary>Legt die Schicht ohne Sitzung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Schicht frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Feature und Element, über die sie abgesichert und ausgeblendet wird.</summary>
    [Test]
    procedure BelongsToRecursionMarkers;
    /// <summary>Ohne Antwort des Servers weder Symbol noch Tooltip noch Links.</summary>
    [Test]
    procedure WithoutAnswerNoMark;
    /// <summary>Kreispfeil: ein Bogen und eine Spitze in derselben Farbe.</summary>
    [Test]
    procedure IconIsArcWithHead;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Elements,
  Atlas.Tests.GutterCanvasFake,
  Atlas.IDE.Editor.Gutter.Hosting.Recursion;

const
  cFile = 'C:\Projekt\Baum.pas';
  cSize = 16;
  cWhite = $FFFFFF;
  cColorLength = 6;

{ TAtlasRecursionGutterTests }

procedure TAtlasRecursionGutterTests.Setup;
begin
  FLayer := TAtlasIdeRecursionGutter.Create(nil, nil);
end;

procedure TAtlasRecursionGutterTests.TearDown;
begin
  FLayer := nil;
end;

procedure TAtlasRecursionGutterTests.BelongsToRecursionMarkers;
begin
  Assert.IsTrue(FLayer.Feature = TAtlasFeature.RecursionMarkers);
  Assert.IsTrue(FLayer.Element = TAtlasDrawnElement.Recursion);
end;

procedure TAtlasRecursionGutterTests.WithoutAnswerNoMark;
var
  mTitle, mText: string;
begin
  Assert.IsFalse(FLayer.HasMarks(cFile));
  Assert.IsFalse(FLayer.MarkAt(cFile, 3, 'Besuche(Kind);', True));
  Assert.IsFalse(FLayer.TipText(cFile, 3, mTitle, mText));
  Assert.AreEqual(0, Integer(Length(FLayer.TipLinks(cFile, 3))));
end;

procedure TAtlasRecursionGutterTests.IconIsArcWithHead;
var
  mFake: TGutterCanvasFake;
  mCanvas: IAtlasGutterCanvas;
  mCalls: TArray<string>;
  mColor: string;
begin
  mFake := TGutterCanvasFake.Create(cWhite);
  mCanvas := mFake;
  FLayer.PaintIcon(mCanvas, TRect.Create(0, 0, cSize, cSize));
  mCalls := mFake.Calls.Split([#10]);
  Assert.AreEqual(2, Integer(Length(mCalls)));
  Assert.IsTrue(mCalls[0].StartsWith('curve 1,1,15,15 '), mCalls[0]);
  Assert.IsTrue(mCalls[1].StartsWith('area '), mCalls[1]);
  // Beide Aufrufe enden mit der Farbe.
  mColor := mCalls[0].Substring(mCalls[0].Length - cColorLength);
  Assert.AreNotEqual('FFFFFF', mColor, 'nicht in der Farbe des Grunds');
  Assert.AreEqual(mColor, mCalls[1].Substring(mCalls[1].Length - cColorLength));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRecursionGutterTests);

end.
