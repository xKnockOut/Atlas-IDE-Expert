/// <summary>Maßlinien über dem Designer.</summary>
/// <remarks>
/// Maßlinien über dem Designer (#605): Linien mit Endstrichen und einer Marke
/// mit dem Abstand in Pixeln; gleiche Abstände in der Akzentfarbe, die übrigen
/// in der Fehlerfarbe (rot wie die Maßlinien gängiger Entwurfswerkzeuge), dazu
/// freie Marken (Breite × Höhe). Durchsichtiges Fenster wie die Umrisse
/// (TAtlasDesignerOutlines): gehört dem Hauptfenster der IDE, nimmt nie den
/// Fokus, alle Klicks gehen durch (WS_EX_TRANSPARENT).</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.MeasureOverlay;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Designer.Forms.Hosting.Overlay;

type
  TAtlasMeasureMark = record
    /// <summary>Linie von FromPoint nach ToPoint im Client des Fensters; gleich = nur eine Marke an FromPoint.
    /// </summary>
    FromPoint: TPoint;
    ToPoint: TPoint;
    Caption: string;
    /// <summary>Hervorgehoben: gleicher Abstand bzw. gleiche Größe wie anderswo.</summary>
    Accent: Boolean;
    /// <summary>Linie von AFrom nach ATo mit der Beschriftung ACaption; AAccent: gleicher Abstand.</summary>
    class function Line(const AFrom, ATo: TPoint; const ACaption: string; AAccent: Boolean): TAtlasMeasureMark;
      static;
    /// <summary>Marke ohne Linie an AAt.</summary>
    class function Badge(const AAt: TPoint; const ACaption: string; AAccent: Boolean): TAtlasMeasureMark; static;
    /// <summary>Gleicht die Marke AOther?</summary>
    function SameAs(const AOther: TAtlasMeasureMark): Boolean;
  end;

  TAtlasMeasureOverlay = class(TAtlasDesignerOverlay)
  private
    FMarks: TArray<TAtlasMeasureMark>;
    /// <summary>Zeichnet die Linie AMark.</summary>
    procedure DrawLine(const AMark: TAtlasMeasureMark);
    procedure DrawBadge(const AAt: TPoint; const ACaption: string; AColor: TColor);
  protected
    procedure Paint; override;
  public
    /// <summary>AOwnerWindow: Hauptfenster der IDE.</summary>
    constructor CreateOverlay(AOwner: TComponent; AOwnerWindow: HWND; const AColors: TAtlasColors);
    /// <summary>Marken über AScreen (Bildschirm) zeigen, ohne den Fokus zu nehmen; gleiche Marken an gleicher
    /// Stelle zeichnen nicht neu.</summary>
    procedure ShowMarks(const AScreen: TRect; const AMarks: TArray<TAtlasMeasureMark>);
    /// <summary>Blendet die Linien aus.</summary>
    procedure HideMarks;
    /// <summary>Ist das Fenster zu sehen?</summary>
    function Shown: Boolean;
    /// <summary>Gezeigte Marken.</summary>
    property Marks: TArray<TAtlasMeasureMark> read FMarks;
  end;

implementation

const
  /// <summary>Länge der Endstriche quer zur Linie und Rundung der Marke, logische Pixel.</summary>
  cTickLength = 4;
  cBadgeRadius = 4;

{ TAtlasMeasureMark }

class function TAtlasMeasureMark.Line(const AFrom, ATo: TPoint; const ACaption: string;
  AAccent: Boolean): TAtlasMeasureMark;
begin
  Result.FromPoint := AFrom;
  Result.ToPoint := ATo;
  Result.Caption := ACaption;
  Result.Accent := AAccent;
end;

class function TAtlasMeasureMark.Badge(const AAt: TPoint; const ACaption: string;
  AAccent: Boolean): TAtlasMeasureMark;
begin
  Result := Line(AAt, AAt, ACaption, AAccent);
end;

function TAtlasMeasureMark.SameAs(const AOther: TAtlasMeasureMark): Boolean;
begin
  Result := (FromPoint = AOther.FromPoint) and (ToPoint = AOther.ToPoint) and (Caption = AOther.Caption) and
    (Accent = AOther.Accent);
end;

