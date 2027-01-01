/// <summary>Bereich „Projektverlauf“: je Reihe eine Kachel mit Wert, Vorwert und Linie über die Builds.</summary>
/// <remarks>
/// Bereich „Projektverlauf“ der Willkommensseite (#758), ohne Open Tools API:
///   Demo · letzte 30 Builds
///   ┌ WARNUNGEN + HINWEISE ┐ ┌ REGELTREFFER SEIT … ┐ ┌ OFFENE TODOS ┐ …
///   │ 0  vorher 3          │ │ 4  vorher 6         │ │ 17 vorher 17 │
///   │ ╲___ (Linie, Fläche) │ │ ── ──  (Lücke)      │ │ ──────────── │
///   Auf einen Punkt klicken, um den Build zu sehen.
/// Je gewählter Reihe eine Kachel: Bezeichnung, letzter Wert mit Einheit,
/// Vorwert („vorher 3“) und eine Linie mit Fläche über die gespeicherten Builds.
/// Innerhalb einer Linie gilt eine Skala, die Nulllinie ist immer sichtbar,
/// der letzte Punkt ist hervorgehoben. Fehlt ein Wert (z. B. ohne Baseline),
/// bricht die Linie dort ab: Lücke statt 0. Ein Klick auf einen Punkt zeigt
/// darunter Build-Nummer, Zeitpunkt, Branch, Commit und den Wert.
/// Die Kacheln brechen nach Breite um. Daten kommen fertig über
/// IAtlasTrendsSource aus der IDE-Schicht (Projekt-Zusammenfassung, #592);
/// hier wird nur gezeichnet.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Trends;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type

  TAtlasTrendsHit = record
    /// <summary>Kachel; -1 = keine.</summary>
    Tile: Integer;
    /// <summary>Punkt in der Linie der Kachel; -1 = keiner.</summary>
    Point: Integer;
  end;

  TAtlasWelcomeTrendsFrame = class(TAtlasWelcomeSectionFrame)
  public const
    cIndent = 8;
    cHeadHeight = 22;
    cTileMinWidth = 150;
    cTileHeight = 86;
    cTileGap = 8;
    cTilePadding = 8;
    cSparkHeight = 36;
    cInfoHeight = 24;
    cDotRadius = 3;
    cEmptyHeight = 40;
  private
    FRules: IAtlasWelcomeStatusRules;
    FSource: IAtlasTrendsSource;
    FBox: TAtlasWelcomeCanvas;
    FView: TAtlasTrendView;
    // Gewählter Punkt: Reihe und Build-Nummer, damit er ein Neuladen übersteht; 0 = keiner.
    FChosenSeries: TAtlasTrendSeries;
    FChosenBuild: Integer;
    FHintTile: Integer;
    FContentHeight: Integer;
    /// <summary>Setzt die Quelle des Verlaufs und füllt den Bereich neu.</summary>
    procedure SetSource(const AValue: IAtlasTrendsSource);
    /// <summary>Zeichnet Kopf, Kacheln und Infozeile; ohne Projekt einen Hinweis.</summary>
    procedure BoxPaint(Sender: TObject);
    /// <summary>Maus über der Fläche: Zeiger und Tooltip nachführen.</summary>
    procedure BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    /// <summary>Klick auf einen Punkt zeigt den Build.</summary>
    procedure BoxLeftClick(Sender: TObject; AX, AY: Integer);
    /// <summary>Größe geändert: Höhe neu messen.</summary>
    procedure BodyResize(Sender: TObject);
    /// <summary>Breite der Zeichenfläche (Breite des Frames).</summary>
    function AreaWidth: Integer;
    /// <summary>Anzahl Kacheln je Reihe bei der Breite AWidth.</summary>
    function Columns(AWidth: Integer): Integer;
    /// <summary>Höhe des Bereichs bei der Breite AWidth.</summary>
    function HeightFor(AWidth: Integer): Integer;
    /// <summary>Obere Kante der Infozeile unter den Kacheln bei der Breite AWidth.</summary>
    function InfoTop(AWidth: Integer): Integer;
    /// <summary>Zeichnet die Kachel AIndex in ARect.</summary>
    procedure DrawTile(ACanvas: TCanvas; AIndex: Integer; const ARect: TRect);
  protected
    function BodyHeight: Integer; override;
  public
    /// <summary>Leerer Bereich; die Ansicht entscheidet und formatiert nach ARules.</summary>
    constructor Create(AOwner: TComponent; const ARules: IAtlasWelcomeStatusRules); reintroduce;
    procedure UpdateContent; override;
    /// <summary>Rechteck der Kachel AIndex bei der Breite AWidth.</summary>
    function TileRect(AIndex, AWidth: Integer): TRect;
    /// <summary>Fläche der Linie in der Kachel ARect.</summary>
    function SparkRect(const ATileRect: TRect): TRect;
    /// <summary>Kachel und nächster Punkt an X, Y (Koordinaten der Zeichenfläche).</summary>
    function HitTest(AX, AY: Integer): TAtlasTrendsHit;
    /// <summary>Klick wie mit der Maus: wählt den Punkt und zeigt darunter seinen Build (auch für Tests).</summary>
    procedure ClickAt(const AHit: TAtlasTrendsHit);
    /// <summary>Gewählter Punkt in den gezeigten Punkten; -1 = keiner.</summary>
    function ChosenPoint: Integer;
    /// <summary>Kachel des gewählten Punkts; -1 = keine.</summary>
    function ChosenTile: Integer;
    /// <summary>Kopfzeile, z. B. „Demo · letzte 30 Builds“; '' ohne Projekt.</summary>
    function HeadingText: string;
    /// <summary>Zeile unter den Kacheln: Hinweis zum Klick, Angaben zum gewählten Punkt oder ein leerer Zustand.
    /// </summary>
    function InfoText: string;
    /// <summary>„Projektverlauf“ in der Sprache der IDE.</summary>
    class function TitleText: string; static;
    /// <summary>Bezeichnung der Reihe ASeries.</summary>
    class function SeriesTitle(ASeries: TAtlasTrendSeries): string; static;
    /// <summary>Wert mit Einheit, z. B. „3“, „12,4 s“ oder „18,5 Zeilen“.</summary>
    function ValueWithUnit(ASeries: TAtlasTrendSeries; ATenths: Integer): string;
    /// <summary>Großer Wert der Kachel: letzter Wert mit Einheit bzw. „kein Wert“.</summary>
    function ValueLine(const ATile: TAtlasTrendTile): string;
    /// <summary>„vorher 3“ mit dem letzten bekannten Wert davor; '' ohne.</summary>
    function PreviousLine(const ATile: TAtlasTrendTile): string;
    /// <summary>„Build 3 von 30 · Nr. 27 · 14.10.2026 17:45 · main · 1a2b3c4 · Offene TODOs: 17“: Position in den
    /// gezeigten Punkten, laufende Nummer des Builds (nur wenn sie abweicht), Zeitpunkt, Branch, Commit,
    /// Wert.</summary>
    function PointInfo(const AView: TAtlasTrendView; ATile, APoint: Integer): string; overload;
    /// <summary>Wie oben; ANumber = False lässt die laufende Nummer weg (zu wenig Platz).</summary>
    function PointInfo(const AView: TAtlasTrendView; ATile, APoint: Integer; ANumber: Boolean): string;
      overload;
    /// <summary>Dezimaltrennzeichen der Oberflächensprache.</summary>
    class function DecimalChar: Char; static;
    /// <summary>UTC-Zeit als lokale Kurzform; '' für 0.</summary>
    class function LocalText(AUtc: TDateTime): string; static;
    /// <summary>Quelle des Verlaufs.</summary>
    property Source: IAtlasTrendsSource read FSource write SetSource;
    /// <summary>Gezeigter Verlauf.</summary>
    property View: TAtlasTrendView read FView;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  System.DateUtils,
  Vcl.Themes,
  Atlas.Text.PathKeys,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Welcome.Page.Hosting.Texts;

