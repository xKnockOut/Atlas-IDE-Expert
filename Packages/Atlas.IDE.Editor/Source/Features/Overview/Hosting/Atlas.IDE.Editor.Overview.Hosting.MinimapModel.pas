/// <summary>Ansichtsmodell der Minimap: Einstellungen, Zeile ↔ Pixel, Faltung und Lage von Marken und
/// Überschriften.</summary>
/// <remarks>
/// Minimap neben der Scrollleiste (#873, experimentell), ohne VCL und OTA:
/// - Options liest die Einstellungen editor.minimap.* (Darstellung, Breite,
///   Maßstab, höchste Spalte, Seite, Schieber, Überschriften, Methode, Marken,
///   Klick) und klemmt sie; unbekannte Namen fallen auf die Vorgabe.
/// - TAtlasMinimapMap rechnet zwischen Editorzeile, Minimap-Zeile und Pixel:
///   Ein gefalteter Bereich nimmt nur eine Zeile ein (die Kopfzeile), damit
///   Mausposition und Editorzeile übereinstimmen. Jede Zeile ist gleich hoch
///   (2 × Maßstab); passt die Datei nicht in die Höhe, scrollt die Minimap mit
///   der Lage im Editor mit (Follow).
/// - Schieber: Lage und Höhe des sichtbaren Bereichs, Ziel beim Ziehen und
///   beim Klick (Klick zentriert die Zeile unter der Maus).
/// - Headers legt die Überschriften an ihre Zeilen; überlappende
///   Beschriftungen fallen weg.
/// - MarkerBars ordnet die Marken der Übersichtsleiste (#519) der Minimap zu:
///   Änderungen als Streifen am linken Rand, Befunde und Suchtreffer als
///   Zeilenband; gefaltete Zeilen landen auf ihrer Kopfzeile.
/// - Expand und GlyphHeight gehören zur Darstellung „characters“: Zeile mit
///   ausgeklappten Tabulatoren und Höhe eines winzigen Zeichens.
/// - Folds erkennt gefaltete Bereiche aus den gezeichneten Zeilen: Folgen
///   zwei Bildschirmzeilen mit einem Sprung in der Editorzeile aufeinander,
///   ist dazwischen gefaltet.
/// Strecken je Wort, Überschriften und die Routine am Cursor rechnet
/// IAtlasMinimapPlan. Zeilen sind 0-basiert.</remarks>
unit Atlas.IDE.Editor.Overview.Hosting.MinimapModel;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Editor.Overview.Hosting.Layout,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan,
  Atlas.IDE.Editor.Overview.Hosting.Settings;

