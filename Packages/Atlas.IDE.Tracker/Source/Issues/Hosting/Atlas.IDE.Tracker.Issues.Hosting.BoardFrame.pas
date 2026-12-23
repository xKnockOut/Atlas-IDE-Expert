/// <summary>Inhalt des andockbaren Fensters „Atlas-Board“, reine VCL ohne Open Tools API.</summary>
/// <remarks>
/// Inhalt des andockbaren Fensters „Atlas-Board“ (#1272), reine VCL ohne Open
/// Tools API (Anordnung: TAtlasBoardLayout, Zeichnen: TAtlasBoardPainter):
///   [Board ▾] [Sprint ▾] [Nur meine|Alle] [Suchen …] [Aktualisieren]
///   (Stand vom … bzw. Fehler, Verschieben …)
///   ▾ Versionen (TAtlasTrackerVersionsPanel, nur mit Versionen im Tracker)
///   OFFEN (3)        IN ARBEIT (2)      ZUR PRÜFUNG (1)    ERLEDIGT (4)
///   ┃ATL-123   ⛔ 3/5 MB
///   ┃Titel in zwei
///   ┃Zeilen …
///   ┃(Star) (Needs review)
/// Karte: Kennung, Titel (zwei Zeilen), Zuständig als Kreis mit Bild bzw.
/// Initialen (#2455, mit issues.avatars aus als Kürzel; der Tooltip darüber
/// nennt den Namen, ein eingetroffenes Bild zeichnet nur neu), Priorität als
/// Farbbalken links, Fortschritt der Checkliste (#1273), Schloss bei offenem
/// „hängt ab von“ (#1279), Rahmen in Akzentfarbe beim aktuellen Issue (#765).
/// Tags stehen als Chips darunter (#3803, issues.tags), sobald eine gezeigte
/// Karte welche hat; Klick auf einen Chip setzt die Suche auf tag:"Name".
/// Schmaler als 360 px: Spalten untereinander als einklappbare Gruppen (Klick
/// auf die Kopfzeile). Hat das Board Swimlanes (TAtlasBoardLanes), steht breit
/// links eine Spalte mit einer Zeile je Wert (z. B. je Zuständigem), die Karten
/// in den Zellen darunter; Klick auf den Namen klappt die Zeile, die eigene
/// Zeile ist links in Akzentfarbe markiert. Ziehen in eine andere Zeile ändert
/// nur die Spalte. Ziehen einer Karte in eine andere Spalte meldet
/// Events.Move; die IDE-Schicht fragt nach, schreibt und ruft danach MoveCard
/// (sofort sichtbar) bzw. RevertMove (springt zurück); Spalten, die der
/// Workflow des Trackers sicher ausschließt (TAtlasBoardTransitions), werden
/// beim Ziehen nicht hervorgehoben. Klick meldet Events.Open,
/// Doppelklick Events.Start, Rechtsklick zeigt das Kontextmenü (Beginnen, Prüfen …,
/// Vorschau, Im Browser öffnen, Kennung kopieren, Mir zuweisen). Mit
/// CanDrag = False (ohne Netz) lässt sich nichts ziehen. Karten, für die im
/// Tracker ein Recht fehlt (#2437, SetLocks), lassen sich nicht ziehen; Tooltip,
/// Mauszeiger und Statuszeile nennen den Grund, das Kontextmenü an den
/// gesperrten Einträgen (kein Zeichen auf der Karte: das Schloss heißt „hängt
/// ab von“). Filter „Nur meine“ und Suche wirken lokal. Netz, Zwischenspeicher und Schreiben liegen in der
/// IDE-Schicht. Die DFM ist leer, weil TCustomFrame.Create für abgeleitete
/// Frames eine Ressource verlangt; aufgebaut wird im Code.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Buttons,
  Vcl.Menus,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout,
  Atlas.IDE.Tracker.Issues.Hosting.BoardTags,
  Atlas.IDE.Tracker.Issues.Hosting.BoardPainter,
  Atlas.IDE.Tracker.Issues.Hosting.VersionsPanel,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.Vcl.Controls.BarCustomizer;

