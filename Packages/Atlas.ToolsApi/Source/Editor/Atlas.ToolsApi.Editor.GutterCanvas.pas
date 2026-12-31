/// <summary>Zeichnet die Symbole der Rinne (IAtlasGutterCanvas) auf eine Fläche der VCL.</summary>
/// <remarks>
/// Jeder Aufruf stellt Stift, Pinsel und Schrift der Fläche danach wieder her: Sie gehört dem Editor der IDE. Nur
/// während des Zeichnens gültig.</remarks>
unit Atlas.ToolsApi.Editor.GutterCanvas;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.ToolsApi.Editor.Contract.GutterLayer;

type
  TAtlasGutterCanvas = class(TInterfacedObject, IAtlasGutterCanvas)
  private type
    /// <summary>Etwas auf die Fläche zeichnen.</summary>
    TDraw = reference to procedure(const ACanvas: TCanvas);
  private
    FCanvas: TCanvas;
    FBack: Cardinal;
    /// <summary>Zeichnet mit ADraw: Rand ALine in der Breite AWidth, Füllung AFill. Danach gelten wieder Stift und
    /// Pinsel von vorher.</summary>
    procedure Draw(AFill, ALine: Cardinal; AWidth: Integer; const ADraw: TDraw);
  public
    /// <summary>Fläche ACanvas; den Grund liest sie gleich am Pixel innen neben ACorner (links oben).</summary>
    constructor Create(ACanvas: TCanvas; const ACorner: TPoint);
    /// <inheritdoc/>
    function Back: Cardinal;
    /// <inheritdoc/>
    procedure Bar(const ARect: TRect; AColor: Cardinal);
    /// <inheritdoc/>
    procedure Circle(const ARect: TRect; AColor: Cardinal; AFill: TAtlasGutterFill);
    /// <inheritdoc/>
    procedure Area(const APoints: TArray<TPoint>; AFill, ALine: Cardinal);
    /// <inheritdoc/>
    procedure Lines(const APoints: TArray<TPoint>; AColor: Cardinal);
    /// <inheritdoc/>
    procedure Curve(const ABox: TRect; const AStart, AEnd: TPoint; AColor: Cardinal; AWidth: Integer);
    /// <inheritdoc/>
    procedure Badge(const ARect: TRect; ACorner: Integer; AFill, ALine: Cardinal);
    /// <inheritdoc/>
    procedure Caption(const ARect: TRect; const AText: string; AHeight: Integer; AColor: Cardinal);
  end;

implementation

uses
  System.UITypes,
  Winapi.Windows;

{ TAtlasGutterCanvas }

constructor TAtlasGutterCanvas.Create(ACanvas: TCanvas; const ACorner: TPoint);
begin
  inherited Create;
  FCanvas := ACanvas;
  FBack := GetPixel(ACanvas.Handle, ACorner.X + 1, ACorner.Y + 1);
  if FBack = CLR_INVALID then
  begin
    FBack := Cardinal(ColorToRGB(ACanvas.Brush.Color));
  end;
end;

procedure TAtlasGutterCanvas.Draw(AFill, ALine: Cardinal; AWidth: Integer; const ADraw: TDraw);
var
  mOldBrush: TBrush;
  mOldPen: TPen;
begin
  mOldBrush := TBrush.Create;
  try
    mOldBrush.Assign(FCanvas.Brush);
    mOldPen := TPen.Create;
    try
      mOldPen.Assign(FCanvas.Pen);
      FCanvas.Brush.Style := bsSolid;
      FCanvas.Brush.Color := TColor(AFill);
      FCanvas.Pen.Color := TColor(ALine);
      FCanvas.Pen.Width := AWidth;
      ADraw(FCanvas);
    finally
      FCanvas.Pen.Assign(mOldPen);
      mOldPen.Free;
    end;
  finally
    FCanvas.Brush.Assign(mOldBrush);
    mOldBrush.Free;
  end;
end;

function TAtlasGutterCanvas.Back: Cardinal;
begin
  Result := FBack;