type
{$SCOPEDENUMS ON}
  TAtlasMinimapRender = (Blocks, Characters);
  TAtlasMinimapSide = (Right, Left);
  TAtlasMinimapSlider = (Always, MouseOver);
{$SCOPEDENUMS OFF}

  TAtlasMinimapOptions = record
    Render: TAtlasMinimapRender;
    /// <summary>Breite in Pixeln bei 96 DPI.</summary>
    Width: Integer;
    /// <summary>Maßstab 1 bis 3; Pixel je Zeile = 2 × Maßstab.</summary>
    Scale: Integer;
    MaxColumn: Integer;
    Side: TAtlasMinimapSide;
    Slider: TAtlasMinimapSlider;
    SectionHeaders: Boolean;
    HighlightMethod: Boolean;
    Markers: Boolean;
    ClickJumps: Boolean;
    /// <summary>Pixel je Zeile bei 96 DPI.</summary>
    function RowHeight: Integer;
    /// <summary>Linker Rand der Spalte AColumn bei AWidth Pixeln Breite.</summary>
    function ColumnX(AColumn, AWidth: Integer): Integer;
    /// <summary>Alle Einstellungen gleich wie in AOther (dann muss die Minimap nichts neu anlegen).</summary>
    function Same(const AOther: TAtlasMinimapOptions): Boolean;
  end;

  /// <summary>Gefalteter Bereich: Kopfzeile Line bleibt sichtbar, die Hidden Zeilen danach nicht.</summary>
  TAtlasMinimapFold = record
    Line: Integer;
    Hidden: Integer;
    /// <summary>Gefalteter Bereich ab Kopfzeile ALine mit AHidden verborgenen Zeilen.</summary>
    class function Create(ALine, AHidden: Integer): TAtlasMinimapFold; static;
  end;

  TAtlasMinimapFolds = TArray<TAtlasMinimapFold>;

  /// <summary>Gezeichnete Bildschirmzeile: oberer Rand in Pixeln und Editorzeile (0-basiert).</summary>
  TAtlasMinimapPainted = record
    Top: Integer;
    Line: Integer;
    /// <summary>Gezeichnete Zeile mit oberem Rand ATop und Editorzeile ALine.</summary>
    class function Create(ATop, ALine: Integer): TAtlasMinimapPainted; static;
  end;

  /// <summary>Pixelbereich von Top bis Bottom (ausschließlich).</summary>
  TAtlasMinimapSpan = record
    Top: Integer;
    Bottom: Integer;
  end;

  /// <summary>Umrechnung Zeile ↔ Minimap-Zeile ↔ Pixel für eine Datei.</summary>
  TAtlasMinimapMap = record
    LineCount: Integer;
    /// <summary>Zeilen der Minimap (Zeilen ohne verborgene).</summary>
    RowCount: Integer;
    RowHeight: Integer;
    Height: Integer;
    Folds: TAtlasMinimapFolds;
    /// <summary>Verschiebung des Inhalts nach oben in Pixeln, wenn er höher ist als die Minimap (Follow).</summary>
    Offset: Integer;
    /// <summary>AFolds werden geordnet und geklemmt (siehe TAtlasMinimap.NormalizeFolds).</summary>
    class function Create(ALineCount: Integer; const AFolds: TAtlasMinimapFolds;
      ARowHeight, AHeight: Integer): TAtlasMinimapMap; static;
    /// <summary>Höhe des ganzen Inhalts in Pixeln (alle Zeilen in voller Höhe).</summary>
    function TotalHeight: Int64;
    /// <summary>Offset aus der Lage im Editor: oben der Anfang, unten das Ende, dazwischen anteilig. True, wenn
    /// sich der Offset geändert hat.</summary>
    function Follow(ATopLine, ABottomLine: Integer): Boolean;
    /// <summary>Minimap-Zeile der Editorzeile; verborgene Zeilen gehören zu ihrer Kopfzeile.</summary>
    function RowOf(ALine: Integer): Integer;
    /// <summary>Editorzeile der Minimap-Zeile ARow (geklemmt); bei Faltung die Kopfzeile.</summary>
    function LineOf(ARow: Integer): Integer;
    /// <summary>Oberer Rand der Minimap-Zeile ARow; ARow = RowCount ist das Ende des Inhalts.</summary>
    function PixelOfRow(ARow: Integer): Integer;
    /// <summary>Minimap-Zeile am Pixel AY (geklemmt).</summary>
    function RowAt(AY: Integer): Integer;
    /// <summary>Oberer Rand der Editorzeile ALine in Pixeln.</summary>
    function PixelOfLine(ALine: Integer): Integer;
    /// <summary>Editorzeile am Pixel AY (geklemmt).</summary>
    function LineAt(AY: Integer): Integer;
    /// <summary>Sichtbare Minimap-Zeilen zwischen ATopLine und ABottomLine (mindestens 1).</summary>
    function VisibleRows(ATopLine, ABottomLine: Integer): Integer;
    /// <summary>Schieber über ATopLine bis ABottomLine, mindestens AMinHeight hoch.</summary>
    function Slider(ATopLine, ABottomLine, AMinHeight: Integer): TAtlasMinimapSpan;
    /// <summary>Oberste Editorzeile beim Ziehen: Maus bei AY, gegriffen AGrab Pixel unter dem oberen Rand des
    /// Schiebers.</summary>
    function DragTop(AY, AGrab, AVisibleRows: Integer): Integer;
    /// <summary>Oberste Editorzeile nach einem Klick bei AY: die Zeile unter der Maus steht in der Mitte.</summary>
    function ClickTop(AY, AVisibleRows: Integer): Integer;
  end;

  /// <summary>Überschrift an ihrer Stelle in der Minimap.</summary>
  TAtlasMinimapHeader = record
    /// <summary>Text, Art und Zeile.</summary>
    Heading: TAtlasMinimapHeading;
    /// <summary>Oberer Rand der Beschriftung in Pixeln.</summary>
    Top: Integer;
  end;

  TAtlasMinimapHeaders = TArray<TAtlasMinimapHeader>;

  TAtlasMinimap = class
  public const
    cDefaultWidth = 120;
    cMinWidth = TAtlasOverviewSettings.cMinMinimapWidth;
    cMaxWidth = TAtlasOverviewSettings.cMaxMinimapWidth;
    cDefaultScale = 2;
    cMinScale = TAtlasOverviewSettings.cMinMinimapScale;
    cMaxScale = TAtlasOverviewSettings.cMaxMinimapScale;
    cDefaultMaxColumn = 120;
    cMinColumn = TAtlasOverviewSettings.cMinMinimapColumn;
    cMaxColumnLimit = TAtlasOverviewSettings.cMaxMinimapColumn;
    cRenderNames: array[TAtlasMinimapRender] of string = ('blocks', 'characters');
    cSideNames: array[TAtlasMinimapSide] of string = ('right', 'left');
    cSliderNames: array[TAtlasMinimapSlider] of string = ('always', 'mouseover');
    /// <summary>Höchstzahl der gemerkten gefalteten Bereiche.</summary>
    cMaxFolds = 2000;
  public
    /// <summary>Vorgaben aus dem Katalog (#873).</summary>
    class function Defaults: TAtlasMinimapOptions; static;
    /// <summary>Einstellungen (Minimap*) als Optionen: Namen ohne Groß-/Kleinschreibung, unbekannte als Vorgabe,
    /// Zahlen geklemmt.</summary>
    class function Options(const ASettings: TAtlasPluginSettings): TAtlasMinimapOptions; static;
    /// <summary>Darstellung zum Namen AName; unbekannt: Zeichen.</summary>
    class function RenderOf(const AName: string): TAtlasMinimapRender; static;
    /// <summary>Seite zum Namen AName; unbekannt: rechts.</summary>
    class function SideOf(const AName: string): TAtlasMinimapSide; static;
    /// <summary>Sichtbarkeit des Schiebers zum Namen AName; unbekannt: immer.</summary>
    class function SliderOf(const AName: string): TAtlasMinimapSlider; static;
    /// <summary>Breite in die erlaubten Grenzen geklemmt.</summary>
    class function ClampWidth(AValue: Integer): Integer; static;
    /// <summary>Maßstab in die erlaubten Grenzen geklemmt.</summary>
    class function ClampScale(AValue: Integer): Integer; static;
    /// <summary>Höchste Spalte in die erlaubten Grenzen geklemmt.</summary>
    class function ClampColumn(AValue: Integer): Integer; static;
    /// <summary>Aufsteigend nach Kopfzeile; Bereiche ohne verborgene Zeilen fallen weg, verschachtelte gehen im
    /// äußeren auf, das Ende bleibt in der Datei.</summary>
    class function NormalizeFolds(const AFolds: TAtlasMinimapFolds; ALineCount: Integer): TAtlasMinimapFolds;
      static;
    /// <summary>Gefaltete Bereiche nach einem Malvorgang: AKnown sind die bisher bekannten, APainted die gemalten
    /// Bildschirmzeilen mit Zeilenhöhe ARowHeight. Ein Sprung zwischen direkt aufeinanderfolgenden Zeilen ist
    /// ein gefalteter Bereich; ein bekannter, dessen Kopfzeile und Folgezeile jetzt direkt untereinander
    /// stehen, ist aufgeklappt.</summary>
    class function Folds(const AKnown: TAtlasMinimapFolds; const APainted: TArray<TAtlasMinimapPainted>;
      ARowHeight, ALineCount: Integer): TAtlasMinimapFolds; static;
    /// <summary>Gleiche Faltungen in derselben Reihenfolge?</summary>
    class function SameFolds(const A, B: TAtlasMinimapFolds): Boolean; static;
    /// <summary>Lage der Überschriften AHeadings (aufsteigend nach Zeile), je ALabelHeight Pixel hoch; eine, die
    /// eine frühere überdecken würde oder unten nicht passt, fällt weg.</summary>
    class function Headers(const AHeadings: TAtlasMinimapHeadings; const AMap: TAtlasMinimapMap;
      ALabelHeight: Integer): TAtlasMinimapHeaders; static;
    /// <summary>Marken als Balken: Änderungen am linken Rand (Lane Left), Befunde und Suchtreffer als Zeilenband
    /// (Lane Full); Cursor, Haltepunkte und Lesezeichen gehören nicht in die Minimap. Gleiche Art auf
    /// demselben Pixel wird zusammengefasst; wichtigere Arten liegen zuletzt.</summary>
    class function MarkerBars(const AMarks: TAtlasOverviewMarks; const AMap: TAtlasMinimapMap;
      AMinHeight: Integer): TAtlasOverviewBars; static;
    /// <summary>Arten der Übersichtsleiste, die die Minimap zeigt.</summary>
    class function MarkerKinds: TAtlasOverviewKinds; static;
    /// <summary>Gleiche Strecken in derselben Reihenfolge?</summary>
    class function SameLine(const A, B: TAtlasMinimapLine): Boolean; static;
    /// <summary>Zeile mit ausgeklappten Tabulatoren, höchstens AMaxColumn Zeichen: Zeichen der Spalte c ist
    /// Result[c + 1] (Darstellung „characters“).</summary>
    class function Expand(const ALine: string; AMaxColumn, ATabWidth: Integer): string; static;
    /// <summary>Zeilen, deren Balken sich zwischen AOld und ANew unterscheiden (für „nur geänderte Zeilen
    /// zeichnen“); bei anderer Zeilenzahl auch alle Zeilen ab der kürzeren.</summary>
    class function ChangedLines(const AOld, ANew: TAtlasMinimapLines): TArray<Integer>; static;
    /// <summary>Höhe eines winzigen Zeichens in einer Zeile von ARowHeight Pixeln: Großbuchstaben, Ziffern und
    /// Klammern ganz, Kleinbuchstaben zwei Drittel, Satzzeichen ein Pixel, Leerraum 0.</summary>
    class function GlyphHeight(AChar: Char; ARowHeight: Integer): Integer; static;
    /// <summary>Hinweis „IDE-Minimap ist auch sichtbar“ zeigen: Atlas-Minimap an, die der IDE sichtbar, noch
    /// nicht gezeigt.</summary>
    class function ShouldNotice(AOurs, AIdeVisible, AShown: Boolean): Boolean; static;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Chars;

