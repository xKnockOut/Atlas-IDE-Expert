/// <summary>Blasendiagramm des Fensters „Atlas-Hotspots“, reine VCL: Änderungen gegen Komplexität, Größe nach
/// Zeilen.</summary>
/// <remarks>
/// Blasendiagramm des Fensters „Atlas-Hotspots“ (#1354), reine VCL: x =
/// Änderungen im Zeitraum, y = kognitive Komplexität, Größe nach Zeilen, Farbe
/// nach Wert (grün → rot wie im HTML-Bericht). Lage und Treffer rechnet
/// TAtlasHotspotChart (Hosting.ChartLayout, getestet). Der Mauszeiger über einer Blase
/// zeigt Name und Zahlen als Hinweis, Klick wählt die Zeile (OnSelect),
/// Doppelklick oder Enter springt (OnOpen), Rechtsklick wählt und öffnet das
/// Kontextmenü (PopupMenu des Frames). Farben der Fläche aus dem IDE-Thema.</remarks>
unit Atlas.IDE.Analysis.Hotspots.Hosting.Chart;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Analysis.Hotspots.Contract,
  Atlas.IDE.Analysis.Hotspots.Hosting.ChartLayout;

type
  TAtlasHotspotChartView = class(TCustomControl)
  private
    FEntries: TArray<TAtlasHotspotEntry>;
    FShown: TArray<Integer>;
    FBubbles: TArray<TAtlasHotspotBubble>;
    FSelected: Integer;
    FHover: Integer;
    FEmptyText: string;
    FOnSelect: TProc<Integer>;
    FOnOpen: TProc<Integer>;
    /// <summary>Faktor der aktuellen DPI gegenüber 96.</summary>
    function Scale: Double;
    /// <summary>Rechnet die Lage der Blasen für die aktuelle Größe neu.</summary>
    procedure Relayout;
    /// <summary>Wählt die Blase an AX, AY (keine: -1) und meldet sie an OnSelect.</summary>
    procedure SelectAt(AX, AY: Integer);
    /// <summary>Achsen mit Teilstrichen und Beschriftung.</summary>
    procedure PaintAxes(const AColors: TAtlasColors);
    /// <summary>Blasen: größte zuerst, damit kleine sichtbar bleiben; gewählte und überfahrene mit Rahmen.</summary>
    procedure PaintBubbles(const AColors: TAtlasColors);
    /// <summary>Name der gewählten Blase daneben.</summary>
    procedure PaintSelectedCaption(const AColors: TAtlasColors);
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeilen AEntries, gezeigt werden die Nummern AShown (Reihenfolge der Rangliste).</summary>
    procedure SetEntries(const AEntries: TArray<TAtlasHotspotEntry>; const AShown: TArray<Integer>);
    /// <summary>Zeile wählen (-1 = keine), ohne OnSelect.</summary>
    procedure SelectEntry(AEntry: Integer);
    /// <summary>Hinweis der Blase (Name und Zahlen).</summary>
    function BubbleText(AEntry: Integer): string;
    /// <summary>Gezeichnete Blasen mit Lage und Radius.</summary>
    property Bubbles: TArray<TAtlasHotspotBubble> read FBubbles;
    /// <summary>Gewählter Eintrag (Index, -1 = keiner).</summary>
    property Selected: Integer read FSelected;
    /// <summary>Text mitten in der Fläche, solange keine Blase da ist.</summary>
    property EmptyText: string read FEmptyText write FEmptyText;
    /// <summary>Eintrag gewählt (Index, -1 = keiner).</summary>
    property OnSelect: TProc<Integer> read FOnSelect write FOnSelect;
    /// <summary>Eintrag öffnen (Doppelklick oder Enter).</summary>
    property OnOpen: TProc<Integer> read FOnOpen write FOnOpen;
    property PopupMenu;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Forms,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Scaling,
  Atlas.IDE.Analysis.Hotspots.Hosting.Texts,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Teilstriche je Achse.</summary>
  cTicks = 4;
  // Vorgabegröße der Grafik in logischen Pixeln.
  cDefaultWidth = 400;
  cDefaultHeight = 220;
  // Abstand der Achsenbeschriftung von der Achse bzw. des Namens von der Blase in logischen Pixeln.
  cAxisCaptionGap = 4;
  cBubbleCaptionGap = 3;
  // Deckkraft der Bewertungsfarbe über dem Hintergrund.
  cBubbleAlpha = 0.75;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