end;

procedure TAtlasGutterCanvas.Bar(const ARect: TRect; AColor: Cardinal);
var
  mRect: TRect;
begin
  mRect := ARect;
  Draw(AColor, AColor, 1,
    procedure(const ACanvas: TCanvas)
    begin
      ACanvas.FillRect(mRect);
    end);
end;

procedure TAtlasGutterCanvas.Circle(const ARect: TRect; AColor: Cardinal; AFill: TAtlasGutterFill);
var
  mRect: TRect;
begin
  mRect := ARect;
  Draw(AColor, AColor, 1,
    procedure(const ACanvas: TCanvas)
    var
      mCenter: Integer;
    begin
      if AFill = TAtlasGutterFill.LeftHalf then
      begin
        // Gegen den Uhrzeigersinn von oben Mitte nach unten Mitte.
        mCenter := mRect.Left + mRect.Width div 2;
        ACanvas.Pie(mRect.Left, mRect.Top, mRect.Right, mRect.Bottom, mCenter, mRect.Top, mCenter, mRect.Bottom);
      end;
      if AFill <> TAtlasGutterFill.Full then
      begin
        ACanvas.Brush.Style := bsClear;
      end;
      ACanvas.Ellipse(mRect);
    end);
end;

procedure TAtlasGutterCanvas.Area(const APoints: TArray<TPoint>; AFill, ALine: Cardinal);
begin
  Draw(AFill, ALine, 1,
    procedure(const ACanvas: TCanvas)
    begin
      ACanvas.Polygon(APoints);
    end);
end;

procedure TAtlasGutterCanvas.Lines(const APoints: TArray<TPoint>; AColor: Cardinal);
begin
  Draw(AColor, AColor, 1,
    procedure(const ACanvas: TCanvas)
    begin
      ACanvas.Polyline(APoints);
    end);
end;

procedure TAtlasGutterCanvas.Curve(const ABox: TRect; const AStart, AEnd: TPoint; AColor: Cardinal; AWidth: Integer);
var
  mBox: TRect;
  mStart, mEnd: TPoint;
begin
  mBox := ABox;
  mStart := AStart;
  mEnd := AEnd;
  Draw(AColor, AColor, AWidth,
    procedure(const ACanvas: TCanvas)
    begin
      ACanvas.Arc(mBox.Left, mBox.Top, mBox.Right, mBox.Bottom, mStart.X, mStart.Y, mEnd.X, mEnd.Y);
    end);
end;

procedure TAtlasGutterCanvas.Badge(const ARect: TRect; ACorner: Integer; AFill, ALine: Cardinal);
var
  mRect: TRect;
begin
  mRect := ARect;
  Draw(AFill, ALine, 1,
    procedure(const ACanvas: TCanvas)
    begin
      ACanvas.RoundRect(mRect.Left, mRect.Top, mRect.Right, mRect.Bottom, ACorner, ACorner);
    end);
end;

procedure TAtlasGutterCanvas.Caption(const ARect: TRect; const AText: string; AHeight: Integer; AColor: Cardinal);
var
  mRect: TRect;
begin
  mRect := ARect;
  Draw(FBack, AColor, 1,
    procedure(const ACanvas: TCanvas)
    var
      mOldFont: TFont;
      mSize: TSize;
    begin
      mOldFont := TFont.Create;
      try
        mOldFont.Assign(ACanvas.Font);
        ACanvas.Font.Height := -AHeight;
        ACanvas.Font.Style := [fsBold];
        ACanvas.Font.Color := TColor(AColor);
        ACanvas.Brush.Style := bsClear;
        mSize := ACanvas.TextExtent(AText);
        ACanvas.TextOut(mRect.Left + (mRect.Width - mSize.cx) div 2, mRect.Top + (mRect.Height - mSize.cy) div 2,
          AText);
      finally
        ACanvas.Font.Assign(mOldFont);
        mOldFont.Free;
      end;
    end);
end;

end.