/// <summary>Gemalte Zeilen nach ihrem oberen Rand (stabil).</summary>
function SortedByTop(const APainted: TArray<TAtlasMinimapPainted>): TArray<TAtlasMinimapPainted>;
var
  mItem, mMoved: TAtlasMinimapPainted;
  mPosition: Integer;
begin
  Result := nil;
  for mItem in APainted do
  begin
    Result := Result + [mItem];
    mPosition := High(Result);
    while (mPosition > 0) and (Result[mPosition - 1].Top > Result[mPosition].Top) do
    begin
      mMoved := Result[mPosition - 1];
      Result[mPosition - 1] := Result[mPosition];
      Result[mPosition] := mMoved;
      Dec(mPosition);
    end;
  end;
end;

/// <summary>Faltungen zwischen direkt aufeinanderfolgenden Bildschirmzeilen; AOpened: Kopfzeilen, deren
/// Folgezeile direkt darunter steht.</summary>
function ObservedFolds(const ARows: TArray<TAtlasMinimapPainted>; ARowHeight: Integer;
  out AOpened: TArray<Integer>): TAtlasMinimapFolds;
var
  mIndex, mGap: Integer;
begin
  Result := nil;
  AOpened := nil;
  for mIndex := 1 to High(ARows) do
  begin
    // Nur direkt aufeinanderfolgende Bildschirmzeilen sagen etwas über die Faltung.
    if (ARowHeight > 0) and (ARows[mIndex].Top - ARows[mIndex - 1].Top = ARowHeight) then
    begin
      mGap := ARows[mIndex].Line - ARows[mIndex - 1].Line;
      if mGap > 1 then
      begin
        Result := Result + [TAtlasMinimapFold.Create(ARows[mIndex - 1].Line, mGap - 1)];
      end
      else if mGap = 1 then
      begin
        AOpened := AOpened + [ARows[mIndex - 1].Line];
      end;
    end;
  end;
