/// <summary>Aktivitätsleiste: schmale, selbst gezeichnete Leiste links bzw. rechts am IDE-Hauptfenster mit Einträgen
/// und Fußteil.</summary>
/// <remarks>
/// Aktivitätsleiste (#3055), Darstellung: eine schmale, senkrechte, selbst gezeichnete Leiste (ein Fenster, keine
/// Kind-Knöpfe) links bzw. rechts am IDE-Hauptfenster.
/// - SetView setzt den Inhalt (TAtlasActivityBarView); gleicher Inhalt zeichnet nicht neu. Oben die Einträge der
///   Leiste in Reihenfolge, unten (nur in der Leiste mit Footer) Atlas-Server mit Statuspunkt und das Zahnrad. Die
///   Lage rechnet TAtlasActivitySlots: Reicht die Höhe nicht, steht im letzten Feld oben „Weitere …“.
/// - Ein aktiver Eintrag (sein Fenster ist zu sehen) bekommt einen Akzentstrich am Außenrand und volle Textfarbe,
///   die anderen sind gedämpft; Hervorhebung beim Überfahren. Zähler als runde Plakette oben rechts am Symbol.
/// - Symbole sind Glyphen aus Segoe Fluent Icons bzw. Segoe MDL2 Assets (IconFont) in der Textfarbe; Farben aus
///   SetColors (Thema der IDE), Breite 44 px bei 96 DPI, je Monitor skaliert (ChangeScale der VCL).
/// - Klick beim Loslassen (TAtlasEditorBar): Eintrag OnItem, „Weitere …“ OnMore, Server OnServer, Zahnrad
///   OnSettings. Rechtsklick bzw. Menütaste: OnItemMenu mit der Kennung des Eintrags ('' außerhalb eines Eintrags).
///   Tooltip je Feld aus der View.
/// - TAtlasActivityDragBar ergänzt das Ziehen eines Eintrags (linke Taste, ab der Ziehschwelle der VCL): OnDragMove
///   meldet laufend Kennung und Ort auf dem Bildschirm, OnDragDrop beim Loslassen; der Klick fällt dann aus. Welche
///   Leiste das Ziel ist, entscheiden die Leisten gemeinsam (TAtlasActivityBars); SetDropMark zeigt die
///   Einfügestelle als Strich, DropIndexAt rechnet sie aus der Höhe.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.ActivityBar.Hosting.Bar;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Base.ActivityBar.Hosting.Slots,
  Atlas.Vcl.Controls.EditorBar;