function SameMarks(const A, B: TArray<TAtlasMeasureMark>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  mIndex := 0;
  while Result and (mIndex < Length(A)) do
  begin
    Result := A[mIndex].SameAs(B[mIndex]);
    Inc(mIndex);
  end;
end;

{ TAtlasMeasureOverlay }

constructor TAtlasMeasureOverlay.CreateOverlay(AOwner: TComponent; AOwnerWindow: HWND; const AColors: TAtlasColors);
begin
  inherited CreateOverlayWindow(AOwner, AOwnerWindow, AColors,
    [TAtlasOverlayOption.Popup, TAtlasOverlayOption.KeyColor, TAtlasOverlayOption.ClickThrough]);
end;

procedure TAtlasMeasureOverlay.Paint;
var
  mMark: TAtlasMeasureMark;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := cKeyColor;
  Canvas.FillRect(ClientRect);
  Canvas.Font := Font;
  for mMark in FMarks do
  begin
    DrawLine(mMark);
  end;
  Canvas.Pen.Style := psSolid;
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasMeasureOverlay.DrawLine(const AMark: TAtlasMeasureMark);
var
  mColor: TColor;
  mTick: Integer;
begin
  mColor := TColor(Colors.Error);
  if AMark.Accent then
  begin
    mColor := TColor(Colors.Accent);
  end;
  if AMark.FromPoint <> AMark.ToPoint then
  begin
    mTick := ScalePx(cTickLength);
    Canvas.Pen.Color := mColor;
    Canvas.Pen.Width := 1;
    Canvas.MoveTo(AMark.FromPoint.X, AMark.FromPoint.Y);
    Canvas.LineTo(AMark.ToPoint.X, AMark.ToPoint.Y);
    // Endstriche quer zur Linie.
    if AMark.FromPoint.Y = AMark.ToPoint.Y then
    begin
      Canvas.MoveTo(AMark.FromPoint.X, AMark.FromPoint.Y - mTick);
      Canvas.LineTo(AMark.FromPoint.X, AMark.FromPoint.Y + mTick + 1);
      Canvas.MoveTo(AMark.ToPoint.X, AMark.ToPoint.Y - mTick);
      Canvas.LineTo(AMark.ToPoint.X, AMark.ToPoint.Y + mTick + 1);
    end
    else
    begin
      Canvas.MoveTo(AMark.FromPoint.X - mTick, AMark.FromPoint.Y);
      Canvas.LineTo(AMark.FromPoint.X + mTick + 1, AMark.FromPoint.Y);
      Canvas.MoveTo(AMark.ToPoint.X - mTick, AMark.ToPoint.Y);
      Canvas.LineTo(AMark.ToPoint.X + mTick + 1, AMark.ToPoint.Y);
    end;
  end;
  if AMark.Caption <> '' then
  begin
    DrawBadge(Point((AMark.FromPoint.X + AMark.ToPoint.X) div 2, (AMark.FromPoint.Y + AMark.ToPoint.Y) div 2),
      AMark.Caption, mColor);
  end;
end;

/// <summary>Marke mit dem Text auf einer Fläche in AColor, mittig an AAt.</summary>
procedure TAtlasMeasureOverlay.DrawBadge(const AAt: TPoint; const ACaption: string; AColor: TColor);
var
  mSize: TSize;
  mBox: TRect;
begin
  mSize := Canvas.TextExtent(ACaption);
  mBox := Rect(AAt.X - mSize.cx div 2 - ScalePx(cTextInset), AAt.Y - mSize.cy div 2 - ScalePx(1),
    AAt.X + (mSize.cx + 1) div 2 + ScalePx(cTextInset),
    AAt.Y + (mSize.cy + 1) div 2 + ScalePx(1));
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := AColor;
  Canvas.Pen.Color := AColor;
  Canvas.RoundRect(mBox.Left, mBox.Top, mBox.Right, mBox.Bottom, ScalePx(cBadgeRadius), ScalePx(cBadgeRadius));
  Canvas.Font.Color := clWhite;
  Canvas.Brush.Style := bsClear;
  Canvas.TextOut(mBox.Left + ScalePx(cTextInset), mBox.Top + ScalePx(1), ACaption);
end;

procedure TAtlasMeasureOverlay.ShowMarks(const AScreen: TRect; const AMarks: TArray<TAtlasMeasureMark>);
begin
  if AScreen.IsEmpty or (Length(AMarks) = 0) then
  begin
    HideMarks;
    Exit;
  end;
  if Shown and (BoundsRect = AScreen) and SameMarks(FMarks, AMarks) then
  begin
    Exit;
  end;
  FMarks := AMarks;
  HandleNeeded;
  SetWindowPos(Handle, HWND_TOP, AScreen.Left, AScreen.Top, AScreen.Width, AScreen.Height,
    SWP_NOACTIVATE or SWP_SHOWWINDOW);
  Invalidate;
end;

procedure TAtlasMeasureOverlay.HideMarks;
begin
  FMarks := nil;
  if HandleAllocated then
  begin
    ShowWindow(Handle, SW_HIDE);
  end;
end;

function TAtlasMeasureOverlay.Shown: Boolean;
begin
  Result := HandleAllocated and IsWindowVisible(Handle);
end;

end.
