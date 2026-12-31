/// <summary>Zeichnet die Symbole der Atlas-Spalte in ihre Zelle, in Größe und Farbe passend zum Grund.</summary>
/// <remarks>
/// Zeichnet die Symbole der Atlas-Spalte (TAtlasIdeGutterColumn) in ihre Zelle:
/// ✕ Fehler, ▲ Warnung, ● Hinweis, ◆ Code-Aktion, ↑/↓ Überschreibungen. Größe
/// aus der Zelle, Farbe aus TAtlasGutterPanel.SymbolColor passend zum Grund der
/// Rinne. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Gutter.Hosting.Symbols;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Editor.GutterColumn;

type
  TAtlasGutterSymbolPainter = class
  public
    /// <summary>Symbol in ARect zeichnen, Farben aus dem Grund der Spalte (hell oder dunkel wie das Thema der IDE);
    /// Pinsel und Stift der IDE bleiben erhalten.</summary>
    class procedure PaintCell(ACanvas: TCanvas; const ARect: TRect; ASymbol: TAtlasGutterSymbol); static;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Gutter.Hosting.Panel;

type
  /// <summary>Maße eines Symbols in seiner Zelle.</summary>
  TSymbolBox = record
    Left: Integer;
    Top: Integer;
    Size: Integer;
    Mid: Integer;
    Center: Integer;
    Pen: Integer;
    constructor Create(const ARect: TRect);
    /// <summary>Unterste Pixelzeile.</summary>
    function Bottom: Integer;
  end;

{ TSymbolBox }

constructor TSymbolBox.Create(const ARect: TRect);
const
  cMinSize = 6;
  cInset = 4;
  cPenDivisor = 7;
begin
  Size := Max(cMinSize, Min(ARect.Width, ARect.Height) - cInset);
  Left := ARect.Left + (ARect.Width - Size) div 2;
  Top := ARect.Top + (ARect.Height - Size) div 2;
  Mid := Top + Size div 2;
  Center := Left + Size div 2;
  Pen := Max(1, Size div cPenDivisor);
end;

function TSymbolBox.Bottom: Integer;
begin
  Result := Top + Size - 1;
end;

/// <summary>↑ (AUp) bzw. ↓: Schaft und gefüllte Spitze.</summary>
procedure PaintArrow(ACanvas: TCanvas; const ABox: TSymbolBox; AUp: Boolean);
const
  cThirds = 3;
var
  mHead: Integer;
begin
  mHead := Max(2, ABox.Size div cThirds);
  ACanvas.Pen.Width := 1;
  if AUp then
  begin
    ACanvas.Polygon([Point(ABox.Center, ABox.Top), Point(ABox.Center + mHead, ABox.Top + mHead),
      Point(ABox.Center - mHead, ABox.Top + mHead)]);
    ACanvas.Pen.Width := ABox.Pen;
    ACanvas.MoveTo(ABox.Center, ABox.Top + mHead);
    ACanvas.LineTo(ABox.Center, ABox.Bottom);
  end
  else
  begin
    ACanvas.Polygon([Point(ABox.Center, ABox.Bottom), Point(ABox.Center + mHead, ABox.Bottom - mHead),
      Point(ABox.Center - mHead, ABox.Bottom - mHead)]);
    ACanvas.Pen.Width := ABox.Pen;
    ACanvas.MoveTo(ABox.Center, ABox.Top);
    ACanvas.LineTo(ABox.Center, ABox.Bottom - mHead);
  end;
end;

procedure PaintSymbol(ACanvas: TCanvas; const ARect: TRect; ASymbol: TAtlasGutterSymbol; ABack: TAtlasColor);
const
  cQuarters = 4;
var
  mBox: TSymbolBox;
  mColor: TColor;
  mQuarter: Integer;
begin
  mBox := TSymbolBox.Create(ARect);
  mColor := TColor(TAtlasGutterPanel.SymbolColor(ASymbol, TAtlasColors.ForBackground(ABack), ABack));
  ACanvas.Pen.Color := mColor;
  ACanvas.Pen.Width := mBox.Pen;
  ACanvas.Brush.Color := mColor;
  ACanvas.Brush.Style := bsSolid;
  if ASymbol <> TAtlasGutterSymbol.Error then
  begin
    ACanvas.Pen.Width := 1;
  end;
  mQuarter := mBox.Size div cQuarters;
  case ASymbol of
    TAtlasGutterSymbol.Error:
      begin
        // ✕: zwei Diagonalen.
        ACanvas.MoveTo(mBox.Left + 1, mBox.Top + 1);
        ACanvas.LineTo(mBox.Left + mBox.Size - 1, mBox.Bottom);
        ACanvas.MoveTo(mBox.Left + mBox.Size - 2, mBox.Top + 1);
        ACanvas.LineTo(mBox.Left, mBox.Bottom);
      end;
    TAtlasGutterSymbol.Warning:
      // ▲: gefülltes Dreieck.
      ACanvas.Polygon([Point(mBox.Center, mBox.Top), Point(mBox.Left + mBox.Size - 1, mBox.Bottom),
        Point(mBox.Left, mBox.Bottom)]);
    TAtlasGutterSymbol.Hint:
      // ●: kleiner Punkt.
      ACanvas.Ellipse(mBox.Center - mQuarter, mBox.Mid - mQuarter, mBox.Center + mQuarter + 1,
        mBox.Mid + mQuarter + 1);
    TAtlasGutterSymbol.Action:
      // ◆: Raute.
      ACanvas.Polygon([Point(mBox.Center, mBox.Top), Point(mBox.Left + mBox.Size - 1, mBox.Mid),
        Point(mBox.Center, mBox.Bottom), Point(mBox.Left, mBox.Mid)]);
    TAtlasGutterSymbol.Overrides, TAtlasGutterSymbol.Overridden:
      PaintArrow(ACanvas, mBox, ASymbol = TAtlasGutterSymbol.Overrides);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

class procedure TAtlasGutterSymbolPainter.PaintCell(ACanvas: TCanvas; const ARect: TRect; ASymbol: TAtlasGutterSymbol);
var
  mSample: COLORREF;
  mBack: TAtlasColor;
  mOldBrush: TBrush;
  mOldPen: TPen;
begin
  mSample := GetPixel(ACanvas.Handle, ARect.Left + 1, ARect.Top + 1);
  mBack := TAtlasColor(mSample);
  if mSample = CLR_INVALID then
  begin
    mBack := TAtlasColor(ColorToRGB(ACanvas.Brush.Color));
  end;
  mOldBrush := TBrush.Create;
  try
    mOldBrush.Assign(ACanvas.Brush);
    mOldPen := TPen.Create;
    try
      mOldPen.Assign(ACanvas.Pen);
      PaintSymbol(ACanvas, ARect, ASymbol, mBack);
    finally
      ACanvas.Pen.Assign(mOldPen);
      mOldPen.Free;
    end;
  finally
    ACanvas.Brush.Assign(mOldBrush);
    mOldBrush.Free;
  end;
end;

end.
