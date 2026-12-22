/// <summary>Bereich „Meine Issues“ der Willkommensseite, selbst gezeichnet, ohne Open Tools API.</summary>
/// <remarks>
/// Bereich „Meine Issues“ der Willkommensseite (#765), ohne
/// Open Tools API. Selbst gezeichnet, je Issue zwei Zeilen im Raster:
///   #753     Atlas-Bereiche und Layout der Willkommens…   [Beginnen]
///            (plugin) (welcome) (PR #760 · CI grün)
///   ─────────────────────────────────────────────────────────────────
///   ATL-123  Tracker im Bereich                           [Beginnen]
///            (In Arbeit) (Hoch) (Sprint 12) (aktuell)
///   „Beginnen“ legt den Branch an und öffnet das Projekt.
/// Kennung grau in Festbreitenschrift (Klick öffnet das Issue im Browser; mit
/// issues.preview zeigt ein Klick auf Zeile oder Kennung das Issue im Fenster
/// „Atlas-Issue“ und Strg+Klick öffnet den Browser, #1264),
/// Titel abgeschnitten, darunter Felder als Chips mit Rahmen (GitHub: Labels
/// und der Pull Request mit CI-Ampel, Klick öffnet ihn; YouTrack: Zustand,
/// Priorität, Sprint). Rechts „Beginnen“ über beide Zeilen. Über der Liste nur
/// bei Bedarf eine Zeile zum Stand (wird abgefragt, Fehler, „Stand vom …“),
/// darunter die Fußzeile bzw. der Hinweis nach „Beginnen“. Kontextmenü: Im
/// Browser öffnen, Pull-Request im Browser, Beginnen, Nur merken, Tracker jetzt
/// abfragen, Zugang hinterlegen, Aktuelles Issue beenden.
/// Ohne Tracker (weder .atlas noch Zuordnung, #1261) ist die Fußzeile der Link
/// „Kein Tracker für dieses Projekt – zuordnen …“ (AssignProject).
/// Abfragen (#1262): rechts in der ersten Zeile die Klappliste „Mir zugewiesen
/// (3) ▾“ mit den passenden Abfragen samt Trefferzahl der letzten Abfrage und
/// „Abfragen bearbeiten …“ (issues.queryPicker aus: keine Klappliste). Unter
/// der Fußzeile eine Zeile mit Verbindung, Tracker-Projekt und der gesendeten
/// Abfrage. Links in derselben Zeile die Klappliste „Projekt: … ▾“ (#1927,
/// TAtlasTrackerProjectPicker). Bei „Alle Tracker-Projekte“ (#1928) steht vor
/// jeder Gruppe eine Kopfzeile „YouTrack · KASSE (7)“ mit „+ N weitere“ bzw.
/// dem Hinweis der Gruppe (kein Zugang, Fehler, keine Issues).
/// Wieder geöffnet (#2127): Marke „wieder offen“ vorn in der Chip-Zeile,
/// darunter der Grund (neuester Kommentar seit dem Beenden, Klick öffnet die
/// Vorschau dort) und die Knöpfe „Weiterarbeiten auf &lt;Branch&gt;“ und „Gelesen“:
///   ATL-2052 Arbeitsstand je Issue merken                    [Beginnen]
///            (wieder offen) (In Bearbeitung)
///            Jana, vor 20 min: „Lesezeichen fehlen.“
///            [Weiterarbeiten auf issue/ATL-2052] [Gelesen]
/// „Alle zusammen“ (#2645): eine Liste über alle Tracker-Projekte; der erste Chip nennt die Quelle, darüber steht
/// die Zeile mit Filter und Sortierung (TAtlasIssuesTogetherBar), Hinweise der Quellen stehen unter der Liste. Was
/// je Projekt verschieden ist (aktuelles Issue, Punkt, Prüfzustände, „Beginnen“), kommt über View.ForRow.
/// Rechte (#2437): Fehlt an einer Zeile das Recht zum Beginnen bzw. Prüfen (View.LocksOf), tragen Knopf und
/// Einträge im Kontextmenü ein Schloss und den Grund, und ihre Klicks tun nichts.
/// Daten und Aktionen kommen über IAtlasIssuesSource aus der IDE-Schicht;
/// Aktionen gehen über die Nachrichtenschleife, weil die Quelle den Bereich
/// daraufhin neu füllt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Vcl.Theme.Canvas,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Text,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Together,
  Atlas.IDE.Tracker.Issues.Hosting.ProjectPicker,
  Atlas.IDE.Tracker.Issues.Hosting.TileView,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView;