const
  /// <summary>Lage von Grün und Blau in TColor ($00BBGGRR) in Bit.</summary>
  cGreenShift = 8;
  cBlueShift = 16;
  /// <summary>Anteile der Vordergrundfarbe in Prozent: Fläche unter der Linie, Rahmen der Kachel, Nulllinie.</summary>
  cAreaPercent = 22;
  cFramePercent = 35;
  cZeroLinePercent = 50;
  // Maße in logischen Pixeln bei 96 dpi.
  /// <summary>Oberkante der Überschrift und der Zeile mit dem gewählten Punkt.</summary>
  cTextTop = 3;
  /// <summary>Radius der Ecken einer Kachel, Oberkante ihrer Bezeichnung und ihres Werts.</summary>
  cTileRadius = 8;
  cCaptionTop = 5;
  cValueTop = 20;
  /// <summary>Abstand zwischen Wert und Vorwert.</summary>
  cPreviousGap = 6;
  /// <summary>Der Wert ist so viele Punkt größer als die Schrift des Bereichs.</summary>
  cValueFontGrow = 3;

type
  /// <summary>Zeichnet die Linie einer Kachel: Nulllinie, Stücke ohne Lücke, letzter und gewählter Punkt.</summary>
  TTrendSparkPainter = record
    Rules: IAtlasWelcomeStatusRules;
    Canvas: TCanvas;
    Tile: TAtlasTrendTile;
    Area: TRect;
    ZeroY: Integer;
    Radius: Integer;
    LineWidth: Integer;
    TextColor: TColor;
    LineColor: TColor;
    BackColor: TColor;
    /// <summary>Nulllinie, alle Stücke und den letzten Punkt; setzt ZeroY.</summary>
    procedure Draw(AZeroLineColor: TColor);
    procedure DrawPiece(const APoints: TArray<TPoint>);
    procedure DrawLast;
    /// <summary>Ring um den gewählten Punkt; nichts, wenn AChosen außerhalb liegt. Erst nach Draw.</summary>
    procedure DrawChosen(AChosen: Integer);
    function PointAt(AIndex: Integer): TPoint;
  end;