end;

function ContainsLine(const ALines: TArray<Integer>; ALine: Integer): Boolean;
var
  mLine: Integer;
begin
  Result := False;
  for mLine in ALines do
  begin
    Result := Result or (mLine = ALine);
  end;
end;

function HasFoldAt(const AFolds: TAtlasMinimapFolds; ALine: Integer): Boolean;
var
  mFold: TAtlasMinimapFold;
begin
  Result := False;
  for mFold in AFolds do
  begin
    Result := Result or (mFold.Line = ALine);
  end;
end;

/// <summary>Pixelbereich der Marke, mindestens AMinHeight hoch und in der Karte.</summary>
function MarkSpan(const AMark: TAtlasOverviewMark; const AMap: TAtlasMinimapMap; AMinHeight: Integer):
  TAtlasMinimapSpan;
var
  mLastLine: Integer;
begin
  mLastLine := Min(AMark.Line + AMark.Count - 1, AMap.LineCount - 1);
  Result.Top := AMap.PixelOfLine(AMark.Line);
  Result.Bottom := Max(AMap.PixelOfRow(AMap.RowOf(mLastLine) + 1), Result.Top + Max(1, AMinHeight));
  if Result.Bottom > AMap.Height then
  begin
    Result.Bottom := AMap.Height;
    Result.Top := Max(0, Min(Result.Top, AMap.Height - Max(1, AMinHeight)));
  end;
end;

/// <summary>Balken der Marken einer Art; überlappende gehen im vorigen auf.</summary>
procedure AddKindBars(const AMarks: TAtlasOverviewMarks; const AMap: TAtlasMinimapMap; AMinHeight: Integer;
  AKind: TAtlasOverviewMarkKind; var ABars: TAtlasOverviewBars);
var
  mIndex, mLast: Integer;
  mSpan: TAtlasMinimapSpan;
  mBar: TAtlasOverviewBar;
begin
  mLast := -1;
  for mIndex in TAtlasOverview.IndexesOfKind(AMarks, AKind) do
  begin
    mSpan := MarkSpan(AMarks[mIndex], AMap, AMinHeight);
    if (mLast >= 0) and (mSpan.Top <= ABars[mLast].Bottom) then
    begin
      ABars[mLast].Bottom := Max(ABars[mLast].Bottom, mSpan.Bottom);
    end
    else
    begin
      mBar.Mark := mIndex;
      mBar.Kind := AKind;
      mBar.Lane := TAtlasOverviewLane.Full;
      if TAtlasOverview.GroupOf(AKind) = TAtlasOverviewKind.Changes then
      begin
        mBar.Lane := TAtlasOverviewLane.Left;
      end;
      mBar.Top := mSpan.Top;
      mBar.Bottom := mSpan.Bottom;
      ABars := ABars + [mBar];
      mLast := High(ABars);
    end;
  end;