type
  TAtlasTrackerIssuesView = class;

  /// <summary>Zeile der Chips beim Zeichnen: Zeichenfläche, nächste linke Kante, Oberkante, rechte Grenze.</summary>
  TAtlasIssuesChipLine = record
    Canvas: TCanvas;
    Left: Integer;
    Top: Integer;
    Limit: Integer;
  end;

  /// <summary>Raster, Zeichnen und Trefferflächen der Liste.</summary>
  TAtlasTrackerIssuesPainter = class
  private
    FOwner: TAtlasTrackerIssuesView;
    FKeyRects: TArray<TRect>;
    FPullRects: TArray<TRect>;
    FStartRects: TArray<TRect>;
    // Wieder geöffnet (#2127): Grund, „Weiterarbeiten“ und „Gelesen“; leer ohne Marke.
    FReasonRects: TArray<TRect>;
    FContinueRects: TArray<TRect>;
    FDismissRects: TArray<TRect>;
    /// <summary>Link „zuordnen …“ in der Fußzeile; leer ohne.</summary>
    FAssignRect: TRect;
    /// <summary>Zeile „Gefiltert: … · alle zeigen“ (#1277); leer ohne Filter.</summary>
    FFilterRect: TRect;
    /// <summary>AValue auf die Bildschirmauflösung skaliert.</summary>
    function Scaled(AValue: Integer): Integer;
    /// <summary>Textfläche ab ATop mit der Höhe AHeight.</summary>
    function TextArea(ATop, AHeight: Integer): TRect;
    /// <summary>Fläche des Links AText ab ATop.</summary>
    function LinkArea(ACanvas: TCanvas; ATop: Integer; const AText: string): TRect;
    /// <summary>Breite des Chips mit Text AText.</summary>
    function ChipWidth(ACanvas: TCanvas; const AText: string): Integer;
    /// <summary>Chip AText mit Farbe AColor in die Zeile ALine zeichnen; ARect erhält seine Fläche.</summary>
    procedure PaintChip(var ALine: TAtlasIssuesChipLine; const AText: string; AColor: TColor; AFilled: Boolean;
      out ARect: TRect);
    /// <summary>Schriftfarbe eines Knopfs auf ACanvas: Fenstertext, mit AEnabled False grau.</summary>
    procedure UseButtonColor(ACanvas: TCanvas; AEnabled: Boolean);
    /// <summary>Schalter „Beginnen“ der Zeile AIndex bis ARight zeichnen, gesperrt (#2437) grau mit Schloss.
    /// </summary>
    procedure PaintStart(ACanvas: TCanvas; AIndex: Integer; ARight: Integer);
    /// <summary>Kennung der Zeile AIndex grau in Festbreitenschrift zeichnen.</summary>
    procedure PaintKey(ACanvas: TCanvas; AIndex, ATop, ALimit: Integer);
    /// <summary>Zweite Zeile: Felder als Chips, dann Pull Request mit CI-Ampel.</summary>
    procedure PaintChips(ACanvas: TCanvas; AIndex: Integer; const ALine: TAtlasIssuesChipLine);
    /// <summary>Zeile AIndex zeichnen.</summary>
    procedure PaintRow(ACanvas: TCanvas; AIndex: Integer);
    /// <summary>Knopf mit Rahmen ab ALeft auf ATop; leer, wenn er nicht bis ALimit passt.</summary>
    function PaintButton(ACanvas: TCanvas; const AText: string; ALeft, ATop, ALimit: Integer): TRect;
    /// <summary>Grund und Knöpfe eines wieder geöffneten Issues (#2127) ab ATop.</summary>
    procedure PaintReopened(ACanvas: TCanvas; AIndex, ALeft, ATop, ALimit: Integer;
      const AReopen: TAtlasTrackerReopen);
    /// <summary>Stand über der Liste zeichnen.</summary>
    procedure PaintStatus(ACanvas: TCanvas);
    /// <summary>Filter der Sprint-Kachel als Link zeichnen, der ihn aufhebt.</summary>
    procedure PaintFilter(ACanvas: TCanvas);
    /// <summary>Herkunft der Liste zeichnen: Verbindung, Tracker-Projekt und Abfrage.</summary>
    procedure PaintSource(ACanvas: TCanvas);
    /// <summary>Fußzeile zeichnen.</summary>
    procedure PaintFooter(ACanvas: TCanvas);
    /// <summary>Kopfzeilen der Gruppen bei „Alle“ (#1928).</summary>
    procedure PaintGroups(ACanvas: TCanvas);
    /// <summary>Kopfzeilen über Zeile AIndex und davor (Gruppen mit First höchstens AIndex).</summary>
    function GroupsAbove(AIndex: Integer): Integer;
    /// <summary>Treffer in der Zeile AIndex an APoint.</summary>
    function HitRow(AIndex: Integer; const APoint: TPoint): TAtlasIssuesHit;
  public
    /// <summary>Zeichnet den Bereich AOwner.</summary>
    constructor Create(AOwner: TAtlasTrackerIssuesView);
    /// <summary>Trefferflächen für ACount Zeilen leeren.</summary>
    procedure Reset(ACount: Integer);
    /// <summary>Bereich auf ACanvas zeichnen.</summary>
    procedure Paint(ACanvas: TCanvas);
    /// <summary>Treffer an AX, AY.</summary>
    function HitTest(AX, AY: Integer): TAtlasIssuesHit;
    /// <summary>Oberkante der Filterzeile bzw. der Liste (unter Stand- und Filterzeile).</summary>
    function FilterTop: Integer;
    /// <summary>Oberkante der Liste.</summary>
    function ListTop: Integer;
    /// <summary>Oberkante der Zeile AIndex.</summary>
    function RowTop(AIndex: Integer): Integer;
    /// <summary>Höhe der Zeile AIndex.</summary>
    function RowHeight(AIndex: Integer): Integer;
    /// <summary>Oberkante der Fußzeile.</summary>
    function FooterTop: Integer;
    /// <summary>Oberkante der Herkunft.</summary>
    function SourceTop: Integer;
    /// <summary>Höhe der Liste samt Stand-, Filter-, Fuß- und Quellzeile.</summary>
    function Height: Integer;
  end;

  /// <summary>Eintrag „Beobachten“ bzw. „Nicht mehr beobachten“ (#2435) im Kontextmenü der Liste.</summary>
  TAtlasTrackerIssuesStarItem = class(TMenuItem)
  private
    /// <summary>Ansicht, der das Menü gehört.</summary>
    FView: TAtlasTrackerIssuesView;
    /// <summary>Zeile, zu der der Eintrag gerade gehört.</summary>
    FRow: Integer;
    /// <summary>Issue der Zeile beobachten oder nicht mehr.</summary>
    procedure ItemClick(Sender: TObject);
  public
    /// <summary>Eintrag am Ende von AMenu; er gehört AView.</summary>
    constructor CreateIn(AMenu: TPopupMenu; AView: TAtlasTrackerIssuesView);
    /// <summary>Stand der Zeile ARow mit AIssue; AHasItem False = keine Zeile.</summary>
    procedure ShowFor(ARow: Integer; AHasItem: Boolean; const AIssue: TAtlasTrackerIssue);
  end;

  /// <summary>Kontextmenü der Liste: Im Browser öffnen, Beginnen, Tracker jetzt abfragen und Weiteres.</summary>
  TAtlasTrackerIssuesMenu = class
  private
    FOwner: TAtlasTrackerIssuesView;
    FMenu: TPopupMenu;
    FPreviewItem: TMenuItem;
    FBrowseItem: TMenuItem;
    FBrowsePullItem: TMenuItem;
    FStartBranchItem: TMenuItem;
    FStartRememberItem: TMenuItem;
    FReviewItem: TMenuItem;
    /// <summary>„Beobachten“ bzw. „Nicht mehr beobachten“ (#2435).</summary>
    FStarItem: TAtlasTrackerIssuesStarItem;
    FQueryItem: TMenuItem;
    FCredentialsItem: TMenuItem;
    FEndItem: TMenuItem;
    FMenuRow: Integer;
    /// <summary>Eintrag ACaption mit Klick AClick anlegen.</summary>
    function AddItem(const ACaption: string; const AClick: TNotifyEvent): TMenuItem;
    /// <summary>Beschriftung ACaption und Bedienbarkeit von AItem; mit dem Grund ALock (#2437) gesperrt.</summary>
    procedure LockItem(AItem: TMenuItem; const ACaption, ALock: string);
    /// <summary>Issue AIssue der Zeile des Menüs; False ohne.</summary>
    function MenuIssue(out AIssue: TAtlasTrackerIssue): Boolean;
    /// <summary>Issue der Zeile des Menüs in der Art AMode beginnen.</summary>
    procedure StartFromMenu(AMode: TAtlasIssueStart);
    /// <summary>Menü öffnet sich: Zeile unter der Maus merken.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Vorschau des Issues zeigen.</summary>
    procedure PreviewClick(Sender: TObject);
    /// <summary>Issue im Browser öffnen.</summary>
    procedure BrowseClick(Sender: TObject);
    /// <summary>Pull Request im Browser öffnen.</summary>
    procedure BrowsePullClick(Sender: TObject);
    /// <summary>Mit eigenem Branch beginnen.</summary>
    procedure StartBranchClick(Sender: TObject);
    /// <summary>Beginnen und nur merken.</summary>
    procedure StartRememberClick(Sender: TObject);
    /// <summary>Issue prüfen.</summary>
    procedure ReviewClick(Sender: TObject);
    /// <summary>Abfrage jetzt ausführen.</summary>
    procedure QueryClick(Sender: TObject);
    /// <summary>Zugang eintragen.</summary>
    procedure CredentialsClick(Sender: TObject);
    /// <summary>Aktuelles Issue beenden.</summary>
    procedure EndClick(Sender: TObject);
  public
    /// <summary>Kontextmenü des Bereichs AOwner.</summary>
    constructor Create(AOwner: TAtlasTrackerIssuesView);
    /// <summary>Einträge für die Zeile MenuRow: Sichtbarkeit, Sperren und Gründe (#2437).</summary>
    procedure UpdateItems;
    /// <summary>Menü.</summary>
    property Menu: TPopupMenu read FMenu;
    /// <summary>Eintrag Vorschau.</summary>
    property PreviewItem: TMenuItem read FPreviewItem;
    /// <summary>Eintrag Im Browser öffnen.</summary>
    property BrowseItem: TMenuItem read FBrowseItem;
    /// <summary>Eintrag Beginnen mit Branch.</summary>
    property StartBranchItem: TMenuItem read FStartBranchItem;
    /// <summary>Eintrag Beginnen und merken.</summary>
    property StartRememberItem: TMenuItem read FStartRememberItem;
    /// <summary>„Prüfen …“ (#2126): für jede Zeile mit Git oder SVN, auch außerhalb der Prüfzustände.</summary>
    property ReviewItem: TMenuItem read FReviewItem;
    /// <summary>„Beobachten“ bzw. „Nicht mehr beobachten“ (#2435); nur bei Trackern mit Stern.</summary>
    property StarItem: TAtlasTrackerIssuesStarItem read FStarItem;
    /// <summary>Eintrag Abfrage.</summary>
    property QueryItem: TMenuItem read FQueryItem;
    /// <summary>Eintrag Zugang.</summary>
    property CredentialsItem: TMenuItem read FCredentialsItem;
    /// <summary>Eintrag Beenden.</summary>
    property EndItem: TMenuItem read FEndItem;
    /// <summary>Zeile, zu der das Menü gehört.</summary>
    property MenuRow: Integer read FMenuRow write FMenuRow;
  end;

  /// <summary>Klappliste der Abfragen (#1262) rechts in der ersten Zeile; die Titelzeile gehört der Seite.</summary>
  TAtlasTrackerIssuesQueries = class
  private
    FOwner: TAtlasTrackerIssuesView;
    FBar: TPanel;
    FLabel: TLabel;
    FMenu: TPopupMenu;
    FProjects: TAtlasTrackerProjectPicker;
    FTogether: TAtlasIssuesTogetherBar;
    /// <summary>Klick auf die Beschriftung: Menü der Abfragen öffnen.</summary>
    procedure LabelClick(Sender: TObject);
    /// <summary>Abfrage gewählt.</summary>
    procedure ItemClick(Sender: TObject);
    /// <summary>Abfragen bearbeiten.</summary>
    procedure EditClick(Sender: TObject);
    /// <summary>Sortierung AOrder und Filter AFilter für „Alle zusammen“ an die Quelle geben.</summary>
    procedure TogetherChanged(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
  public
    /// <summary>Wahl der Abfrage im Bereich AOwner.</summary>
    constructor Create(AOwner: TAtlasTrackerIssuesView);
    destructor Destroy; override;
    /// <summary>Sichtbarkeit und Beschriftung nach dem Stand der Ansicht.</summary>
    procedure Update;
    /// <summary>Klappliste füllen (auch für Tests): passende Abfragen, die gewählte mit Haken, dann
    /// „Abfragen bearbeiten …“.</summary>
    procedure Fill;
    /// <summary>Höhe der sichtbaren Zeilen über der Liste.</summary>
    function Height: Integer;
    /// <summary>Zeile über der Liste.</summary>
    property Bar: TPanel read FBar;
    /// <summary>Beschriftung der Abfrage.</summary>
    property QueryLabel: TLabel read FLabel;
    /// <summary>Menü der Abfragen.</summary>
    property QueryMenu: TPopupMenu read FMenu;
    /// <summary>Klappliste „Tracker-Projekt“ (#1927) links in derselben Zeile.</summary>
    property Projects: TAtlasTrackerProjectPicker read FProjects;
    /// <summary>Zeile „Filter“ und „Sortierung“ bei „Alle zusammen“ (#2645).</summary>
    property Together: TAtlasIssuesTogetherBar read FTogether;
  end;

  /// <summary>Aktion der Quelle, nach dem eigenen Ereignis ausgeführt.</summary>
  TAtlasIssuesAction = reference to procedure(const ASource: IAtlasIssuesSource);
  TAtlasIssuesItemAction = reference to procedure(const ASource: IAtlasIssuesSource;
    const AIssue: TAtlasTrackerIssue);

  TAtlasTrackerIssuesView = class(TAtlasTrackerTileView)
  public const
    cIndent = 8;
    cKeyWidth = 76;
    cLineHeight = 20;
    cChipLineHeight = 22;
    cRowPadding = 5;
    cStatusHeight = 22;
    cFooterHeight = 24;
    cButtonHeight = 26;
    cButtonPadding = 12;
    cButtonRadius = 6;
    cChipHeight = 18;
    cChipPadding = 6;
    cChipGap = 4;
    cChipRadius = 8;
    /// <summary>Abstand nach Kennung und vor „Beginnen“.</summary>
    cKeyGap = 8;
    /// <summary>Abstand der Fuß- und Quellzeile von ihrer Oberkante.</summary>
    cFooterOffset = 4;
    /// <summary>Durchmesser des Punkts vor der Kennung eines Issues mit neuen Änderungen (#1271).</summary>
    cUnseenDot = 6;
    /// <summary>Knöpfe „Weiterarbeiten“ und „Gelesen“ (#2127): Höhe und Zeile samt Abstand darunter.</summary>
    cActionHeight = 22;
    cActionLineHeight = 28;
    cMonoFont = 'Consolas';
  private
    FSource: IAtlasIssuesSource;
    FRules: IAtlasMyIssuesRules;
    FBox: TAtlasStyledCanvas;
    FView: TAtlasIssuesView;
    FPainter: TAtlasTrackerIssuesPainter;
    FMenus: TAtlasTrackerIssuesMenu;
    FQueries: TAtlasTrackerIssuesQueries;
    FHintKey: string;
    /// <summary>Quelle AValue setzen.</summary>
    procedure SetSource(const AValue: IAtlasIssuesSource);
    /// <summary>Bereich zeichnen.</summary>
    procedure BoxPaint(Sender: TObject);
    /// <summary>Maus bewegt: Zeiger und Hinweis nachführen.</summary>
    procedure BoxMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Linksklick ausführen, mit Strg im Browser.</summary>
    procedure BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Klick auf ein Issue: Vorschau oder mit ABrowse im Browser.</summary>
    procedure ClickIssue(const AHit: TAtlasIssuesHit; ABrowse: Boolean);
    /// <summary>Klick in die Zeile eines wieder geöffneten Issues.</summary>
    procedure ClickReopened(const AHit: TAtlasIssuesHit);
    /// <summary>AAction später im Hauptthread ausführen, nicht im eigenen Ereignis.</summary>
    class procedure Post(const AAction: TThreadProcedure); static;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function BodyHeight: Integer; override;
    procedure UpdateContent; override;
    /// <summary>Treffer an AX, AY.</summary>
    function HitTest(AX, AY: Integer): TAtlasIssuesHit;
    /// <summary>Klick wie mit der Maus (auch für Tests): Kennung und Pull Request öffnen den Browser, „Beginnen“
    /// beginnt mit der Einstellung issues.start.</summary>
    procedure ClickAt(const AHit: TAtlasIssuesHit); overload;
    /// <summary>ABrowse: Strg+Klick, öffnet den Browser auch mit issues.preview.</summary>
    procedure ClickAt(const AHit: TAtlasIssuesHit; ABrowse: Boolean); overload;
    /// <summary>„Beginnen“ nutzbar: Quelle da, keine laufende Aktion.</summary>
    function CanStart: Boolean;
    /// <summary>Zeile AIndex bietet „Prüfen …“ statt „Beginnen“ (#2126); False ohne Quelle.</summary>
    function Reviews(AIndex: Integer): Boolean;
    /// <summary>Felder der Zeile AIssue (Labels bzw. Zustand, Priorität, Sprint); leer ohne Quelle.</summary>
    function Fields(const AIssue: TAtlasTrackerIssue): TArray<string>;
    /// <summary>AAction mit der Quelle nach dem eigenen Ereignis; nichts ohne Quelle.</summary>
    procedure Send(const AAction: TAtlasIssuesAction);
    /// <summary>AAction mit der Quelle und dem Issue der Zeile AIndex.</summary>
    procedure SendIssue(AIndex: Integer; const AAction: TAtlasIssuesItemAction);
    /// <summary>Quelle der Issues.</summary>
    property Source: IAtlasIssuesSource read FSource write SetSource;
    /// <summary>Regeln der Quelle; nil ohne Quelle.</summary>
    property Rules: IAtlasMyIssuesRules read FRules;
    /// <summary>Gezeigter Stand.</summary>
    property View: TAtlasIssuesView read FView;
    /// <summary>Zeichenfläche.</summary>
    property PaintBox: TAtlasStyledCanvas read FBox;
    /// <summary>Zeichnen.</summary>
    property Painter: TAtlasTrackerIssuesPainter read FPainter;
    /// <summary>Kontextmenü.</summary>
    property Menus: TAtlasTrackerIssuesMenu read FMenus;
    /// <summary>Wahl der Abfrage.</summary>
    property Queries: TAtlasTrackerIssuesQueries read FQueries;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  System.UITypes,
  System.Math,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Theme.Service;

const
  cMenuLine = '-';
  cHintKeyFormat = '%d:%d';
  /// <summary>Ränder der Klappliste (links, oben, rechts).</summary>
  cQueryMargin = 4;
  cGroupTextOffset = 3;
  cQueryMarginRight = 6;

function Inside(const ARects: TArray<TRect>; AIndex: Integer; const APoint: TPoint): Boolean;
begin
  Result := (AIndex <= High(ARects)) and not ARects[AIndex].IsEmpty and ARects[AIndex].Contains(APoint);
end;

{ TAtlasTrackerIssuesPainter }

constructor TAtlasTrackerIssuesPainter.Create(AOwner: TAtlasTrackerIssuesView);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TAtlasTrackerIssuesPainter.Scaled(AValue: Integer): Integer;
begin
  Result := FOwner.ScaleValue(AValue);
end;

function TAtlasTrackerIssuesPainter.TextArea(ATop, AHeight: Integer): TRect;
begin
  Result := Rect(Scaled(TAtlasTrackerIssuesView.cIndent), ATop,
    FOwner.PaintBox.Width - Scaled(TAtlasTrackerIssuesView.cIndent), ATop + AHeight);
end;

function TAtlasTrackerIssuesPainter.LinkArea(ACanvas: TCanvas; ATop: Integer; const AText: string): TRect;
var
  mLeft: Integer;
begin
  mLeft := Scaled(TAtlasTrackerIssuesView.cIndent);
  Result := Rect(mLeft, ATop, Min(mLeft + ACanvas.TextWidth(AText), FOwner.PaintBox.Width - mLeft),
    ATop + ACanvas.TextHeight(AText));
end;

function TAtlasTrackerIssuesPainter.ChipWidth(ACanvas: TCanvas; const AText: string): Integer;
begin
  Result := ACanvas.TextWidth(AText) + 2 * Scaled(TAtlasTrackerIssuesView.cChipPadding);
end;

procedure TAtlasTrackerIssuesPainter.PaintChip(var ALine: TAtlasIssuesChipLine; const AText: string;
  AColor: TColor; AFilled: Boolean; out ARect: TRect);
var
  mCanvas: TCanvas;
  mWidth, mRadius: Integer;
begin
  ARect := TRect.Empty;
  mCanvas := ALine.Canvas;
  mWidth := ChipWidth(mCanvas, AText);
  if ALine.Left + mWidth > ALine.Limit then
  begin
    Exit;
  end;
  ARect := Rect(ALine.Left, ALine.Top, ALine.Left + mWidth, ALine.Top + Scaled(TAtlasTrackerIssuesView.cChipHeight));
  mRadius := 2 * Scaled(TAtlasTrackerIssuesView.cChipRadius);
  mCanvas.Pen.Color := AColor;
  mCanvas.Brush.Style := bsClear;
  mCanvas.Font.Color := AColor;
  if AFilled then
  begin
    mCanvas.Brush.Style := bsSolid;
    mCanvas.Brush.Color := AColor;
    mCanvas.Font.Color := clWhite;
  end;
  mCanvas.RoundRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, mRadius, mRadius);
  mCanvas.Brush.Style := bsClear;
  mCanvas.TextOut(ARect.Left + Scaled(TAtlasTrackerIssuesView.cChipPadding),
    ARect.Top + (ARect.Height - mCanvas.TextHeight(AText)) div 2, AText);
  ALine.Left := ARect.Right + Scaled(TAtlasTrackerIssuesView.cChipGap);