type
  /// <summary>Ereignisse der Zeichenfläche; nil = nichts.</summary>
  TAtlasBoardViewEvents = record
    Open: TAtlasBoardCardEvent;
    Start: TAtlasBoardCardEvent;
    Move: TAtlasBoardMoveEvent;
    /// <summary>Ziehen einer gesperrten Karte versucht; der Grund.</summary>
    Refused: TProc<string>;
    /// <summary>Rechtsklick auf eine Karte; Punkt in Bildschirmkoordinaten.</summary>
    Context: TProc<Integer, TPoint>;
    /// <summary>Klick auf einen Chip: Name des Tags, nach dem gefiltert werden soll.</summary>
    Tag: TProc<string>;
    /// <summary>Beschriftung einer Spalte (Board-Nummer, -1 = ohne Spalte).</summary>
    ColumnName: TFunc<Integer, string>;
  end;

  /// <summary>Letzter Druck mit der linken Maustaste.</summary>
  TAtlasBoardPress = record
    /// <summary>Wo gedrückt wurde.</summary>
    Point: TPoint;
    /// <summary>Die gedrückte Karte ist gesperrt, der Versuch gemeldet.</summary>
    Refused: Boolean;
    /// <summary>Der letzte Klick galt einem Chip: Ein Doppelklick beginnt und öffnet dann nichts, denn nach dem
    /// Filtern kann eine andere Karte unter der Maus liegen.</summary>
    TagClicked: Boolean;
  end;

  /// <summary>Zeichenfläche des Boards: Spalten, Karten, Ziehen.</summary>
  TAtlasBoardView = class(TCustomControl)
  public const
    /// <summary>So weit (Pixel bei 96 dpi) muss die Maus wandern, bis aus einem Klick ein Ziehen wird.</summary>
    cDragDistance = 5;
  private
    FSnapshot: TAtlasBoardSnapshot;
    FVisible: TArray<Integer>;
    FLayout: TAtlasBoardLayout;
    FColors: TAtlasColors;
    FFolds: TAtlasBoardFolds;
    FActiveKey: string;
    FCanDrag: Boolean;
    /// <summary>Gedrückte Karte (-1 = keine) und ihr Ziehen.</summary>
    FDrag: TAtlasBoardPaintDrag;
    FPress: TAtlasBoardPress;
    /// <summary>Sperren je Karte des Stands; kürzer = Rest frei.</summary>
    FLocks: TArray<TAtlasBoardCardLock>;
    FEvents: TAtlasBoardViewEvents;
    FRules: IAtlasBoardRules;
    /// <summary>Höhe einer Textzeile in Bildschirmpixeln für die aktuelle Schrift.</summary>
    function LineHeight: Integer;
    /// <summary>Tag und Hinweis unter APoint; leer, wenn die Karten keine Tags zeigen.</summary>
    function SpotAt(const APoint: TPoint): TAtlasBoardTagSpot;
    /// <summary>Maße der Karten und Spalten für die aktuelle Schrift.</summary>
    function Metrics: TAtlasBoardMetrics;
    /// <summary>Laufendes Ziehen abbrechen.</summary>
    procedure CancelDrag;
    /// <summary>Die Maus ist mit der gedrückten Karte gewandert: Ziehen beginnen bzw. bei einer Sperre den Grund
    /// melden.</summary>
    procedure LiftCard;
    /// <summary>Maus verlässt das Board: gedrückte Karte vergessen, außer beim Ziehen.</summary>
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
    /// <summary>Tooltip: über dem Kreis des Zuständigen dessen Name (#2455, nicht beim Ziehen), sonst der des Tags
    /// bzw. der gesperrten Karte unter der Maus; über allem anderen keiner.</summary>
    procedure CMHintShow(var AMessage: TCMHintShow); message CM_HINTSHOW;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Neu anordnen für die Breite AWidth; setzt Width und Height auf den Inhalt.</summary>
    procedure Relayout(AWidth: Integer);
    /// <summary>Stand ASnapshot mit den sichtbaren Karten AVisible zeigen.</summary>
    procedure SetData(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>);
    /// <summary>Sperre der Karte ACard; frei auch ohne solche Karte.</summary>
    function LockOf(ACard: Integer): TAtlasBoardCardLock;
    /// <summary>Gezeigter Stand des Boards.</summary>
    property Snapshot: TAtlasBoardSnapshot read FSnapshot;
    /// <summary>Anordnung der Spalten und Karten.</summary>
    property Layout: TAtlasBoardLayout read FLayout;
    /// <summary>Eingeklappte Spalten (nur schmal) und Swimlanes; Klick auf Kopfzeile bzw. Namen schaltet um.
    /// </summary>
    property Folds: TAtlasBoardFolds read FFolds;
    /// <summary>Farben.</summary>
    property Colors: TAtlasColors read FColors write FColors;
    /// <summary>Kennung des aktuellen Issues, hervorgehoben.</summary>
    property ActiveKey: string read FActiveKey write FActiveKey;
    /// <summary>Dürfen Karten gezogen werden?</summary>
    property CanDrag: Boolean read FCanDrag write FCanDrag;
    /// <summary>Sperren ohne Recht im Tracker (#2437), je Karte des Stands; nil = alles frei.</summary>
    property Locks: TArray<TAtlasBoardCardLock> read FLocks write FLocks;
    /// <summary>Ereignisse der Ansicht.</summary>
    property Events: TAtlasBoardViewEvents read FEvents write FEvents;
    /// <summary>Regeln für Ziehen und Ablegen; nil = nichts lässt sich verschieben.</summary>
    property Rules: IAtlasBoardRules read FRules write FRules;
  end;

  /// <summary>Steuerelemente des Frames; sie gehören dem Frame.</summary>
  TAtlasBoardFrameParts = record
    Head: TFlowPanel;
    Boards: TComboBox;
    Sprints: TComboBox;
    Mine: TSpeedButton;
    All: TSpeedButton;
    Search: TEdit;
    Refresh: TButton;
    Status: TLabel;
    Versions: TAtlasTrackerVersionsPanel;
    Scroll: TScrollBox;
    View: TAtlasBoardView;
    Empty: TLabel;
    /// <summary>Gezeigter Text der Statuszeile.</summary>
    function StatusText: string;
  end;

  /// <summary>Auswahl von Board und Sprint in der Kopfleiste: Namen aus dem Stand, je Eintrag die ID. Eine Auswahl
  /// gibt es nur bei mehreren Boards bzw. mit Sprints; Füllen meldet keine Wahl.</summary>
  TAtlasBoardChoices = class
  private
    FBoards: TComboBox;
    FSprints: TComboBox;
    FBoardIds: TArray<string>;
    FSprintIds: TArray<string>;
    FFilling: Boolean;
    /// <summary>Leiste anpassen (#3546); zeigt die Auswahlen statt Fill, sobald gesetzt.</summary>
    FBars: TAtlasBarCustomizer;
    /// <summary>Kennung AId des in ABox gewählten Eintrags aus AIds; False beim Füllen oder ohne Wahl.</summary>
    function Chosen(ABox: TComboBox; const AIds: TArray<string>; out AId: string): Boolean;
  public
    /// <summary>Auswahl über die Klapplisten ABoards und ASprints.</summary>
    constructor Create(ABoards, ASprints: TComboBox);
    destructor Destroy; override;
    /// <summary>Klapplisten aus dem Stand füllen (brauchen ein Fenster).</summary>
    procedure Fill(const ASnapshot: TAtlasBoardSnapshot);
    /// <summary>Gewähltes Board; False beim Füllen oder ohne Auswahl.</summary>
    function ChosenBoard(out AId: string): Boolean;
    /// <summary>Kennung AId des gewählten Sprints; False ohne.</summary>
    function ChosenSprint(out AId: string): Boolean;
  end;

  /// <summary>Statuszeile über den Karten: der Text der Steuerung, nach dem Versuch an einer gesperrten Karte (#2437)
  /// deren Grund, solange er gilt.</summary>
  TAtlasBoardStatus = class
  private
    FLabel: TLabel;
    /// <summary>Was unter der Statuszeile steht.</summary>
    FBelow: TControl;
    /// <summary>Text der Steuerung.</summary>
    FText: string;
    /// <summary>Gezeigter Grund einer Sperre; '' = FText ist zu sehen.</summary>
    FReason: string;
    /// <summary>AText im Label; '' blendet es aus.</summary>
    procedure Display(const AText: string);
  public
    /// <summary>Statuszeile im Label ALabel, direkt über ABelow; beide gehören dem Frame.</summary>
    constructor Create(ALabel: TLabel; ABelow: TControl);
    /// <summary>Text der Steuerung; '' = keine Zeile.</summary>
    procedure Show(const AText: string);
    /// <summary>Grund AReason einer Sperre zeigen; False ohne ('' = frei).</summary>
    function Refuse(const AReason: string): Boolean;
    /// <summary>Neue Sperren ALocks: Gilt der gezeigte Grund für keine Karte mehr, kommt der Text der Steuerung
    /// zurück.</summary>
    procedure LocksChanged(const ALocks: TArray<TAtlasBoardCardLock>);
  end;

  TAtlasBoardFrame = class;

  /// <summary>Kontextmenü einer Karte: Beginnen, Prüfen …, Vorschau, Im Browser öffnen, Kennung kopieren, Mir
  /// zuweisen.</summary>
  TAtlasBoardCardMenu = class
  private
    FFrame: TAtlasBoardFrame;
    FMenu: TPopupMenu;
    FCard: Integer;
    /// <summary>Eintrag des Menüs (Tag: TBoardMenu).</summary>
    procedure ItemClick(Sender: TObject);
  public
    /// <summary>Menü zu Karten des Frames AFrame.</summary>
    constructor Create(AFrame: TAtlasBoardFrame);
    /// <summary>Einträge auf die Karte ACard einstellen: gesperrte grau mit Grund (#2437).</summary>
    procedure Prepare(ACard: Integer);
    /// <summary>Menü zur Karte ACard an APoint (Bildschirmkoordinaten).</summary>
    procedure Popup(ACard: Integer; const APoint: TPoint);
    /// <summary>Menü.</summary>
    property Menu: TPopupMenu read FMenu;
  end;

  /// <summary>Gezeigter Stand des Boards, Filter „Nur meine“ und Ereignisse des Frames.</summary>
  TAtlasBoardFrameState = record
    Snapshot: TAtlasBoardSnapshot;
    HasSnapshot: Boolean;
    OnlyMine: Boolean;
    Events: TAtlasBoardFrameEvents;
  end;

  TAtlasBoardFrame = class(TFrame, IAtlasBoardView)
  private
    FParts: TAtlasBoardFrameParts;
    FChoices: TAtlasBoardChoices;
    FCardMenu: TAtlasBoardCardMenu;
    /// <summary>Statuszeile über den Karten.</summary>
    FStatus: TAtlasBoardStatus;
    FBoard: TAtlasBoardFrameState;
    /// <summary>Kopfleiste: Board, Sprint, „Nur meine“/„Alle“, Suche, Aktualisieren.</summary>
    procedure AddHead;
    /// <summary>Statuszeile, Fläche mit Zeichenfläche und Hinweis.</summary>
    procedure AddBody;
    /// <summary>Ereignisse der Zeichenfläche an die des Frames weiterreichen.</summary>
    function ViewEvents: TAtlasBoardViewEvents;
    /// <summary>Board, Sprint oder Suche geändert.</summary>
    procedure ChoiceChange(Sender: TObject);
    /// <summary>„Nur meine“, „Alle“ oder „Aktualisieren“.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Größe geändert: neu anordnen.</summary>
    procedure ScrollResize(Sender: TObject);
    /// <summary>Fenster aus- oder eingeblendet; Verstecken gilt wie Schließen.</summary>
    procedure CMShowingChanged(var AMessage: TMessage); message CM_SHOWINGCHANGED;
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Farben AColors übernehmen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors);
    /// <inheritdoc/>
    procedure SetSnapshot(const ASnapshot: TAtlasBoardSnapshot; const AStatus: string);
    /// <inheritdoc/>
    procedure Rearrange;
    /// <inheritdoc/>
    procedure ShowNotice(const AText: string);
    /// <inheritdoc/>
    procedure SetStatus(const AText: string);
    /// <inheritdoc/>
    procedure SetLoading(AValue: Boolean);
    /// <inheritdoc/>
    function MoveCard(ACard, AColumn: Integer): string;
    /// <inheritdoc/>
    procedure RevertMove(const AKey, AState: string);
    /// <inheritdoc/>
    procedure SetActiveKey(const AKey: string);
    /// <inheritdoc/>
    procedure SetCanDrag(AValue: Boolean);
    /// <inheritdoc/>
    procedure SetLocks(const ALocks: TArray<TAtlasBoardCardLock>);
    /// <inheritdoc/>
    procedure SetOnlyMine(AValue: Boolean);
    /// <inheritdoc/>
    procedure ShowVersions(const ASource: IAtlasTrackerVersionsSource);
    /// <summary>Karten nach Filter und Suche.</summary>
    function VisibleCards: TArray<Integer>;
    /// <inheritdoc/>
    function Card(AIndex: Integer): TAtlasBoardCard;
    /// <inheritdoc/>
    function ColumnCaption(AColumn: Integer): string;
    { IAtlasBoardView }
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasBoardRules);
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasBoardFrameEvents);
    /// <inheritdoc/>
    procedure UseIdeColors(AEnabled: Boolean);
    /// <inheritdoc/>
    function GetSnapshot: TAtlasBoardSnapshot;
    /// <inheritdoc/>
    function GetHasSnapshot: Boolean;
    /// <summary>Ereignisse des Frames.</summary>
    property Events: TAtlasBoardFrameEvents read FBoard.Events;
    /// <summary>Nur eigene Karten?</summary>
    property OnlyMine: Boolean read FBoard.OnlyMine;
    /// <summary>Steuerelemente des Frames.</summary>
    property Parts: TAtlasBoardFrameParts read FParts;
  end;

