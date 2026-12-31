/// <summary>Benannte Lesezeichen in der Rinne als Schicht der gemeinsamen Zeichenschicht: das Symbol.</summary>
/// <remarks>
/// Benannte Lesezeichen in der Rinne (#622) als Schicht der gemeinsamen
/// Zeichenschicht TAtlasIdeGutterMarks (wie die Notizen, #545):
/// - Symbol: kleines Lesezeichenband in der Warnfarbe, wenn an der Zeile ein
///   gefundenes Lesezeichen steht und der Zeileninhalt noch zum Anker passt
///   (sonst wartet das Symbol auf das nächste Wiederfinden).
/// Hier nur Zeichnen; den Tooltip liefert TAtlasMarksTipTexts, die Schicht der Rinne (Wiederfinden,
/// Abfrage, Einstellung) setzt die Shell aus IAtlasBookmarks und diesem Maler zusammen.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.Gutter;

interface

uses
  System.Types,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Editor.Contract.GutterLayer;

type
  TAtlasBookmarksGutterPainter = class
  public
    /// <summary>Symbol im Feld AIcon.</summary>
    class procedure PaintIcon(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); static;
  end;

implementation

uses
  System.Math;

const
  // Band: drei Viertel der Symbolbreite, mindestens 4 Pixel; Kerbe ein Viertel der Höhe.
  cBandShare = 3;
  cBandShareOf = 4;
  cMinBandWidth = 4;
  cNotchShareOf = 4;
  // Anteil der Warnfarbe in der Füllung (Rest Hintergrund).
  cBandFillMix = 0.85;

{ TAtlasBookmarksGutterPainter }

class procedure TAtlasBookmarksGutterPainter.PaintIcon(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect;
  const AColors: TAtlasColors; ABack: TAtlasColor);
var
  mNotch, mLeft, mRight, mWidth: Integer;
begin
  // Lesezeichenband: schmales Rechteck mit Kerbe unten, in der Warnfarbe.
  mWidth := Max(cMinBandWidth, (AIcon.Width * cBandShare) div cBandShareOf);
  mLeft := AIcon.Left + Max(0, (AIcon.Width - mWidth) div 2);
  mRight := mLeft + mWidth;
  mNotch := Max(2, AIcon.Height div cNotchShareOf);
  ACanvas.Area(TArray<TPoint>.Create(TPoint.Create(mLeft, AIcon.Top), TPoint.Create(mRight, AIcon.Top),
    TPoint.Create(mRight, AIcon.Bottom), TPoint.Create((mLeft + mRight) div 2, AIcon.Bottom - mNotch),
    TPoint.Create(mLeft, AIcon.Bottom)), TAtlasColorMath.Mix(AColors.Warn, ABack, cBandFillMix), AColors.Warn);
end;

end.