end;

procedure TAtlasTrackerIssuesPainter.UseButtonColor(ACanvas: TCanvas; AEnabled: Boolean);
begin
  if AEnabled then
  begin
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clWindowText);
  end
  else
  begin
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  end;
end;

procedure TAtlasTrackerIssuesPainter.PaintStart(ACanvas: TCanvas; AIndex: Integer; ARight: Integer);
var
  mText: string;
  mArea: TRect;
  mTop, mWidth, mHeight, mRadius: Integer;
begin
  ACanvas.Font.Assign(FOwner.Font);
  mText := TAtlasTrackerIssuesText.StartText(FOwner.Rules, FOwner.View, AIndex);
  mWidth := ACanvas.TextWidth(mText) + 2 * Scaled(TAtlasTrackerIssuesView.cButtonPadding);
  mHeight := Scaled(TAtlasTrackerIssuesView.cButtonHeight);
  // Über beide Zeilen der Zeile mittig.
  mTop := RowTop(AIndex) + (RowHeight(AIndex) - mHeight) div 2;
  mArea := Rect(ARight - mWidth, mTop, ARight, mTop + mHeight);
  FStartRects[AIndex] := mArea;
  mRadius := Scaled(TAtlasTrackerIssuesView.cButtonRadius);
  ACanvas.Brush.Style := bsClear;
  ACanvas.Pen.Color := TAtlasUiTheme.SystemColor(FOwner, clBtnShadow);
  ACanvas.RoundRect(mArea.Left, mArea.Top, mArea.Right, mArea.Bottom, mRadius, mRadius);
  UseButtonColor(ACanvas, FOwner.CanStart and
    (TAtlasTrackerIssuesText.StartLock(FOwner.Rules, FOwner.View, AIndex) = ''));
  ACanvas.TextOut(mArea.Left + (mArea.Width - ACanvas.TextWidth(mText)) div 2,
    mArea.Top + (mArea.Height - ACanvas.TextHeight(mText)) div 2, mText);