implementation

uses
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Plugin.Style.Color,
  System.Math,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Clipbrd,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.Helpers;

{$R *.dfm}

type
  /// <summary>Einträge des Kontextmenüs einer Karte (Tag).</summary>
  {$SCOPEDENUMS ON}
  TBoardMenu = (Start, Review, Preview, Browse, Copy, Assign);
  {$SCOPEDENUMS OFF}

const
  /// <summary>Bildschirmpunkte je Zoll, für die die Maße gelten.</summary>
  cDesignPpi = 96;
  /// <summary>Schrifthöhe ohne Fenster: unter cMinLine gilt cDefaultLine.</summary>
  cMinLine = 8;
  cDefaultLine = 15;
  // Hinweis ohne Board bzw. unter einem leeren Board bei 96 dpi.
  cEmptyTop = 40;
  cEmptyGap = 8;
  cEmptyWidth = 300;
  cEmptyMinWidth = 100;
  cEmptyHeight = 60;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

{ TAtlasBoardView }

constructor TAtlasBoardView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque, csDoubleClicks];
  DoubleBuffered := True;
  TabStop := True;
  // Den Text liefert CMHintShow.
  ShowHint := True;
  FColors := TAtlasColors.Light;
  FFolds := TAtlasBoardFolds.Create;
  FDrag.Card := -1;
  FDrag.DropColumn := TAtlasBoardLayout.cNoColumn;
  TAtlasAvatarPainter.Listen(Self,
    procedure
    begin
      Invalidate;
    end);
end;

destructor TAtlasBoardView.Destroy;
begin
  FreeAndNil(FFolds);
  inherited;
end;

procedure TAtlasBoardView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mCard: Integer;
begin
  inherited;
  FPress.TagClicked := FPress.TagClicked and (ssDouble in Shift);
  // CanFocus prüft das Formular nicht: in einem unsichtbaren wirft SetFocus.
  if Showing and CanFocus then
  begin
    SetFocus;
  end;
  mCard := FLayout.CardAt(Point(X, Y));
  if Button = mbRight then
  begin
    if (mCard >= 0) and Assigned(FEvents.Context) then
    begin
      FEvents.Context(mCard, ClientToScreen(Point(X, Y)));
    end;
    Exit;
  end;
  if (Button <> mbLeft) or FPress.TagClicked then
  begin
    Exit;
  end;
  // Das Loslassen kann ausbleiben (Meldung, Wechsel des Programms): Ein alter Versuch verwirft kein neues Ziehen.
  if FPress.Refused then
  begin
    CancelDrag;
  end;
  FDrag.Card := mCard;
  FDrag.Dragging := False;
  FPress.Point := Point(X, Y);
  // Schmal: Klick auf die Kopfzeile klappt die Gruppe; breit: Klick auf den Namen die Swimlane.
  if (mCard < 0) and FLayout.Narrow and (FLayout.HeaderAt(Point(X, Y)) <> TAtlasBoardLayout.cNoColumn) then
  begin
    FFolds.ToggleColumn(FLayout.HeaderAt(Point(X, Y)));
    Relayout(Width);
  end
  else if (mCard < 0) and (FLayout.LaneAt(Point(X, Y)) >= 0) then
  begin
    FFolds.ToggleLane(TAtlasBoardLayout.LaneKey(FLayout.Lanes[FLayout.LaneAt(Point(X, Y))]));
    Relayout(Width);
  end;
end;

function TAtlasBoardView.LockOf(ACard: Integer): TAtlasBoardCardLock;
begin
  Result := Default(TAtlasBoardCardLock);
  if (ACard >= 0) and (ACard <= High(FLocks)) then
  begin
    Result := FLocks[ACard];
  end;
end;

procedure TAtlasBoardView.LiftCard;
var
  mReason: string;
begin
  mReason := LockOf(FDrag.Card).Move;
  if mReason = '' then
  begin
    FDrag.Dragging := True;
    MouseCapture := True;
  end
  else if not FPress.Refused then
  begin
    FPress.Refused := True;
    // Beim Drücken gefangen (csCaptureMouse): Solange wechselt Windows den Mauszeiger nicht.
    MouseCapture := False;
    Cursor := crNoDrop;
    if Assigned(FEvents.Refused) then
    begin
      FEvents.Refused(mReason);
    end;
  end;
end;

procedure TAtlasBoardView.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mDistance: Integer;
begin
  inherited;
  if not (ssLeft in Shift) then
  begin
    SpotAt(Point(X, Y)).ShowOn(Self);
  end;
  if (FDrag.Card < 0) or not (ssLeft in Shift) then
  begin
    Exit;
  end;
  mDistance := MulDiv(cDragDistance, CurrentPPI, cDesignPpi);
  if not FDrag.Dragging and FCanDrag and
    ((Abs(X - FPress.Point.X) > mDistance) or (Abs(Y - FPress.Point.Y) > mDistance)) then
  begin
    LiftCard;
  end;
  if FDrag.Dragging then
  begin
    FDrag.Offset := Point(X - FPress.Point.X, Y - FPress.Point.Y);
    FDrag.DropColumn := FLayout.ColumnAt(Point(X, Y));
    // Spalten, die der Workflow des Trackers sicher nicht zulässt, nehmen nichts an (Grund beim Loslassen).
    FDrag.DropAllowed := (FRules <> nil) and FRules.Allowed(FSnapshot, FDrag.Card, FDrag.DropColumn);
    if FDrag.DropAllowed then
    begin
      Cursor := crDrag;
    end
    else
    begin
      Cursor := crNoDrop;
    end;
    Invalidate;
  end;
