unit Atlas.IDE.Editor.Overview.Hosting.MinimapModel.Tests;

// Minimap (#873): Auswertung der Einstellungen, Umrechnung Mausposition ↔
// Zeile mit Faltung und Mitscrollen, Lage und Höhe des Schiebers, Ziel beim
// Ziehen und Klicken, Lage der Überschriften, Zuordnung der Marken, geänderte
// Zeilen, Erkennen gefalteter Bereiche.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasMinimapTests = class
  public
    [Test]
    procedure OptionsFromSettings;
    [Test]
    procedure SameComparesEveryOption;
    [Test]
    procedure LinesAndRowsWithFolds;
    [Test]
    procedure PixelsPerLine;
    [Test]
    procedure LongFilesScrollWithEditor;
    [Test]
    procedure SliderPositionAndHeight;
    [Test]
    procedure DragAndClickTargets;
    /// <summary>Überschriften stehen an ihrer Zeile; überdeckte und unten abgeschnittene fallen weg.</summary>
    [Test]
    procedure HeadersStandAtTheirLine;
    [Test]
    procedure MarkersMapToRows;
    [Test]
    procedure TabsExpandToColumns;
    [Test]
    procedure ChangedLinesOnly;
    [Test]
    procedure GlyphHeights;
    [Test]
    procedure FoldsFromPaintedLines;
    [Test]
    procedure NormalizeNestedFolds;
    [Test]
    procedure NoticeOnlyOnce;
    /// <summary>Ohne Zeilen oder ohne Höhe rechnet die Karte überall mit 0 statt mit ungültigen Bereichen.</summary>
    [Test]
    procedure EmptyMapAnswersZero;
    /// <summary>Am unteren Rand rücken Schieber und Marke mit Mindesthöhe nach oben, statt über die Karte zu
    /// ragen.</summary>
    [Test]
    procedure MinimumHeightStaysInsideMap;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Overview.Hosting.Layout,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan,
  Atlas.IDE.Editor.Overview.Hosting.MinimapModel;

/// <summary>Überschrift AText in Zeile ALine.</summary>
function Heading(const AText: string; ALine: Integer): TAtlasMinimapHeading;
begin
  Result.Text := AText;
  Result.Line := ALine;
  Result.IsType := False;
end;

/// <summary>Zeile mit einer Strecke ab Spalte 0 bis AStop.</summary>
function Line(AStop: Integer): TAtlasMinimapLine;
begin
  SetLength(Result, 1);
  Result[0].Start := 0;
  Result[0].Stop := AStop;
  Result[0].Kind := TAtlasMinimapRunKind.Plain;
end;

function Fold(ALine, AHidden: Integer): TAtlasMinimapFold;
begin
  Result := TAtlasMinimapFold.Create(ALine, AHidden);
end;

/// <summary>Vorgaben mit den Minimap-Einstellungen aus den Argumenten.</summary>
function MinimapSettings(const ARender, ASide, ASlider: string; AWidth, AScale, AMaxColumn: Integer):
  TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
  PutSetting(Result, 'MinimapRender', ARender);
  PutSetting(Result, 'MinimapSide', ASide);
  PutSetting(Result, 'MinimapShowSlider', ASlider);
  PutSetting(Result, 'MinimapWidth', AWidth);
  PutSetting(Result, 'MinimapScale', AScale);
  PutSetting(Result, 'MinimapMaxColumn', AMaxColumn);
end;

/// <summary>Überschriften, Methode, Marken und Klicksprung zugleich an bzw. aus.</summary>
procedure SetMinimapFlags(var ASettings: TAtlasPluginSettings; AValue: Boolean);
begin
  PutSetting(ASettings, 'MinimapSectionHeaders', AValue);
  PutSetting(ASettings, 'MinimapHighlightMethod', AValue);
  PutSetting(ASettings, 'MinimapMarkers', AValue);
  PutSetting(ASettings, 'MinimapClickJumps', AValue);
end;

{ TAtlasMinimapTests }

procedure TAtlasMinimapTests.SameComparesEveryOption;
var
  mOptions, mOther: TAtlasMinimapOptions;