end;

procedure TAtlasTrackerIssuesPainter.PaintKey(ACanvas: TCanvas; AIndex, ATop, ALimit: Integer);
var
  mKey: string;
  mLeft, mDot, mLine: Integer;
begin
  // Kennung grau in Festbreitenschrift.
  mKey := FOwner.View.Items[AIndex].Key;
  mLeft := Scaled(TAtlasTrackerIssuesView.cIndent);
  mLine := Scaled(TAtlasTrackerIssuesView.cLineHeight);
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Name := TAtlasTrackerIssuesView.cMonoFont;
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  FKeyRects[AIndex] := Rect(mLeft, ATop, Min(mLeft + ACanvas.TextWidth(mKey), ALimit), ATop + mLine);
  ACanvas.TextRect(FKeyRects[AIndex], mLeft, ATop + Scaled(1), mKey);
  // Neue Änderungen seit dem letzten Öffnen (#1271): Punkt im Rand vor der Kennung.
  if FOwner.View.ForRow(AIndex).IsUnseen(mKey) then
  begin
    mDot := Scaled(TAtlasTrackerIssuesView.cUnseenDot);
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := TAtlasUiTheme.SystemColor(FOwner, clHighlight);
    ACanvas.Pen.Color := ACanvas.Brush.Color;
    ACanvas.Ellipse(Rect((mLeft - mDot) div 2, ATop + (mLine - mDot) div 2, (mLeft + mDot) div 2,
      ATop + (mLine + mDot) div 2));
    ACanvas.Brush.Style := bsClear;
  end;
end;

procedure TAtlasTrackerIssuesPainter.PaintChips(ACanvas: TCanvas; AIndex: Integer;
  const ALine: TAtlasIssuesChipLine);
var
  mView: TAtlasIssuesView;
  mOrigin: TAtlasIssuesOrigin;
  mItem: TAtlasTrackerIssue;
  mLine: TAtlasIssuesChipLine;
  mField, mText: string;
  mChip: TRect;
  mReopen: TAtlasTrackerReopen;
begin
  // Zweite Zeile: Felder als Chips mit Rahmen, dann der Pull Request mit CI-Ampel.
  mView := FOwner.View.ForRow(AIndex);
  mItem := mView.Items[AIndex];
  mLine := ALine;
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  FPullRects[AIndex] := TRect.Empty;
  // „Alle zusammen“ (#2645): zuerst die Quelle.
  if mView.Together.OriginOf(AIndex, mOrigin) and (mOrigin.Mark <> '') then
  begin
    PaintChip(mLine, mOrigin.Mark, TAtlasUiTheme.SystemColor(FOwner, clHotLight), False, mChip);
  end;
  // Wieder geöffnet (#2127): Marke vor den Feldern.
  if mView.ReopenOf(mItem.Key, mReopen) then
  begin
    PaintChip(mLine, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesReopened),
      TAtlasTrackerIssuesText.cYellowColor, True, mChip);
  end;
  if SameText(mItem.Key, mView.Active.Key) then
  begin
    PaintChip(mLine, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesActive),
      TAtlasUiTheme.SystemColor(FOwner, clHighlight), True, mChip);
  end;
  for mField in FOwner.Fields(mItem) do
  begin
    PaintChip(mLine, mField, TAtlasUiTheme.SystemColor(FOwner, clGrayText), False, mChip);
  end;
  mText := TAtlasTrackerIssuesText.PullRequestText(mItem.PullRequest);
  if mText <> '' then
  begin
    PaintChip(mLine, mText, TAtlasTrackerIssuesText.ChecksColor(mItem.PullRequest.Checks), False, mChip);
    FPullRects[AIndex] := mChip;
  end;
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerIssuesPainter.PaintRow(ACanvas: TCanvas; AIndex: Integer);
var
  mView: TAtlasIssuesView;
  mItem: TAtlasTrackerIssue;
  mTop, mLeft, mLimit, mRight, mLine: Integer;
  mChips: TAtlasIssuesChipLine;
  mReopen: TAtlasTrackerReopen;
begin
  mView := FOwner.View.ForRow(AIndex);
  mItem := mView.Items[AIndex];
  mTop := RowTop(AIndex);
  mLeft := Scaled(TAtlasTrackerIssuesView.cIndent);
  mRight := FOwner.PaintBox.Width - mLeft;
  mLine := Scaled(TAtlasTrackerIssuesView.cLineHeight);
  // Trennlinie zwischen den Zeilen.
  if AIndex > 0 then
  begin
    ACanvas.Pen.Color := TAtlasUiTheme.SystemColor(FOwner, clBtnFace);
    ACanvas.MoveTo(mLeft, mTop);
    ACanvas.LineTo(mRight, mTop);
  end;
  PaintStart(ACanvas, AIndex, mRight);
  mLimit := FStartRects[AIndex].Left - Scaled(TAtlasTrackerIssuesView.cKeyGap);
  Inc(mTop, Scaled(TAtlasTrackerIssuesView.cRowPadding));
  PaintKey(ACanvas, AIndex, mTop, mLimit);
  mLeft := mLeft + Max(Scaled(TAtlasTrackerIssuesView.cKeyWidth),
    ACanvas.TextWidth(mItem.Key) + Scaled(TAtlasTrackerIssuesView.cKeyGap));
  // Titel, abgeschnitten.
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clWindowText);
  if SameText(mItem.Key, mView.Active.Key) then
  begin
    ACanvas.Font.Style := [fsBold];
  end;
  if mLeft < mLimit then
  begin
    ACanvas.TextRect(Rect(mLeft, mTop, mLimit, mTop + mLine), mLeft, mTop + Scaled(1), mItem.Title);
  end;
  ACanvas.Font.Style := [];
  mChips.Canvas := ACanvas;
  mChips.Left := mLeft;
  mChips.Top := mTop + mLine + (Scaled(TAtlasTrackerIssuesView.cChipLineHeight) -
    Scaled(TAtlasTrackerIssuesView.cChipHeight)) div 2;
  mChips.Limit := mLimit;
  PaintChips(ACanvas, AIndex, mChips);
  FReasonRects[AIndex] := TRect.Empty;
  FContinueRects[AIndex] := TRect.Empty;
  FDismissRects[AIndex] := TRect.Empty;
  if mView.ReopenOf(mItem.Key, mReopen) then
  begin
    PaintReopened(ACanvas, AIndex, mLeft, mTop + mLine + Scaled(TAtlasTrackerIssuesView.cChipLineHeight), mLimit,
      mReopen);
  end;
end;

function TAtlasTrackerIssuesPainter.PaintButton(ACanvas: TCanvas; const AText: string;
  ALeft, ATop, ALimit: Integer): TRect;
var
  mWidth, mRadius: Integer;
begin
  Result := TRect.Empty;
  mWidth := ACanvas.TextWidth(AText) + 2 * Scaled(TAtlasTrackerIssuesView.cChipPadding);
  if ALeft + mWidth > ALimit then
  begin
    Exit;
  end;
  Result := Rect(ALeft, ATop, ALeft + mWidth, ATop + Scaled(TAtlasTrackerIssuesView.cActionHeight));
  mRadius := Scaled(TAtlasTrackerIssuesView.cButtonRadius);
  ACanvas.Brush.Style := bsClear;
  ACanvas.Pen.Color := TAtlasUiTheme.SystemColor(FOwner, clBtnShadow);
  ACanvas.RoundRect(Result.Left, Result.Top, Result.Right, Result.Bottom, mRadius, mRadius);
  ACanvas.TextOut(Result.Left + Scaled(TAtlasTrackerIssuesView.cChipPadding),
    Result.Top + (Result.Height - ACanvas.TextHeight(AText)) div 2, AText);
end;