/// <summary>Mischfarbe: APercent Prozent von AFore auf ABack.</summary>
function Blend(AFore, ABack: TColor; APercent: Integer): TColor;
var
  mFore, mBack: Integer;
  R, G, B: Integer;
begin
  mFore := ColorToRGB(AFore);
  mBack := ColorToRGB(ABack);
  // TColor nach ColorToRGB: $00BBGGRR.
  R := ((mFore and $FF) * APercent + (mBack and $FF) * (100 - APercent)) div 100;
  G := (((mFore shr cGreenShift) and $FF) * APercent + ((mBack shr cGreenShift) and $FF) * (100 - APercent)) div 100;
  B := (((mFore shr cBlueShift) and $FF) * APercent + ((mBack shr cBlueShift) and $FF) * (100 - APercent)) div 100;
  Result := TColor(R or (G shl cGreenShift) or (B shl cBlueShift));
end;

{ TTrendSparkPainter }

procedure TTrendSparkPainter.Draw(AZeroLineColor: TColor);
var
  mCount, mIndex: Integer;
  mPoints: TArray<TPoint>;
begin
  mCount := Length(Tile.Values);
  ZeroY := Rules.PointY(0, Tile.Bottom, Tile.Top, Area.Top, Area.Height);
  Canvas.Pen.Color := AZeroLineColor;
  Canvas.Pen.Style := psDot;
  Canvas.MoveTo(Area.Left, ZeroY);
  Canvas.LineTo(Area.Right, ZeroY);
  Canvas.Pen.Style := psSolid;
  // Zusammenhängende Stücke ohne Lücke: Fläche bis zur Nulllinie, darüber die Linie.
  mIndex := 0;
  while mIndex < mCount do
  begin
    mPoints := nil;
    while (mIndex < mCount) and Tile.Has[mIndex] do
    begin
      mPoints := mPoints + [PointAt(mIndex)];
      Inc(mIndex);
    end;
    if mPoints <> nil then
    begin
      DrawPiece(mPoints);
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
  DrawLast;
end;