end;

/// <summary>Klick auf die Karte ACard an AEvents melden. APressed und AReleased sind die Tags unter der Maus beim
/// Drücken und Loslassen ('' neben den Chips): dasselbe filtert, keines öffnet, verschiedene tun nichts.</summary>
procedure FireClick(const AEvents: TAtlasBoardViewEvents; ACard: Integer; const APressed, AReleased: string);
begin
  if APressed <> AReleased then
  begin
    Exit;
  end;
  if (APressed <> '') and Assigned(AEvents.Tag) then
  begin
    AEvents.Tag(APressed);
  end
  else if (APressed = '') and Assigned(AEvents.Open) then
  begin
    AEvents.Open(ACard);
  end;
end;

procedure TAtlasBoardView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mCard, mColumn: Integer;
  mDragging: Boolean;
  mRefused: Boolean;
  mPressed, mReleased: string;
begin
  inherited;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  mCard := FDrag.Card;
  mDragging := FDrag.Dragging;
  mRefused := FPress.Refused;
  mColumn := FLayout.ColumnAt(Point(X, Y));
  CancelDrag;
  // Nach dem Versuch an einer gesperrten Karte ist das Loslassen kein Klick.
  if (mCard < 0) or mRefused then
  begin
    Exit;
  end;
  if mDragging then
  begin
    if (FRules <> nil) and FRules.CanMove(FSnapshot, mCard, mColumn) and Assigned(FEvents.Move) then
    begin
      FEvents.Move(mCard, mColumn);
    end;
  end
  else if FLayout.CardAt(Point(X, Y)) = mCard then
  begin
    mPressed := SpotAt(FPress.Point).Name;
    mReleased := SpotAt(Point(X, Y)).Name;
    FPress.TagClicked := (mPressed <> '') or (mReleased <> '');
    FireClick(FEvents, mCard, mPressed, mReleased);
  end;
end;

procedure TAtlasBoardView.DblClick;
var
  mCard: Integer;
begin
  inherited;
  mCard := FLayout.CardAt(ScreenToClient(Mouse.CursorPos));
  if (mCard >= 0) and not FPress.TagClicked and Assigned(FEvents.Start) then
  begin
    FEvents.Start(mCard);
  end;
end;

procedure TAtlasBoardView.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if (Key = VK_ESCAPE) and FDrag.Dragging then
  begin
    Key := 0;
    CancelDrag;
  end;
end;

function TAtlasBoardView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result or not (Parent is TScrollBox) then
  begin
    Exit;
  end;
  // Das Rad blättert die umgebende Fläche, mit Umschalt waagerecht.
  if ssShift in Shift then
  begin
    TScrollBox(Parent).HorzScrollBar.Position := TScrollBox(Parent).HorzScrollBar.Position - WheelDelta div 2;
  end
  else
  begin
    TScrollBox(Parent).VertScrollBar.Position := TScrollBox(Parent).VertScrollBar.Position - WheelDelta div 2;
  end;
  Result := True;
end;

function TAtlasBoardView.SpotAt(const APoint: TPoint): TAtlasBoardTagSpot;
begin
  Result := Default(TAtlasBoardTagSpot);
  if (FLayout.TagRow > 0) and HandleAllocated then
  begin
    Canvas.Font := Font;
    Result := TAtlasBoardTagSpot.At(Canvas, FSnapshot, FLayout, APoint, CurrentPPI);
  end;
end;

function TAtlasBoardView.LineHeight: Integer;
begin
  Result := Abs(Font.Height);
  if HandleAllocated then
  begin
    Canvas.Font := Font;
    Result := Canvas.TextHeight('Ag');
  end
  else if Result < cMinLine then
  begin
    Result := cDefaultLine;
  end;
end;

function TAtlasBoardView.Metrics: TAtlasBoardMetrics;
var
  mLine, mTagRow: Integer;
begin
  mLine := LineHeight;
  mTagRow := TAtlasBoardTagRow.ShownHeight(FSnapshot, FVisible, mLine, CurrentPPI);
  // Beide Höhen sind schon in Bildschirmpixeln; Breiten und Abstände skalieren mit der Schrift.
  Result := TAtlasBoardMetrics.Create(mLine, mTagRow).Scaled(CurrentPPI, cDesignPpi);
end;

procedure TAtlasBoardView.Paint;
var
  mInput: TAtlasBoardPaintInput;
  mPainter: TAtlasBoardPainter;
begin
  Canvas.Font := Font;
  mInput := Default(TAtlasBoardPaintInput);
  mInput.Snapshot := FSnapshot;
  mInput.Layout := FLayout;
  mInput.Colors := FColors;
  mInput.ActiveKey := FActiveKey;
  mInput.Folds := FFolds;
  mInput.ColumnName := FEvents.ColumnName;
  mInput.Drag := FDrag;
  mInput.PixelsPerInch := CurrentPPI;
  mInput.Gap := Metrics.Gap;
  mPainter := TAtlasBoardPainter.Create(Canvas, mInput);
  try
    mPainter.Paint(ClientRect);
  finally
    mPainter.Free;
  end;
end;

procedure TAtlasBoardView.CancelDrag;
begin
  if FDrag.Dragging then
  begin
    MouseCapture := False;
  end;
  FDrag := Default(TAtlasBoardPaintDrag);
  FDrag.Card := -1;
  FDrag.DropColumn := TAtlasBoardLayout.cNoColumn;
  FPress.Refused := False;
  Cursor := crDefault;
  Invalidate;
end;

procedure TAtlasBoardView.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  if FPress.Refused then
  begin
    CancelDrag;
  end
  else if not FDrag.Dragging then
  begin
    FDrag.Card := -1;
  end;
end;

/// <summary>Teil der Karte ABounds um APoint ohne den Kreis APerson: Darüber zählt ein anderer Hinweis.</summary>
function WithoutPerson(const ABounds, APerson: TRect; const APoint: TPoint): TRect;
begin
  Result := ABounds;
  if not APerson.IsEmpty then
  begin
    if APoint.X < APerson.Left then
    begin
      Result.Right := APerson.Left;
    end
    else if APoint.Y >= APerson.Bottom then
    begin
      Result.Top := APerson.Bottom;
    end;
  end;
end;

/// <summary>Tooltip über einer Karte: auf einem Chip der des Tags ASpot, sonst der Grund AReason ihrer Sperre und
/// darunter ihre Tags, wenn nicht alle zu sehen sind; '' ohne beides.</summary>
function CardHint(const ASpot: TAtlasBoardTagSpot; const AReason: string): string;
begin
  Result := ASpot.Hint;
  if (ASpot.Name = '') and (AReason <> '') then
  begin
    Result := AReason;
    if ASpot.Hint <> '' then
    begin
      Result := AReason + sLineBreak + ASpot.Hint;
    end;
  end;
end;

procedure TAtlasBoardView.CMHintShow(var AMessage: TCMHintShow);
var
  mPlace: TAtlasBoardPlace;
  mPoint: TPoint;
  mArea: TRect;
  mText: string;