procedure TAtlasTrackerIssuesPainter.PaintReopened(ACanvas: TCanvas; AIndex, ALeft, ATop, ALimit: Integer;
  const AReopen: TAtlasTrackerReopen);
var
  mText, mLock: string;
  mLine, mGap: Integer;
begin
  mLine := Scaled(TAtlasTrackerIssuesView.cLineHeight);
  mGap := Scaled(TAtlasTrackerIssuesView.cChipGap);
  // Grund: Klick öffnet die Vorschau am Kommentar.
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clHotLight);
  mText := TAtlasTrackerIssuesText.ReasonText(AReopen, TTimeZone.Local.ToUniversalTime(Now));
  if ALeft < ALimit then
  begin
    FReasonRects[AIndex] := Rect(ALeft, ATop, Min(ALeft + ACanvas.TextWidth(mText), ALimit), ATop + mLine);
    ACanvas.TextRect(Rect(ALeft, ATop, ALimit, ATop + mLine), ALeft, ATop + Scaled(2), mText);
  end;
  // Knöpfe „Weiterarbeiten auf …“ (nur mit „Beginnen“ möglich) und „Gelesen“.
  ACanvas.Font.Assign(FOwner.Font);
  mLock := FOwner.View.LocksOf(AIndex).Resume;
  UseButtonColor(ACanvas, FOwner.CanStart and (mLock = ''));
  mText := TAtlasControlLocks.LockedCaption(TAtlasTrackerIssuesText.ContinueText(AReopen), mLock);
  FContinueRects[AIndex] := PaintButton(ACanvas, mText, ALeft, ATop + mLine, ALimit);
  UseButtonColor(ACanvas, True);
  if not FContinueRects[AIndex].IsEmpty then
  begin
    FDismissRects[AIndex] := PaintButton(ACanvas,
      TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesReopenedRead), FContinueRects[AIndex].Right + mGap,
      ATop + mLine, ALimit);
  end;
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerIssuesPainter.PaintStatus(ACanvas: TCanvas);
var
  mText: string;
  mTop: Integer;
begin
  mText := TAtlasTrackerIssuesText.StatusText(FOwner.View);
  if mText = '' then
  begin
    Exit;
  end;
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  if FOwner.View.Status in [TAtlasIssuesStatus.Failed, TAtlasIssuesStatus.Stale] then
  begin
    ACanvas.Font.Color := TAtlasTrackerIssuesText.cYellowColor;
  end
  else
  begin
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  end;
  mTop := Scaled(TAtlasTrackerIssuesView.cIndent) div 2;
  ACanvas.TextRect(TextArea(mTop, Scaled(TAtlasTrackerIssuesView.cStatusHeight)),
    Scaled(TAtlasTrackerIssuesView.cIndent), mTop + Scaled(2), mText);
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerIssuesPainter.PaintFilter(ACanvas: TCanvas);
var
  mText: string;
  mTop: Integer;
begin
  // Filter der Sprint-Kachel (#1277): Link, der ihn aufhebt.
  FFilterRect := TRect.Empty;
  mText := TAtlasTrackerIssuesText.FilterText(FOwner.View);
  if mText = '' then
  begin
    Exit;
  end;
  mTop := FilterTop + Scaled(2);
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clHotLight);
  FFilterRect := LinkArea(ACanvas, mTop, mText);
  ACanvas.TextRect(TextArea(mTop, Scaled(TAtlasTrackerIssuesView.cStatusHeight)),
    Scaled(TAtlasTrackerIssuesView.cIndent), mTop, mText);
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerIssuesPainter.PaintSource(ACanvas: TCanvas);
var
  mText: string;
  mTop: Integer;
begin
  // Woher die Liste kommt (#1262): Verbindung, Tracker-Projekt, gesendete Abfrage.
  mText := TAtlasTrackerIssuesText.SourceText(FOwner.View);
  if mText = '' then
  begin
    Exit;
  end;
  mTop := SourceTop + Scaled(TAtlasTrackerIssuesView.cFooterOffset);
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  ACanvas.TextRect(TextArea(mTop, Scaled(TAtlasTrackerIssuesView.cFooterHeight)),
    Scaled(TAtlasTrackerIssuesView.cIndent), mTop, mText);
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerIssuesPainter.PaintFooter(ACanvas: TCanvas);
var
  mText: string;
  mTop: Integer;
begin
  mText := TAtlasTrackerIssuesText.FooterText(FOwner.View);
  if mText = '' then
  begin
    Exit;
  end;
  mTop := FooterTop + Scaled(TAtlasTrackerIssuesView.cFooterOffset);
  ACanvas.Font.Assign(FOwner.Font);
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  if FOwner.View.NoticeFailed then
  begin
    ACanvas.Font.Color := TAtlasTrackerIssuesText.cRedColor;
  end
  else if TAtlasTrackerIssuesText.FooterIsAssign(FOwner.View) then
  begin
    // Link „zuordnen …“: Akzentfarbe, Klickfläche nur über dem Text.
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clHotLight);
    FAssignRect := LinkArea(ACanvas, mTop, mText);
  end
  else
  begin
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
  end;
  ACanvas.TextRect(TextArea(mTop, Scaled(TAtlasTrackerIssuesView.cFooterHeight)),
    Scaled(TAtlasTrackerIssuesView.cIndent), mTop, mText);
  ACanvas.Font.Assign(FOwner.Font);
end;

procedure TAtlasTrackerIssuesPainter.PaintGroups(ACanvas: TCanvas);
var
  mIndex, mTop, mHeight, mRow: Integer;
  mGroup: TAtlasIssuesGroup;
  mArea: TRect;
  mNote: string;
begin
  mHeight := Scaled(TAtlasTrackerIssuesView.cStatusHeight);
  for mIndex := 0 to High(FOwner.View.Groups) do
  begin
    mGroup := FOwner.View.Groups[mIndex];
    // Über der ersten Zeile der Gruppe, unter den Köpfen davor.
    mTop := ListTop + mIndex * mHeight;
    for mRow := 0 to mGroup.First - 1 do
    begin
      Inc(mTop, RowHeight(mRow));
    end;
    mArea := TextArea(mTop, mHeight);
    ACanvas.Font.Assign(FOwner.Font);
    ACanvas.Font.Size := FOwner.Font.Size - 1;
    ACanvas.Font.Style := [fsBold];
    ACanvas.Font.Color := TAtlasUiTheme.SystemColor(FOwner, clGrayText);
    ACanvas.TextRect(mArea, mArea.Left, mTop + Scaled(cGroupTextOffset),
      TAtlasTrackerIssuesText.GroupCaption(mGroup));
    mNote := TAtlasTrackerIssuesText.GroupNote(mGroup);
    ACanvas.Font.Style := [];
    if mNote <> '' then
    begin
      if mGroup.Status in [TAtlasIssuesStatus.Failed, TAtlasIssuesStatus.Stale, TAtlasIssuesStatus.NotConfigured] then
      begin
        ACanvas.Font.Color := TAtlasTrackerIssuesText.cYellowColor;
      end;
      ACanvas.TextOut(Max(mArea.Left, mArea.Right - ACanvas.TextWidth(mNote)), mTop + Scaled(cGroupTextOffset),
        mNote);
    end;
  end;
  ACanvas.Font.Assign(FOwner.Font);
end;

function TAtlasTrackerIssuesPainter.GroupsAbove(AIndex: Integer): Integer;
var
  mGroup: TAtlasIssuesGroup;
begin
  Result := 0;
  for mGroup in FOwner.View.Groups do
  begin
    if mGroup.First <= AIndex then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasTrackerIssuesPainter.HitRow(AIndex: Integer; const APoint: TPoint): TAtlasIssuesHit;
begin
  if Inside(FStartRects, AIndex, APoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Start, AIndex);
  end
  else if Inside(FContinueRects, AIndex, APoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Continue, AIndex);
  end
  else if Inside(FDismissRects, AIndex, APoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Dismiss, AIndex);
  end
  else if Inside(FReasonRects, AIndex, APoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Reason, AIndex);
  end
  else if Inside(FKeyRects, AIndex, APoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, AIndex);
  end
  else if Inside(FPullRects, AIndex, APoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.PullRequest, AIndex);
  end
  else
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, AIndex);
  end;
end;

procedure TAtlasTrackerIssuesPainter.Reset(ACount: Integer);
begin
  FKeyRects := nil;
  FPullRects := nil;
  FStartRects := nil;
  FReasonRects := nil;
  FContinueRects := nil;
  FDismissRects := nil;
  FAssignRect := TRect.Empty;
  FFilterRect := TRect.Empty;
  SetLength(FKeyRects, ACount);
  SetLength(FPullRects, ACount);
  SetLength(FStartRects, ACount);
  SetLength(FReasonRects, ACount);
  SetLength(FContinueRects, ACount);
  SetLength(FDismissRects, ACount);
end;

procedure TAtlasTrackerIssuesPainter.Paint(ACanvas: TCanvas);
var
  mIndex: Integer;
begin
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Assign(FOwner.Font);
  PaintStatus(ACanvas);
  PaintFilter(ACanvas);
  if Length(FStartRects) = Length(FOwner.View.Items) then
  begin
    for mIndex := 0 to High(FOwner.View.Items) do
    begin
      PaintRow(ACanvas, mIndex);
    end;
    PaintGroups(ACanvas);
    PaintSource(ACanvas);
    PaintFooter(ACanvas);
  end;
