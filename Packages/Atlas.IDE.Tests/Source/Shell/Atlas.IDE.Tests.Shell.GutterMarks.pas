unit Atlas.IDE.Tests.Shell.GutterMarks;

// Marken des Moduls Tests (IAtlasTestsMarks) als Schicht der gemeinsamen Rinne von Base (TAtlasIdeGutterMarks):
// Testabdeckung (#275) als schmaler Balken, Ergebnisse des Mutationslaufs (#1460) als Punkt; Farben Add, Error und
// Muted aus dem Grund der Rinne. Ausblenden am Element (#628), gesichert über TAtlasFeature.Build. Nur im
// Hauptthread.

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
  Atlas.IDE.Base.Platform.GutterMarks;

{$SCOPEDENUMS ON}

type
  /// <summary>Form einer Marke: Balken über die Höhe der Zeile oder Punkt.</summary>
  TAtlasTestsMarkShape = (Bar, Dot);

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
    /// <summary>Deckkraft der Farbe über dem Grund der Rinne.</summary>
    cStrength = 0.85;
  private
    FMarks: IAtlasTestsMarks;
    FElement: TAtlasDrawnElement;
    FShape: TAtlasTestsMarkShape;
    /// <summary>Farbe aus dem letzten MarkAt; TAtlasIdeGutterMarks zeichnet direkt danach.</summary>
    FLastTone: TAtlasTestMarkTone;
  public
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

implementation

uses
  System.Math;

{ TAtlasTestsGutterLayer }

constructor TAtlasTestsGutterLayer.Create(const AMarks: IAtlasTestsMarks; AElement: TAtlasDrawnElement;
  AShape: TAtlasTestsMarkShape);
begin
  inherited Create;
  FMarks := AMarks;
  FElement := AElement;
  FShape := AShape;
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
end;

procedure TAtlasTestsGutterLayer.PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
  ABack: TAtlasColor);
var
  mMark: TRect;
  mSize: Integer;
  mColor: TAtlasColor;
begin
  case FLastTone of
    TAtlasTestMarkTone.Good:
      mColor := AColors.Add;
    TAtlasTestMarkTone.Bad:
      mColor := AColors.Error;
  else
    mColor := AColors.Muted;
  end;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(TAtlasColorMath.Mix(mColor, ABack, cStrength));
  if FShape = TAtlasTestsMarkShape.Bar then
  begin
    // Schmaler Balken über die ganze Höhe des Symbols, mittig im Platz.
    mMark := AIcon;
    mMark.Left := AIcon.Left + Max(0, (AIcon.Width - Max(cBarMinWidth, AIcon.Width div cBarShare)) div 2);
    mMark.Right := mMark.Left + Max(cBarMinWidth, AIcon.Width div cBarShare);
    ACanvas.FillRect(mMark);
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

end.