type
  TAtlasActivityCell = record
    Id: string;
    /// <summary>Codepunkt im Symbolzeichensatz.</summary>
    Glyph: Integer;
    Hint: string;
    /// <summary>Das Fenster ist zu sehen.</summary>
    Active: Boolean;
    /// <summary>Text der Plakette; '' = keine.</summary>
    Badge: string;
    /// <summary>Feld mit Kennung AId, Bild AGlyph, Hinweis AHint, Zustand AActive und Plakette ABadge.</summary>
    class function Create(const AId: string; AGlyph: Integer; const AHint: string; AActive: Boolean;
      const ABadge: string): TAtlasActivityCell; static;
  end;

  TAtlasActivityBarView = record
    Items: TArray<TAtlasActivityCell>;
    /// <summary>Atlas-Server und Zahnrad unten zeigen.</summary>
    Footer: Boolean;
    ServerState: TAtlasStatusState;
    ServerHint: string;
    SettingsHint: string;
    MoreHint: string;
    /// <summary>True, wenn AOther dieselben Felder, denselben Fußteil und dieselben Hinweise zeigt; dann zeichnet die
    /// Leiste nicht neu.</summary>
    function SameAs(const AOther: TAtlasActivityBarView): Boolean;
  end;

  TAtlasActivityIdEvent = reference to procedure(const AId: string);
  /// <summary>Rechtsklick: Kennung des Eintrags ('' = Leiste) und Ort des Menüs (Bildschirm).</summary>
  TAtlasActivityMenuEvent = reference to procedure(const AId: string; const APoint: TPoint);
  /// <summary>Ziehen: Kennung des gezogenen Eintrags und Ort der Maus (Bildschirm).</summary>
  TAtlasActivityDragEvent = reference to procedure(const AId: string; const APoint: TPoint);

  TAtlasActivityBar = class(TAtlasEditorBar)
  public const
    /// <summary>Maße bei 96 DPI.</summary>
    cBaseWidth = 44;
    cSlot = 40;
    cRim = 4;
    cGlyphSize = 18;
    cAccentWidth = 2;
    cAccentInset = 8;
    cHotInset = 4;
    cHotRadius = 4;
    cBadgeHeight = 14;
    cBadgePadding = 6;
    /// <summary>Schrift der Plakette so viel kleiner als die Plakette.</summary>
    cBadgeFontInset = 4;
    /// <summary>Feste Felder unten: Atlas-Server und Zahnrad.</summary>
    cFooterParts = 2;
    cDotSize = 8;
    /// <summary>Teile über den Einträgen (0 … n-1).</summary>
    cPartMore = 100000;
    cPartServer = 100001;
    cPartSettings = 100002;
    /// <summary>Glyphen der festen Felder: Weitere, Server (Datenbank), Zahnrad.</summary>
    cGlyphMore = $E712;
    cGlyphServer = $E968;
    cGlyphSettings = $E713;
  private
    FSide: TAtlasActivitySide;
    FView: TAtlasActivityBarView;
    FOnItem: TAtlasActivityIdEvent;
    FOnItemMenu: TAtlasActivityMenuEvent;
    FOnMore: TProc<TPoint>;
    FOnServer: TProc;
    FOnSettings: TProc<TPoint>;
    /// <summary>Zahl der Felder unten: die Teile des Fußteils, ohne Fußteil 0.</summary>
    function BottomCount: Integer;
    /// <summary>Bildschirmpunkt für ein Menü am Feld APart, neben der Leiste zur Mitte des Fensters hin.</summary>
    function ScreenPointOf(APart: Integer): TPoint;
    /// <summary>Zeichnet das Bild AGlyph im Feld ARect, mit Hintergrund bei AHot und voller Textfarbe bei
    /// AActive.</summary>
    procedure PaintSlot(const ARect: TRect; AGlyph: Integer; AActive, AHot: Boolean);
    /// <summary>Zeichnet den Akzentstrich des aktiven Eintrags am Außenrand der Leiste.</summary>
    procedure PaintAccent(const ARect: TRect);
    /// <summary>Zeichnet die Plakette AText in die Ecke des Felds ARect; leerer Text zeichnet nichts.</summary>
    procedure PaintBadge(const ARect: TRect; const AText: string);
    /// <summary>Zeichnet den Statuspunkt des Atlas-Servers unten rechts am Serversymbol.</summary>
    procedure PaintServerDot(const ARect: TRect);
    /// <summary>Füllt den Hintergrund der Leiste und zieht die Trennlinie zur Innenseite.</summary>
    procedure PaintEdge;
    /// <summary>Setzt die Seite der Leiste und zeichnet neu, wenn sie sich ändert.</summary>
    procedure SetSide(AValue: TAtlasActivitySide);
  protected
    /// <summary>Lage der Felder für die aktuelle Höhe: Einträge oben, Fußteil unten, bei Platzmangel „Weitere
    /// …“.</summary>
    function Plan: TAtlasActivitySlotPlan;
    /// <summary>Kennung des Eintrags APart; '' außerhalb der Einträge.</summary>
    function ItemIdOf(APart: Integer): string;
    function PartAt(AX, AY: Integer): Integer; override;
    function PartHint(APart: Integer): string; override;
    function PartEnabled(APart: Integer): Boolean; override;
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); override;
    procedure ContextMenu(const APoint: TPoint; APart: Integer); override;
    procedure Paint; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Setzt den Inhalt der Leiste; gleicher Inhalt zeichnet nicht neu.</summary>
    procedure SetView(const AView: TAtlasActivityBarView);
    /// <summary>Feld des Teils APart (Eintrag 0 … n-1, cPartMore, cPartServer, cPartSettings); leer, wenn er nicht
    /// zu sehen ist.</summary>
    function PartRect(APart: Integer): TRect;
    /// <summary>Kennungen der Einträge, die nicht in die Leiste passen (Menü „Weitere …“).</summary>
    function OverflowIds: TArray<string>;
    /// <summary>Symbolzeichensatz: Segoe Fluent Icons, sonst Segoe MDL2 Assets.</summary>
    class function IconFont: string; static;
    /// <summary>Breite der Leiste bei APPI.</summary>
    class function BarWidth(APPI: Integer): Integer; static;
    /// <summary>Seite am IDE-Hauptfenster, links oder rechts.</summary>
    property Side: TAtlasActivitySide read FSide write SetSide;
    /// <summary>Aktueller Inhalt der Leiste.</summary>
    property View: TAtlasActivityBarView read FView;
    /// <summary>Klick auf einen Eintrag, mit seiner Kennung.</summary>
    property OnItem: TAtlasActivityIdEvent read FOnItem write FOnItem;
    /// <summary>Rechtsklick auf einen Eintrag: Kennung und Bildschirmpunkt für das Kontextmenü.</summary>
    property OnItemMenu: TAtlasActivityMenuEvent read FOnItemMenu write FOnItemMenu;
    /// <summary>Klick auf „Weitere …“ mit dem Bildschirmpunkt für das Menü.</summary>
    property OnMore: TProc<TPoint> read FOnMore write FOnMore;
    /// <summary>Klick auf das Serversymbol im Fußteil.</summary>
    property OnServer: TProc read FOnServer write FOnServer;
    /// <summary>Klick auf das Zahnrad mit dem Bildschirmpunkt für das Menü.</summary>
    property OnSettings: TProc<TPoint> read FOnSettings write FOnSettings;
  end;

  /// <summary>Aktivitätsleiste, deren Einträge sich ziehen lassen (#3055).</summary>
  TAtlasActivityDragBar = class(TAtlasActivityBar)
  public const
    /// <summary>Dicke des Strichs an der Einfügestelle beim Ziehen.</summary>
    cDropMarkHeight = 2;
  private
    FOnDragMove: TAtlasActivityDragEvent;
    FOnDragDrop: TAtlasActivityDragEvent;
    /// <summary>Eintrag unter der gedrückten Taste ('' ohne), Ort des Drückens, Ziehen läuft, Klick fällt aus.
    /// </summary>
    FDragId: string;
    FDragFrom: TPoint;
    FDragging: Boolean;
    FSkipClick: Boolean;
    /// <summary>Einfügestelle beim Ziehen; -1 ohne.</summary>
    FDropMark: Integer;
    /// <summary>Zeichnet den Einfügestrich an der Einfügestelle DropMark; ohne Einfügestelle nichts.</summary>
    procedure PaintDropMark;
  protected
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Einfügestelle beim Ziehen auf der Höhe AY (Client): vor den wievielten gezeigten Eintrag.</summary>
    function DropIndexAt(AY: Integer): Integer;
    /// <summary>Einfügestelle zeigen (vor Eintrag AIndex, ab ihrer Zahl unter dem letzten); -1 = keine.</summary>
    procedure SetDropMark(AIndex: Integer);
    /// <summary>Maus beim Ziehen eines Eintrags bewegt.</summary>
    property OnDragMove: TAtlasActivityDragEvent read FOnDragMove write FOnDragMove;
    /// <summary>Eintrag beim Ziehen losgelassen.</summary>
    property OnDragDrop: TAtlasActivityDragEvent read FOnDragDrop write FOnDragDrop;
    /// <summary>Einfügestelle beim Ziehen; -1 ohne.</summary>
    property DropMark: Integer read FDropMark;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Forms,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.StatusDot,
  Atlas.Plugin.Status.Signal;

