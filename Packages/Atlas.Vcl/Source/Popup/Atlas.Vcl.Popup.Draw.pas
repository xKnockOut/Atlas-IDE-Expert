/// <summary>Gemeinsame Zeichenbausteine der Popups: Farbumwandlung, Maße der Chips und Tags, Daumen der Scrollleisten
/// und Trennlinie.</summary>
/// <remarks>
/// Gemeinsame Zeichenbausteine der Popups: Farbumwandlung, Maße der
/// Chips und Tags (einheitlich Innenabstand 12, Radius 4 in logischen Pixeln),
/// Daumen der Scrollleisten (Muted über Fläche, AtlasMixThumb) und Trennlinie,
/// dazu das Bild eines Hinweises.
/// Bisher hatte jedes Fenster eigene Kopien mit leicht abweichenden Werten.</remarks>
unit Atlas.Vcl.Popup.Draw;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Notifications.Contract;

type
  TAtlasDraw = class
  public const
    /// <summary>Innenabstand links und rechts zusammen (logische Pixel) für Chips und Tags.</summary>
    cChipPad = cAtlasChipPad;
    /// <summary>Eckenradius (logische Pixel) für Chips und Tags.</summary>
    cChipRadius = cAtlasChipRadius;
  public
    /// <summary>Farbe des Scroll-Daumens.</summary>
    class function ThumbColor(const AColors: TAtlasColors): TAtlasColor; static;
    /// <summary>Daumen einer Scrollleiste in ARect; ARadius in Gerätepixeln, 0 = eckig.</summary>
    class procedure Thumb(ACanvas: TCanvas; const ARect: TRect; const AColors: TAtlasColors;
      ARadius: Integer); static;
    /// <summary>Waagrechte Trennlinie von ALeft bis ARight auf Höhe AY.</summary>
    class procedure Separator(ACanvas: TCanvas; ALeft, ARight, AY: Integer; AColor: TAtlasColor); static;
    /// <summary>APicture in AArea zeichnen lassen; nil zeichnet nichts. ACanvas hat danach dieselben Objekte, Farben
    /// und denselben Ausschnitt wie zuvor.</summary>
    class procedure Picture(ACanvas: TCanvas; const APicture: TAtlasNotificationPicture; const AArea: TRect); static;
  end;

/// <summary>TColor zur Atlas-Farbe (gleiches Format); eine Stelle für alle Popups.</summary>
function ToColor(AColor: TAtlasColor): TColor;

implementation

uses
  Winapi.Windows;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

{ TAtlasDraw }

class function TAtlasDraw.ThumbColor(const AColors: TAtlasColors): TAtlasColor;
begin
  Result := TAtlasColorMath.Mix(AColors.Muted, AColors.Surface, cAtlasMixThumb);
end;

class procedure TAtlasDraw.Thumb(ACanvas: TCanvas; const ARect: TRect; const AColors: TAtlasColors;
  ARadius: Integer);
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := ToColor(ThumbColor(AColors));
  if ARadius <= 0 then
  begin
    ACanvas.FillRect(ARect);
    Exit;
  end;
  ACanvas.Pen.Style := psClear;
  // Bei psClear zeichnet RoundRect ein Pixel kleiner; deshalb +1.
  ACanvas.RoundRect(ARect.Left, ARect.Top, ARect.Right + 1, ARect.Bottom + 1, 2 * ARadius, 2 * ARadius);
  ACanvas.Pen.Style := psSolid;
end;

class procedure TAtlasDraw.Separator(ACanvas: TCanvas; ALeft, ARight, AY: Integer; AColor: TAtlasColor);
begin
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Color := ToColor(AColor);
  ACanvas.MoveTo(ALeft, AY);
  ACanvas.LineTo(ARight, AY);
end;

class procedure TAtlasDraw.Picture(ACanvas: TCanvas; const APicture: TAtlasNotificationPicture; const AArea: TRect);
var
  mDC: HDC;
  mState: Integer;
begin
  if not Assigned(APicture) then
  begin
    Exit;
  end;
  mDC := ACanvas.Handle;
  mState := SaveDC(mDC);
  try
    APicture(mDC, AArea);
  finally
    RestoreDC(mDC, mState);
  end;
end;

end.