begin
  mPoint := AMessage.HintInfo.CursorPos;
  mText := '';
  mArea := TRect.Empty;
  if not FDrag.Dragging then
  begin
    mText := TAtlasBoardPainter.PersonHint(FSnapshot, FLayout, mPoint, LineHeight, mArea);
  end;
  if (mText = '') and FLayout.PlaceOf(FLayout.CardAt(mPoint), mPlace) then
  begin
    mText := CardHint(SpotAt(mPoint), LockOf(mPlace.Card).Move);
    mArea := WithoutPerson(mPlace.Bounds, mArea, mPoint);
  end;
  if mText = '' then
  begin
    // Kein Hinweis: Als gezeigter gälte er für die ganze Fläche, und die nächste Karte bliebe stumm.
    AMessage.Result := 1;
    Exit;
  end;
  // Zwischen Chip und Karte wechselt MouseMove den Hinweis (TAtlasBoardTagSpot.ShowOn).
  AMessage.HintInfo.HintStr := mText;
  AMessage.HintInfo.CursorRect := mArea;
  AMessage.Result := 0;
end;

procedure TAtlasBoardView.Relayout(AWidth: Integer);
var
  mLeft, mTop: Integer;
begin
  FLayout := TAtlasBoardLayout.Build(FSnapshot, FVisible, AWidth, FFolds.Columns, FFolds.Lanes, Metrics);
  // Die Lage in einer Scrollbox zählt ab dem sichtbaren Bereich.
  mLeft := 0;
  mTop := 0;
  if Parent is TScrollBox then
  begin
    mLeft := -TScrollBox(Parent).HorzScrollBar.Position;
    mTop := -TScrollBox(Parent).VertScrollBar.Position;
  end;
  SetBounds(mLeft, mTop, FLayout.Width, Max(FLayout.Height, 1));
  Invalidate;
end;

procedure TAtlasBoardView.SetData(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>);
begin
  CancelDrag;
  FSnapshot := ASnapshot;
  FVisible := AVisible;
end;

{ TAtlasBoardFrameParts }

function TAtlasBoardFrameParts.StatusText: string;
begin
  Result := TAtlasControls.ShownCaption(Status);
end;

{ TAtlasBoardChoices }

/// <summary>Namen ANames in ABox; gewählt ist der Eintrag, dessen ID in AIds ASelected ist.</summary>
procedure FillBox(ABox: TComboBox; const ANames, AIds: TArray<string>; const ASelected: string);
var
  mIndex: Integer;
begin
  ABox.Items.BeginUpdate;
  try
    ABox.Items.Clear;
    for mIndex := 0 to High(ANames) do
    begin
      ABox.Items.Add(ANames[mIndex]);
      if SameText(AIds[mIndex], ASelected) then
      begin
        ABox.ItemIndex := mIndex;
      end;
    end;
  finally
    ABox.Items.EndUpdate;
  end;
end;

/// <summary>Namen und IDs der Boards ABoards.</summary>
procedure BoardLists(const ABoards: TArray<TAtlasBoardRef>; out ANames, AIds: TArray<string>);
var
  mBoard: TAtlasBoardRef;
begin
  ANames := nil;
  AIds := nil;
  for mBoard in ABoards do
  begin
    ANames := ANames + [mBoard.Name];
    AIds := AIds + [mBoard.Id];
  end;
end;

/// <summary>Namen und IDs der Sprints ASprints.</summary>
procedure SprintLists(const ASprints: TArray<TAtlasBoardSprint>; out ANames, AIds: TArray<string>);
var
  mSprint: TAtlasBoardSprint;
begin
  ANames := nil;
  AIds := nil;
  for mSprint in ASprints do
  begin
    ANames := ANames + [mSprint.Name];
    AIds := AIds + [mSprint.Id];
  end;
end;

constructor TAtlasBoardChoices.Create(ABoards, ASprints: TComboBox);
begin
  inherited Create;
  FBoards := ABoards;
  FSprints := ASprints;
end;

destructor TAtlasBoardChoices.Destroy;
begin
  FBoardIds := nil;
  FSprintIds := nil;
  inherited;
end;

procedure TAtlasBoardChoices.Fill(const ASnapshot: TAtlasBoardSnapshot);
var
  mNames: TArray<string>;
begin
  FFilling := True;
  try
    BoardLists(ASnapshot.Boards, mNames, FBoardIds);
    FillBox(FBoards, mNames, FBoardIds, ASnapshot.Board.Id);
    // Eine Auswahl nur, wenn es mehrere Boards gibt.
    FBoards.Visible := Length(FBoardIds) > 1;
    SprintLists(ASnapshot.Sprints, mNames, FSprintIds);
    FillBox(FSprints, mNames, FSprintIds, ASnapshot.Sprint.Id);
    if (FSprints.ItemIndex < 0) and (ASnapshot.Sprint.Name <> '') then
    begin
      FSprints.Items.Add(ASnapshot.Sprint.Name);
      FSprintIds := FSprintIds + [ASnapshot.Sprint.Id];
      FSprints.ItemIndex := FSprints.Items.Count - 1;
    end;
    FSprints.Visible := FSprints.Items.Count > 0;
    if Assigned(FBars) then
    begin
      // Ausgeblendete Auswahlen (Leiste anpassen) bleiben verborgen.
      FBars.Apply;
    end;
  finally
    FFilling := False;
  end;
end;

function TAtlasBoardChoices.Chosen(ABox: TComboBox; const AIds: TArray<string>; out AId: string): Boolean;
begin
  AId := '';
  Result := not FFilling and (ABox.ItemIndex >= 0) and (ABox.ItemIndex <= High(AIds));
  if Result then
  begin
    AId := AIds[ABox.ItemIndex];
  end;
end;

function TAtlasBoardChoices.ChosenBoard(out AId: string): Boolean;
begin
  Result := Chosen(FBoards, FBoardIds, AId);
end;

function TAtlasBoardChoices.ChosenSprint(out AId: string): Boolean;
begin
  Result := Chosen(FSprints, FSprintIds, AId);
end;

{ TAtlasBoardStatus }

constructor TAtlasBoardStatus.Create(ALabel: TLabel; ABelow: TControl);
begin
  inherited Create;
  FLabel := ALabel;
  FBelow := ABelow;
end;

procedure TAtlasBoardStatus.Display(const AText: string);
begin
  FLabel.Caption := AText;
  if (AText <> '') and not FLabel.Visible then
  begin
    // Knapp über FBelow, sonst käme die Statuszeile darunter zu stehen.
    FLabel.Top := FBelow.Top - 1;
  end;
  FLabel.Visible := AText <> '';
end;

procedure TAtlasBoardStatus.Show(const AText: string);
begin
  FText := AText;
  FReason := '';
  Display(AText);
end;

function TAtlasBoardStatus.Refuse(const AReason: string): Boolean;
begin
  Result := AReason <> '';
  if Result then
  begin
    FReason := AReason;
    Display(AReason);
  end;
end;

procedure TAtlasBoardStatus.LocksChanged(const ALocks: TArray<TAtlasBoardCardLock>);
var
  mLock: TAtlasBoardCardLock;
begin
  if FReason = '' then
  begin
    Exit;
  end;
  for mLock in ALocks do
  begin
    if (mLock.Change = FReason) or (mLock.Start = FReason) or (mLock.Review = FReason) then
    begin
      Exit;
    end;
  end;
  Show(FText);
end;

{ TAtlasBoardCardMenu }

/// <summary>Beschriftung des Eintrags ACommand ohne Sperre.</summary>
function MenuText(ACommand: TBoardMenu): string;
begin
  case ACommand of
    TBoardMenu.Start:
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuStart);
    TBoardMenu.Review:
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewCommand);
    TBoardMenu.Preview:
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuPreview);
    TBoardMenu.Browse:
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuBrowse);
    TBoardMenu.Copy:
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuCopy);
  else
    Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardMenuAssign);
  end;
end;