end;

{ TAtlasMinimapOptions }

function TAtlasMinimapOptions.RowHeight: Integer;
begin
  Result := 2 * TAtlasMinimap.ClampScale(Scale);
end;

function TAtlasMinimapOptions.ColumnX(AColumn, AWidth: Integer): Integer;
begin
  Result := Integer((Int64(EnsureRange(AColumn, 0, MaxColumn)) * Max(0, AWidth)) div Max(1, MaxColumn));
end;

function TAtlasMinimapOptions.Same(const AOther: TAtlasMinimapOptions): Boolean;
begin
  Result := (Render = AOther.Render) and (Width = AOther.Width) and (Scale = AOther.Scale) and
    (MaxColumn = AOther.MaxColumn) and (Side = AOther.Side) and (Slider = AOther.Slider) and
    (SectionHeaders = AOther.SectionHeaders) and (HighlightMethod = AOther.HighlightMethod) and
    (Markers = AOther.Markers) and (ClickJumps = AOther.ClickJumps);
end;

{ TAtlasMinimapFold }

class function TAtlasMinimapFold.Create(ALine, AHidden: Integer): TAtlasMinimapFold;
begin
  Result.Line := ALine;
  Result.Hidden := AHidden;
end;

{ TAtlasMinimapPainted }

class function TAtlasMinimapPainted.Create(ATop, ALine: Integer): TAtlasMinimapPainted;
begin
  Result.Top := ATop;
  Result.Line := ALine;
end;

{ TAtlasMinimapMap }

class function TAtlasMinimapMap.Create(ALineCount: Integer; const AFolds: TAtlasMinimapFolds;
  ARowHeight, AHeight: Integer): TAtlasMinimapMap;
var
  mFold: TAtlasMinimapFold;
begin
  Result.LineCount := Max(0, ALineCount);
  Result.RowHeight := Max(1, ARowHeight);
  Result.Height := Max(0, AHeight);
  Result.Folds := TAtlasMinimap.NormalizeFolds(AFolds, Result.LineCount);
  Result.RowCount := Result.LineCount;
  for mFold in Result.Folds do
  begin
    Dec(Result.RowCount, mFold.Hidden);
  end;
  Result.Offset := 0;
end;

function TAtlasMinimapMap.TotalHeight: Int64;
begin
  Result := Int64(Max(0, RowCount)) * RowHeight;
end;

function TAtlasMinimapMap.Follow(ATopLine, ABottomLine: Integer): Boolean;
var
  mOverflow: Int64;
  mScrollable, mTop, mNewOffset: Integer;
begin
  mOverflow := TotalHeight - Height;
  mNewOffset := 0;
  if (mOverflow > 0) and (RowCount > 0) then
  begin
    // Anteil der Lage im Editor: 0 ganz oben, 1 ganz unten (letzte Seite sichtbar).
    mScrollable := Max(1, RowCount - VisibleRows(ATopLine, Max(ATopLine, ABottomLine)));
    mTop := EnsureRange(RowOf(ATopLine), 0, mScrollable);
    mNewOffset := Integer((mOverflow * mTop) div mScrollable);
  end;
  Result := mNewOffset <> Offset;
  Offset := mNewOffset;
end;

function TAtlasMinimapMap.RowOf(ALine: Integer): Integer;
var
  mFold: TAtlasMinimapFold;
  mLine, mHiddenBefore: Integer;
begin
  if LineCount <= 0 then
  begin
    Exit(0);
  end;
  mLine := EnsureRange(ALine, 0, LineCount - 1);
  mHiddenBefore := 0;
  for mFold in Folds do
  begin
    if mFold.Line >= mLine then
    begin
      Break;
    end;
    // In der Faltung verborgen: Zeile der Kopfzeile.
    if mLine <= mFold.Line + mFold.Hidden then
    begin
      Exit(mFold.Line - mHiddenBefore);
    end;
    Inc(mHiddenBefore, mFold.Hidden);
  end;
  Result := mLine - mHiddenBefore;
end;

function TAtlasMinimapMap.LineOf(ARow: Integer): Integer;
var
  mFold: TAtlasMinimapFold;
  mRow, mHiddenBefore: Integer;
begin
  if RowCount <= 0 then
  begin
    Exit(0);
  end;
  mRow := EnsureRange(ARow, 0, RowCount - 1);
  mHiddenBefore := 0;
  for mFold in Folds do
  begin
    if mFold.Line - mHiddenBefore >= mRow then
    begin
      Break;
    end;
    Inc(mHiddenBefore, mFold.Hidden);
  end;
  Result := Min(mRow + mHiddenBefore, LineCount - 1);
end;

function TAtlasMinimapMap.PixelOfRow(ARow: Integer): Integer;
var
  mRow: Integer;