procedure TTrendSparkPainter.DrawPiece(const APoints: TArray<TPoint>);
var
  mRadius: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  if Length(APoints) = 1 then
  begin
    // Einzelner Wert zwischen Lücken: als kleiner Punkt.
    Canvas.Brush.Color := LineColor;
    Canvas.Pen.Color := LineColor;
    mRadius := Radius - 1;
    Canvas.Ellipse(APoints[0].X - mRadius, APoints[0].Y - mRadius, APoints[0].X + mRadius + 1,
      APoints[0].Y + mRadius + 1);
    Exit;
  end;
  Canvas.Brush.Color := Blend(LineColor, BackColor, cAreaPercent);
  Canvas.Pen.Style := psClear;
  Canvas.Polygon(APoints + [Point(APoints[High(APoints)].X, ZeroY), Point(APoints[0].X, ZeroY)]);
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := LineColor;
  Canvas.Pen.Width := LineWidth;
  Canvas.Polyline(APoints);
  Canvas.Pen.Width := 1;
end;

procedure TTrendSparkPainter.DrawLast;
var
  mCount, mX, mY: Integer;
begin
  // Letzter Punkt hervorgehoben.
  if not Tile.HasLast then
  begin
    Exit;
  end;
  mCount := Length(Tile.Values);
  mX := Rules.PointX(mCount - 1, mCount, Area.Left, Area.Width);
  mY := Rules.PointY(Tile.Last, Tile.Bottom, Tile.Top, Area.Top, Area.Height);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := LineColor;
  Canvas.Pen.Color := LineColor;
  Canvas.Ellipse(mX - Radius, mY - Radius, mX + Radius + 1, mY + Radius + 1);
end;

procedure TTrendSparkPainter.DrawChosen(AChosen: Integer);
var
  mX, mY: Integer;
begin
  if (AChosen < 0) or (AChosen >= Length(Tile.Values)) then
  begin
    Exit;
  end;
  mX := Rules.PointX(AChosen, Length(Tile.Values), Area.Left, Area.Width);
  mY := ZeroY;
  if Tile.Has[AChosen] then
  begin
    mY := PointAt(AChosen).Y;
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := BackColor;
  Canvas.Pen.Color := TextColor;
  Canvas.Pen.Width := LineWidth;
  Canvas.Ellipse(mX - Radius - 1, mY - Radius - 1, mX + Radius + 2, mY + Radius + 2);
  Canvas.Pen.Width := 1;
end;

function TTrendSparkPainter.PointAt(AIndex: Integer): TPoint;
begin
  Result := Point(Rules.PointX(AIndex, Length(Tile.Values), Area.Left, Area.Width),
    Rules.PointY(Tile.Values[AIndex], Tile.Bottom, Tile.Top, Area.Top, Area.Height));
end;

{ TAtlasWelcomeTrendsFrame }

constructor TAtlasWelcomeTrendsFrame.Create(AOwner: TComponent; const ARules: IAtlasWelcomeStatusRules);
begin
  inherited Create(AOwner);
  FRules := ARules;
  FHintTile := -1;
  FBox := TAtlasWelcomeCanvas.Create(Self);
  FBox.Parent := Body;
  FBox.Align := alClient;
  FBox.ShowHint := True;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseMove := BoxMouseMove;
  FBox.OnLeftClick := BoxLeftClick;
  Body.OnResize := BodyResize;
end;

procedure TAtlasWelcomeTrendsFrame.SetSource(const AValue: IAtlasTrendsSource);
begin
  FSource := AValue;
  UpdateContent;
end;

function TAtlasWelcomeTrendsFrame.BodyHeight: Integer;
begin
  // Für die aktuelle Breite: Der Frame „Atlas“ setzt erst die Breite, dann die Höhe.
  FContentHeight := HeightFor(ClientWidth);
  Result := FContentHeight;
end;

procedure TAtlasWelcomeTrendsFrame.UpdateContent;
var
  mOldProject: string;
  mOldHeight: Integer;