/// <summary>Grund aus ALock, der den Eintrag ACommand sperrt; '' = frei.</summary>
function MenuLock(ACommand: TBoardMenu; const ALock: TAtlasBoardCardLock): string;
begin
  case ACommand of
    TBoardMenu.Start:
      Result := ALock.Start;
    TBoardMenu.Review:
      Result := ALock.Review;
    TBoardMenu.Assign:
      Result := ALock.Change;
  else
    Result := '';
  end;
end;

constructor TAtlasBoardCardMenu.Create(AFrame: TAtlasBoardFrame);
var
  mCommand: TBoardMenu;
  mItem: TMenuItem;
begin
  inherited Create;
  FFrame := AFrame;
  FCard := -1;
  // Das Menü gehört dem Frame.
  FMenu := TPopupMenu.Create(AFrame);
  for mCommand := Low(TBoardMenu) to High(TBoardMenu) do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := MenuText(mCommand);
    mItem.Tag := Ord(mCommand);
    mItem.OnClick := ItemClick;
    mItem.Default := mCommand = TBoardMenu.Start;
    FMenu.Items.Add(mItem);
  end;
end;

procedure TAtlasBoardCardMenu.Prepare(ACard: Integer);
var
  mCommand: TBoardMenu;
  mLock: TAtlasBoardCardLock;
  mReason: string;
begin
  FCard := ACard;
  mLock := FFrame.Parts.View.LockOf(ACard);
  for mCommand := Low(TBoardMenu) to High(TBoardMenu) do
  begin
    mReason := MenuLock(mCommand, mLock);
    FMenu.Items[Ord(mCommand)].Caption := TAtlasControlLocks.MenuCaption(MenuText(mCommand), mReason);
    FMenu.Items[Ord(mCommand)].Enabled := mReason = '';
  end;
end;

procedure TAtlasBoardCardMenu.Popup(ACard: Integer; const APoint: TPoint);
begin
  Prepare(ACard);
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure FireCard(const AEvent: TAtlasBoardCardEvent; ACard: Integer);
begin
  if Assigned(AEvent) then
  begin
    AEvent(ACard);
  end;
end;

procedure TAtlasBoardCardMenu.ItemClick(Sender: TObject);
var
  mEvents: TAtlasBoardFrameEvents;
begin
  mEvents := FFrame.FBoard.Events;
  case TBoardMenu(TMenuItem(Sender).Tag) of
    TBoardMenu.Start:
      FireCard(mEvents.Start, FCard);
    TBoardMenu.Review:
      FireCard(mEvents.Review, FCard);
    TBoardMenu.Preview:
      FireCard(mEvents.Open, FCard);
    TBoardMenu.Browse:
      FireCard(mEvents.Browse, FCard);
    TBoardMenu.Copy:
      begin
        if (FCard >= 0) and (FCard <= High(FFrame.FBoard.Snapshot.Cards)) then
        begin
          Clipboard.AsText := FFrame.Card(FCard).Key;
        end;
      end;
    TBoardMenu.Assign:
      FireCard(mEvents.Assign, FCard);
  end;
end;

{ TAtlasBoardFrame }

/// <summary>Auswahl in der Kopfleiste; AWidth in logischen Pixeln (96 dpi).</summary>
function AddCombo(AOwner: TComponent; AParent: TWinControl; AWidth: Integer; const AHint: string;
  AChange: TNotifyEvent): TComboBox;
begin
  Result := TComboBox.Create(AOwner);
  Result.Parent := AParent;
  Result.Style := csDropDownList;
  Result.Width := Result.ScaleValue(AWidth);
  Result.Hint := AHint;
  Result.ShowHint := True;
  Result.AlignWithMargins := True;
  Result.OnChange := AChange;
end;

/// <summary>Schalter in der Kopfleiste; AWidth und AHeight in logischen Pixeln (96 dpi).</summary>
function AddToggle(AOwner: TComponent; AParent: TWinControl; AWidth, AHeight: Integer; const ACaption: string;
  AClick: TNotifyEvent): TSpeedButton;
begin
  Result := TSpeedButton.Create(AOwner);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.GroupIndex := 1;
  Result.Flat := True;
  Result.Width := Result.ScaleValue(AWidth);
  Result.Height := Result.ScaleValue(AHeight);
  Result.AlignWithMargins := True;
  Result.OnClick := AClick;
end;

procedure TAtlasBoardFrame.AddHead;
const
  // Breiten der Auswahlen und Schalter in der Kopfleiste.
  cBoardsWidth = 150;
  cSprintsWidth = 130;
  cMineWidth = 80;
  cAllWidth = 50;
  cToggleHeight = 23;
  cSearchWidth = 150;
  cRefreshWidth = 90;
  cHeadMargin = 4;
var
  mSearchBar: TAtlasFilterBar;
begin
  FParts.Head := TFlowPanel.Create(Self);
  FParts.Head.Parent := Self;
  FParts.Head.Align := alTop;
  FParts.Head.AutoSize := True;
  FParts.Head.BevelOuter := bvNone;
  FParts.Head.AlignWithMargins := True;
  FParts.Head.Margins.SetBounds(cHeadMargin, cHeadMargin, cHeadMargin, 0);
  FParts.Boards := AddCombo(Self, FParts.Head, cBoardsWidth,
    TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardBoardHint), ChoiceChange);
  FParts.Sprints := AddCombo(Self, FParts.Head, cSprintsWidth,
    TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardSprintHint), ChoiceChange);
  FParts.Mine := AddToggle(Self, FParts.Head, cMineWidth, cToggleHeight,
    TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardOnlyMine), ButtonClick);
  FParts.Mine.Down := True;
  FParts.All := AddToggle(Self, FParts.Head, cAllWidth, cToggleHeight,
    TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardAll), ButtonClick);
  mSearchBar := TAtlasFilterBar.Create(Self);
  mSearchBar.Parent := FParts.Head;
  mSearchBar.FitToEdit;
  mSearchBar.Width := ScaleValue(cSearchWidth);
  mSearchBar.Delay := 0;
  mSearchBar.OnFilter := ChoiceChange;
  FParts.Search := mSearchBar.Edit;
  FParts.Search.TextHint := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardSearchHint);
  FParts.Refresh := TButton.Create(Self);
  FParts.Refresh.Parent := FParts.Head;
  FParts.Refresh.Caption := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardRefresh);
  FParts.Refresh.Width := ScaleValue(cRefreshWidth);
  FParts.Refresh.AlignWithMargins := True;
  FParts.Refresh.OnClick := ButtonClick;
end;

function TAtlasBoardFrame.ViewEvents: TAtlasBoardViewEvents;
var
  mFrame: TAtlasBoardFrame;
begin
  mFrame := Self;
  Result := Default(TAtlasBoardViewEvents);
  Result.ColumnName :=
    function(AColumn: Integer): string
    begin
      Result := mFrame.ColumnCaption(AColumn);
    end;
  Result.Open :=
    procedure(ACard: Integer)
    begin
      FireCard(mFrame.FBoard.Events.Open, ACard);
    end;
  Result.Start :=
    procedure(ACard: Integer)
    begin
      if not mFrame.FStatus.Refuse(mFrame.FParts.View.LockOf(ACard).Start) then
      begin
        FireCard(mFrame.FBoard.Events.Start, ACard);
      end;
    end;
  Result.Refused :=
    procedure(AReason: string)
    begin
      mFrame.FStatus.Refuse(AReason);
    end;
  Result.Move :=
    procedure(ACard, AColumn: Integer)
    begin
      if Assigned(mFrame.FBoard.Events.Move) then
      begin
        mFrame.FBoard.Events.Move(ACard, AColumn);
      end;
    end;
  Result.Context :=
    procedure(ACard: Integer; APoint: TPoint)
    begin
      mFrame.FCardMenu.Popup(ACard, APoint);
    end;
  Result.Tag :=
    procedure(AName: string)
    begin
      TAtlasBoardTagFilter.Apply(mFrame.FParts.Search, mFrame.FChoices.FBars, AName);
    end;