begin
  mOptions := TAtlasMinimap.Defaults;
  mOther := mOptions;
  Assert.IsTrue(mOptions.Same(mOther));
  mOther.ClickJumps := not mOther.ClickJumps;
  Assert.IsFalse(mOptions.Same(mOther), 'letzte Einstellung');
  mOther := mOptions;
  mOther.Side := TAtlasMinimapSide.Left;
  Assert.IsFalse(mOptions.Same(mOther));
  mOther := mOptions;
  mOther.Scale := mOther.Scale + 1;
  Assert.IsFalse(mOptions.Same(mOther));
end;

procedure TAtlasMinimapTests.OptionsFromSettings;
var
  mOptions: TAtlasMinimapOptions;
  mSettings: TAtlasPluginSettings;
begin
  mOptions := TAtlasMinimap.Defaults;
  Assert.AreEqual(Ord(TAtlasMinimapRender.Characters), Ord(mOptions.Render));
  Assert.AreEqual(120, mOptions.Width);
  Assert.AreEqual(2, mOptions.Scale);
  Assert.AreEqual(120, mOptions.MaxColumn);
  Assert.AreEqual(Ord(TAtlasMinimapSide.Right), Ord(mOptions.Side));
  Assert.AreEqual(Ord(TAtlasMinimapSlider.Always), Ord(mOptions.Slider));
  Assert.IsTrue(mOptions.SectionHeaders and mOptions.HighlightMethod and mOptions.Markers and mOptions.ClickJumps);
  Assert.AreEqual(4, mOptions.RowHeight);

  mSettings := MinimapSettings('Characters', 'LEFT', 'mouseover', 80, 3, 60);
  SetMinimapFlags(mSettings, False);
  mOptions := TAtlasMinimap.Options(mSettings);
  Assert.AreEqual(Ord(TAtlasMinimapRender.Characters), Ord(mOptions.Render));
  Assert.AreEqual(Ord(TAtlasMinimapSide.Left), Ord(mOptions.Side));
  Assert.AreEqual(Ord(TAtlasMinimapSlider.MouseOver), Ord(mOptions.Slider));
  Assert.AreEqual(80, mOptions.Width);
  Assert.AreEqual(6, mOptions.RowHeight, 'Pixel je Zeile = 2 × Maßstab');
  Assert.AreEqual(60, mOptions.MaxColumn);
  Assert.IsFalse(mOptions.SectionHeaders or mOptions.HighlightMethod or mOptions.Markers or mOptions.ClickJumps);
  // Spalte 30 von 60 liegt bei 80 Pixeln Breite in der Mitte.
  Assert.AreEqual(40, mOptions.ColumnX(30, 80));
  Assert.AreEqual(80, mOptions.ColumnX(200, 80), 'nach der höchsten Spalte geklemmt');

  // Unbekannte Namen: Vorgabe; Zahlen geklemmt.
  mSettings := MinimapSettings('pixel', 'oben', '', 5, 9, 10000);
  SetMinimapFlags(mSettings, True);
  mOptions := TAtlasMinimap.Options(mSettings);
  Assert.AreEqual(Ord(TAtlasMinimapRender.Characters), Ord(mOptions.Render));
  Assert.AreEqual(Ord(TAtlasMinimapSide.Right), Ord(mOptions.Side));
  Assert.AreEqual(Ord(TAtlasMinimapSlider.Always), Ord(mOptions.Slider));
  Assert.AreEqual(TAtlasMinimap.cMinWidth, mOptions.Width);
  Assert.AreEqual(TAtlasMinimap.cMaxScale, mOptions.Scale);
  Assert.AreEqual(TAtlasMinimap.cMaxColumnLimit, mOptions.MaxColumn);
  Assert.AreEqual(TAtlasMinimap.cMaxWidth, TAtlasMinimap.ClampWidth(1000));
  Assert.AreEqual(TAtlasMinimap.cMinScale, TAtlasMinimap.ClampScale(0));
  Assert.AreEqual(TAtlasMinimap.cMinColumn, TAtlasMinimap.ClampColumn(1));
end;

procedure TAtlasMinimapTests.LinesAndRowsWithFolds;
var
  mMap: TAtlasMinimapMap;