end;

function TAtlasTrackerIssuesPainter.HitTest(AX, AY: Integer): TAtlasIssuesHit;
var
  mIndex, mTop: Integer;
  mPoint: TPoint;
begin
  Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.None, -1);
  mPoint := Point(AX, AY);
  if not FAssignRect.IsEmpty and FAssignRect.Contains(mPoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Assign, -1);
  end
  else if not FFilterRect.IsEmpty and FFilterRect.Contains(mPoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Filter, -1);
  end
  else
  begin
    for mIndex := 0 to High(FOwner.View.Items) do
    begin
      // RowTop zählt die Köpfe der Gruppen (#1928) mit.
      mTop := RowTop(mIndex);
      if (Result.Kind = TAtlasIssuesHitKind.None) and (AY >= mTop) and (AY < mTop + RowHeight(mIndex)) then
      begin
        Result := HitRow(mIndex, mPoint);
      end;
    end;
  end;
end;

function TAtlasTrackerIssuesPainter.FilterTop: Integer;
begin
  Result := Scaled(TAtlasTrackerIssuesView.cIndent) div 2;
  if TAtlasTrackerIssuesText.StatusText(FOwner.View) <> '' then
  begin
    Inc(Result, Scaled(TAtlasTrackerIssuesView.cStatusHeight));
  end;
end;

function TAtlasTrackerIssuesPainter.ListTop: Integer;
begin
  Result := FilterTop;
  if TAtlasTrackerIssuesText.FilterText(FOwner.View) <> '' then
  begin
    Inc(Result, Scaled(TAtlasTrackerIssuesView.cStatusHeight));
  end;
end;

function TAtlasTrackerIssuesPainter.RowTop(AIndex: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := ListTop + GroupsAbove(AIndex) * Scaled(TAtlasTrackerIssuesView.cStatusHeight);
  for mIndex := 0 to AIndex - 1 do
  begin
    Inc(Result, RowHeight(mIndex));
  end;
end;

function TAtlasTrackerIssuesPainter.RowHeight(AIndex: Integer): Integer;
var
  mView: TAtlasIssuesView;
  mItem: TAtlasTrackerIssue;
  mReopen: TAtlasTrackerReopen;
  mReopened: Boolean;
begin
  Result := 2 * Scaled(TAtlasTrackerIssuesView.cRowPadding) + Scaled(TAtlasTrackerIssuesView.cLineHeight);
  if (AIndex >= 0) and (AIndex <= High(FOwner.View.Items)) then
  begin
    mView := FOwner.View.ForRow(AIndex);
    mItem := mView.Items[AIndex];
    mReopened := mView.ReopenOf(mItem.Key, mReopen);
    // „Alle zusammen“ (#2645): jede Zeile nennt ihre Quelle.
    if mView.Together.Active or (Length(FOwner.Fields(mItem)) > 0) or (mItem.PullRequest.Number > 0) or
      SameText(mItem.Key, mView.Active.Key) or mReopened then
    begin
      Inc(Result, Scaled(TAtlasTrackerIssuesView.cChipLineHeight));
    end;
    // Wieder geöffnet (#2127): Zeile mit dem Grund und Zeile mit den Knöpfen.
    if mReopened then
    begin
      Inc(Result, Scaled(TAtlasTrackerIssuesView.cLineHeight) + Scaled(TAtlasTrackerIssuesView.cActionLineHeight));
    end;
  end;
end;

function TAtlasTrackerIssuesPainter.FooterTop: Integer;
begin
  Result := RowTop(Length(FOwner.View.Items));
end;

function TAtlasTrackerIssuesPainter.SourceTop: Integer;
begin
  Result := FooterTop + Scaled(TAtlasTrackerIssuesView.cFooterHeight);
end;

function TAtlasTrackerIssuesPainter.Height: Integer;
begin
  Result := SourceTop + Scaled(TAtlasTrackerIssuesView.cIndent) div 2;
  if TAtlasTrackerIssuesText.SourceText(FOwner.View) <> '' then
  begin
    Inc(Result, Scaled(TAtlasTrackerIssuesView.cFooterHeight));
  end;
end;

{ TAtlasTrackerIssuesStarItem }

/// <summary>Stern von AIssue; AHasItem False = keine Zeile, kein Stern.</summary>
/// <remarks>Eigene Routine, weil TMenuItem.Default in den Methoden des Eintrags Default(…) verdeckt.</remarks>
function StarOfRow(AView: TAtlasTrackerIssuesView; AHasItem: Boolean;
  const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
begin
  Result := Default(TAtlasTrackerStarState);
  if AHasItem then
  begin
    Result := AView.Source.StarOf(AIssue);
  end;
end;

constructor TAtlasTrackerIssuesStarItem.CreateIn(AMenu: TPopupMenu; AView: TAtlasTrackerIssuesView);
begin
  inherited Create(AView);
  FView := AView;
  FRow := -1;
  OnClick := ItemClick;
  AMenu.Items.Add(Self);
end;

procedure TAtlasTrackerIssuesStarItem.ShowFor(ARow: Integer; AHasItem: Boolean; const AIssue: TAtlasTrackerIssue);
var
  mStar: TAtlasTrackerStarState;
  mCaption: string;
begin
  FRow := ARow;
  mStar := StarOfRow(FView, AHasItem, AIssue);
  mCaption := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStar);
  if mStar.Starred then
  begin
    mCaption := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesUnstar);
  end;
  Visible := mStar.Available;
  Caption := TAtlasControlLocks.MenuCaption(mCaption, mStar.Lock);
  Enabled := mStar.CanToggle;
end;

procedure TAtlasTrackerIssuesStarItem.ItemClick(Sender: TObject);
begin
  FView.SendIssue(FRow,
    procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
    begin
      ASource.IssueAction(AIssue, TAtlasIssueAction.Star);
    end);
end;

{ TAtlasTrackerIssuesMenu }

constructor TAtlasTrackerIssuesMenu.Create(AOwner: TAtlasTrackerIssuesView);
var
  mLine: TMenuItem;
begin
  inherited Create;
  FOwner := AOwner;
  FMenuRow := -1;
  FMenu := TPopupMenu.Create(AOwner);
  FMenu.OnPopup := MenuPopup;
  FPreviewItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesPreview), PreviewClick);
  FBrowseItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesBrowse), BrowseClick);
  FBrowsePullItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesBrowsePullRequest),
    BrowsePullClick);
  FStartBranchItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStartBranch),
    StartBranchClick);
  FStartRememberItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStartRemember),
    StartRememberClick);
  FReviewItem := AddItem(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewCommand), ReviewClick);
  FStarItem := TAtlasTrackerIssuesStarItem.CreateIn(FMenu, AOwner);
  mLine := TMenuItem.Create(AOwner);
  mLine.Caption := cMenuLine;
  FMenu.Items.Add(mLine);
  FQueryItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQueryNow), QueryClick);
  FCredentialsItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.TrackerLoginCommand), CredentialsClick);
  FEndItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesEnd), EndClick);
end;

function TAtlasTrackerIssuesMenu.AddItem(const ACaption: string; const AClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(FOwner);
  Result.Caption := ACaption;
  Result.OnClick := AClick;
  FMenu.Items.Add(Result);
end;

procedure TAtlasTrackerIssuesMenu.LockItem(AItem: TMenuItem; const ACaption, ALock: string);
begin
  AItem.Caption := TAtlasControlLocks.MenuCaption(ACaption, ALock);
  AItem.Enabled := FOwner.CanStart and (ALock = '');
end;

function TAtlasTrackerIssuesMenu.MenuIssue(out AIssue: TAtlasTrackerIssue): Boolean;
begin
  AIssue := TAtlasTrackerIssue.Empty;
  Result := (FOwner.Source <> nil) and (FMenuRow >= 0) and (FMenuRow <= High(FOwner.View.Items));
  if Result then
  begin
    AIssue := FOwner.View.Items[FMenuRow];
  end;
end;

procedure TAtlasTrackerIssuesMenu.StartFromMenu(AMode: TAtlasIssueStart);
var
  mItem: TAtlasTrackerIssue;
  mMode: TAtlasIssueStart;
begin
  if FOwner.CanStart and MenuIssue(mItem) and (FOwner.View.LocksOf(FMenuRow).Start = '') then
  begin
    mMode := AMode;
    FOwner.SendIssue(FMenuRow,
      procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
      begin
        ASource.Start(AIssue, mMode);
      end);
  end;
end;

procedure TAtlasTrackerIssuesMenu.MenuPopup(Sender: TObject);
var
  mPosition: TPoint;
begin
  mPosition := FOwner.PaintBox.ScreenToClient(FMenu.PopupPoint);
  FMenuRow := FOwner.HitTest(mPosition.X, mPosition.Y).Index;
  UpdateItems;
end;

procedure TAtlasTrackerIssuesMenu.UpdateItems;
var
  mView: TAtlasIssuesView;
  mItem: TAtlasTrackerIssue;
  mLocks: TAtlasIssueRowLocks;
  mHasItem, mBranching, mConfigured: Boolean;
begin
  mView := FOwner.View.ForRow(FMenuRow);
  mLocks := FOwner.View.LocksOf(FMenuRow);
  mHasItem := MenuIssue(mItem);
  mBranching := (mView.VcsKind = TAtlasVcsKind.Git) or (mView.VcsKind = TAtlasVcsKind.Svn);
  mConfigured := mView.Status <> TAtlasIssuesStatus.NotConfigured;
  FPreviewItem.Visible := mHasItem and mView.Options.Preview;
  FPreviewItem.Default := FPreviewItem.Visible;
  FBrowseItem.Visible := mHasItem;
  FBrowsePullItem.Visible := mHasItem and (mItem.PullRequest.Number > 0);
  FStartBranchItem.Visible := mHasItem and mBranching;
  LockItem(FStartBranchItem, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStartBranch),
    mLocks.Start);
  FStartRememberItem.Visible := mHasItem;
  LockItem(FStartRememberItem, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStartRemember),
    mLocks.Start);
  FReviewItem.Visible := mHasItem and mBranching and not SameText(mItem.Key, mView.Active.Key);
  LockItem(FReviewItem, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewCommand), mLocks.Review);
  FStarItem.ShowFor(FMenuRow, mHasItem, mItem);
  FQueryItem.Visible := mConfigured;
  FQueryItem.Enabled := not mView.Querying;
  FCredentialsItem.Visible := mConfigured and (FOwner.Source <> nil) and FOwner.Source.CanEnterCredentials;
  // „Beenden“ gilt dem Issue des gezeigten Projekts, auch bei „Alle zusammen“.
  FEndItem.Visible := FOwner.View.Active.Active;