end;

procedure TAtlasBoardFrame.AddBody;
const
  cStatusMargin = 8;
begin
  FParts.Status := TAtlasWrapLabel.Create(Self);
  FParts.Status.Parent := Self;
  FParts.Status.Align := alTop;
  FParts.Status.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FParts.Status, cStatusMargin, 2, cStatusMargin, 2);
  FParts.Status.Visible := False;
  FParts.Status.Top := FParts.Head.Top + FParts.Head.Height + 1;
  FParts.Versions := TAtlasTrackerVersionsPanel.Create(Self);
  FParts.Versions.Visible := False;
  FParts.Versions.Top := FParts.Status.Top + FParts.Status.Height + 1;
  FParts.Versions.Align := alTop;
  FParts.Versions.Parent := Self;
  FParts.Scroll := TScrollBox.Create(Self);
  FParts.Scroll.Parent := Self;
  FParts.Scroll.Align := alClient;
  FParts.Scroll.BorderStyle := bsNone;
  FParts.Scroll.HorzScrollBar.Tracking := True;
  FParts.Scroll.VertScrollBar.Tracking := True;
  FParts.Scroll.OnResize := ScrollResize;
  FParts.View := TAtlasBoardView.Create(Self);
  FParts.View.Parent := FParts.Scroll;
  FParts.View.Events := ViewEvents;
  FParts.Empty := TAtlasWrapLabel.Create(Self);
  FParts.Empty.Parent := FParts.Scroll;
  FParts.Empty.AutoSize := False;
  FParts.Empty.Alignment := taCenter;
  FParts.Empty.SetBounds(0, ScaleValue(cEmptyTop), ScaleValue(cEmptyWidth), ScaleValue(cEmptyHeight));
  FParts.Empty.Visible := False;
end;

/// <summary>Leiste anpassen (#3546): Kopfleiste und Versionen; „Nur meine“ ausgeblendet zeigt alle Karten.</summary>
procedure CustomizeBoardBar(AFrame: TFrame; const AParts: TAtlasBoardFrameParts; AChoices: TAtlasBoardChoices;
  const AButtonClick: TNotifyEvent);
var
  mBars: TAtlasBarCustomizer;
  mAll: TSpeedButton;
  mSearch: TEdit;
  mClick: TNotifyEvent;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'tracker.board');
  mAll := AParts.All;
  mSearch := AParts.Search;
  mClick := AButtonClick;
  mBars.Add('board', AParts.Boards.Hint, [AParts.Boards]);
  mBars.SetAvailable('board',
    function: Boolean
    begin
      Result := Length(AChoices.FBoardIds) > 1;
    end);
  mBars.Add('sprint', AParts.Sprints.Hint, [AParts.Sprints]);
  mBars.SetAvailable('sprint',
    function: Boolean
    begin
      Result := Length(AChoices.FSprintIds) > 0;
    end);
  mBars.Add('onlyMine', AParts.Mine.Caption, [AParts.Mine, AParts.All]);
  mBars.SetOnHide('onlyMine',
    procedure
    begin
      mAll.Down := True;
      mClick(mAll);
    end);
  mBars.Add(TAtlasBoardTagFilter.cSearchItem, TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField),
    [AParts.Search.Parent]);
  mBars.SetOnHide(TAtlasBoardTagFilter.cSearchItem,
    procedure
    begin
      mSearch.Text := '';
    end);
  mBars.EndGroup;
  mBars.AddControl('refresh', AParts.Refresh);
  AParts.Versions.JoinBars(mBars);
  mBars.AddBars([AParts.Head]);
  mBars.AttachMenu(AParts.Scroll);
  mBars.AttachMenu(AParts.Empty);
  mBars.Load;
  AChoices.FBars := mBars;
end;

constructor TAtlasBoardFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBoard.OnlyMine := True;
  AddHead;
  AddBody;
  FStatus := TAtlasBoardStatus.Create(FParts.Status, FParts.Versions);
  FChoices := TAtlasBoardChoices.Create(FParts.Boards, FParts.Sprints);
  FCardMenu := TAtlasBoardCardMenu.Create(Self);
  CustomizeBoardBar(Self, FParts, FChoices, ButtonClick);
end;

destructor TAtlasBoardFrame.Destroy;
begin
  if Assigned(FBoard.Events.Hidden) then
  begin
    FBoard.Events.Hidden();
  end;
  FBoard.Events := Default(TAtlasBoardFrameEvents);
  FreeAndNil(FCardMenu);
  FreeAndNil(FChoices);
  FreeAndNil(FStatus);
  inherited;
end;

procedure TAtlasBoardFrame.ButtonClick(Sender: TObject);
begin
  if Sender = FParts.Refresh then
  begin
    if Assigned(FBoard.Events.Refresh) then
    begin
      FBoard.Events.Refresh();
    end;
  end
  else if FParts.Mine.Down <> FBoard.OnlyMine then
  begin
    SetOnlyMine(FParts.Mine.Down);
    if Assigned(FBoard.Events.OnlyMine) then
    begin
      FBoard.Events.OnlyMine(FBoard.OnlyMine);
    end;
  end;
end;

procedure TAtlasBoardFrame.CreateWnd;
begin
  inherited CreateWnd;
  // Hier und nicht erst beim Erscheinen: Danach legte die VCL dem Abschnitt kein Fenster mehr an.
  FParts.Versions.Arrange;
end;

procedure TAtlasBoardFrame.Resize;
begin
  inherited Resize;
  // Erst nach dem Ausrichten: Dann steht die neue Breite fest, und die VCL übernimmt die Höhe.
  if FParts.Versions <> nil then
  begin
    FParts.Versions.FitTo(Height);
  end;
end;

procedure TAtlasBoardFrame.CMShowingChanged(var AMessage: TMessage);
begin
  inherited;
  FParts.Versions.ParentShowing;
  // Das X versteckt die Form samt Frame: wie Schließen.
  if not Showing and Assigned(FBoard.Events.Hidden) then
  begin
    FBoard.Events.Hidden();
  end;
end;

procedure TAtlasBoardFrame.ShowVersions(const ASource: IAtlasTrackerVersionsSource);
begin
  FParts.Versions.Source := ASource;
  FParts.Versions.Arrange;
end;

procedure TAtlasBoardFrame.SetRules(const ARules: IAtlasBoardRules);
begin
  FParts.View.Rules := ARules;
end;

procedure TAtlasBoardFrame.SetEvents(const AEvents: TAtlasBoardFrameEvents);
begin
  FBoard.Events := AEvents;
end;

procedure TAtlasBoardFrame.UseIdeColors(AEnabled: Boolean);
begin
  // In der IDE liefert der Stil des Frames die Fensterfarben ihres Themas.
  ApplyColors(TAtlasUiTheme.WindowColorsIf(Self, AEnabled));
end;

function TAtlasBoardFrame.GetSnapshot: TAtlasBoardSnapshot;
begin
  Result := FBoard.Snapshot;
end;

function TAtlasBoardFrame.GetHasSnapshot: Boolean;
begin
  Result := FBoard.HasSnapshot;
end;

/// <summary>Alle Karten von ASnapshot, solange die Regeln fehlen (vor SetRules).</summary>
function AllCards(const ASnapshot: TAtlasBoardSnapshot): TArray<Integer>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ASnapshot.Cards));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := mIndex;
  end;
end;

