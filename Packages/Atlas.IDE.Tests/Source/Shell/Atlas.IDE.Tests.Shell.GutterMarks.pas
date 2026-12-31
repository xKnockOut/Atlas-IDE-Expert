/// <summary>Marken des Moduls Tests als Schicht der gemeinsamen Rinne: Abdeckung, Mutationsergebnisse und
/// Zweigabdeckung.</summary>
/// <remarks>
/// Marken des Moduls Tests (IAtlasTestsMarks) als Schicht der gemeinsamen Rinne von Base (TAtlasIdeGutterMarks):
/// Testabdeckung (#275) als schmaler Balken, Ergebnisse des Mutationslaufs (#1460) als Punkt, Zweigabdeckung (#2617)
/// als Kreis (halb gefüllt: eine Seite der Bedingung lief nie, hohl: ein case-Zweig lief nie); Farben Add, Error und
/// Muted aus dem Grund der Rinne. Ausblenden am Element (#628), gesichert über TAtlasFeature.Build. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Tests.Shell.GutterMarks;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Contract.Service,
  Atlas.ToolsApi.Editor.GutterMarks;

{$SCOPEDENUMS ON}

type
  /// <summary>Form einer Marke: Balken über die Höhe der Zeile, Punkt oder Zweigmarke (Kreis, halb oder hohl).
  /// </summary>
  TAtlasTestsMarkShape = (Bar, Dot, Branch);

  TAtlasTestsGutterLayer = class(TAtlasGutterLayer)
  private const
    /// <summary>Mindestbreite des Balkens in Pixeln.</summary>
    cBarMinWidth = 3;
    /// <summary>Der Balken nimmt ein Drittel des Symbolplatzes.</summary>
    cBarShare = 3;
    /// <summary>Der Punkt nimmt die Hälfte des Symbolplatzes.</summary>
    cDotShare = 2;
    /// <summary>Kleinster Punkt in Pixeln.</summary>
    cDotMinSize = 3;
    /// <summary>Die Zweigmarke nimmt zwei Drittel des Symbolplatzes (größer als der Punkt, damit die Hälfte zu sehen
    /// ist).</summary>
    cBranchShare = 3;
    cBranchMinSize = 6;
    /// <summary>Deckkraft der Farbe über dem Grund der Rinne.</summary>
    cStrength = 0.85;
  private
    FMarks: IAtlasTestsMarks;
    /// <summary>Dieselben Marken als Zweigmarken (#2617); nil bei den anderen Arten.</summary>
    FBranchMarks: IAtlasTestsBranchMarks;
    FElement: TAtlasDrawnElement;
    FShape: TAtlasTestsMarkShape;
    /// <summary>Farbe aus dem letzten MarkAt; TAtlasIdeGutterMarks zeichnet direkt danach.</summary>
    FLastTone: TAtlasTestMarkTone;
    /// <summary>Form aus dem letzten MarkAt (nur Zweigmarken).</summary>
    FLastGlyph: TAtlasTestBranchGlyph;
    /// <summary>Farbe zur Bewertung aus dem letzten MarkAt: gut = Add, schlecht = Error, sonst Muted.</summary>
    function ToneColor(const AColors: TAtlasColors): TAtlasColor;
    /// <summary>Zweigmarke: Kreis, halb gefüllt oder hohl, in AIcon.</summary>
    procedure PaintBranch(ACanvas: TCanvas; const AIcon: TRect);
  public
    /// <summary>Schicht für die Marken AMarks am gezeichneten Element AElement in der Form AShape anlegen.</summary>
    constructor Create(const AMarks: IAtlasTestsMarks; AElement: TAtlasDrawnElement; AShape: TAtlasTestsMarkShape);
    function Feature: TAtlasFeature; override;
    function Element: TAtlasDrawnElement; override;
    function Wanted: Boolean; override;
    procedure Track(const AFileName, AText: string; AOpened: Boolean); override;
    function HasMarks(const AFileName: string): Boolean; override;
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; override;
    procedure PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); override;
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean; override;
    /// <summary>Schicht für AMarks über den Scope des Moduls bereitstellen.</summary>
    class procedure ProvideIn(const AScope: IAtlasModuleScope; const AMarks: IAtlasTestsMarks;
      AElement: TAtlasDrawnElement; AShape: TAtlasTestsMarkShape); static;
  end;

/// <summary>Die drei Schichten des Moduls mit den Marken aus AMarks über AScope bereitstellen.</summary>
procedure ProvideGutterMarks(const AScope: IAtlasModuleScope; const AMarks: IAtlasTestsMarksSource);

implementation

uses
  System.Math,
  System.SysUtils;

{ TAtlasTestsGutterLayer }

constructor TAtlasTestsGutterLayer.Create(const AMarks: IAtlasTestsMarks; AElement: TAtlasDrawnElement;
  AShape: TAtlasTestsMarkShape);
begin
  inherited Create;
  FMarks := AMarks;
  FElement := AElement;
  FShape := AShape;
  FLastGlyph := TAtlasTestBranchGlyph.Half;
  if AShape = TAtlasTestsMarkShape.Branch then
  begin
    Supports(AMarks, IAtlasTestsBranchMarks, FBranchMarks);
  end;
end;

function TAtlasTestsGutterLayer.Feature: TAtlasFeature;
begin
  Result := TAtlasFeature.Build;