end;

procedure TAtlasTrackerIssuesMenu.PreviewClick(Sender: TObject);
begin
  FOwner.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, FMenuRow), False);
end;

procedure TAtlasTrackerIssuesMenu.BrowseClick(Sender: TObject);
begin
  FOwner.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Key, FMenuRow), True);
end;

procedure TAtlasTrackerIssuesMenu.BrowsePullClick(Sender: TObject);
begin
  FOwner.ClickAt(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.PullRequest, FMenuRow));
end;

procedure TAtlasTrackerIssuesMenu.StartBranchClick(Sender: TObject);
begin
  StartFromMenu(TAtlasIssueStart.Branch);
end;

procedure TAtlasTrackerIssuesMenu.StartRememberClick(Sender: TObject);
begin
  StartFromMenu(TAtlasIssueStart.Remember);
end;

procedure TAtlasTrackerIssuesMenu.ReviewClick(Sender: TObject);
var
  mItem: TAtlasTrackerIssue;
begin
  if FOwner.CanStart and MenuIssue(mItem) and (FOwner.View.LocksOf(FMenuRow).Review = '') then
  begin
    FOwner.SendIssue(FMenuRow,
      procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
      begin
        ASource.IssueAction(AIssue, TAtlasIssueAction.Review);
      end);
  end;
end;

procedure TAtlasTrackerIssuesMenu.QueryClick(Sender: TObject);
begin
  FOwner.Send(
    procedure(const ASource: IAtlasIssuesSource)
    begin
      ASource.QueryNow;
    end);
end;

procedure TAtlasTrackerIssuesMenu.CredentialsClick(Sender: TObject);
begin
  FOwner.Send(
    procedure(const ASource: IAtlasIssuesSource)
    begin
      ASource.Credentials;
    end);
end;

procedure TAtlasTrackerIssuesMenu.EndClick(Sender: TObject);
begin
  FOwner.Send(
    procedure(const ASource: IAtlasIssuesSource)
    begin
      ASource.EndActive;
    end);
end;

{ TAtlasTrackerIssuesQueries }

constructor TAtlasTrackerIssuesQueries.Create(AOwner: TAtlasTrackerIssuesView);
begin
  inherited Create;
  FOwner := AOwner;
  // Über der Liste, nur bei Bedarf sichtbar.
  FBar := TPanel.Create(AOwner);
  FBar.Parent := AOwner;
  FBar.Align := alTop;
  FBar.BevelOuter := bvNone;
  FBar.ShowCaption := False;
  FBar.ParentBackground := True;
  FBar.Height := AOwner.ScaleValue(TAtlasTrackerIssuesView.cStatusHeight);
  FBar.Visible := False;
  FMenu := TPopupMenu.Create(AOwner);
  FLabel := TLabel.Create(AOwner);
  FLabel.Parent := FBar;
  FLabel.Align := alRight;
  FLabel.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FLabel, cQueryMargin, cQueryMargin, cQueryMarginRight, 0);
  FLabel.Cursor := crHandPoint;
  FLabel.ShowHint := True;
  FLabel.Hint := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQueryHint);
  TAtlasUiTheme.UseFontColor(FLabel, clHotLight);
  FLabel.Visible := False;
  FLabel.OnClick := LabelClick;
  FProjects := TAtlasTrackerProjectPicker.Create(AOwner, FBar,
    procedure(AKey: string)
    begin
      FOwner.Send(
        procedure(const ASource: IAtlasIssuesSource)
        begin
          ASource.SelectProject(AKey);
        end);
    end,
    procedure
    begin
      FOwner.Send(
        procedure(const ASource: IAtlasIssuesSource)
        begin
          ASource.EditProjects;
        end);
    end);
  FTogether := TAtlasIssuesTogetherBar.Create(AOwner, AOwner,
    procedure(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter)
    begin
      TogetherChanged(AOrder, AFilter);
    end);
end;

destructor TAtlasTrackerIssuesQueries.Destroy;
begin
  // Beschriftungen und Menüs gehören der Ansicht (Owner).
  FTogether.Free;
  FProjects.Free;
  inherited Destroy;
end;

procedure TAtlasTrackerIssuesQueries.TogetherChanged(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
var
  mFilter: TAtlasMergeFilter;
begin
  mFilter := AFilter;
  FOwner.Send(
    procedure(const ASource: IAtlasIssuesSource)
    begin
      ASource.SelectTogether(AOrder, mFilter);
    end);
end;

function TAtlasTrackerIssuesQueries.Height: Integer;
begin
  Result := 0;
  if FBar.Visible then
  begin
    Inc(Result, FBar.Height);
  end;
  if FTogether.Bar.Visible then
  begin
    Inc(Result, FTogether.Bar.Height);
  end;
end;

procedure TAtlasTrackerIssuesQueries.LabelClick(Sender: TObject);
begin
  Fill;
  TAtlasMenus.PopupBelow(FMenu, FLabel);
end;

procedure TAtlasTrackerIssuesQueries.ItemClick(Sender: TObject);
var
  mName: string;
  mIndex: Integer;
begin
  mIndex := TMenuItem(Sender).Tag;
  if (mIndex >= 0) and (mIndex <= High(FOwner.View.Queries)) then
  begin
    mName := FOwner.View.Queries[mIndex].Name;
    FOwner.Send(
      procedure(const ASource: IAtlasIssuesSource)
      begin
        ASource.SelectQuery(mName);
      end);
  end;
end;

procedure TAtlasTrackerIssuesQueries.EditClick(Sender: TObject);
begin
  FOwner.Send(
    procedure(const ASource: IAtlasIssuesSource)
    begin
      ASource.EditQueries;
    end);
end;

procedure TAtlasTrackerIssuesQueries.Update;
var
  mView: TAtlasIssuesView;
  mCount: Integer;
begin
  mView := FOwner.View;
  FLabel.Visible := TAtlasTrackerIssuesText.ShowsQueryPicker(mView);
  FProjects.Update(mView, FOwner.HasWindow);
  FBar.Visible := FLabel.Visible or FProjects.Visible;
  FTogether.Update(mView, FBar, FOwner.HasWindow);
  // Die Beschriftung misst ihren Text: erst mit Fenster (CreateWnd holt UpdateContent nach).
  if FLabel.Visible and FOwner.HasWindow then
  begin
    mCount := -1;
    if mView.QueryIndex <= High(mView.QueryCounts) then
    begin
      mCount := mView.QueryCounts[mView.QueryIndex];
    end;
    FLabel.Caption := TAtlasTrackerIssuesText.QueryCaption(mView.Queries[mView.QueryIndex].Name, mCount) + ' ' +
      #$25BE;
  end;
end;

procedure TAtlasTrackerIssuesQueries.Fill;
var
  mView: TAtlasIssuesView;
  mIndex, mCount: Integer;
  mItem: TMenuItem;
begin
  mView := FOwner.View;
  FMenu.Items.Clear;
  for mIndex := 0 to High(mView.Queries) do
  begin
    mCount := -1;
    if mIndex <= High(mView.QueryCounts) then
    begin
      mCount := mView.QueryCounts[mIndex];
    end;
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := TAtlasTrackerIssuesText.QueryCaption(mView.Queries[mIndex].Name, mCount);
    mItem.RadioItem := True;
    mItem.Checked := mIndex = mView.QueryIndex;
    mItem.Tag := mIndex;
    mItem.OnClick := ItemClick;
    FMenu.Items.Add(mItem);
  end;
  mItem := TMenuItem.Create(FMenu);
  mItem.Caption := cMenuLine;
  FMenu.Items.Add(mItem);
  mItem := TMenuItem.Create(FMenu);
  mItem.Caption := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQueriesEdit);
  mItem.OnClick := EditClick;
  FMenu.Items.Add(mItem);