begin
  // Zeilen 11–15 und 21–23 sind gefaltet.
  mMap := TAtlasMinimapMap.Create(100, [Fold(20, 3), Fold(10, 5)], 2, 500);
  Assert.AreEqual(92, mMap.RowCount);
  Assert.AreEqual(10, mMap.Folds[0].Line, 'sortiert');
  Assert.AreEqual(9, mMap.RowOf(9));
  Assert.AreEqual(10, mMap.RowOf(10));
  Assert.AreEqual(10, mMap.RowOf(12), 'verborgen: Kopfzeile');
  Assert.AreEqual(10, mMap.RowOf(15));
  Assert.AreEqual(11, mMap.RowOf(16));
  Assert.AreEqual(15, mMap.RowOf(20));
  Assert.AreEqual(15, mMap.RowOf(22));
  Assert.AreEqual(16, mMap.RowOf(24));
  Assert.AreEqual(91, mMap.RowOf(99));
  Assert.AreEqual(10, mMap.LineOf(10));
  Assert.AreEqual(16, mMap.LineOf(11));
  Assert.AreEqual(20, mMap.LineOf(15));
  Assert.AreEqual(24, mMap.LineOf(16));
  Assert.AreEqual(99, mMap.LineOf(91));
  Assert.AreEqual(99, mMap.LineOf(500), 'geklemmt');
  Assert.AreEqual(0, mMap.LineOf(-3));
  Assert.AreEqual(3, mMap.VisibleRows(10, 17), 'gefaltete Zeilen zählen einmal');
end;

procedure TAtlasMinimapTests.PixelsPerLine;
var
  mMap: TAtlasMinimapMap;
begin
  mMap := TAtlasMinimapMap.Create(100, [Fold(10, 5)], 2, 500);
  Assert.AreEqual(Int64(190), mMap.TotalHeight);
  Assert.AreEqual(20, mMap.PixelOfLine(10));
  Assert.AreEqual(20, mMap.PixelOfLine(13));
  Assert.AreEqual(22, mMap.PixelOfLine(16));
  Assert.AreEqual(16, mMap.LineAt(22));
  Assert.AreEqual(16, mMap.LineAt(23));
  Assert.AreEqual(10, mMap.LineAt(21));
  Assert.AreEqual(0, mMap.LineAt(-10));
  Assert.AreEqual(99, mMap.LineAt(1000), 'unter dem Inhalt: letzte Zeile');
end;

procedure TAtlasMinimapTests.LongFilesScrollWithEditor;
var
  mMap: TAtlasMinimapMap;
begin
  // 10 000 Zeilen mit 2 Pixeln brauchen 20 000 Pixel; 500 sind da: Die Minimap scrollt mit.
  mMap := TAtlasMinimapMap.Create(10000, nil, 2, 500);
  Assert.AreEqual(0, mMap.Offset, 'oben: Anfang');
  // Mitte: Offset anteilig, 19 500 × 5000 / 9950.
  Assert.IsTrue(mMap.Follow(5000, 5049));
  Assert.AreEqual(9798, mMap.Offset);
  Assert.AreEqual(202, mMap.PixelOfLine(5000));
  Assert.AreEqual(5000, mMap.LineAt(202));
  // Ende: die letzte Zeile ganz unten.
  mMap.Follow(9950, 9999);
  Assert.AreEqual(19500, mMap.Offset);
  Assert.AreEqual(9999, mMap.LineAt(499));
  Assert.AreEqual(498, mMap.PixelOfLine(9999));
  // Zurück nach oben.
  Assert.IsTrue(mMap.Follow(0, 49));
  Assert.AreEqual(0, mMap.Offset);
  // Mit Faltung: verborgene Zeilen gehören zur Kopfzeile.
  mMap := TAtlasMinimapMap.Create(1000, [Fold(0, 499)], 2, 100);
  Assert.AreEqual(501, mMap.RowCount);
  Assert.AreEqual(0, mMap.PixelOfLine(300), 'in der Faltung: Kopfzeile');
  // Passt in die Höhe: kein Offset, Follow ändert nichts.
  mMap := TAtlasMinimapMap.Create(250, nil, 2, 500);
  Assert.IsFalse(mMap.Follow(200, 249));
  Assert.AreEqual(0, mMap.Offset);
end;

procedure TAtlasMinimapTests.SliderPositionAndHeight;
var
  mMap: TAtlasMinimapMap;
  mSpan: TAtlasMinimapSpan;