begin
  if (RowCount <= 0) or (Height <= 0) then
  begin
    Exit(0);
  end;
  mRow := EnsureRange(ARow, 0, RowCount);
  Result := mRow * RowHeight - Offset;
end;

function TAtlasMinimapMap.RowAt(AY: Integer): Integer;
begin
  if (RowCount <= 0) or (Height <= 0) then
  begin
    Exit(0);
  end;
  Result := (Max(0, AY) + Offset) div RowHeight;
  Result := EnsureRange(Result, 0, RowCount - 1);
end;

function TAtlasMinimapMap.PixelOfLine(ALine: Integer): Integer;
begin
  Result := PixelOfRow(RowOf(ALine));
end;

function TAtlasMinimapMap.LineAt(AY: Integer): Integer;
begin
  Result := LineOf(RowAt(AY));
end;

function TAtlasMinimapMap.VisibleRows(ATopLine, ABottomLine: Integer): Integer;
begin
  Result := Max(1, RowOf(ABottomLine) - RowOf(ATopLine) + 1);
end;

function TAtlasMinimapMap.Slider(ATopLine, ABottomLine, AMinHeight: Integer): TAtlasMinimapSpan;
var
  mMinHeight: Integer;
begin
  Result.Top := 0;
  Result.Bottom := 0;
  if (RowCount <= 0) or (Height <= 0) then
  begin
    Exit;
  end;
  mMinHeight := Min(Max(1, AMinHeight), Height);
  Result.Top := PixelOfRow(RowOf(ATopLine));
  Result.Bottom := Max(PixelOfRow(RowOf(Max(ATopLine, ABottomLine)) + 1), Result.Top + mMinHeight);
  if Result.Bottom > Height then
  begin
    Result.Bottom := Height;
    Result.Top := Max(0, Min(Result.Top, Height - mMinHeight));
  end;
end;

function TAtlasMinimapMap.DragTop(AY, AGrab, AVisibleRows: Integer): Integer;
var
  mRow: Integer;
begin
  if RowCount <= 0 then
  begin
    Exit(0);
  end;
  if TotalHeight > Height then
  begin
    // Mitscrollend (Follow): Die Oberkante des Schiebers läuft linear von 0 bis Height − Schieberhöhe, während die
    // oberste Zeile von 0 bis RowCount − AVisibleRows läuft. Umkehrung davon; der Offset ändert sich beim Ziehen mit
    // und darf nicht in die Rechnung eingehen, sonst läuft der Schieber davon.
    mRow := Integer((Int64(Max(0, AY - AGrab)) * Max(1, RowCount - Max(1, AVisibleRows))) div
      Max(1, Height - Max(1, AVisibleRows) * RowHeight));
  end
  else
  begin
    mRow := RowAt(AY - AGrab);
  end;
  // Ganz oben gegriffen und darüber hinaus gezogen: erste Zeile.
  if AY - AGrab <= 0 then
  begin
    mRow := 0;
  end;
  mRow := EnsureRange(mRow, 0, Max(0, RowCount - Max(1, AVisibleRows)));
  Result := LineOf(mRow);
end;

function TAtlasMinimapMap.ClickTop(AY, AVisibleRows: Integer): Integer;
var
  mRow: Integer;
begin
  if RowCount <= 0 then
  begin
    Exit(0);
  end;
  mRow := RowAt(AY) - Max(1, AVisibleRows) div 2;
  mRow := EnsureRange(mRow, 0, Max(0, RowCount - Max(1, AVisibleRows)));
  Result := LineOf(mRow);
end;

{ TAtlasMinimap }

class function TAtlasMinimap.Defaults: TAtlasMinimapOptions;
begin
  // Winzige Zeichen wie VS Code; Balken je Wort sind die Alternative.
  Result.Render := TAtlasMinimapRender.Characters;
  Result.Width := cDefaultWidth;
  Result.Scale := cDefaultScale;
  Result.MaxColumn := cDefaultMaxColumn;
  Result.Side := TAtlasMinimapSide.Right;
  Result.Slider := TAtlasMinimapSlider.Always;
  Result.SectionHeaders := True;
  Result.HighlightMethod := True;
  Result.Markers := True;
  Result.ClickJumps := True;
end;

class function TAtlasMinimap.Options(const ASettings: TAtlasPluginSettings): TAtlasMinimapOptions;
var
  mOverview: TAtlasOverviewValues;
begin
  mOverview := TAtlasOverviewSettings.From(ASettings);
  Result.Render := RenderOf(mOverview.MinimapRender);
  Result.Width := ClampWidth(mOverview.MinimapWidth);
  Result.Scale := ClampScale(mOverview.MinimapScale);
  Result.MaxColumn := ClampColumn(mOverview.MinimapMaxColumn);
  Result.Side := SideOf(mOverview.MinimapSide);
  Result.Slider := SliderOf(mOverview.MinimapShowSlider);
  Result.SectionHeaders := mOverview.MinimapSectionHeaders;
  Result.HighlightMethod := mOverview.MinimapHighlightMethod;
  Result.Markers := mOverview.MinimapMarkers;
  Result.ClickJumps := mOverview.MinimapClickJumps;