const
  cDefaultPpi = 96;
  cFluentFont = 'Segoe Fluent Icons';
  cMdl2Font = 'Segoe MDL2 Assets';

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

{ TAtlasActivityCell }

class function TAtlasActivityCell.Create(const AId: string; AGlyph: Integer; const AHint: string; AActive: Boolean;
  const ABadge: string): TAtlasActivityCell;
begin
  Result.Id := AId;
  Result.Glyph := AGlyph;
  Result.Hint := AHint;
  Result.Active := AActive;
  Result.Badge := ABadge;
end;

{ TAtlasActivityBarView }

function TAtlasActivityBarView.SameAs(const AOther: TAtlasActivityBarView): Boolean;
var
  mIndex: Integer;
begin
  Result := (Length(Items) = Length(AOther.Items)) and (Footer = AOther.Footer) and
    (ServerState = AOther.ServerState) and (ServerHint = AOther.ServerHint) and
    (SettingsHint = AOther.SettingsHint) and (MoreHint = AOther.MoreHint);
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Items) do
  begin
    if (Items[mIndex].Id <> AOther.Items[mIndex].Id) or (Items[mIndex].Glyph <> AOther.Items[mIndex].Glyph) or
      (Items[mIndex].Hint <> AOther.Items[mIndex].Hint) or (Items[mIndex].Active <> AOther.Items[mIndex].Active) or
      (Items[mIndex].Badge <> AOther.Items[mIndex].Badge) then
    begin
      Exit(False);
    end;
  end;
