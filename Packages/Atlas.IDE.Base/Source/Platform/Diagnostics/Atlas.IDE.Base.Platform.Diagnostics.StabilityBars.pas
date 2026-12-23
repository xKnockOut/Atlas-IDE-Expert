/// <summary>Tagesbalken des Reiters „Stabilität“ (#4016): je Tag ein gestapelter Balken der Ereignisarten mit den
/// Grenzen der Atlas-Versionen.</summary>
/// <remarks>
/// Selbst gezeichnet, reine VCL, einzige Verwendung im Diagnosefenster: Abstürze stehen in Fehlerfarbe zuunterst,
/// darüber Hänger in Warnfarbe, dann Abschaltungen, Neustarts des Servers und Compilerfehler in Akzentfarbe und
/// gedämpft. Oben steht je Abschnitt die Version, an ihrer Grenze eine senkrechte Linie, unten der erste und der
/// letzte Tag. Der gewählte Tag ist hinterlegt; ein Klick wählt ihn. Die Lage rechnet TAtlasStabilityBarMath.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityBars;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Text.Stability.Contract,
  Atlas.Vcl.Controls.PaintSurface;

type
  /// <summary>Gezeichnete Tagesbalken; ein Klick wählt den Tag.</summary>
  TAtlasStabilityBars = class(TAtlasPaintSurface)
  private
    FColors: TAtlasColors;
    FDays: TArray<TStabilityDay>;
    FSelected: Integer;
    FOnSelectDay: TProc<Integer>;
    /// <summary>AValue (96 dpi) in Gerätepixeln.</summary>
    function Scaled(AValue: Integer): Integer;
    /// <summary>Text gedämpft in ARect, rechtsbündig bei ARight, bei Platzmangel mit „…“.</summary>
    procedure PaintLabel(const ARect: TRect; const AText: string; ARight: Boolean);
    /// <summary>Hinterlegt den gewählten Tag.</summary>
    procedure PaintSelection;
    /// <summary>Balken aller Tage in der Fläche AArea, der höchste reicht bis an ihren oberen Rand.</summary>
    procedure PaintDays(const AArea: TRect);
    /// <summary>Versionen in der obersten Zeile der Höhe AHeight und Linien an ihren Grenzen.</summary>
    procedure PaintVersions(AHeight: Integer);
  protected
    /// <summary>Zeichnet Hintergrund, gewählten Tag, Balken, Versionen und die beiden Randtage.</summary>
    procedure Paint; override;
    /// <summary>Ein Linksklick meldet den Tag unter der Maus.</summary>
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    /// <summary>Fläche ohne Tage in den hellen Farben.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Farbe der Ereignisart AKind in AColors.</summary>
    class function KindColor(AKind: TStabilityKind; const AColors: TAtlasColors): TColor; static;
    /// <summary>Zeigt ADays; ASelected ist der Index des gewählten Tages oder -1.</summary>
    procedure SetDays(const ADays: TArray<TStabilityDay>; ASelected: Integer);
    /// <summary>Setzt die Farben und zeichnet neu.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Gezeigte Tage, ältester zuerst.</summary>
    property Days: TArray<TStabilityDay> read FDays;
    /// <summary>Index des gewählten Tages; -1 ohne.</summary>
    property Selected: Integer read FSelected;
    /// <summary>Klick auf den Tag mit diesem Index.</summary>
    property OnSelectDay: TProc<Integer> read FOnSelectDay write FOnSelectDay;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Plugin.Diagnostics.StabilityLayout;

const
  // Bei 96 dpi: Höhe der Zeilen für Versionen und Tage, Abstand der Texte zum Rand, Lücke zwischen zwei Balken und
  // Mindesthöhe eines Stücks.
  cLabelHeight = 18;
  cLabelGap = 4;
  cBarGap = 2;
  cMinSegment = 2;
  // Deckkraft der Farbe für Compilerfehler (von der Abschaltung) und für Bremsungen (vom Hänger), damit sich beide
  // von ihrem kräftigen Gegenstück abheben.
  cSoftAccent = 0.5;

{ TAtlasStabilityBars }

constructor TAtlasStabilityBars.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FColors := TAtlasColors.Light;
  FSelected := -1;
end;

class function TAtlasStabilityBars.KindColor(AKind: TStabilityKind; const AColors: TAtlasColors): TColor;
var
  mColor: TAtlasColor;
begin
  case AKind of
    TStabilityKind.Crash:
      mColor := AColors.Error;
    TStabilityKind.Hang:
      mColor := AColors.Warn;
    TStabilityKind.Trip:
      mColor := AColors.Accent;
    TStabilityKind.ServerCrash:
      mColor := AColors.Muted;
    TStabilityKind.Brake:
      mColor := TAtlasColorMath.Mix(AColors.Warn, AColors.Surface, cSoftAccent);
  else
    mColor := TAtlasColorMath.Mix(AColors.Accent, AColors.Surface, cSoftAccent);
  end;
  Result := TColor(mColor);