begin
  mOldProject := FView.Project;
  mOldHeight := HeightFor(ClientWidth);
  FView := Default(TAtlasTrendView);
  if FSource <> nil then
  begin
    FView := FSource.View;
  end;
  // Anderes Projekt: der gewählte Punkt gehört zum alten.
  if not TPathKeys.Same(mOldProject, FView.Project) then
  begin
    FChosenBuild := 0;
  end;
  FHintTile := -1;
  FBox.Invalidate;
  inherited;
  if mOldHeight <> HeightFor(ClientWidth) then
  begin
    HeightChanged;
  end;
end;

procedure TAtlasWelcomeTrendsFrame.BoxPaint(Sender: TObject);
var
  mCanvas: TCanvas;
  mIndex, mWidth: Integer;
  mMutedColor: TColor;
  mInfo: string;
begin
  mCanvas := FBox.Canvas;
  mCanvas.Brush.Style := bsClear;
  mCanvas.Font.Assign(Font);
  mMutedColor := StyleServices(Self).GetSystemColor(clGrayText);
  mWidth := AreaWidth;
  if FView.Project = '' then
  begin
    mCanvas.Font.Color := mMutedColor;
    mCanvas.TextOut(ScaleValue(cIndent), ScaleValue(cIndent), InfoText);
    Exit;
  end;
  mCanvas.Font.Color := mMutedColor;
  mCanvas.TextOut(ScaleValue(cIndent), ScaleValue(cTextTop), HeadingText);
  if Length(FView.Points) > 0 then
  begin
    for mIndex := 0 to High(FView.Tiles) do
    begin
      DrawTile(mCanvas, mIndex, TileRect(mIndex, mWidth));
    end;
  end;
  mCanvas.Brush.Style := bsClear;
  mCanvas.Font.Assign(Font);
  mCanvas.Font.Color := mMutedColor;
  mInfo := InfoText;
  // Zu schmal für alles: die laufende Nummer weglassen.
  if (ChosenTile >= 0) and (mCanvas.TextWidth(mInfo) > mWidth - 2 * ScaleValue(cIndent)) then
  begin
    mInfo := PointInfo(FView, ChosenTile, ChosenPoint, False);
  end;
  mCanvas.TextOut(ScaleValue(cIndent), InfoTop(mWidth) + ScaleValue(cTextTop), mInfo);
end;

procedure TAtlasWelcomeTrendsFrame.BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  mHit: TAtlasTrendsHit;
begin
  mHit := HitTest(X, Y);
  if mHit.Point >= 0 then
  begin
    FBox.Cursor := crHandPoint;
  end
  else
  begin
    FBox.Cursor := crDefault;
  end;
  if mHit.Tile = FHintTile then
  begin
    Exit;
  end;
  FHintTile := mHit.Tile;
  if mHit.Tile >= 0 then
  begin
    FBox.Hint := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeTrendsTileHint,
      [SeriesTitle(FView.Tiles[mHit.Tile].Series)]);
  end
  else
  begin
    FBox.Hint := '';
  end;
  Application.CancelHint;
end;

procedure TAtlasWelcomeTrendsFrame.BoxLeftClick(Sender: TObject; AX, AY: Integer);
begin
  ClickAt(HitTest(AX, AY));
end;

procedure TAtlasWelcomeTrendsFrame.BodyResize(Sender: TObject);
begin
  // Andere Anzahl Reihen von Kacheln: Der Frame „Atlas“ ordnet die Spalten neu.
  TAtlasControls.Remeasure(FContentHeight, HeightFor(ClientWidth), HeightChanged);
end;

function TAtlasWelcomeTrendsFrame.AreaWidth: Integer;
begin
  // Breite des Frames statt der Zeichenfläche: Die richtet sich erst später nach dem Frame aus; so passen
  // Zeichnen, Treffertest und Höhe immer zusammen.
  Result := ClientWidth;
end;

function TAtlasWelcomeTrendsFrame.Columns(AWidth: Integer): Integer;
begin
  Result := (AWidth - 2 * ScaleValue(cIndent) + ScaleValue(cTileGap)) div (ScaleValue(cTileMinWidth) +
    ScaleValue(cTileGap));
  Result := Max(1, Min(Result, Integer(Length(FView.Tiles))));
end;