end;

{ TAtlasActivityBar }

constructor TAtlasActivityBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Höhe vom Elternteil (alLeft/alRight), Breite fest nach DPI; die VCL skaliert sie beim Einhängen.
  FixedHeight := False;
  Width := ScaleValue(cBaseWidth);
  FSide := TAtlasActivitySide.Left;
end;

class function TAtlasActivityBar.IconFont: string;
begin
  if Screen.Fonts.IndexOf(cFluentFont) >= 0 then
  begin
    Result := cFluentFont;
  end
  else
  begin
    Result := cMdl2Font;
  end;
end;

class function TAtlasActivityBar.BarWidth(APPI: Integer): Integer;
begin
  Result := MulDiv(cBaseWidth, APPI, cDefaultPpi);
end;

procedure TAtlasActivityBar.SetSide(AValue: TAtlasActivitySide);
begin
  if FSide = AValue then
  begin
    Exit;
  end;
  FSide := AValue;
  Invalidate;
end;

procedure TAtlasActivityBar.SetView(const AView: TAtlasActivityBarView);
begin
  if FView.SameAs(AView) then
  begin
    Exit;
  end;
  FView := AView;
  FView.Items := Copy(AView.Items);
  if (Hot <> cPartNone) and (Hot < cPartMore) and (Hot > High(FView.Items)) then
  begin
    SetHot(cPartNone);
  end;
  Invalidate;
end;

function TAtlasActivityBar.BottomCount: Integer;
begin
  if FView.Footer then
  begin
    Result := cFooterParts;
  end
  else
  begin
    Result := 0;
  end;
end;

function TAtlasActivityBar.Plan: TAtlasActivitySlotPlan;
begin
  Result := TAtlasActivitySlots.Plan(Length(FView.Items), BottomCount, ClientHeight, Scale(cSlot), Scale(cRim));
end;

function TAtlasActivityBar.OverflowIds: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := Plan.FirstHidden to High(FView.Items) do
  begin
    Result := Result + [FView.Items[mIndex].Id];
  end;
end;

function TAtlasActivityBar.PartRect(APart: Integer): TRect;
var
  mPlan: TAtlasActivitySlotPlan;
begin
  Result := TRect.Empty;
  mPlan := Plan;
  if (APart >= 0) and (APart < Length(mPlan.Tops)) then
  begin
    Result := TAtlasActivitySlots.SlotRect(mPlan.Tops[APart], ClientWidth, Scale(cSlot));
  end
  else if (APart = cPartMore) and (mPlan.OverflowTop >= 0) then
  begin
    Result := TAtlasActivitySlots.SlotRect(mPlan.OverflowTop, ClientWidth, Scale(cSlot));
  end
  else if (APart = cPartServer) and (Length(mPlan.BottomTops) = cFooterParts) then
  begin
    Result := TAtlasActivitySlots.SlotRect(mPlan.BottomTops[0], ClientWidth, Scale(cSlot));
  end
  else if (APart = cPartSettings) and (Length(mPlan.BottomTops) >= 1) then
  begin
    Result := TAtlasActivitySlots.SlotRect(mPlan.BottomTops[High(mPlan.BottomTops)], ClientWidth, Scale(cSlot));
  end;
