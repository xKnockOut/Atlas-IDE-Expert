/// <summary>Benannte Lesezeichen in der Rinne als Schicht der gemeinsamen Zeichenschicht: Symbol und Tooltip.</summary>
/// <remarks>
/// Benannte Lesezeichen in der Rinne (#622) als Schicht der gemeinsamen
/// Zeichenschicht TAtlasIdeGutterMarks (wie die Notizen, #545):
/// - Symbol: kleines Lesezeichenband in der Warnfarbe, wenn an der Zeile ein
///   gefundenes Lesezeichen steht und der Zeileninhalt noch zum Anker passt
///   (sonst wartet das Symbol auf das nächste Wiederfinden).
/// - Tooltip: „Lesezeichen“ und der Name, bei mehreren Lesezeichen an der
///   Zeile alle Namen untereinander.
/// Hier nur Zeichnen und Tooltip-Text; die Schicht der Rinne (Wiederfinden,
/// Abfrage, Einstellung) setzt die Shell aus Wurzel und diesem Maler zusammen.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.Gutter;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasBookmarksGutterPainter = class
  public
    /// <summary>Symbol im Feld AIcon.</summary>
    class procedure PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); static;
    /// <summary>Überschrift und Text des Tooltips für die Einträge einer Zeile.</summary>
    class procedure BookmarksTipText(const ABookmarks: TArray<TAtlasBookmarkView>; out ATitle, AText: string); static;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts;

const
  // Band: drei Viertel der Symbolbreite, mindestens 4 Pixel; Kerbe ein Viertel der Höhe.
  cBandShare = 3;
  cBandShareOf = 4;
  cMinBandWidth = 4;
  cNotchShareOf = 4;
  // Anteil der Warnfarbe in der Füllung (Rest Hintergrund).
  cBandFillMix = 0.85;

{ TAtlasBookmarksGutterPainter }

class procedure TAtlasBookmarksGutterPainter.PaintIcon(ACanvas: TCanvas; const AIcon: TRect;
  const AColors: TAtlasColors; ABack: TAtlasColor);
var
  mNotch, mLeft, mRight, mWidth: Integer;
begin
  // Lesezeichenband: schmales Rechteck mit Kerbe unten, in der Warnfarbe.
  mWidth := Max(cMinBandWidth, (AIcon.Width * cBandShare) div cBandShareOf);
  mLeft := AIcon.Left + Max(0, (AIcon.Width - mWidth) div 2);
  mRight := mLeft + mWidth;
  mNotch := Max(2, AIcon.Height div cNotchShareOf);
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(TAtlasColorMath.Mix(AColors.Warn, ABack, cBandFillMix));
  ACanvas.Pen.Color := TColor(AColors.Warn);
  ACanvas.Pen.Width := 1;
  ACanvas.Polygon([Point(mLeft, AIcon.Top), Point(mRight, AIcon.Top), Point(mRight, AIcon.Bottom),
    Point((mLeft + mRight) div 2, AIcon.Bottom - mNotch), Point(mLeft, AIcon.Bottom)]);
end;

class procedure TAtlasBookmarksGutterPainter.BookmarksTipText(const ABookmarks: TArray<TAtlasBookmarkView>;
  out ATitle, AText: string);
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  ATitle := '';
  AText := '';
  if Length(ABookmarks) = 0 then
  begin
    Exit;
  end;
  if Length(ABookmarks) = 1 then
  begin
    ATitle := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksTipTitle);
  end
  else
  begin
    ATitle := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.BookmarksTipMore, [Length(ABookmarks)]);
  end;
  SetLength(mNames, Length(ABookmarks));
  for mIndex := 0 to High(ABookmarks) do
  begin
    mNames[mIndex] := ABookmarks[mIndex].Name;
  end;
  AText := string.Join(#10, mNames);
end;

end.