{ TAtlasHotspotChartView }

constructor TAtlasHotspotChartView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  TabStop := True;
  ShowHint := True;
  FSelected := -1;
  FHover := -1;
  Width := ScaleValue(cDefaultWidth);
  Height := ScaleValue(cDefaultHeight);
end;

procedure TAtlasHotspotChartView.Paint;
var
  mColors: TAtlasColors;
  mSize: TSize;
begin
  mColors := TAtlasUiTheme.WindowColors(Self);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(mColors.Surface);
  Canvas.FillRect(ClientRect);
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := ToColor(mColors.Muted);
  if Length(FBubbles) = 0 then
  begin
    mSize := Canvas.TextExtent(FEmptyText);
    Canvas.TextOut((ClientWidth - mSize.cx) div 2, (ClientHeight - mSize.cy) div 2, FEmptyText);
    Exit;
  end;
  PaintAxes(mColors);
  PaintBubbles(mColors);
  PaintSelectedCaption(mColors);
end;

procedure TAtlasHotspotChartView.Resize;
begin
  inherited Resize;
  Relayout;
  Invalidate;
end;

procedure TAtlasHotspotChartView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if CanFocus and Showing then
  begin
    SetFocus;
  end;
  // Rechtsklick wählt die Blase, bevor das Kontextmenü aufgeht.
  if Button in [mbLeft, mbRight] then
  begin
    SelectAt(X, Y);
  end;
end;

procedure TAtlasHotspotChartView.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHit: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  mHit := TAtlasHotspotChart.HitTest(FBubbles, X, Y);
  if mHit = FHover then
  begin
    Exit;
  end;
  FHover := mHit;
  Hint := BubbleText(mHit);
  Application.CancelHint;
  Invalidate;
end;

procedure TAtlasHotspotChartView.DblClick;
begin
  inherited DblClick;
  if (FSelected >= 0) and Assigned(FOnOpen) then
  begin
    FOnOpen(FSelected);
  end;
end;

procedure TAtlasHotspotChartView.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Key = VK_RETURN) and (FSelected >= 0) and Assigned(FOnOpen) then
  begin
    FOnOpen(FSelected);
    Key := 0;
  end;
end;

function TAtlasHotspotChartView.Scale: Double;
begin
  Result := CurrentPPI / TAtlasScaling.cBasePPI;
end;

procedure TAtlasHotspotChartView.Relayout;
begin
  FBubbles := TAtlasHotspotChart.Layout(FEntries, FShown, ClientWidth, ClientHeight, Scale);
end;

procedure TAtlasHotspotChartView.SelectAt(AX, AY: Integer);
var
  mHit: Integer;
begin
  mHit := TAtlasHotspotChart.HitTest(FBubbles, AX, AY);
  SelectEntry(mHit);
  if Assigned(FOnSelect) then
  begin
    FOnSelect(mHit);
  end;
end;

procedure TAtlasHotspotChartView.PaintAxes(const AColors: TAtlasColors);
var
  mLeft, mBottom, mTop, mRight, mTick, mX, mY, mMaxChanges, mMaxComplexity: Integer;
  mCaption: string;
  mSize: TSize;