end;

function TAtlasActivityBar.PartAt(AX, AY: Integer): Integer;
var
  mPart: Integer;
  mPoint: TPoint;
begin
  mPoint := TPoint.Create(AX, AY);
  for mPart := 0 to High(FView.Items) do
  begin
    if PartRect(mPart).Contains(mPoint) then
    begin
      Exit(mPart);
    end;
  end;
  for mPart in TArray<Integer>.Create(cPartMore, cPartServer, cPartSettings) do
  begin
    if PartRect(mPart).Contains(mPoint) then
    begin
      Exit(mPart);
    end;
  end;
  Result := cPartNone;
end;

function TAtlasActivityBar.PartHint(APart: Integer): string;
begin
  case APart of
    cPartMore:
      Result := FView.MoreHint;
    cPartServer:
      Result := FView.ServerHint;
    cPartSettings:
      Result := FView.SettingsHint;
  else
    Result := ItemIdOf(APart);
    if Result <> '' then
    begin
      Result := FView.Items[APart].Hint;
    end;
  end;
end;

function TAtlasActivityBar.PartEnabled(APart: Integer): Boolean;
begin
  Result := APart <> cPartNone;
end;

function TAtlasActivityBar.ItemIdOf(APart: Integer): string;
begin
  Result := '';
  if (APart >= 0) and (APart <= High(FView.Items)) then
  begin
    Result := FView.Items[APart].Id;
  end;
end;

function TAtlasActivityBar.ScreenPointOf(APart: Integer): TPoint;
var
  mRect: TRect;
begin
  mRect := PartRect(APart);
  // Menüs öffnen neben der Leiste, zur Mitte des Fensters hin.
  if FSide = TAtlasActivitySide.Left then
  begin
    Result := ClientToScreen(TPoint.Create(ClientWidth, mRect.Top));
  end
  else
  begin
    Result := ClientToScreen(TPoint.Create(0, mRect.Top));
  end;
end;

procedure TAtlasActivityBar.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  case APart of
    cPartMore:
      if Assigned(FOnMore) then
      begin
        FOnMore(ScreenPointOf(APart));
      end;
    cPartServer:
      if Assigned(FOnServer) then
      begin
        FOnServer();
      end;
    cPartSettings:
      if Assigned(FOnSettings) then
      begin
        FOnSettings(ScreenPointOf(APart));
      end;
  else
    if (ItemIdOf(APart) <> '') and Assigned(FOnItem) then
    begin
      FOnItem(ItemIdOf(APart));
    end;
  end;
end;

procedure TAtlasActivityBar.ContextMenu(const APoint: TPoint; APart: Integer);
begin
  if Assigned(FOnItemMenu) then
  begin
    FOnItemMenu(ItemIdOf(APart), ClientToScreen(APoint));
  end;
end;

procedure TAtlasActivityBar.Resize;
begin
  inherited Resize;
  Invalidate;
end;

procedure TAtlasActivityBar.PaintEdge;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Gutter);
  Canvas.FillRect(ClientRect);
  // Trennlinie zur Innenseite (zum Editor hin).
  Canvas.Pen.Color := ToColor(Colors.Line);
  if FSide = TAtlasActivitySide.Left then
  begin
    Canvas.MoveTo(ClientWidth - 1, 0);
    Canvas.LineTo(ClientWidth - 1, ClientHeight);
  end
  else
  begin
    Canvas.MoveTo(0, 0);
    Canvas.LineTo(0, ClientHeight);
  end;
end;

procedure TAtlasActivityBar.PaintAccent(const ARect: TRect);
var
  mLeft: Integer;