function TAtlasWelcomeTrendsFrame.HeightFor(AWidth: Integer): Integer;
begin
  if FView.Project = '' then
  begin
    Exit(ScaleValue(cEmptyHeight));
  end;
  Result := InfoTop(AWidth) + ScaleValue(cInfoHeight);
end;

function TAtlasWelcomeTrendsFrame.InfoTop(AWidth: Integer): Integer;
var
  mRows: Integer;
begin
  Result := ScaleValue(cHeadHeight);
  if (Length(FView.Points) = 0) or (Length(FView.Tiles) = 0) then
  begin
    Exit;
  end;
  mRows := (Length(FView.Tiles) + Columns(AWidth) - 1) div Columns(AWidth);
  Inc(Result, mRows * (ScaleValue(cTileHeight) + ScaleValue(cTileGap)));
end;

procedure TAtlasWelcomeTrendsFrame.DrawTile(ACanvas: TCanvas; AIndex: Integer; const ARect: TRect);
var
  mTile: TAtlasTrendTile;
  mSpark: TTrendSparkPainter;
  mMutedColor: TColor;
  mText: string;
  mX, mY, mValueHeight: Integer;
begin
  mTile := FView.Tiles[AIndex];
  mMutedColor := StyleServices(Self).GetSystemColor(clGrayText);
  mSpark.Rules := FRules;
  mSpark.Canvas := ACanvas;
  mSpark.Tile := mTile;
  mSpark.TextColor := StyleServices(Self).GetSystemColor(clWindowText);
  mSpark.LineColor := StyleServices(Self).GetSystemColor(clHighlight);
  mSpark.BackColor := StyleServices(Self).GetSystemColor(clWindow);
  // Rahmen der Kachel.
  ACanvas.Brush.Style := bsClear;
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Width := 1;
  ACanvas.Pen.Color := Blend(mMutedColor, mSpark.BackColor, cFramePercent);
  ACanvas.RoundRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, ScaleValue(cTileRadius), ScaleValue(cTileRadius));
  // Bezeichnung klein und in Großbuchstaben.
  ACanvas.Font.Assign(Font);
  ACanvas.Font.Size := Font.Size - 1;
  ACanvas.Font.Color := mMutedColor;
  ACanvas.TextRect(Rect(ARect.Left + ScaleValue(cTilePadding), ARect.Top + ScaleValue(cCaptionTop),
    ARect.Right - ScaleValue(cTilePadding), ARect.Top + ScaleValue(cCaptionTop) + ACanvas.TextHeight('Ag')),
    ARect.Left + ScaleValue(cTilePadding), ARect.Top + ScaleValue(cCaptionTop),
    AnsiUpperCase(SeriesTitle(mTile.Series)));
  // Letzter Wert groß, Vorwert klein daneben.
  ACanvas.Font.Assign(Font);
  ACanvas.Font.Size := Font.Size + cValueFontGrow;
  ACanvas.Font.Style := [fsBold];
  ACanvas.Font.Color := mSpark.TextColor;
  mText := ValueLine(mTile);
  mX := ARect.Left + ScaleValue(cTilePadding);
  mY := ARect.Top + ScaleValue(cValueTop);
  ACanvas.TextOut(mX, mY, mText);
  Inc(mX, ACanvas.TextWidth(mText) + ScaleValue(cPreviousGap));
  mValueHeight := ACanvas.TextHeight(mText);
  ACanvas.Font.Assign(Font);
  ACanvas.Font.Size := Font.Size - 1;
  ACanvas.Font.Color := mMutedColor;
  ACanvas.TextOut(mX, mY + mValueHeight - ACanvas.TextHeight('Ag') - ScaleValue(1), PreviousLine(mTile));
  // Linie: eine Skala je Kachel, Nulllinie immer sichtbar.
  mSpark.Area := SparkRect(ARect);
  mSpark.Radius := ScaleValue(cDotRadius);
  mSpark.LineWidth := ScaleValue(2);
  mSpark.Draw(Blend(mMutedColor, mSpark.BackColor, cZeroLinePercent));
  // Gewählter Punkt als Ring; in einer Lücke auf der Nulllinie.
  if mTile.Series = FChosenSeries then
  begin
    mSpark.DrawChosen(ChosenPoint);
  end;
  ACanvas.Brush.Style := bsClear;