begin
  mLeft := Round(TAtlasHotspotChart.cMarginLeft * Scale);
  mBottom := ClientHeight - Round(TAtlasHotspotChart.cMarginBottom * Scale);
  mTop := Round(TAtlasHotspotChart.cMarginTop * Scale);
  mRight := ClientWidth - Round(TAtlasHotspotChart.cMarginRight * Scale);
  TAtlasHotspotChart.Extent(FEntries, FShown, mMaxChanges, mMaxComplexity);
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Width := 1;
  Canvas.Pen.Color := ToColor(AColors.Line);
  Canvas.MoveTo(mLeft, mTop);
  Canvas.LineTo(mLeft, mBottom);
  Canvas.LineTo(mRight, mBottom);
  Canvas.Brush.Style := bsClear;
  for mTick := 0 to cTicks do
  begin
    mX := mLeft + (mRight - mLeft) * mTick div cTicks;
    mCaption := IntToStr(Round(mMaxChanges * mTick / cTicks));
    mSize := Canvas.TextExtent(mCaption);
    Canvas.TextOut(mX - mSize.cx div 2, mBottom + Round(2 * Scale), mCaption);
    mY := mBottom - (mBottom - mTop) * mTick div cTicks;
    mCaption := IntToStr(Round(mMaxComplexity * mTick / cTicks));
    mSize := Canvas.TextExtent(mCaption);
    Canvas.TextOut(mLeft - mSize.cx - Round(cAxisCaptionGap * Scale), mY - mSize.cy div 2, mCaption);
  end;
  mCaption := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsColChanges);
  mSize := Canvas.TextExtent(mCaption);
  Canvas.TextOut(mRight - mSize.cx, mBottom - mSize.cy - Round(2 * Scale), mCaption);
  Canvas.TextOut(mLeft + Round(cAxisCaptionGap * Scale), mTop,
    TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsColComplexity));
end;

procedure TAtlasHotspotChartView.PaintBubbles(const AColors: TAtlasColors);
var
  mBubble: TAtlasHotspotBubble;
begin
  Canvas.Brush.Style := bsSolid;
  for mBubble in FBubbles do
  begin
    Canvas.Brush.Color := ToColor(TAtlasColorMath.Mix(TAtlasColor(TAtlasHotspotChart.ScoreColor(
      FEntries[mBubble.Entry].Score)), AColors.Surface, cBubbleAlpha));
    if (mBubble.Entry = FSelected) or (mBubble.Entry = FHover) then
    begin
      Canvas.Pen.Color := ToColor(AColors.Accent);
      Canvas.Pen.Width := Round(2 * Scale);
    end
    else
    begin
      Canvas.Pen.Color := ToColor(AColors.Surface);
      Canvas.Pen.Width := 1;
    end;
    Canvas.Ellipse(mBubble.X - mBubble.Radius, mBubble.Y - mBubble.Radius, mBubble.X + mBubble.Radius + 1,
      mBubble.Y + mBubble.Radius + 1);
  end;
  Canvas.Pen.Width := 1;
end;

procedure TAtlasHotspotChartView.PaintSelectedCaption(const AColors: TAtlasColors);
var
  mBubble: TAtlasHotspotBubble;
begin
  for mBubble in FBubbles do
  begin
    if mBubble.Entry = FSelected then
    begin
      Canvas.Brush.Style := bsClear;
      Canvas.Font.Color := ToColor(AColors.Text);
      Canvas.TextOut(mBubble.X + mBubble.Radius + Round(cBubbleCaptionGap * Scale),
        mBubble.Y - Canvas.TextHeight('Ag') div 2, FEntries[mBubble.Entry].Caption);
    end;
  end;
end;

procedure TAtlasHotspotChartView.SetEntries(const AEntries: TArray<TAtlasHotspotEntry>;
  const AShown: TArray<Integer>);
begin
  FEntries := AEntries;
  FShown := AShown;
  FHover := -1;
  if (FSelected < 0) or (FSelected > High(FEntries)) then
  begin
    FSelected := -1;
  end;
  Hint := '';
  Relayout;
  Invalidate;
end;

procedure TAtlasHotspotChartView.SelectEntry(AEntry: Integer);
begin
  if (AEntry < 0) or (AEntry > High(FEntries)) then
  begin
    AEntry := -1;
  end;
  if AEntry = FSelected then
  begin
    Exit;
  end;
  FSelected := AEntry;
  Invalidate;
end;

function TAtlasHotspotChartView.BubbleText(AEntry: Integer): string;
var
  mEntry: TAtlasHotspotEntry;
begin
  Result := '';
  if (AEntry < 0) or (AEntry > High(FEntries)) then
  begin
    Exit;
  end;
  mEntry := FEntries[AEntry];
  Result := TAtlasHotspotsStrings.Fmt(TAtlasHotspotsTextId.HotspotsBubbleHint,
    [mEntry.Caption, mEntry.Changes, mEntry.Complexity,
    mEntry.Lines, FormatFloat('0.00', mEntry.Score, FormatSettings)]);
end;

end.