end;

class function TAtlasMinimap.RenderOf(const AName: string): TAtlasMinimapRender;
var
  mRender: TAtlasMinimapRender;
begin
  for mRender := Low(TAtlasMinimapRender) to High(TAtlasMinimapRender) do
  begin
    if SameText(Trim(AName), cRenderNames[mRender]) then
    begin
      Exit(mRender);
    end;
  end;
  Result := TAtlasMinimapRender.Characters;
end;

class function TAtlasMinimap.SideOf(const AName: string): TAtlasMinimapSide;
var
  mSide: TAtlasMinimapSide;
begin
  for mSide := Low(TAtlasMinimapSide) to High(TAtlasMinimapSide) do
  begin
    if SameText(Trim(AName), cSideNames[mSide]) then
    begin
      Exit(mSide);
    end;
  end;
  Result := TAtlasMinimapSide.Right;
end;

class function TAtlasMinimap.SliderOf(const AName: string): TAtlasMinimapSlider;
var
  mSlider: TAtlasMinimapSlider;
begin
  for mSlider := Low(TAtlasMinimapSlider) to High(TAtlasMinimapSlider) do
  begin
    if SameText(Trim(AName), cSliderNames[mSlider]) then
    begin
      Exit(mSlider);
    end;
  end;
  Result := TAtlasMinimapSlider.Always;
end;

class function TAtlasMinimap.ClampWidth(AValue: Integer): Integer;
begin
  Result := EnsureRange(AValue, cMinWidth, cMaxWidth);
end;

class function TAtlasMinimap.ClampScale(AValue: Integer): Integer;
begin
  Result := EnsureRange(AValue, cMinScale, cMaxScale);
end;

class function TAtlasMinimap.ClampColumn(AValue: Integer): Integer;
begin
  Result := EnsureRange(AValue, cMinColumn, cMaxColumnLimit);
end;

class function TAtlasMinimap.NormalizeFolds(const AFolds: TAtlasMinimapFolds; ALineCount: Integer):
  TAtlasMinimapFolds;
var
  mSorted: TAtlasMinimapFolds;
  mFold, mMoved: TAtlasMinimapFold;
  mIndex, mPosition, mLast, mStop: Integer;
begin
  Result := nil;
  // Gültige Bereiche, nach Kopfzeile sortiert (Einfügen; die Listen sind meist schon sortiert).
  mSorted := nil;
  for mFold in AFolds do
  begin
    if (mFold.Hidden < 1) or (mFold.Line < 0) or (mFold.Line >= ALineCount - 1) then
    begin
      Continue;
    end;
    mSorted := mSorted + [TAtlasMinimapFold.Create(mFold.Line, Min(mFold.Hidden, ALineCount - 1 - mFold.Line))];
    mPosition := High(mSorted);
    while (mPosition > 0) and (mSorted[mPosition - 1].Line > mSorted[mPosition].Line) do
    begin
      mMoved := mSorted[mPosition - 1];
      mSorted[mPosition - 1] := mSorted[mPosition];
      mSorted[mPosition] := mMoved;
      Dec(mPosition);
    end;
  end;
  for mIndex := 0 to High(mSorted) do
  begin
    mLast := High(Result);
    if (mLast >= 0) and (mSorted[mIndex].Line <= Result[mLast].Line + Result[mLast].Hidden) then
    begin
      // Kopfzeile liegt im vorigen Bereich (oder ist dieselbe): geht in ihm auf.
      mStop := Max(Result[mLast].Line + Result[mLast].Hidden, mSorted[mIndex].Line + mSorted[mIndex].Hidden);
      Result[mLast].Hidden := mStop - Result[mLast].Line;
      Continue;
    end;
    Result := Result + [mSorted[mIndex]];
    if Length(Result) >= cMaxFolds then
    begin
      Break;
    end;
  end;
end;

class function TAtlasMinimap.Folds(const AKnown: TAtlasMinimapFolds; const APainted: TArray<TAtlasMinimapPainted>;
  ARowHeight, ALineCount: Integer): TAtlasMinimapFolds;
var
  mOpened: TArray<Integer>;
  mFold: TAtlasMinimapFold;
begin
  Result := ObservedFolds(SortedByTop(APainted), ARowHeight, mOpened);
  for mFold in AKnown do
  begin
    // Bekannte bleiben, außer sie sind aufgeklappt oder neu beobachtet (dann gilt der neue Stand).
    if not ContainsLine(mOpened, mFold.Line) and not HasFoldAt(Result, mFold.Line) then
    begin
      Result := Result + [mFold];
    end;
  end;
  Result := NormalizeFolds(Result, ALineCount);
end;