end;

function TAtlasWelcomeTrendsFrame.TileRect(AIndex, AWidth: Integer): TRect;
var
  mCount, mColumn, mRow, mWidth, mLeft, mTop: Integer;
begin
  mCount := Columns(AWidth);
  mColumn := AIndex mod mCount;
  mRow := AIndex div mCount;
  mWidth := (AWidth - 2 * ScaleValue(cIndent) - (mCount - 1) * ScaleValue(cTileGap)) div mCount;
  mLeft := ScaleValue(cIndent) + mColumn * (mWidth + ScaleValue(cTileGap));
  mTop := ScaleValue(cHeadHeight) + mRow * (ScaleValue(cTileHeight) + ScaleValue(cTileGap));
  Result := Rect(mLeft, mTop, mLeft + mWidth, mTop + ScaleValue(cTileHeight));
end;

function TAtlasWelcomeTrendsFrame.SparkRect(const ATileRect: TRect): TRect;
var
  mPadding: Integer;
begin
  // Platz für den Punkt am Rand: Der letzte steht ganz rechts.
  mPadding := ScaleValue(cTilePadding) + ScaleValue(cDotRadius);
  Result := Rect(ATileRect.Left + mPadding, ATileRect.Bottom - ScaleValue(cTilePadding) - ScaleValue(cSparkHeight),
    ATileRect.Right - mPadding, ATileRect.Bottom - ScaleValue(cTilePadding));
end;

function TAtlasWelcomeTrendsFrame.HitTest(AX, AY: Integer): TAtlasTrendsHit;
var
  mIndex, mWidth: Integer;
  mArea: TRect;
begin
  Result.Tile := -1;
  Result.Point := -1;
  if Length(FView.Points) = 0 then
  begin
    Exit;
  end;
  mWidth := AreaWidth;
  for mIndex := 0 to High(FView.Tiles) do
  begin
    if TileRect(mIndex, mWidth).Contains(Point(AX, AY)) then
    begin
      Result.Tile := mIndex;
      mArea := SparkRect(TileRect(mIndex, mWidth));
      // Ein paar Punkte Spielraum um die Linie: Sie ist dünn.
      if (AY >= mArea.Top - ScaleValue(cTilePadding)) and (AY <= mArea.Bottom + ScaleValue(cTilePadding)) then
      begin
        Result.Point := FRules.NearestPoint(AX, Length(FView.Points), mArea.Left, mArea.Width);
      end;
      Exit;
    end;
  end;
end;

procedure TAtlasWelcomeTrendsFrame.ClickAt(const AHit: TAtlasTrendsHit);
begin
  // Nur Anzeige im Bereich: keine Aktion der IDE, darum direkt und ohne Nachrichtenschleife.
  if (AHit.Tile < 0) or (AHit.Tile > High(FView.Tiles)) or (AHit.Point < 0) or (AHit.Point > High(FView.Points)) then
  begin
    Exit;
  end;
  FChosenSeries := FView.Tiles[AHit.Tile].Series;
  FChosenBuild := FView.Points[AHit.Point].Build;
  FBox.Invalidate;
end;

function TAtlasWelcomeTrendsFrame.ChosenPoint: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if FChosenBuild <= 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FView.Points) do
  begin
    if FView.Points[mIndex].Build = FChosenBuild then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasWelcomeTrendsFrame.ChosenTile: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if ChosenPoint < 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FView.Tiles) do
  begin
    if FView.Tiles[mIndex].Series = FChosenSeries then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasWelcomeTrendsFrame.HeadingText: string;
begin
  Result := '';
  if FView.Project <> '' then
  begin
    Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeTrendsHeading, [FView.Name, FView.Limit]);
  end;
end;

function TAtlasWelcomeTrendsFrame.InfoText: string;
begin
  if FView.Project = '' then
  begin
    Exit(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsNoProject));
  end;
  if Length(FView.Points) = 0 then
  begin
    Exit(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeTrendsNoPoints, [FView.Name]));
  end;
  if Length(FView.Tiles) = 0 then
  begin
    Exit(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsNoSeries));
  end;
  if ChosenTile >= 0 then
  begin
    Exit(PointInfo(FView, ChosenTile, ChosenPoint));
  end;
  Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsClickHint);