begin
  // Akzentstrich am Außenrand der Leiste.
  if FSide = TAtlasActivitySide.Left then
  begin
    mLeft := 0;
  end
  else
  begin
    mLeft := ClientWidth - Scale(cAccentWidth);
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Accent);
  Canvas.FillRect(TRect.Create(mLeft, ARect.Top + Scale(cAccentInset), mLeft + Scale(cAccentWidth),
    ARect.Bottom - Scale(cAccentInset)));
end;

procedure TAtlasActivityBar.PaintSlot(const ARect: TRect; AGlyph: Integer; AActive, AHot: Boolean);
var
  mText: string;
  mRect: TRect;
begin
  if AHot then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := ToColor(Colors.Selection);
    Canvas.Pen.Color := ToColor(Colors.Selection);
    Canvas.RoundRect(ARect.Left + Scale(cHotInset), ARect.Top + Scale(cHotInset) div 2,
      ARect.Right - Scale(cHotInset), ARect.Bottom - Scale(cHotInset) div 2, Scale(cHotRadius), Scale(cHotRadius));
  end;
  if AActive then
  begin
    PaintAccent(ARect);
  end;
  Canvas.Font.Name := IconFont;
  Canvas.Font.Height := -Scale(cGlyphSize);
  Canvas.Font.Style := [];
  if AActive or AHot then
  begin
    Canvas.Font.Color := ToColor(Colors.Text);
  end
  else
  begin
    Canvas.Font.Color := ToColor(Colors.Muted);
  end;
  Canvas.Brush.Style := bsClear;
  mText := Char(AGlyph);
  mRect := ARect;
  DrawText(Canvas.Handle, PChar(mText), Length(mText), mRect, DT_CENTER or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX);
end;

procedure TAtlasActivityBar.PaintBadge(const ARect: TRect; const AText: string);
var
  mPill: TRect;
  mWidth, mHeight, mRight, mTop: Integer;
  mSignal: TAtlasSignal;