end;

function TAtlasStabilityBars.Scaled(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

procedure TAtlasStabilityBars.SetDays(const ADays: TArray<TStabilityDay>; ASelected: Integer);
begin
  FDays := ADays;
  FSelected := ASelected;
  Invalidate;
end;

procedure TAtlasStabilityBars.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  Invalidate;
end;

procedure TAtlasStabilityBars.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mDay: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  mDay := TAtlasStabilityBarMath.DayAt(X, Length(FDays), Width);
  if (Button = mbLeft) and (mDay >= 0) and Assigned(FOnSelectDay) then
  begin
    FOnSelectDay(mDay);
  end;
end;

procedure TAtlasStabilityBars.PaintLabel(const ARect: TRect; const AText: string; ARight: Boolean);
const
  cFlags: array[Boolean] of Cardinal = (DT_LEFT, DT_RIGHT);
var
  mRect: TRect;
begin
  mRect := ARect;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := TColor(FColors.Muted);
  DrawText(Canvas.Handle, PChar(AText), Length(AText), mRect, cFlags[ARight] or DT_SINGLELINE or DT_VCENTER or
    DT_NOPREFIX or DT_END_ELLIPSIS);
end;

procedure TAtlasStabilityBars.PaintSelection;
var
  mColumn: TPoint;
begin
  if (FSelected >= 0) and (FSelected <= High(FDays)) then
  begin
    mColumn := TAtlasStabilityBarMath.Column(FSelected, Length(FDays), Width);
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := TColor(FColors.Selection);
    Canvas.FillRect(Rect(mColumn.X, 0, mColumn.Y, Height));
  end;
end;

procedure TAtlasStabilityBars.PaintDays(const AArea: TRect);
var
  mColumn: TPoint;
  mHighest, mIndex: Integer;
  mSegment: TAtlasStabilitySegment;
begin
  mHighest := TAtlasStabilityBarMath.Highest(FDays);
  Canvas.Brush.Style := bsSolid;
  for mIndex := 0 to High(FDays) do
  begin
    mColumn := TAtlasStabilityBarMath.Column(mIndex, Length(FDays), Width);
    for mSegment in TAtlasStabilityBarMath.Segments(FDays[mIndex].Counts, mHighest, AArea.Top, AArea.Bottom,
      Scaled(cMinSegment)) do
    begin
      Canvas.Brush.Color := KindColor(mSegment.Kind, FColors);
      // Auch bei 90 Tagen in einem schmalen Fenster bleibt ein Balken einen Punkt breit.
      Canvas.FillRect(Rect(mColumn.X, mSegment.Top, Max(mColumn.X + 1, mColumn.Y - Scaled(cBarGap)),
        mSegment.Bottom));
    end;
  end;
  Canvas.Pen.Color := TColor(FColors.Line);
  Canvas.MoveTo(0, AArea.Bottom);
  Canvas.LineTo(Width, AArea.Bottom);
end;

procedure TAtlasStabilityBars.PaintVersions(AHeight: Integer);
var
  mDay, mEnd, mIndex, mLeft: Integer;
  mDays: TArray<Integer>;
begin
  Canvas.Pen.Color := TColor(FColors.Muted);
  mEnd := Width;
  mDays := TAtlasStabilityBarMath.VersionDays(FDays);
  // Von rechts: Jede Beschriftung endet an der nächsten Grenze.
  for mIndex := High(mDays) downto 0 do
  begin
    mDay := mDays[mIndex];
    mLeft := TAtlasStabilityBarMath.Column(mDay, Length(FDays), Width).X;
    if (mDay > 0) and FDays[mDay].VersionStart then
    begin
      Canvas.MoveTo(mLeft, 0);
      Canvas.LineTo(mLeft, Height - AHeight);
    end;
    PaintLabel(Rect(mLeft + Scaled(cLabelGap), 0, mEnd, AHeight), FDays[mDay].Version, False);
    mEnd := mLeft;
  end;
end;

procedure TAtlasStabilityBars.Paint;
var
  mLabel: Integer;
  mFoot: TRect;
begin
  Canvas.Font := Font;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColor(FColors.Surface);
  Canvas.FillRect(ClientRect);
  if Length(FDays) > 0 then
  begin
    mLabel := Scaled(cLabelHeight);
    PaintSelection;
    PaintDays(Rect(0, mLabel, Width, Height - mLabel));
    PaintVersions(mLabel);
    mFoot := Rect(Scaled(cLabelGap), Height - mLabel, Width div 2, Height);
    PaintLabel(mFoot, TAtlasStabilityView.DayText(FDays[0].Day), False);
    mFoot := Rect(Width div 2, Height - mLabel, Width - Scaled(cLabelGap), Height);
    PaintLabel(mFoot, TAtlasStabilityView.DayText(FDays[High(FDays)].Day), True);
  end;
  inherited Paint;
end;

end.