end;

{ TAtlasTrackerIssuesView }

constructor TAtlasTrackerIssuesView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FView := Default(TAtlasIssuesView);
  FPainter := TAtlasTrackerIssuesPainter.Create(Self);
  // Klappliste der Abfragen (#1262) über der Liste.
  FQueries := TAtlasTrackerIssuesQueries.Create(Self);
  FBox := TAtlasStyledCanvas.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.ShowHint := True;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseMove := BoxMouseMove;
  FBox.OnMouseUp := BoxMouseUp;
  FMenus := TAtlasTrackerIssuesMenu.Create(Self);
  FBox.PopupMenu := FMenus.Menu;
end;

destructor TAtlasTrackerIssuesView.Destroy;
begin
  // Steuerelemente und Menüs gehören der Ansicht (Owner) und gehen mit inherited; die Helfer nur sich selbst.
  FreeAndNil(FMenus);
  FreeAndNil(FQueries);
  FreeAndNil(FPainter);
  inherited;
end;

procedure TAtlasTrackerIssuesView.SetSource(const AValue: IAtlasIssuesSource);
begin
  FSource := AValue;
  FRules := nil;
  if FSource <> nil then
  begin
    FRules := FSource.Rules;
  end;
  SourceChanged(FSource);
end;

function TAtlasTrackerIssuesView.Reviews(AIndex: Integer): Boolean;
begin
  Result := (FRules <> nil) and (AIndex >= 0) and (AIndex < Length(FView.Items)) and
    FRules.Reviews(FView.ForRow(AIndex), FView.Items[AIndex]);
end;

function TAtlasTrackerIssuesView.Fields(const AIssue: TAtlasTrackerIssue): TArray<string>;
begin
  Result := nil;
  if FRules <> nil then
  begin
    Result := FRules.Fields(AIssue);
  end;
end;

function TAtlasTrackerIssuesView.BodyHeight: Integer;
begin
  Result := FPainter.Height + FQueries.Height;
end;

procedure TAtlasTrackerIssuesView.UpdateContent;
var
  mOldHeight: Integer;
begin
  if not HasWindow then
  begin
    Exit;
  end;
  mOldHeight := BodyHeight;
  FView := Default(TAtlasIssuesView);
  if FSource <> nil then
  begin
    FView := FSource.View;
  end;
  FPainter.Reset(Length(FView.Items));
  FHintKey := '';
  FQueries.Update;
  FBox.Invalidate;
  inherited;
  if mOldHeight <> BodyHeight then
  begin
    HeightChanged;
  end;
end;

procedure TAtlasTrackerIssuesView.BoxPaint(Sender: TObject);
begin
  FPainter.Paint(FBox.Canvas);
end;

procedure TAtlasTrackerIssuesView.BoxMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
var
  mHit: TAtlasIssuesHit;
  mKey: string;
begin
  mHit := HitTest(AX, AY);
  if TAtlasTrackerIssuesText.Clickable(FRules, FView, mHit) then
  begin
    FBox.Cursor := crHandPoint;
  end
  else
  begin
    FBox.Cursor := crDefault;
  end;
  mKey := Format(cHintKeyFormat, [Ord(mHit.Kind), mHit.Index], TFormatSettings.Invariant);
  if mKey <> FHintKey then
  begin
    FHintKey := mKey;
    FBox.Hint := TAtlasTrackerIssuesText.HintAt(FRules, FView, mHit);
    Application.CancelHint;
  end;
end;

procedure TAtlasTrackerIssuesView.BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX,
  AY: Integer);
begin
  if Button = mbLeft then
  begin
    ClickAt(HitTest(AX, AY), ssCtrl in Shift);
  end;
end;

procedure TAtlasTrackerIssuesView.ClickIssue(const AHit: TAtlasIssuesHit; ABrowse: Boolean);
var
  mPreview: Boolean;
  mMode: TAtlasIssueStart;
begin
  mPreview := FView.Options.Preview;
  // Leerraum und Zeilentext lösen ohne Vorschau nichts aus; sie zeigen nur den Hinweis (BoxMouseMove).
  if (AHit.Kind in [TAtlasIssuesHitKind.Row, TAtlasIssuesHitKind.Key]) and mPreview and not ABrowse then
  begin
    SendIssue(AHit.Index,
      procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
      begin
        ASource.Preview(AIssue);
      end);
  end
  else if (AHit.Kind = TAtlasIssuesHitKind.Key) or ((AHit.Kind = TAtlasIssuesHitKind.Row) and ABrowse and mPreview) then
  begin
    SendIssue(AHit.Index,
      procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
      begin
        ASource.Browse(AIssue);
      end);
  end
  else if AHit.Kind = TAtlasIssuesHitKind.PullRequest then
  begin
    SendIssue(AHit.Index,
      procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
      begin
        ASource.BrowsePullRequest(AIssue);
      end);
  end
  else if (AHit.Kind = TAtlasIssuesHitKind.Start) and CanStart and not Reviews(AHit.Index) and
    (FView.LocksOf(AHit.Index).Start = '') then
  begin
    mMode := FView.ForRow(AHit.Index).Options.Start;
    SendIssue(AHit.Index,
      procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
      begin
        ASource.Start(AIssue, mMode);
      end);
  end
  else
  begin
    ClickReopened(AHit);
  end;
end;

procedure TAtlasTrackerIssuesView.ClickReopened(const AHit: TAtlasIssuesHit);
var
  mAction: TAtlasIssueAction;
  mLock: string;
begin
  mLock := '';
  // Wieder geöffnet (#2127): Weiterarbeiten, Gelesen, Grund in der Vorschau; „Prüfen …“ (#2126) im Prüfzustand.
  case AHit.Kind of
    TAtlasIssuesHitKind.Start:
      if Reviews(AHit.Index) then
      begin
        mAction := TAtlasIssueAction.Review;
        mLock := FView.LocksOf(AHit.Index).Review;
      end
      else
      begin
        Exit;
      end;
    TAtlasIssuesHitKind.Continue:
      begin
        mAction := TAtlasIssueAction.Continue;
        mLock := FView.LocksOf(AHit.Index).Resume;
      end;
    TAtlasIssuesHitKind.Dismiss:
      mAction := TAtlasIssueAction.Dismiss;
    TAtlasIssuesHitKind.Reason:
      mAction := TAtlasIssueAction.Reason;
  else
    Exit;
  end;
  if (mLock <> '') or ((mAction in [TAtlasIssueAction.Continue, TAtlasIssueAction.Review]) and not CanStart) then
  begin
    Exit;
  end;
  SendIssue(AHit.Index,
    procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
    begin
      ASource.IssueAction(AIssue, mAction);
    end);
end;

class procedure TAtlasTrackerIssuesView.Post(const AAction: TThreadProcedure);
begin
  // Die Quelle füllt den Bereich danach neu: nicht im eigenen Maus- bzw. Menüereignis.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tracker, AAction);
end;

function TAtlasTrackerIssuesView.HitTest(AX, AY: Integer): TAtlasIssuesHit;
begin
  Result := FPainter.HitTest(AX, AY);
end;

procedure TAtlasTrackerIssuesView.ClickAt(const AHit: TAtlasIssuesHit);
begin
  ClickAt(AHit, False);
end;

procedure TAtlasTrackerIssuesView.ClickAt(const AHit: TAtlasIssuesHit; ABrowse: Boolean);
begin
  case AHit.Kind of
    TAtlasIssuesHitKind.Assign:
      Send(
        procedure(const ASource: IAtlasIssuesSource)
        begin
          ASource.AssignProject;
        end);
    TAtlasIssuesHitKind.Filter:
      Send(
        procedure(const ASource: IAtlasIssuesSource)
        begin
          ASource.ClearFilter;
        end);
  else
    if (FSource <> nil) and (AHit.Index >= 0) and (AHit.Index <= High(FView.Items)) then
    begin
      ClickIssue(AHit, ABrowse);
    end;
  end;
end;

function TAtlasTrackerIssuesView.CanStart: Boolean;
begin
  Result := (FSource <> nil) and not FView.Starting;
end;

procedure TAtlasTrackerIssuesView.Send(const AAction: TAtlasIssuesAction);
var
  mSource: IAtlasIssuesSource;
  mAction: TAtlasIssuesAction;
begin
  mSource := FSource;
  mAction := AAction;
  if mSource <> nil then
  begin
    Post(
      procedure
      begin
        mAction(mSource);
      end);
  end;
end;

procedure TAtlasTrackerIssuesView.SendIssue(AIndex: Integer; const AAction: TAtlasIssuesItemAction);
var
  mItem: TAtlasTrackerIssue;
  mAction: TAtlasIssuesItemAction;
begin
  if (AIndex >= 0) and (AIndex <= High(FView.Items)) then
  begin
    mItem := FView.Items[AIndex];
    mAction := AAction;
    Send(
      procedure(const ASource: IAtlasIssuesSource)
      begin
        mAction(ASource, mItem);
      end);
  end;
end;

end.
