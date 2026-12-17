/// <summary>Zeichnet den Statuspunkt in Signalfarbe (Füllung und Rand eines TAtlasSignal) an einer Stelle für alle
/// Fenster (#1255).</summary>
/// <remarks>
/// Statuspunkt in Signalfarbe (#1255): ein Kreis mit Füllung Fill und Rand Ring eines TAtlasSignal. Statusleiste,
/// Statusfenster, Benachrichtigungen, Einrichtung, Atlas-Feld der IDE-Statusleiste und Aktivitätsleiste zeichneten
/// ihn je selbst (Pinsel, Stift, Ellipse, Rechteck um die Mitte); dabei lag der Kreis mal um einen Mittelpunkt mit
/// Radius (rechts und unten ein Pixel mehr, damit er symmetrisch wirkt), mal in einem Quadrat ab der linken oberen
/// Ecke. TAtlasStatusDot rechnet beide Lagen und zeichnet; die Farben kommen aus der Palette der Fläche, auf der der
/// Punkt liegt (Aufrufer: TAtlasColors.Signals bzw. ForChrome), nie aus den Textfarben.
/// TAtlasStatusDotView ist der Punkt als eigenes Steuerelement für Fenster, die ihn neben Beschriftungen setzen: Farbe
/// nach Kind aus TAtlasUiTheme.WindowColors, Größe cSize in 96 dpi.</remarks>
unit Atlas.Vcl.Controls.StatusDot;

interface

uses
  System.Types,
  System.Classes,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.Plugin.Style.Signal;

type
  TAtlasStatusDot = record
  public
    /// <summary>Rechteck des Punkts um ACenter mit ARadius: rechts und unten ein Pixel mehr (Ellipse schließt die
    /// rechte und untere Kante aus).</summary>
    class function AroundCenter(const ACenter: TPoint; ARadius: Integer): TRect; static;
    /// <summary>Rechteck des Punkts als Quadrat der Kante ASize ab ALeft/ATop.</summary>
    class function InSquare(ALeft, ATop, ASize: Integer): TRect; static;
    /// <summary>Zeichnet den Punkt in ARect: Füllung ASignal.Fill, Rand ASignal.Ring.</summary>
    class procedure Paint(ACanvas: TCanvas; const ARect: TRect; const ASignal: TAtlasSignal); static;
  end;

  TAtlasStatusDotView = class(TGraphicControl)
  public const
    /// <summary>Durchmesser in 96 dpi.</summary>
    cSize = 10;
  private
    FKind: TAtlasSignalKind;
    /// <summary>Setzt die Bedeutung des Punkts und zeichnet ihn in der zugehörigen Signalfarbe neu; gleicher Wert
    /// ändert nichts.</summary>
    procedure SetKind(AValue: TAtlasSignalKind);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Bedeutung des Punkts (etwa Fehler, Warnung, in Ordnung); bestimmt Füllung und Rand.</summary>
    property Kind: TAtlasSignalKind read FKind write SetKind;
  end;

implementation

uses
  Atlas.Vcl.Theme.Service;

{ TAtlasStatusDot }

class function TAtlasStatusDot.AroundCenter(const ACenter: TPoint; ARadius: Integer): TRect;
begin
  Result := TRect.Create(ACenter.X - ARadius, ACenter.Y - ARadius, ACenter.X + ARadius + 1, ACenter.Y + ARadius + 1);
end;

class function TAtlasStatusDot.InSquare(ALeft, ATop, ASize: Integer): TRect;
begin
  Result := TRect.Create(ALeft, ATop, ALeft + ASize, ATop + ASize);
end;

class procedure TAtlasStatusDot.Paint(ACanvas: TCanvas; const ARect: TRect; const ASignal: TAtlasSignal);
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(ASignal.Fill);
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Color := TColor(ASignal.Ring);
  ACanvas.Ellipse(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom);
end;

{ TAtlasStatusDotView }

constructor TAtlasStatusDotView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FKind := TAtlasSignalKind.Idle;
  Width := ScaleValue(cSize);
  Height := ScaleValue(cSize);
end;

procedure TAtlasStatusDotView.SetKind(AValue: TAtlasSignalKind);
begin
  if AValue = FKind then
  begin
    Exit;
  end;
  FKind := AValue;
  Invalidate;
end;

procedure TAtlasStatusDotView.Paint;
var
  mSize: Integer;
begin
  mSize := Width;
  if Height < mSize then
  begin
    mSize := Height;
  end;
  TAtlasStatusDot.Paint(Canvas, TAtlasStatusDot.InSquare((Width - mSize) div 2, (Height - mSize) div 2, mSize),
    TAtlasUiTheme.WindowColors(Self).Signals.Get(FKind));
end;

end.