begin
  mMap := TAtlasMinimapMap.Create(100, nil, 2, 500);
  mSpan := mMap.Slider(20, 39, 4);
  Assert.AreEqual(40, mSpan.Top);
  Assert.AreEqual(80, mSpan.Bottom);
  mSpan := mMap.Slider(0, 0, 8);
  Assert.AreEqual(0, mSpan.Top);
  Assert.AreEqual(8, mSpan.Bottom, 'Mindesthöhe');
  // Faltung im sichtbaren Bereich macht den Schieber kürzer.
  mMap := TAtlasMinimapMap.Create(100, [Fold(25, 5)], 2, 500);
  mSpan := mMap.Slider(20, 39, 4);
  Assert.AreEqual(40, mSpan.Top);
  Assert.AreEqual(70, mSpan.Bottom);
  // Mitscrollend: Am Ende steht der Schieber unten, in der Mitte anteilig.
  mMap := TAtlasMinimapMap.Create(10000, nil, 2, 500);
  mMap.Follow(9990, 9999);
  mSpan := mMap.Slider(9990, 9999, 4);
  Assert.AreEqual(480, mSpan.Top);
  Assert.AreEqual(500, mSpan.Bottom);
  mMap.Follow(5000, 5099);
  mSpan := mMap.Slider(5000, 5099, 4);
  Assert.AreEqual(152, mSpan.Top);
  Assert.AreEqual(352, mSpan.Bottom);
end;

procedure TAtlasMinimapTests.DragAndClickTargets;
var
  mMap: TAtlasMinimapMap;
begin
  mMap := TAtlasMinimapMap.Create(100, nil, 2, 500);
  // Schieber 10 Pixel unter seinem oberen Rand gegriffen, Maus bei 100: oberer Rand bei 90 = Zeile 45.
  Assert.AreEqual(45, mMap.DragTop(100, 10, 20));
  Assert.AreEqual(80, mMap.DragTop(1000, 10, 20), 'unten: die letzte Seite');
  Assert.AreEqual(0, mMap.DragTop(5, 10, 20), 'über den Anfang hinaus');
  // Klick zentriert die Zeile unter der Maus.
  Assert.AreEqual(40, mMap.ClickTop(100, 20));
  Assert.AreEqual(0, mMap.ClickTop(0, 20));
  Assert.AreEqual(80, mMap.ClickTop(499, 20));
  // Mit Faltung: Minimap-Zeile 10 ist die Kopfzeile 10.
  mMap := TAtlasMinimapMap.Create(100, [Fold(10, 5)], 2, 500);
  Assert.AreEqual(10, mMap.ClickTop(40, 20));
  Assert.AreEqual(16, mMap.DragTop(22, 0, 20));
  // Mitscrollend über 10 000 Zeilen: Der Schieber läuft linear über 400 Pixel (500 − 50 Zeilen × 2), unabhängig
  // vom Offset; Oberkante bei 250 = 62,5 % von 9950.
  mMap := TAtlasMinimapMap.Create(10000, nil, 2, 500);
  Assert.AreEqual(6218, mMap.DragTop(260, 10, 50));
  mMap.Follow(6218, 6267);
  Assert.AreEqual(6218, mMap.DragTop(260, 10, 50), 'Offset ändert das Ziel nicht');
  Assert.AreEqual(9950, mMap.DragTop(499, 0, 50));
end;

procedure TAtlasMinimapTests.MarkersMapToRows;
var
  mMarks: TAtlasOverviewMarks;
  mMap: TAtlasMinimapMap;
  mBars: TAtlasOverviewBars;
  mBar: TAtlasOverviewBar;
  mFound: Integer;