end;

class function TAtlasWelcomeTrendsFrame.TitleText: string;
begin
  Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsTitle);
end;

class function TAtlasWelcomeTrendsFrame.SeriesTitle(ASeries: TAtlasTrendSeries): string;
begin
  case ASeries of
    TAtlasTrendSeries.Warnings:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsWarnings);
    TAtlasTrendSeries.RuleHits:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsRuleHits);
    TAtlasTrendSeries.Todos:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsTodos);
    TAtlasTrendSeries.Duration:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsDuration);
  else
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsMethodLength);
  end;
end;

function TAtlasWelcomeTrendsFrame.ValueWithUnit(ASeries: TAtlasTrendSeries; ATenths: Integer): string;
begin
  Result := FRules.ValueText(ASeries, ATenths, DecimalChar);
  case ASeries of
    TAtlasTrendSeries.Duration:
      Result := Result + ' ' + TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsSeconds);
    TAtlasTrendSeries.MethodLength:
      Result := Result + ' ' + TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsLines);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

function TAtlasWelcomeTrendsFrame.ValueLine(const ATile: TAtlasTrendTile): string;
begin
  if ATile.HasLast then
  begin
    Result := ValueWithUnit(ATile.Series, ATile.Last);
  end
  else
  begin
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsNoValue);
  end;
end;

function TAtlasWelcomeTrendsFrame.PreviousLine(const ATile: TAtlasTrendTile): string;
var
  mValue: Integer;
begin
  Result := '';
  if ATile.Previous(mValue) then
  begin
    Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeTrendsPrevious,
      [ValueWithUnit(ATile.Series, mValue)]);
  end;
end;

function TAtlasWelcomeTrendsFrame.PointInfo(const AView: TAtlasTrendView; ATile, APoint: Integer): string;
begin
  Result := PointInfo(AView, ATile, APoint, True);
end;

function TAtlasWelcomeTrendsFrame.PointInfo(const AView: TAtlasTrendView; ATile, APoint: Integer;
  ANumber: Boolean): string;
var
  mPoint: TAtlasTrendPoint;
  mTile: TAtlasTrendTile;
  mValue: string;
begin
  Result := '';
  if (ATile < 0) or (ATile > High(AView.Tiles)) or (APoint < 0) or (APoint > High(AView.Points)) then
  begin
    Exit;
  end;
  mPoint := AView.Points[APoint];
  mTile := AView.Tiles[ATile];
  // „Build i von N“ in den gezeigten Punkten; die laufende Nummer zählt alle Builds.
  Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeTrendsBuild, [APoint + 1, Length(AView.Points)]);
  if ANumber and (mPoint.Build > 0) and (mPoint.Build <> APoint + 1) then
  begin
    Result := Result + ' · ' + TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeTrendsBuildNumber, [mPoint.Build]);
  end;
  if mPoint.At > 0 then
  begin
    Result := Result + ' · ' + LocalText(mPoint.At);
  end;
  if mPoint.Branch <> '' then
  begin
    Result := Result + ' · ' + mPoint.Branch;
  end;
  if mPoint.Commit <> '' then
  begin
    Result := Result + ' · ' + FRules.ShortCommit(mPoint.Commit);
  end;
  if mTile.Has[APoint] then
  begin
    mValue := ValueWithUnit(mTile.Series, mTile.Values[APoint]);
  end
  else
  begin
    mValue := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeTrendsNoValue);
  end;
  Result := Result + ' · ' + SeriesTitle(mTile.Series) + ': ' + mValue;
end;

class function TAtlasWelcomeTrendsFrame.DecimalChar: Char;
begin
  if TAtlasStrings.Language = TAtlasLanguage.German then
  begin
    Result := ',';
  end
  else
  begin
    Result := '.';
  end;
end;

class function TAtlasWelcomeTrendsFrame.LocalText(AUtc: TDateTime): string;
begin
  Result := TAtlasWelcomeStrings.LocalTime(AUtc);
end;

end.