begin
  if AText = '' then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Height := -Scale(cBadgeHeight - cBadgeFontInset);
  mHeight := Scale(cBadgeHeight);
  mWidth := Max(mHeight, Canvas.TextWidth(AText) + Scale(cBadgePadding));
  mRight := Min(ARect.Right - Scale(2), (ARect.Left + ARect.Right) div 2 + Scale(cGlyphSize));
  mTop := ARect.Top + Scale(cRim);
  mPill := TRect.Create(mRight - mWidth, mTop, mRight, mTop + mHeight);
  mSignal := Colors.Signals.Get(TAtlasSignalKind.Info);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(mSignal.Solid);
  Canvas.Pen.Color := ToColor(mSignal.Solid);
  Canvas.RoundRect(mPill.Left, mPill.Top, mPill.Right, mPill.Bottom, mHeight, mHeight);
  Canvas.Font.Color := ToColor(mSignal.OnSolid);
  Canvas.Brush.Style := bsClear;
  DrawText(Canvas.Handle, PChar(AText), -1, mPill, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TAtlasActivityBar.PaintServerDot(const ARect: TRect);
var
  mSize, mLeft, mTop: Integer;
  mSignal: TAtlasSignal;
begin
  // Statuspunkt unten rechts am Serversymbol, wie im Atlas-Feld der Statuszeile.
  mSize := Scale(cDotSize);
  mLeft := (ARect.Left + ARect.Right) div 2 + Scale(cGlyphSize) div 2 - mSize div 2;
  mTop := (ARect.Top + ARect.Bottom) div 2 + Scale(cGlyphSize) div 2 - mSize div 2;
  mSignal := TAtlasStatusSignal.ForState(Colors.Signals, FView.ServerState);
  TAtlasStatusDot.Paint(Canvas, TAtlasStatusDot.InSquare(mLeft, mTop, mSize), mSignal);
end;

procedure TAtlasActivityBar.Paint;
var
  mPlan: TAtlasActivitySlotPlan;
  mIndex: Integer;
  mRect: TRect;
begin
  PaintEdge;
  mPlan := Plan;
  for mIndex := 0 to High(mPlan.Tops) do
  begin
    mRect := PartRect(mIndex);
    PaintSlot(mRect, FView.Items[mIndex].Glyph, FView.Items[mIndex].Active, Hot = mIndex);
    PaintBadge(mRect, FView.Items[mIndex].Badge);
  end;
  if mPlan.OverflowTop >= 0 then
  begin
    PaintSlot(PartRect(cPartMore), cGlyphMore, False, Hot = cPartMore);
  end;
  if Length(mPlan.BottomTops) = cFooterParts then
  begin
    mRect := PartRect(cPartServer);
    PaintSlot(mRect, cGlyphServer, False, Hot = cPartServer);
    PaintServerDot(mRect);
  end;
  if Length(mPlan.BottomTops) >= 1 then
  begin
    PaintSlot(PartRect(cPartSettings), cGlyphSettings, False, Hot = cPartSettings);
  end;
end;

{ TAtlasActivityDragBar }

constructor TAtlasActivityDragBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FDropMark := -1;
end;

procedure TAtlasActivityDragBar.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  // Loslassen nach dem Ziehen ist kein Klick.
  if FSkipClick then
  begin
    Exit;
  end;
  inherited PartClicked(APart, AShift, AX, AY);
end;

procedure TAtlasActivityDragBar.Paint;
begin
  inherited Paint;
  PaintDropMark;
end;

function TAtlasActivityDragBar.DropIndexAt(AY: Integer): Integer;
begin
  Result := TAtlasActivitySlots.DropIndex(Plan.Tops, Scale(cSlot), AY);
end;

procedure TAtlasActivityDragBar.SetDropMark(AIndex: Integer);
begin
  if AIndex < 0 then
  begin
    AIndex := -1;
  end;
  if FDropMark = AIndex then
  begin
    Exit;
  end;
  FDropMark := AIndex;
  Invalidate;
end;

procedure TAtlasActivityDragBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  FDragging := False;
  FDragId := '';
  if Button = mbLeft then
  begin
    FDragId := ItemIdOf(PartAt(X, Y));
    FDragFrom := TPoint.Create(X, Y);
  end;
end;

procedure TAtlasActivityDragBar.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  if (FDragId = '') or not (ssLeft in Shift) then
  begin
    Exit;
  end;
  if not FDragging and ((Abs(X - FDragFrom.X) > Mouse.DragThreshold) or
    (Abs(Y - FDragFrom.Y) > Mouse.DragThreshold)) then
  begin
    FDragging := True;
  end;
  if FDragging then
  begin
    Cursor := crDrag;
    if Assigned(FOnDragMove) then
    begin
      FOnDragMove(FDragId, ClientToScreen(TPoint.Create(X, Y)));
    end;
  end;
end;

procedure TAtlasActivityDragBar.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mId: string;
  mDropped: Boolean;
begin
  mDropped := FDragging and (Button = mbLeft);
  mId := FDragId;
  FSkipClick := mDropped;
  try
    inherited MouseUp(Button, Shift, X, Y);
  finally
    FSkipClick := False;
  end;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  FDragging := False;
  FDragId := '';
  if mDropped then
  begin
    Cursor := crDefault;
    if Assigned(FOnDragDrop) then
    begin
      FOnDragDrop(mId, ClientToScreen(TPoint.Create(X, Y)));
    end;
  end;
end;

procedure TAtlasActivityDragBar.PaintDropMark;
var
  mTops: TArray<Integer>;
  mTop: Integer;
begin
  if FDropMark < 0 then
  begin
    Exit;
  end;
  mTops := Plan.Tops;
  if FDropMark <= High(mTops) then
  begin
    mTop := mTops[FDropMark];
  end
  else if mTops <> nil then
  begin
    mTop := mTops[High(mTops)] + Scale(cSlot);
  end
  else
  begin
    mTop := Scale(cRim);
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Accent);
  Canvas.FillRect(TRect.Create(Scale(cHotInset), mTop - Scale(cDropMarkHeight) div 2, ClientWidth - Scale(cHotInset),
    mTop + Scale(cDropMarkHeight) - Scale(cDropMarkHeight) div 2));
end;

end.