procedure TAtlasBoardFrame.ApplyColors(const AColors: TAtlasColors);
begin
  FParts.View.Colors := AColors;
  FParts.Scroll.Color := ToColor(AColors.Surface);
  FParts.Scroll.ParentBackground := False;
  FParts.Empty.Font.Color := ToColor(AColors.Muted);
  FParts.Status.Font.Color := ToColor(AColors.Muted);
  FParts.Versions.SetColors(AColors);
  FParts.View.Invalidate;
end;

procedure TAtlasBoardFrame.SetStatus(const AText: string);
begin
  FStatus.Show(AText);
end;

procedure TAtlasBoardFrame.SetLoading(AValue: Boolean);
begin
  FParts.Refresh.Enabled := not AValue;
  if AValue then
  begin
    SetStatus(TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardLoading));
  end;
end;

/// <summary>Innenbreite der Scrollbox; ohne Fenster ihre Breite (ClientWidth bräuchte ein Handle).</summary>
function ScrollWidth(AScroll: TScrollBox): Integer;
begin
  if AScroll.HandleAllocated then
  begin
    Result := AScroll.ClientWidth;
  end
  else
  begin
    Result := AScroll.Width;
  end;
end;

procedure TAtlasBoardFrame.ScrollResize(Sender: TObject);
begin
  if FBoard.HasSnapshot then
  begin
    FParts.View.Relayout(ScrollWidth(FParts.Scroll));
  end;
  FParts.Empty.Width := Max(ScrollWidth(FParts.Scroll), ScaleValue(cEmptyMinWidth));
end;

procedure TAtlasBoardFrame.SetSnapshot(const ASnapshot: TAtlasBoardSnapshot; const AStatus: string);
begin
  FBoard.Snapshot := ASnapshot;
  FBoard.HasSnapshot := True;
  FParts.View.Locks := nil;
  FParts.Empty.Visible := False;
  // Klapplisten brauchen ein Fenster; ohne Form bleibt die Auswahl leer (Tests).
  if GetParentForm(Self) <> nil then
  begin
    FChoices.Fill(FBoard.Snapshot);
  end;
  SetStatus(AStatus);
  Rearrange;
end;

procedure TAtlasBoardFrame.Rearrange;
var
  mVisible: TArray<Integer>;
begin
  if not FBoard.HasSnapshot then
  begin
    Exit;
  end;
  mVisible := VisibleCards;
  FParts.View.SetData(FBoard.Snapshot, mVisible);
  FParts.View.Visible := True;
  FParts.View.Relayout(ScrollWidth(FParts.Scroll));
  if Length(mVisible) = 0 then
  begin
    if FBoard.OnlyMine and (Length(FBoard.Snapshot.Cards) > 0) then
    begin
      FParts.Empty.Caption := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardEmptyMine);
    end
    else
    begin
      FParts.Empty.Caption := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardEmpty);
    end;
    FParts.Empty.Visible := True;
    FParts.Empty.Top := FParts.View.Top + FParts.View.Height + ScaleValue(cEmptyGap);
  end
  else
  begin
    FParts.Empty.Visible := False;
  end;
  FParts.Empty.Width := Max(ScrollWidth(FParts.Scroll), ScaleValue(cEmptyMinWidth));
end;

procedure TAtlasBoardFrame.ShowNotice(const AText: string);
begin
  FBoard.HasSnapshot := False;
  FBoard.Snapshot := TAtlasBoardSnapshot.Empty;
  FParts.View.Locks := nil;
  FParts.View.SetData(FBoard.Snapshot, nil);
  FParts.View.Visible := False;
  FParts.Empty.Caption := AText;
  FParts.Empty.Top := ScaleValue(cEmptyTop);
  FParts.Empty.Width := Max(ScrollWidth(FParts.Scroll), ScaleValue(cEmptyMinWidth));
  FParts.Empty.Visible := AText <> '';
end;

function TAtlasBoardFrame.MoveCard(ACard, AColumn: Integer): string;
begin
  Result := '';
  if (ACard < 0) or (ACard > High(FBoard.Snapshot.Cards)) or (AColumn < 0)
    or (AColumn > High(FBoard.Snapshot.Columns)) then
  begin
    Exit;
  end;
  Result := FBoard.Snapshot.Cards[ACard].State;
  if Length(FBoard.Snapshot.Columns[AColumn].Values) > 0 then
  begin
    FBoard.Snapshot.Cards[ACard].State := FBoard.Snapshot.Columns[AColumn].Values[0];
  end;
  Rearrange;
end;

procedure TAtlasBoardFrame.RevertMove(const AKey, AState: string);
var
  mCard: Integer;
begin
  mCard := FBoard.Snapshot.CardIndex(AKey);
  if mCard < 0 then
  begin
    Exit;
  end;
  FBoard.Snapshot.Cards[mCard].State := AState;
  Rearrange;
end;

procedure TAtlasBoardFrame.SetActiveKey(const AKey: string);
begin
  FParts.View.ActiveKey := AKey;
  FParts.View.Invalidate;
end;

procedure TAtlasBoardFrame.SetCanDrag(AValue: Boolean);
begin
  FParts.View.CanDrag := AValue;
end;

procedure TAtlasBoardFrame.SetLocks(const ALocks: TArray<TAtlasBoardCardLock>);
begin
  FParts.View.Locks := ALocks;
  FStatus.LocksChanged(ALocks);
end;

procedure TAtlasBoardFrame.SetOnlyMine(AValue: Boolean);
begin
  FBoard.OnlyMine := AValue;
  FParts.Mine.Down := AValue;
  FParts.All.Down := not AValue;
  Rearrange;
end;

function TAtlasBoardFrame.VisibleCards: TArray<Integer>;
begin
  if FParts.View.Rules = nil then
  begin
    Result := AllCards(FBoard.Snapshot);
    Exit;
  end;
  Result := FParts.View.Rules.Visible(FBoard.Snapshot, FBoard.OnlyMine, FParts.Search.Text);
end;

procedure TAtlasBoardFrame.ChoiceChange(Sender: TObject);
var
  mId: string;
begin
  // Die Suche meldet sich über ihre Filterleiste.
  if Sender = FParts.Search.Parent then
  begin
    // Treffer beginnen oben, auch wenn weiter unten geklickt wurde. Ohne Fenster legte die Bildlaufleiste eins an.
    if FParts.Scroll.HandleAllocated then
    begin
      FParts.Scroll.VertScrollBar.Position := 0;
    end;
    Rearrange;
  end
  else if (Sender = FParts.Boards) and FChoices.ChosenBoard(mId) and Assigned(FBoard.Events.Board) then
  begin
    FBoard.Events.Board(mId);
  end
  else if (Sender = FParts.Sprints) and FChoices.ChosenSprint(mId) and Assigned(FBoard.Events.Sprint) then
  begin
    FBoard.Events.Sprint(mId);
  end;
end;

function TAtlasBoardFrame.Card(AIndex: Integer): TAtlasBoardCard;
begin
  Result := Default(TAtlasBoardCard);
  if (AIndex >= 0) and (AIndex <= High(FBoard.Snapshot.Cards)) then
  begin
    Result := FBoard.Snapshot.Cards[AIndex];
  end;
end;

function TAtlasBoardFrame.ColumnCaption(AColumn: Integer): string;
begin
  if (AColumn < 0) or (AColumn > High(FBoard.Snapshot.Columns)) then
  begin
    Exit(TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardNoColumn));
  end;
  Result := FBoard.Snapshot.Columns[AColumn].Name;
  // GitHub ohne Projekt: Zustände des Issues in der Sprache der Oberfläche.
  if FBoard.Snapshot.Kind = TAtlasBoardKind.Repository then
  begin
    if FBoard.Snapshot.Columns[AColumn].Resolved then
    begin
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardColumnClosed);
    end
    else
    begin
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId.BoardColumnOpen);
    end;
  end;
end;

end.