end;

function TAtlasTestsGutterLayer.Element: TAtlasDrawnElement;
begin
  Result := FElement;
end;

function TAtlasTestsGutterLayer.Wanted: Boolean;
begin
  Result := FMarks.Wanted;
end;

procedure TAtlasTestsGutterLayer.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  FMarks.Track(AFileName, AText, AOpened);
end;

function TAtlasTestsGutterLayer.HasMarks(const AFileName: string): Boolean;
begin
  Result := FMarks.HasMarks(AFileName);
end;

function TAtlasTestsGutterLayer.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
begin
  Result := FMarks.MarkAt(AFileName, ALine, FLastTone);
  if Result and (FBranchMarks <> nil) then
  begin
    FLastGlyph := FBranchMarks.GlyphAt(AFileName, ALine);
  end;
end;

function TAtlasTestsGutterLayer.ToneColor(const AColors: TAtlasColors): TAtlasColor;
begin
  case FLastTone of
    TAtlasTestMarkTone.Good:
      Result := AColors.Add;
    TAtlasTestMarkTone.Bad:
      Result := AColors.Error;
  else
    Result := AColors.Muted;
  end;
end;

procedure TAtlasTestsGutterLayer.PaintBranch(ACanvas: TCanvas; const AIcon: TRect);
var
  mMark: TRect;
  mSize, mCenter: Integer;
begin
  mSize := Max(cBranchMinSize, Min(AIcon.Width, AIcon.Height) * 2 div cBranchShare);
  mMark := TRect.Create(0, 0, mSize, mSize);
  mMark.Offset(AIcon.Left + (AIcon.Width - mSize) div 2, AIcon.Top + (AIcon.Height - mSize) div 2);
  ACanvas.Pen.Color := ACanvas.Brush.Color;
  if FLastGlyph = TAtlasTestBranchGlyph.Half then
  begin
    // Linke Hälfte gefüllt: gegen den Uhrzeigersinn von oben Mitte nach unten Mitte.
    mCenter := mMark.Left + mSize div 2;
    ACanvas.Pie(mMark.Left, mMark.Top, mMark.Right, mMark.Bottom, mCenter, mMark.Top, mCenter, mMark.Bottom);
  end;
  // Umriss des ganzen Kreises, bei der hohlen Marke allein.
  ACanvas.Brush.Style := bsClear;
  ACanvas.Ellipse(mMark);
end;

procedure TAtlasTestsGutterLayer.PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
  ABack: TAtlasColor);
var
  mMark: TRect;
  mSize: Integer;
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(TAtlasColorMath.Mix(ToneColor(AColors), ABack, cStrength));
  if FShape = TAtlasTestsMarkShape.Bar then
  begin
    // Schmaler Balken über die ganze Höhe des Symbols, mittig im Platz.
    mMark := AIcon;
    mMark.Left := AIcon.Left + Max(0, (AIcon.Width - Max(cBarMinWidth, AIcon.Width div cBarShare)) div 2);
    mMark.Right := mMark.Left + Max(cBarMinWidth, AIcon.Width div cBarShare);
    ACanvas.FillRect(mMark);
    Exit;
  end;
  if FShape = TAtlasTestsMarkShape.Branch then
  begin
    PaintBranch(ACanvas, AIcon);
    Exit;
  end;
  mSize := Max(cDotMinSize, Min(AIcon.Width, AIcon.Height) div cDotShare);
  mMark := TRect.Create(0, 0, mSize, mSize);
  mMark.Offset(AIcon.Left + (AIcon.Width - mSize) div 2, AIcon.Top + (AIcon.Height - mSize) div 2);
  ACanvas.Pen.Color := ACanvas.Brush.Color;
  ACanvas.Ellipse(mMark);
end;

function TAtlasTestsGutterLayer.TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
begin
  Result := FMarks.TipText(AFileName, ALine, ATitle, AText);
end;

class procedure TAtlasTestsGutterLayer.ProvideIn(const AScope: IAtlasModuleScope; const AMarks: IAtlasTestsMarks;
  AElement: TAtlasDrawnElement; AShape: TAtlasTestsMarkShape);
var
  mLayer: IAtlasGutterLayer;
begin
  mLayer := TAtlasTestsGutterLayer.Create(AMarks, AElement, AShape);
  AScope.Provide(IAtlasGutterLayer, mLayer);
end;

procedure ProvideGutterMarks(const AScope: IAtlasModuleScope; const AMarks: IAtlasTestsMarksSource);
begin
  TAtlasTestsGutterLayer.ProvideIn(AScope, AMarks.NewMarks(TAtlasTestsMarkKind.Coverage),
    TAtlasDrawnElement.TestCoverage, TAtlasTestsMarkShape.Bar);
  // Die Zweigmarke teilt das Element der Testabdeckung: Ausblenden am Element gilt für beide.
  TAtlasTestsGutterLayer.ProvideIn(AScope, AMarks.NewMarks(TAtlasTestsMarkKind.Branches),
    TAtlasDrawnElement.TestCoverage, TAtlasTestsMarkShape.Branch);
  TAtlasTestsGutterLayer.ProvideIn(AScope, AMarks.NewMarks(TAtlasTestsMarkKind.Mutation),
    TAtlasDrawnElement.MutationResults, TAtlasTestsMarkShape.Dot);
end;

end.