begin
  mMarks := [
    TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Cursor, 3, 1),
    TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Bookmark, 4, 1),
    TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Breakpoint, 5, 1),
    TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Added, 10, 3),
    TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Search, 60, 1),
    TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Search, 61, 1),
    TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Error, 50, 1)];
  mMap := TAtlasMinimapMap.Create(100, [Fold(48, 5)], 2, 500);
  mBars := TAtlasMinimap.MarkerBars(mMarks, mMap, 2);
  Assert.AreEqual(3, Integer(Length(mBars)), 'ohne Cursor, Lesezeichen, Haltepunkt; Treffer zusammengefasst');
  Assert.AreEqual(Ord(TAtlasOverviewMarkKind.Added), Ord(mBars[0].Kind));
  Assert.AreEqual(Ord(TAtlasOverviewLane.Left), Ord(mBars[0].Lane), 'Änderungen am linken Rand');
  Assert.AreEqual(20, mBars[0].Top);
  Assert.AreEqual(26, mBars[0].Bottom);
  mFound := 0;
  for mBar in mBars do
  begin
    if mBar.Kind = TAtlasOverviewMarkKind.Search then
    begin
      Inc(mFound);
      Assert.AreEqual(Ord(TAtlasOverviewLane.Full), Ord(mBar.Lane), 'Zeilenband');
      Assert.AreEqual(110, mBar.Top);
      Assert.AreEqual(114, mBar.Bottom);
    end;
  end;
  Assert.AreEqual(1, mFound);
  // Der Fehler liegt in der Faltung: auf ihrer Kopfzeile, wichtigste Art zuletzt.
  Assert.AreEqual(Ord(TAtlasOverviewMarkKind.Error), Ord(mBars[2].Kind));
  Assert.AreEqual(96, mBars[2].Top);
  Assert.AreEqual(6, mBars[2].Mark);
  Assert.AreEqual<TAtlasOverviewKinds>([TAtlasOverviewKind.Diagnostics, TAtlasOverviewKind.Search,
    TAtlasOverviewKind.Changes], TAtlasMinimap.MarkerKinds);
end;

