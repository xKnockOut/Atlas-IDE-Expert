unit Atlas.IDE.Tests.Adapters.GutterMarks.Tests;

// Tests für die Marken des Moduls Tests in der Rinne: Farbe nach Bewertung und Form nach Art, auf einer Fläche ohne
// VCL.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Adapters.GutterMarks;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsGutterLayerTests = class
  private
    /// <summary>Zeichnung der Marke ATone/AGlyph in der Form AShape im Feld 10,20 mit 12 × 16 Pixeln auf Weiß.
    /// </summary>
    function Painted(AShape: TAtlasTestsMarkShape; ATone: TAtlasTestMarkTone; AGlyph: TAtlasTestBranchGlyph): string;
  public
    [Test]
    procedure CoverageIsNarrowBarOverFullHeight;
    [Test]
    procedure MutationIsCenteredDot;
    [Test]
    procedure BranchShowsHalfOrHollowCircle;
    [Test]
    procedure WithoutMarkNothingIsReported;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Contract,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.Tests.GutterCanvasFake;

const
  cBack = $FFFFFF;
  cFile = 'Unit1.pas';
  cMarkedLine = 4;

type
  /// <summary>Eine Marke an cMarkedLine.</summary>
  TOneMark = class(TInterfacedObject, IAtlasTestsMarks, IAtlasTestsBranchMarks)
  private
    FTone: TAtlasTestMarkTone;
    FGlyph: TAtlasTestBranchGlyph;
  public
    constructor Create(ATone: TAtlasTestMarkTone; AGlyph: TAtlasTestBranchGlyph);
    function Wanted: Boolean;
    procedure Track(const AFileName, AText: string; AOpened: Boolean);
    function HasMarks(const AFileName: string): Boolean;
    function MarkAt(const AFileName: string; ALine: Integer; out ATone: TAtlasTestMarkTone): Boolean;
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
    function GlyphAt(const AFileName: string; ALine: Integer): TAtlasTestBranchGlyph;
  end;

{ TOneMark }

constructor TOneMark.Create(ATone: TAtlasTestMarkTone; AGlyph: TAtlasTestBranchGlyph);
begin
  inherited Create;
  FTone := ATone;
  FGlyph := AGlyph;
end;

function TOneMark.Wanted: Boolean;
begin
  Result := True;
end;

procedure TOneMark.Track(const AFileName, AText: string; AOpened: Boolean);
begin
end;

function TOneMark.HasMarks(const AFileName: string): Boolean;
begin
  Result := AFileName = cFile;
end;

function TOneMark.MarkAt(const AFileName: string; ALine: Integer; out ATone: TAtlasTestMarkTone): Boolean;
begin
  ATone := FTone;
  Result := HasMarks(AFileName) and (ALine = cMarkedLine);
end;

function TOneMark.TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
begin
  ATitle := '';
  AText := '';
  Result := False;
end;

function TOneMark.GlyphAt(const AFileName: string; ALine: Integer): TAtlasTestBranchGlyph;
begin
  Result := FGlyph;
end;

{ TAtlasTestsGutterLayerTests }

function TAtlasTestsGutterLayerTests.Painted(AShape: TAtlasTestsMarkShape; ATone: TAtlasTestMarkTone;
  AGlyph: TAtlasTestBranchGlyph): string;
var
  mMarks: IAtlasTestsMarks;
  mLayer: IAtlasGutterLayer;
  mFake: TGutterCanvasFake;
  mCanvas: IAtlasGutterCanvas;
begin
  mMarks := TOneMark.Create(ATone, AGlyph);
  mLayer := TAtlasTestsGutterLayer.Create(mMarks, TAtlasDrawnElement.TestCoverage, AShape);
  mFake := TGutterCanvasFake.Create(cBack);
  mCanvas := mFake;
  Assert.IsTrue(mLayer.MarkAt(cFile, cMarkedLine, '', False));
  mLayer.PaintIcon(mCanvas, TRect.Create(10, 20, 22, 36));
  Result := mFake.Calls;
end;

procedure TAtlasTestsGutterLayerTests.CoverageIsNarrowBarOverFullHeight;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.ForBackground(cBack);
  Assert.AreEqual(Format('bar 14,20,18,36 %.6x', [TAtlasColorMath.Mix(mColors.Add, cBack, 0.85)]),
    Painted(TAtlasTestsMarkShape.Bar, TAtlasTestMarkTone.Good, TAtlasTestBranchGlyph.Half));
  Assert.AreEqual(Format('bar 14,20,18,36 %.6x', [TAtlasColorMath.Mix(mColors.Error, cBack, 0.85)]),
    Painted(TAtlasTestsMarkShape.Bar, TAtlasTestMarkTone.Bad, TAtlasTestBranchGlyph.Half));
end;

procedure TAtlasTestsGutterLayerTests.MutationIsCenteredDot;
begin
  Assert.AreEqual(Format('circle 13,25,19,31 full %.6x',
    [TAtlasColorMath.Mix(TAtlasColors.ForBackground(cBack).Muted, cBack, 0.85)]),
    Painted(TAtlasTestsMarkShape.Dot, TAtlasTestMarkTone.Neutral, TAtlasTestBranchGlyph.Half));
end;

procedure TAtlasTestsGutterLayerTests.BranchShowsHalfOrHollowCircle;
begin
  Assert.StartsWith('circle 12,24,20,32 left ',
    Painted(TAtlasTestsMarkShape.Branch, TAtlasTestMarkTone.Bad, TAtlasTestBranchGlyph.Half));
  Assert.StartsWith('circle 12,24,20,32 hollow ',
    Painted(TAtlasTestsMarkShape.Branch, TAtlasTestMarkTone.Bad, TAtlasTestBranchGlyph.Hollow));
end;

procedure TAtlasTestsGutterLayerTests.WithoutMarkNothingIsReported;
var
  mMarks: IAtlasTestsMarks;
  mLayer: IAtlasGutterLayer;
begin
  mMarks := TOneMark.Create(TAtlasTestMarkTone.Good, TAtlasTestBranchGlyph.Half);
  mLayer := TAtlasTestsGutterLayer.Create(mMarks, TAtlasDrawnElement.TestCoverage, TAtlasTestsMarkShape.Bar);
  Assert.IsFalse(mLayer.MarkAt(cFile, cMarkedLine + 1, '', False));
  Assert.IsFalse(mLayer.HasMarks('Unit2.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestsGutterLayerTests);

end.