class function TAtlasMinimap.SameFolds(const A, B: TAtlasMinimapFolds): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(A) do
  begin
    if (A[mIndex].Line <> B[mIndex].Line) or (A[mIndex].Hidden <> B[mIndex].Hidden) then
    begin
      Exit(False);
    end;
  end;
end;

class function TAtlasMinimap.Headers(const AHeadings: TAtlasMinimapHeadings; const AMap: TAtlasMinimapMap;
  ALabelHeight: Integer): TAtlasMinimapHeaders;
var
  mHeading: TAtlasMinimapHeading;
  mTop, mLastBottom, mHeight: Integer;
  mHeader: TAtlasMinimapHeader;
begin
  Result := nil;
  mHeight := Max(1, ALabelHeight);
  mLastBottom := -1;
  for mHeading in AHeadings do
  begin
    mTop := AMap.PixelOfLine(mHeading.Line);
    // Überdeckt keine frühere und passt in die Karte.
    if ((mLastBottom < 0) or (mTop >= mLastBottom)) and ((AMap.Height <= 0) or (mTop + mHeight <= AMap.Height)) then
    begin
      mHeader.Heading := mHeading;
      mHeader.Top := mTop;
      Result := Result + [mHeader];
      mLastBottom := mTop + mHeight;
    end;
  end;
end;

class function TAtlasMinimap.MarkerBars(const AMarks: TAtlasOverviewMarks; const AMap: TAtlasMinimapMap;
  AMinHeight: Integer): TAtlasOverviewBars;
var
  mKind: TAtlasOverviewMarkKind;
begin
  Result := nil;
  if (AMap.LineCount > 0) and (AMap.Height > 0) then
  begin
    for mKind := Low(TAtlasOverviewMarkKind) to High(TAtlasOverviewMarkKind) do
    begin
      if TAtlasOverview.GroupOf(mKind) in MarkerKinds then
      begin
        AddKindBars(AMarks, AMap, AMinHeight, mKind, Result);
      end;
    end;
  end;
end;

class function TAtlasMinimap.MarkerKinds: TAtlasOverviewKinds;
begin
  Result := [TAtlasOverviewKind.Diagnostics, TAtlasOverviewKind.Search, TAtlasOverviewKind.Changes];
end;

class function TAtlasMinimap.SameLine(const A, B: TAtlasMinimapLine): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(A) do
  begin
    if (A[mIndex].Start <> B[mIndex].Start) or (A[mIndex].Stop <> B[mIndex].Stop) or
      (A[mIndex].Kind <> B[mIndex].Kind) then
    begin
      Exit(False);
    end;
  end;
end;

class function TAtlasMinimap.Expand(const ALine: string; AMaxColumn, ATabWidth: Integer): string;
var
  mIndex, mColumn, mNext: Integer;
begin
  Result := '';
  mColumn := 0;
  for mIndex := 1 to Length(ALine) do
  begin
    if mColumn >= AMaxColumn then
    begin
      Break;
    end;
    if ALine[mIndex] = #9 then
    begin
      mNext := Min((mColumn div Max(1, ATabWidth) + 1) * Max(1, ATabWidth), AMaxColumn);
      Result := Result + StringOfChar(' ', mNext - mColumn);
      mColumn := mNext;
    end
    else
    begin
      Result := Result + ALine[mIndex];
      Inc(mColumn);
    end;
  end;
end;

class function TAtlasMinimap.ChangedLines(const AOld, ANew: TAtlasMinimapLines): TArray<Integer>;
var
  mIndex, mCommon: Integer;
begin
  Result := nil;
  mCommon := Min(Length(AOld), Length(ANew));
  for mIndex := 0 to mCommon - 1 do
  begin
    if not SameLine(AOld[mIndex], ANew[mIndex]) then
    begin
      Result := Result + [mIndex];
    end;
  end;
  for mIndex := mCommon to Max(Length(AOld), Length(ANew)) - 1 do
  begin
    Result := Result + [mIndex];
  end;
end;

class function TAtlasMinimap.GlyphHeight(AChar: Char; ARowHeight: Integer): Integer;
const
  // Kleinbuchstaben: zwei Drittel der Zeile, gerundet.
  cThirds = 3;
begin
  if ARowHeight <= 0 then
  begin
    Exit(0);
  end;
  if (AChar = ' ') or (AChar = #9) or (AChar < ' ') then
  begin
    Exit(0);
  end;
  if CharInSet(AChar, ['A'..'Z', '0'..'9', '(', ')', '[', ']', '{', '}', '''', '"', '#', '$', '@', '|']) then
  begin
    Exit(ARowHeight);
  end;
  if CharInSet(AChar, ['a'..'z']) or TTextChars.IsIdentStart(AChar) then
  begin
    Exit(Max(1, (ARowHeight * 2 + 2) div cThirds));
  end;
  Result := 1;
end;

class function TAtlasMinimap.ShouldNotice(AOurs, AIdeVisible, AShown: Boolean): Boolean;
begin
  Result := AOurs and AIdeVisible and not AShown;
end;

end.