procedure TAtlasMinimapTests.TabsExpandToColumns;
begin
  Assert.AreEqual('    a', TAtlasMinimap.Expand(#9'a', 120, 4));
  Assert.AreEqual('x   b', TAtlasMinimap.Expand('x'#9'b', 120, 4));
  Assert.AreEqual('abc', TAtlasMinimap.Expand('abcdef', 3, 4));
  Assert.AreEqual('a ', TAtlasMinimap.Expand('a'#9'b', 2, 4), 'Tabulator am Rand geklemmt');
end;

procedure TAtlasMinimapTests.ChangedLinesOnly;
var
  mOld, mNew: TAtlasMinimapLines;
  mChanged: TArray<Integer>;
begin
  mOld := [Line(1), Line(2), Line(3)];
  mNew := [Line(1), Line(5), Line(3), Line(4)];
  mChanged := TAtlasMinimap.ChangedLines(mOld, mNew);
  Assert.AreEqual(2, Integer(Length(mChanged)));
  Assert.AreEqual(1, mChanged[0]);
  Assert.AreEqual(3, mChanged[1], 'neue Zeile am Ende');
  Assert.AreEqual(0, Integer(Length(TAtlasMinimap.ChangedLines(mOld, mOld))));
  Assert.IsTrue(TAtlasMinimap.SameLine(mOld[0], mNew[0]));
  Assert.IsFalse(TAtlasMinimap.SameLine(mOld[1], mNew[1]));
  mNew[0][0].Kind := TAtlasMinimapRunKind.Comment;
  Assert.IsFalse(TAtlasMinimap.SameLine(mOld[0], mNew[0]), 'andere Art, andere Farbe');
end;

procedure TAtlasMinimapTests.HeadersStandAtTheirLine;
var
  mHeadings: TAtlasMinimapHeadings;
  mMap: TAtlasMinimapMap;
  mHeaders: TAtlasMinimapHeaders;
begin
  mHeadings := [Heading('TFoo', 5), Heading('TFoo.Bar', 30), Heading('Helper', 31), Heading('Free', 50)];
  mMap := TAtlasMinimapMap.Create(100, nil, 2, 500);
  mHeaders := TAtlasMinimap.Headers(mHeadings, mMap, 8);
  Assert.AreEqual(3, Integer(Length(mHeaders)), 'die überdeckte fällt weg');
  Assert.AreEqual('TFoo', mHeaders[0].Heading.Text);
  Assert.AreEqual(10, mHeaders[0].Top);
  Assert.AreEqual('TFoo.Bar', mHeaders[1].Heading.Text);
  Assert.AreEqual(60, mHeaders[1].Top);
  Assert.AreEqual('Free', mHeaders[2].Heading.Text);
  // Unten ohne Platz für die Beschriftung: weg.
  mMap := TAtlasMinimapMap.Create(100, nil, 2, 200);
  mHeaders := TAtlasMinimap.Headers(mHeadings + [Heading('Last', 97)], mMap, 8);
  Assert.AreEqual(3, Integer(Length(mHeaders)));
  // In einer Faltung: an der Kopfzeile.
  mMap := TAtlasMinimapMap.Create(100, [Fold(25, 10)], 2, 500);
  mHeaders := TAtlasMinimap.Headers(mHeadings, mMap, 8);
  Assert.AreEqual(50, mHeaders[1].Top);
  // Gleiche Zeile: Die erste Überschrift gewinnt.
  mHeaders := TAtlasMinimap.Headers([Heading('Load', 30), Heading('Save', 30)], mMap, 8);
  Assert.AreEqual(1, Integer(Length(mHeaders)));
  Assert.AreEqual('Load', mHeaders[0].Heading.Text);
end;

procedure TAtlasMinimapTests.GlyphHeights;
begin
  Assert.AreEqual(4, TAtlasMinimap.GlyphHeight('A', 4));
  Assert.AreEqual(4, TAtlasMinimap.GlyphHeight('7', 4));
  Assert.AreEqual(4, TAtlasMinimap.GlyphHeight('(', 4));
  Assert.AreEqual(3, TAtlasMinimap.GlyphHeight('a', 4));
  Assert.AreEqual(1, TAtlasMinimap.GlyphHeight('a', 1));
  Assert.AreEqual(1, TAtlasMinimap.GlyphHeight('.', 4));
  Assert.AreEqual(0, TAtlasMinimap.GlyphHeight(' ', 4));
  Assert.AreEqual(0, TAtlasMinimap.GlyphHeight(#9, 4));
  Assert.AreEqual(0, TAtlasMinimap.GlyphHeight('A', 0));
end;

procedure TAtlasMinimapTests.FoldsFromPaintedLines;
var
  mFolds: TAtlasMinimapFolds;
begin
  // Zeilenhöhe 16: auf Zeile 11 folgt direkt Zeile 20, dazwischen ist gefaltet.
  mFolds := TAtlasMinimap.Folds(nil, [TAtlasMinimapPainted.Create(32, 20), TAtlasMinimapPainted.Create(0, 10),
    TAtlasMinimapPainted.Create(16, 11)], 16, 100);
  Assert.AreEqual(1, Integer(Length(mFolds)));
  Assert.AreEqual(11, mFolds[0].Line);
  Assert.AreEqual(8, mFolds[0].Hidden);
  // Nicht direkt untereinander (Teil neu gemalt): sagt nichts.
  mFolds := TAtlasMinimap.Folds(nil, [TAtlasMinimapPainted.Create(0, 10), TAtlasMinimapPainted.Create(48, 30)], 16,
    100);
  Assert.AreEqual(0, Integer(Length(mFolds)));
  // Aufgeklappt: Kopfzeile und Folgezeile stehen untereinander; ein anderer bekannter Bereich bleibt.
  mFolds := TAtlasMinimap.Folds([Fold(11, 8), Fold(50, 3)], [TAtlasMinimapPainted.Create(0, 11),
    TAtlasMinimapPainted.Create(16, 12)], 16, 100);
  Assert.AreEqual(1, Integer(Length(mFolds)));
  Assert.AreEqual(50, mFolds[0].Line);
  // Geändert: der neue Stand gilt.
  mFolds := TAtlasMinimap.Folds([Fold(11, 8)], [TAtlasMinimapPainted.Create(0, 11),
    TAtlasMinimapPainted.Create(16, 15)], 16, 100);
  Assert.AreEqual(3, mFolds[0].Hidden);
  Assert.IsTrue(TAtlasMinimap.SameFolds([Fold(11, 3)], mFolds));
  Assert.IsFalse(TAtlasMinimap.SameFolds([Fold(11, 4)], mFolds));
end;

procedure TAtlasMinimapTests.NormalizeNestedFolds;
var
  mFolds: TAtlasMinimapFolds;
begin
  mFolds := TAtlasMinimap.NormalizeFolds([Fold(40, 0), Fold(12, 2), Fold(10, 10), Fold(18, 6), Fold(95, 20),
    Fold(-1, 3), Fold(99, 1)], 100);
  Assert.AreEqual(2, Integer(Length(mFolds)));
  Assert.AreEqual(10, mFolds[0].Line);
  Assert.AreEqual(14, mFolds[0].Hidden, 'verschachtelte gehen auf, überstehende verlängern');
  Assert.AreEqual(95, mFolds[1].Line);
  Assert.AreEqual(4, mFolds[1].Hidden, 'am Dateiende geklemmt');
end;

procedure TAtlasMinimapTests.NoticeOnlyOnce;
begin
  Assert.IsTrue(TAtlasMinimap.ShouldNotice(True, True, False));
  Assert.IsFalse(TAtlasMinimap.ShouldNotice(True, True, True));
  Assert.IsFalse(TAtlasMinimap.ShouldNotice(True, False, False));
  Assert.IsFalse(TAtlasMinimap.ShouldNotice(False, True, False));
end;

procedure TAtlasMinimapTests.EmptyMapAnswersZero;
var
  mMap: TAtlasMinimapMap;
  mSpan: TAtlasMinimapSpan;
begin
  mMap := TAtlasMinimapMap.Create(0, nil, 2, 500);
  Assert.AreEqual(0, mMap.RowOf(5), 'Zeile ohne Zeilen');
  Assert.AreEqual(0, mMap.LineOf(3), 'Minimap-Zeile ohne Zeilen');
  Assert.AreEqual(0, mMap.PixelOfRow(4), 'Pixel ohne Zeilen');
  Assert.AreEqual(0, mMap.RowAt(40), 'Mausposition ohne Zeilen');
  Assert.AreEqual(0, mMap.DragTop(100, 10, 20), 'Ziehen ohne Zeilen');
  Assert.AreEqual(0, mMap.ClickTop(100, 20), 'Klick ohne Zeilen');
  mSpan := mMap.Slider(0, 10, 8);
  Assert.AreEqual(0, mSpan.Top, 'Schieber ohne Zeilen');
  Assert.AreEqual(0, mSpan.Bottom, 'Schieber ohne Zeilen');
  mMap := TAtlasMinimapMap.Create(100, nil, 2, 0);
  Assert.AreEqual(0, mMap.PixelOfRow(4), 'Pixel ohne Höhe');
  Assert.AreEqual(0, mMap.RowAt(40), 'Mausposition ohne Höhe');
  mSpan := mMap.Slider(10, 20, 8);
  Assert.AreEqual(0, mSpan.Bottom, 'Schieber ohne Höhe');
  Assert.AreEqual(0, Integer(Length(TAtlasMinimap.MarkerBars(
    [TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Error, 5, 1)], mMap, 2))), 'Marken ohne Höhe');
end;

procedure TAtlasMinimapTests.MinimumHeightStaysInsideMap;
var
  mMap: TAtlasMinimapMap;
  mSpan: TAtlasMinimapSpan;
  mBars: TAtlasOverviewBars;
begin
  // 250 Zeilen zu 2 Pixeln füllen die 500 Pixel genau.
  mMap := TAtlasMinimapMap.Create(250, nil, 2, 500);
  mSpan := mMap.Slider(240, 249, 40);
  Assert.AreEqual(500, mSpan.Bottom, 'Schieber endet am unteren Rand');
  Assert.AreEqual(460, mSpan.Top, 'Schieber behält die Mindesthöhe');
  mSpan := mMap.Slider(240, 249, 1000);
  Assert.AreEqual(0, mSpan.Top, 'Mindesthöhe höchstens die Karte');
  Assert.AreEqual(500, mSpan.Bottom, 'Mindesthöhe höchstens die Karte');
  mBars := TAtlasMinimap.MarkerBars([TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Error, 249, 1)], mMap, 6);
  Assert.AreEqual(1, Integer(Length(mBars)), 'eine Marke');
  Assert.AreEqual(500, mBars[0].Bottom, 'Marke endet am unteren Rand');
  Assert.AreEqual(494, mBars[0].Top, 'Marke behält die Mindesthöhe');
  mBars := TAtlasMinimap.MarkerBars([TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Error, 249, 1)], mMap, 1000);
  Assert.AreEqual(0, mBars[0].Top, 'Mindesthöhe über der Karte: ab oben');
  Assert.AreEqual(500, mBars[0].Bottom, 'Mindesthöhe über der Karte: bis unten');
end;

end.
