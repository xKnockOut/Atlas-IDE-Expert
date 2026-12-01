unit Atlas.IDE.Bookmarks.Marks.Hosting.Gutter;

// Benannte Lesezeichen in der Rinne (#622) als Schicht der gemeinsamen
// Zeichenschicht TAtlasIdeGutterMarks (wie die Notizen, #545):
// - Symbol: kleines Lesezeichenband in der Warnfarbe, wenn an der Zeile ein
//   gefundenes Lesezeichen steht und der Zeileninhalt noch zum Anker passt
//   (sonst wartet das Symbol auf das nächste Wiederfinden).
// - Tooltip: „Lesezeichen“ und der Name, bei mehreren Lesezeichen an der
//   Zeile alle Namen untereinander.
// - Wiederfinden: neue Datei vorn bzw. nach einer Tipp-Pause über
//   TAtlasIdeBookmarks.Track.
// Abschaltbar über bookmarks.named; Sicherung über TAtlasFeature.Bookmarks
// (#493).

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Bookmarks.Marks.Store,
  Atlas.IDE.Foundation.GutterMarks;

type
  TAtlasIdeBookmarksGutter = class(TAtlasGutterLayer)
  public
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
    /// <summary>Überschrift und Text des Tooltips für die Lesezeichen einer Zeile.</summary>
    class procedure BookmarksTipText(const ABookmarks: TArray<TAtlasBookmark>; out ATitle, AText: string); static;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Editor.LineAnchor,
  Atlas.IDE.Bookmarks.Marks.Hosting.Strings,
  Atlas.IDE.Bookmarks.Marks.Hosting.Service,
  Atlas.IDE.Foundation.Settings;

const
  // Band: drei Viertel der Symbolbreite, mindestens 4 Pixel; Kerbe ein Viertel der Höhe.
  cBandShare = 3;
  cBandShareOf = 4;
  cMinBandWidth = 4;
  cNotchShareOf = 4;
  // Anteil der Warnfarbe in der Füllung (Rest Hintergrund).
  cBandFillMix = 0.85;

{ TAtlasIdeBookmarksGutter }

function TAtlasIdeBookmarksGutter.Feature: TAtlasFeature;
begin
  Result := TAtlasFeature.Bookmarks;
end;

function TAtlasIdeBookmarksGutter.Element: TAtlasDrawnElement;
begin
  Result := TAtlasDrawnElement.Bookmarks;
end;

function TAtlasIdeBookmarksGutter.Wanted: Boolean;
begin
  Result := TAtlasIdeSettings.Current.BookmarksNamed;
end;

procedure TAtlasIdeBookmarksGutter.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  TAtlasIdeBookmarks.Track(AFileName, AText);
end;

function TAtlasIdeBookmarksGutter.HasMarks(const AFileName: string): Boolean;
begin
  Result := TAtlasIdeBookmarks.HasBookmarks(AFileName);
end;

function TAtlasIdeBookmarksGutter.MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean): Boolean;
var
  mMarks: TArray<TAtlasBookmark>;
begin
  mMarks := TAtlasIdeBookmarks.BookmarksAt(AFileName, ALine);
  // Nur, wenn die Zeile im Editor noch zum Anker passt; nach dem Tippen folgt das Wiederfinden.
  Result := (Length(mMarks) > 0) and
    (not AHasText or (TAtlasLineAnchors.Normalize(ALineText) = mMarks[0].Anchor.Text));
end;

procedure TAtlasIdeBookmarksGutter.PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
  ABack: TAtlasColor);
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

function TAtlasIdeBookmarksGutter.TipText(const AFileName: string; ALine: Integer;
  out ATitle, AText: string): Boolean;
var
  mMarks: TArray<TAtlasBookmark>;
begin
  mMarks := TAtlasIdeBookmarks.BookmarksAt(AFileName, ALine);
  BookmarksTipText(mMarks, ATitle, AText);
  Result := Length(mMarks) > 0;
end;

class procedure TAtlasIdeBookmarksGutter.BookmarksTipText(const ABookmarks: TArray<TAtlasBookmark>;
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
    ATitle := TAtlasBookmarksStrings.Text(TAtlasBookmarksTextId.BookmarksTipTitle);
  end
  else
  begin
    ATitle := TAtlasBookmarksStrings.Fmt(TAtlasBookmarksTextId.BookmarksTipMore, [Length(ABookmarks)]);
  end;
  SetLength(mNames, Length(ABookmarks));
  for mIndex := 0 to High(ABookmarks) do
  begin
    mNames[mIndex] := ABookmarks[mIndex].Name;
  end;
  AText := string.Join(#10, mNames);
end;

end.
