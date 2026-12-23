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
/// Priorität, Sprint); vorn in dieser Zeile der Zuständige als kleiner Kreis
/// (#2455, nur mit issues.avatars und bekannter Person) und vor den Feldern die
/// Stimmen „▲ 7“ (#2457), beides nennt auch der Hinweis der Zeile. Trifft ein
/// Bild ein, wird nur neu gezeichnet (AvatarsChanged).
/// Rechts „Beginnen“ über beide Zeilen. Über der Liste nur
/// bei Bedarf eine Zeile zum Stand (wird abgefragt, Fehler, „Stand vom …“),
/// darunter die Fußzeile bzw. der Hinweis nach „Beginnen“. Kontextmenü: Im
/// Browser öffnen, Pull-Request im Browser, Beginnen, Nur merken, Tracker jetzt
/// abfragen, Nach Stimmen sortieren (#2457), Zugang hinterlegen, Aktuelles
/// Issue beenden.
/// Ohne Tracker (weder .atlas noch Zuordnung, #1261) ist die Fußzeile der Link
/// „Kein Tracker für dieses Projekt – zuordnen …“ (AssignProject).
/// Abfragen (#1262): rechts in der ersten Zeile die Klappliste „Mir zugewiesen
/// (3) ▾“ mit den passenden Abfragen samt Trefferzahl der letzten Abfrage und
/// „Abfragen bearbeiten …“ (issues.queryPicker aus: keine Klappliste);
/// gespeicherte Suchen des Trackers stehen dahinter (TAtlasIssuesQueryMenu). Unter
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
/// Auswählen (#3804, TAtlasIssuesPickBar): Mit „Auswählen“ zeigt jede Zeile ein Kästchen; ein Klick hakt sie an,
/// „Befehl …“ in der Leiste darüber ändert alle ausgewählten Issues.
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
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionBar,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Text,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.QueryMenu,
  Atlas.IDE.Tracker.Issues.Hosting.QueryNarrow,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Together,
  Atlas.IDE.Tracker.Issues.Hosting.ProjectPicker,
  Atlas.IDE.Tracker.Issues.Hosting.TileView,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView;

type
  TAtlasTrackerIssuesView = class;

  /// <summary>Aktion der Quelle, nach dem eigenen Ereignis ausgeführt.</summary>
  TAtlasIssuesAction = reference to procedure(const ASource: IAtlasIssuesSource);
  /// <summary>Aktion der Quelle mit dem Issue AIssue, nach dem eigenen Ereignis ausgeführt.</summary>
  TAtlasIssuesItemAction = reference to procedure(const ASource: IAtlasIssuesSource;
    const AIssue: TAtlasTrackerIssue);

  /// <summary>Zeile der Chips beim Zeichnen: Zeichenfläche, nächste linke Kante, Oberkante, rechte Grenze.</summary>
  TAtlasIssuesChipLine = record
    Canvas: TCanvas;
    Left: Integer;
    Top: Integer;
    Limit: Integer;
  end;

  /// <summary>Flächen eines wieder geöffneten Issues (#2127), je Zeile; leer ohne Marke.</summary>
  TAtlasIssuesReopenRects = record
    /// <summary>Grund: der neueste Kommentar.</summary>
    Reason: TArray<TRect>;
    /// <summary>„Weiterarbeiten“.</summary>
    Resume: TArray<TRect>;
    /// <summary>„Gelesen“.</summary>
    Dismiss: TArray<TRect>;
    /// <summary>Leere Flächen für ACount Zeilen.</summary>
    procedure Reset(ACount: Integer);
    /// <summary>Flächen der Zeile AIndex leeren.</summary>
    procedure Clear(AIndex: Integer);
  end;

  /// <summary>Höhen der Zeilen, aufsummiert: einmal je Stand der Ansicht, Auflösung und issues.avatars gerechnet.
  /// </summary>
  TAtlasIssuesRowSums = record
    /// <summary>cScaleProbe in der Auflösung, für die Sums gilt; 0 = noch nicht gerechnet.</summary>
    Scale: Integer;
    /// <summary>Bilder waren eingeschaltet (#2455): Ein Zuständiger allein bringt dann die Zeile mit Chips.</summary>
    Avatars: Boolean;
    /// <summary>Höhe aller Zeilen vor der Zeile des Index; ein Eintrag mehr als Zeilen.</summary>
    Sums: TArray<Integer>;
  end;

  /// <summary>Raster, Zeichnen und Trefferflächen der Liste.</summary>
  TAtlasTrackerIssuesPainter = class
  private
    FOwner: TAtlasTrackerIssuesView;
    FKeyRects: TArray<TRect>;
    FPullRects: TArray<TRect>;
    FStartRects: TArray<TRect>;
    /// <summary>Flächen der wieder geöffneten Issues (#2127).</summary>
    FReopened: TAtlasIssuesReopenRects;
    /// <summary>Link „zuordnen …“ in der Fußzeile; leer ohne.</summary>
    FAssignRect: TRect;
    /// <summary>Zeile „Gefiltert: … · alle zeigen“ (#1277); leer ohne Filter.</summary>
    FFilterRect: TRect;
    /// <summary>Tags der Zeilen als farbige Chips (#3803).</summary>
    FTags: TAtlasIssuesTagChips;
    /// <summary>Höhen der Zeilen für RowTop.</summary>
    FSums: TAtlasIssuesRowSums;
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
    /// <summary>Zuständigen von AIssue (#2455) als Kreis vorn in die Zeile ALine zeichnen, wenn er bekannt ist und
    /// der Platz reicht.</summary>
    procedure PaintPerson(var ALine: TAtlasIssuesChipLine; const AIssue: TAtlasTrackerIssue);
    /// <summary>Zweite Zeile: Zuständiger, Chips in der Reihenfolge von TAtlasTrackerIssuesText.Chips, Tags in ihren
    /// Farben (#3803), dann Pull Request mit CI-Ampel.</summary>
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
    FQueryItem: TMenuItem;
    FCredentialsItem: TMenuItem;
    FEndItem: TMenuItem;
    FVotesItem: TMenuItem;
    /// <summary>Zeile und Issue, denen das Menü gilt.</summary>
    FTarget: TAtlasIssuesMenuTarget;
    /// <summary>Zeile AValue und ihr Issue merken.</summary>
    procedure SetMenuRow(AValue: Integer);
    /// <summary>Eintrag ACaption mit Klick AClick anlegen.</summary>
    function AddItem(const ACaption: string; const AClick: TNotifyEvent): TMenuItem;
    /// <summary>AAction für das Issue des Menüs; nichts ohne.</summary>
    procedure SendMenuItem(const AAction: TAtlasIssuesItemAction);
    /// <summary>Beschriftung ACaption und Bedienbarkeit von AItem; mit dem Grund ALock (#2437) gesperrt.</summary>
    procedure LockItem(AItem: TMenuItem; const ACaption, ALock: string);
    /// <summary>Menü öffnet sich: Zeile unter der Maus merken.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Vorschau des Issues zeigen.</summary>
    procedure PreviewClick(Sender: TObject);
    /// <summary>Issue im Browser öffnen.</summary>
    procedure BrowseClick(Sender: TObject);
    /// <summary>Pull Request im Browser öffnen.</summary>
    procedure BrowsePullClick(Sender: TObject);
    /// <summary>Issue der Zeile beginnen: mit eigenem Branch oder, über StartRememberItem, nur gemerkt.</summary>
    procedure StartClick(Sender: TObject);
    /// <summary>Issue prüfen.</summary>
    procedure ReviewClick(Sender: TObject);
    /// <summary>Abfrage jetzt ausführen.</summary>
    procedure QueryClick(Sender: TObject);
    /// <summary>Sortierung nach Stimmen (#2457) ein- bzw. ausschalten.</summary>
    procedure VotesClick(Sender: TObject);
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
    /// <summary>Eintrag Abfrage.</summary>
    property QueryItem: TMenuItem read FQueryItem;
    /// <summary>„Nach Stimmen sortieren“ (#2457): bei gezeigten Stimmen, nicht bei „Alle zusammen“ (eigene Zeile
    /// „Sortierung“).</summary>
    property VotesItem: TMenuItem read FVotesItem;
    /// <summary>Eintrag Zugang.</summary>
    property CredentialsItem: TMenuItem read FCredentialsItem;
    /// <summary>Eintrag Beenden.</summary>
    property EndItem: TMenuItem read FEndItem;
    /// <summary>Zeile, zu der das Menü gehört.</summary>
    property MenuRow: Integer read FTarget.Row write SetMenuRow;
  end;

  /// <summary>Klappliste der Abfragen (#1262) rechts in der ersten Zeile; die Titelzeile gehört der Seite.</summary>
  TAtlasTrackerIssuesQueries = class
  private
    FOwner: TAtlasTrackerIssuesView;
    FBar: TPanel;
    FLabel: TLabel;
    /// <summary>Klappliste: eigene Abfragen und gespeicherte Suchen.</summary>
    FMenu: TAtlasIssuesQueryMenu;
    FProjects: TAtlasTrackerProjectPicker;
    FTogether: TAtlasIssuesTogetherBar;
    /// <summary>Zeile „Zusätzlich filtern“ (#2438).</summary>
    FNarrow: TAtlasIssuesNarrowBar;
    /// <summary>Auswahl für einen Befehl auf mehrere Issues (#3804).</summary>
    FPick: TAtlasIssuesPickBar;
    /// <summary>Klick auf die Beschriftung: Menü der Abfragen öffnen.</summary>
    procedure LabelClick(Sender: TObject);
    /// <summary>Was die Einträge der Klappliste bei der Quelle auslösen.</summary>
    function MenuActions: TAtlasIssuesQueryActions;
    /// <summary>Werkzeuge der jetzigen Quelle; nil ohne Quelle.</summary>
    function CurrentTools: IAtlasIssuesTools;
    /// <summary>Was die Zeile „Zusätzlich filtern“ bei der Quelle auslöst.</summary>
    function NarrowActions: TAtlasIssuesNarrowActions;
    /// <summary>Was die Auswahl bei der Quelle auslöst.</summary>
    function PickActions: TAtlasIssuesPickActions;
    /// <summary>Menü der Abfragen.</summary>
    function GetMenu: TPopupMenu;
    /// <summary>Sortierung AOrder und Filter AFilter an die Quelle geben.</summary>
    procedure TogetherChanged(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
  public
    /// <summary>Wahl der Abfrage im Bereich AOwner.</summary>
    constructor Create(AOwner: TAtlasTrackerIssuesView);
    destructor Destroy; override;
    /// <summary>Sichtbarkeit und Beschriftung nach dem Stand der Ansicht.</summary>
    procedure Update;
    /// <summary>Klappliste füllen (auch für Tests): passende Abfragen, die gewählte mit Haken, gespeicherte Suchen
    /// des Trackers (#2439), dann „Abfragen bearbeiten …“.</summary>
    procedure Fill;
    /// <summary>Höhe der sichtbaren Zeilen über der Liste.</summary>
    function Height: Integer;
    /// <summary>Zeile über der Liste.</summary>
    property Bar: TPanel read FBar;
    /// <summary>Beschriftung der Abfrage.</summary>
    property QueryLabel: TLabel read FLabel;
    /// <summary>Menü der Abfragen.</summary>
    property QueryMenu: TPopupMenu read GetMenu;
    /// <summary>Klappliste „Tracker-Projekt“ (#1927) links in derselben Zeile.</summary>
    property Projects: TAtlasTrackerProjectPicker read FProjects;
    /// <summary>Zeile „Filter“ und „Sortierung“ bei „Alle zusammen“ (#2645).</summary>
    property Together: TAtlasIssuesTogetherBar read FTogether;
    /// <summary>Zeile „Zusätzlich filtern“ (#2438).</summary>
    property Narrow: TAtlasIssuesNarrowBar read FNarrow;
    /// <summary>Auswahl für einen Befehl auf mehrere Issues (#3804).</summary>
    property Pick: TAtlasIssuesPickBar read FPick;
  end;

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
    FBox: TAtlasPickCanvas;
    FView: TAtlasIssuesView;
    FPainter: TAtlasTrackerIssuesPainter;
    FMenus: TAtlasTrackerIssuesMenu;
    FQueries: TAtlasTrackerIssuesQueries;
    FHintKey: string;
    /// <summary>Zuletzt gemeldete Höhe: Sie ändert sich auch mit der Breite (die Leiste der Auswahl bricht um) und mit
    /// issues.avatars; ReportHeight meldet das.</summary>
    FShownHeight: Integer;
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
    /// <summary>Klick auf einen Tag-Chip (#3803): nur noch Issues mit diesem Tag aus dem Tracker der Zeile.</summary>
    procedure ClickTag(const AHit: TAtlasIssuesHit);
    /// <summary>Klick in die Zeile eines wieder geöffneten Issues.</summary>
    procedure ClickReopened(const AHit: TAtlasIssuesHit);
    /// <summary>Die Höhe melden, wenn sie anders ist als zuletzt gemeldet.</summary>
    procedure ReportHeight;
    /// <summary>Bild eingetroffen oder issues.avatars umgeschaltet (#2455): neu zeichnen und nur eine andere Höhe
    /// melden.</summary>
    procedure AvatarsChanged;
    /// <summary>AAction später im Hauptthread ausführen, nicht im eigenen Ereignis.</summary>
    class procedure Post(const AAction: TThreadProcedure); static;
  protected
    /// <summary>Meldet eine andere Höhe, wenn die neue Breite die Zeilen über der Liste anders umbricht.</summary>
    procedure Resize; override;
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
    /// <summary>AAction mit der Quelle und AIssue.</summary>
    procedure SendItem(const AIssue: TAtlasTrackerIssue; const AAction: TAtlasIssuesItemAction);
    /// <summary>Quelle der Issues.</summary>
    property Source: IAtlasIssuesSource read FSource write SetSource;
    /// <summary>Regeln der Quelle; nil ohne Quelle.</summary>
    property Rules: IAtlasMyIssuesRules read FRules;
    /// <summary>Gezeigter Stand.</summary>
    property View: TAtlasIssuesView read FView;
    /// <summary>Zeichenfläche.</summary>
    property PaintBox: TAtlasPickCanvas read FBox;
    /// <summary>Zeichnen.</summary>
    property Painter: TAtlasTrackerIssuesPainter read FPainter;
    /// <summary>Kontextmenü.</summary>
    property Menus: TAtlasTrackerIssuesMenu read FMenus;
    /// <summary>Wahl der Abfrage.</summary>
    property Queries: TAtlasTrackerIssuesQueries read FQueries;
  end;

implementation

uses
  System.UITypes,
  System.Math,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Theme.Service;

const
  cMenuLine = '-';
  cHintKeyFormat = '%d:%d:%d';
  /// <summary>Ränder der Klappliste (links, oben, rechts).</summary>
  cQueryMargin = 4;
  cGroupTextOffset = 3;
  cQueryMarginRight = 6;
  /// <summary>Skaliert verrät dieses Maß die Auflösung (TAtlasIssuesRowSums).</summary>
  cScaleProbe = 96;

function Inside(const ARects: TArray<TRect>; AIndex: Integer; const APoint: TPoint): Boolean;
begin
  Result := (AIndex <= High(ARects)) and not ARects[AIndex].IsEmpty and ARects[AIndex].Contains(APoint);
end;

/// <summary>Steht der Zuständige von AIssue als Kreis in der Zeile? Nur mit issues.avatars und bekannter Person.
/// </summary>
function ShowsPerson(const AIssue: TAtlasTrackerIssue): Boolean;
begin
  Result := TAtlasAvatarPainter.Enabled and (AIssue.AssigneeUser.Login <> '');
end;

/// <summary>Farbe eines Chips der Art AKind auf AControl.</summary>
function ChipColor(AControl: TControl; AKind: TAtlasIssuesChipKind): TColor;
begin
  case AKind of
    TAtlasIssuesChipKind.Source:
      Result := TAtlasUiTheme.SystemColor(AControl, clHotLight);
    TAtlasIssuesChipKind.Reopened:
      Result := TAtlasTrackerIssuesText.cYellowColor;
    TAtlasIssuesChipKind.Active:
      Result := TAtlasUiTheme.SystemColor(AControl, clHighlight);
  else
    Result := TAtlasUiTheme.SystemColor(AControl, clGrayText);
  end;
end;

{ TAtlasIssuesReopenRects }

procedure TAtlasIssuesReopenRects.Reset(ACount: Integer);
begin
  Reason := nil;
  Resume := nil;
  Dismiss := nil;
  SetLength(Reason, ACount);
  SetLength(Resume, ACount);
  SetLength(Dismiss, ACount);
end;

procedure TAtlasIssuesReopenRects.Clear(AIndex: Integer);
begin
  Reason[AIndex] := TRect.Empty;
  Resume[AIndex] := TRect.Empty;
  Dismiss[AIndex] := TRect.Empty;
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
  mLeft, mIndent, mDot, mLine: Integer;
begin
  // Kennung grau in Festbreitenschrift, beim Auswählen hinter dem Kästchen.
  mKey := FOwner.View.Items[AIndex].Key;
  mIndent := Scaled(TAtlasTrackerIssuesView.cIndent);
  mLeft := mIndent + FOwner.Queries.Pick.Inset;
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
    ACanvas.Ellipse(Rect((mIndent - mDot) div 2, ATop + (mLine - mDot) div 2, (mIndent + mDot) div 2,
      ATop + (mLine + mDot) div 2));
    ACanvas.Brush.Style := bsClear;
  end;
end;

procedure TAtlasTrackerIssuesPainter.PaintPerson(var ALine: TAtlasIssuesChipLine; const AIssue: TAtlasTrackerIssue);
var
  mSize: Integer;
begin
  mSize := Scaled(TAtlasTrackerIssuesView.cChipHeight);
  if ShowsPerson(AIssue) and (ALine.Left + mSize <= ALine.Limit) then
  begin
    TAtlasAvatarPainter.Paint(ALine.Canvas, Rect(ALine.Left, ALine.Top, ALine.Left + mSize, ALine.Top + mSize),
      AIssue.AssigneeUser, TAtlasUiTheme.WindowColors(FOwner));
    ALine.Left := ALine.Left + mSize + Scaled(TAtlasTrackerIssuesView.cChipGap);
  end;
end;

procedure TAtlasTrackerIssuesPainter.PaintChips(ACanvas: TCanvas; AIndex: Integer;
  const ALine: TAtlasIssuesChipLine);
var
  mView: TAtlasIssuesView;
  mItem: TAtlasTrackerIssue;
  mLine: TAtlasIssuesChipLine;
  mKind: TAtlasIssuesChip;
  mText: string;
  mChip: TRect;
  mPull: Integer;
begin
  mView := FOwner.View.ForRow(AIndex);
  mItem := mView.Items[AIndex];
  mLine := ALine;
  ACanvas.Font.Size := FOwner.Font.Size - 1;
  FPullRects[AIndex] := TRect.Empty;
  PaintPerson(mLine, mItem);
  for mKind in TAtlasTrackerIssuesText.Chips(mView, AIndex, FOwner.Fields(mItem)) do
  begin
    // Gefüllt sind nur die Marken „wieder offen“ (#2127) und „aktuell“.
    PaintChip(mLine, mKind.Text, ChipColor(FOwner, mKind.Kind),
      mKind.Kind in [TAtlasIssuesChipKind.Reopened, TAtlasIssuesChipKind.Active], mChip);
  end;
  mText := TAtlasTrackerIssuesText.PullRequestText(mItem.PullRequest);
  mChip := Rect(mLine.Left, mLine.Top, mLine.Limit, mLine.Top + Scaled(TAtlasTrackerIssuesView.cChipHeight));
  // Viele Tags verdrängen den Pull Request nicht, außer er passt auch allein nicht.
  mPull := ChipWidth(ACanvas, mText);
  if (mText <> '') and (mLine.Left + mPull <= mLine.Limit) then
  begin
    Dec(mChip.Right, mPull + Scaled(TAtlasTrackerIssuesView.cChipGap));
  end;
  mLine.Left := FTags.Paint(FOwner, ACanvas, AIndex, mChip, TAtlasIssuesTagChips.Shown(mView, mItem));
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
  FOwner.Queries.Pick.PaintRow(ACanvas, AIndex, Rect(0, mTop, FOwner.PaintBox.Width, mTop + RowHeight(AIndex)), mLeft,
    mTop + Scaled(TAtlasTrackerIssuesView.cRowPadding) + mLine div 2);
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
  mLeft := mLeft + FOwner.Queries.Pick.Inset + Max(Scaled(TAtlasTrackerIssuesView.cKeyWidth),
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
  FReopened.Clear(AIndex);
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
  mText := TAtlasTrackerIssuesText.ReasonText(AReopen, TAtlasTrackerIssuesText.NowUtc);
  if ALeft < ALimit then
  begin
    FReopened.Reason[AIndex] := Rect(ALeft, ATop, Min(ALeft + ACanvas.TextWidth(mText), ALimit), ATop + mLine);
    ACanvas.TextRect(Rect(ALeft, ATop, ALimit, ATop + mLine), ALeft, ATop + Scaled(2), mText);
  end;
  // Knöpfe „Weiterarbeiten auf …“ (nur mit „Beginnen“ möglich) und „Gelesen“.
  ACanvas.Font.Assign(FOwner.Font);
  mLock := FOwner.View.LocksOf(AIndex).Resume;
  UseButtonColor(ACanvas, FOwner.CanStart and (mLock = ''));
  mText := TAtlasControlLocks.LockedCaption(TAtlasTrackerIssuesText.ContinueText(AReopen), mLock);
  FReopened.Resume[AIndex] := PaintButton(ACanvas, mText, ALeft, ATop + mLine, ALimit);
  UseButtonColor(ACanvas, True);
  if not FReopened.Resume[AIndex].IsEmpty then
  begin
    FReopened.Dismiss[AIndex] := PaintButton(ACanvas,
      TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesReopenedRead), FReopened.Resume[AIndex].Right + mGap,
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
  mText, mPicked: string;
  mTop: Integer;
begin
  mText := TAtlasTrackerIssuesText.FooterText(FOwner.View);
  // Ausgewähltes, das hier nicht steht (#3804).
  mPicked := FOwner.Queries.Pick.FooterText;
  if mPicked <> '' then
  begin
    mText := mPicked;
  end;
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
  mIndex, mTop, mHeight: Integer;
  mGroup: TAtlasIssuesGroup;
  mArea: TRect;
  mNote: string;
begin
  mHeight := Scaled(TAtlasTrackerIssuesView.cStatusHeight);
  for mIndex := 0 to High(FOwner.View.Groups) do
  begin
    mGroup := FOwner.View.Groups[mIndex];
    // Über der ersten Zeile der Gruppe, unter den Köpfen davor; leere Gruppen teilen sich diese Zeile.
    mTop := RowTop(mGroup.First) - (GroupsAbove(mGroup.First) - mIndex) * mHeight;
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
  else if Inside(FReopened.Resume, AIndex, APoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Continue, AIndex);
  end
  else if Inside(FReopened.Dismiss, AIndex, APoint) then
  begin
    Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Dismiss, AIndex);
  end
  else if Inside(FReopened.Reason, AIndex, APoint) then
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
    Result := FTags.HitAt(AIndex, APoint);
  end;
end;

procedure TAtlasTrackerIssuesPainter.Reset(ACount: Integer);
begin
  FKeyRects := nil;
  FPullRects := nil;
  FStartRects := nil;
  FAssignRect := TRect.Empty;
  FFilterRect := TRect.Empty;
  SetLength(FKeyRects, ACount);
  SetLength(FPullRects, ACount);
  SetLength(FStartRects, ACount);
  FReopened.Reset(ACount);
  FTags.Reset(ACount);
  FSums := Default(TAtlasIssuesRowSums);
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
    mIndex := 0;
    while (Result.Kind = TAtlasIssuesHitKind.None) and (mIndex <= High(FOwner.View.Items)) do
    begin
      // RowTop zählt die Köpfe der Gruppen (#1928) mit.
      mTop := RowTop(mIndex);
      if (AY >= mTop) and (AY < mTop + FSums.Sums[mIndex + 1] - FSums.Sums[mIndex]) then
      begin
        Result := HitRow(mIndex, mPoint);
      end;
      Inc(mIndex);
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
  mIndex, mCount: Integer;
begin
  mCount := Length(FOwner.View.Items);
  if (FSums.Scale <> Scaled(cScaleProbe)) or (FSums.Avatars <> TAtlasAvatarPainter.Enabled) or
    (Length(FSums.Sums) <> mCount + 1) then
  begin
    FSums.Scale := Scaled(cScaleProbe);
    FSums.Avatars := TAtlasAvatarPainter.Enabled;
    FSums.Sums := nil;
    SetLength(FSums.Sums, mCount + 1);
    for mIndex := 0 to mCount - 1 do
    begin
      FSums.Sums[mIndex + 1] := FSums.Sums[mIndex] + RowHeight(mIndex);
    end;
  end;
  Result := ListTop + GroupsAbove(AIndex) * Scaled(TAtlasTrackerIssuesView.cStatusHeight) +
    FSums.Sums[EnsureRange(AIndex, 0, mCount)];
end;

/// <summary>Braucht AItem in der Ansicht AView von AOwner die zweite Zeile mit Chips? Zuständiger (#2455) und Stimmen
/// (#2457) brauchen sie auch ohne Felder, ein wieder geöffnetes (#2127) hat sie immer.</summary>
function HasChips(AOwner: TAtlasTrackerIssuesView; const AView: TAtlasIssuesView;
  const AItem: TAtlasTrackerIssue): Boolean;
begin
  // „Alle zusammen“ (#2645): jede Zeile nennt ihre Quelle.
  Result := AView.Together.Active or (AItem.PullRequest.Number > 0) or SameText(AItem.Key, AView.Active.Key) or
    (AItem.Votes > 0) or ShowsPerson(AItem);
  if not Result then
  begin
    Result := (Length(AOwner.Fields(AItem)) > 0) or (Length(TAtlasIssuesTagChips.Shown(AView, AItem)) > 0);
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
    if mReopened or HasChips(FOwner, mView, mItem) then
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

{ TAtlasTrackerIssuesMenu }

constructor TAtlasTrackerIssuesMenu.Create(AOwner: TAtlasTrackerIssuesView);
var
  mLine: TMenuItem;
begin
  inherited Create;
  FOwner := AOwner;
  FTarget := TAtlasIssuesMenuTarget.Create(AOwner.View, -1);
  FMenu := TPopupMenu.Create(AOwner);
  FMenu.OnPopup := MenuPopup;
  FPreviewItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesPreview), PreviewClick);
  FBrowseItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesBrowse), BrowseClick);
  FBrowsePullItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesBrowsePullRequest),
    BrowsePullClick);
  FStartBranchItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStartBranch),
    StartClick);
  FStartRememberItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStartRemember),
    StartClick);
  FReviewItem := AddItem(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewCommand), ReviewClick);
  mLine := TMenuItem.Create(AOwner);
  mLine.Caption := cMenuLine;
  FMenu.Items.Add(mLine);
  FQueryItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQueryNow), QueryClick);
  FVotesItem := AddItem(TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesSortByVotes), VotesClick);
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

procedure TAtlasTrackerIssuesMenu.SetMenuRow(AValue: Integer);
begin
  FTarget := TAtlasIssuesMenuTarget.Create(FOwner.View, AValue);
  FTarget.HasItem := FTarget.HasItem and (FOwner.Source <> nil);
end;

procedure TAtlasTrackerIssuesMenu.SendMenuItem(const AAction: TAtlasIssuesItemAction);
begin
  if FTarget.HasItem then
  begin
    FOwner.SendItem(FTarget.Item, AAction);
  end;
end;

procedure TAtlasTrackerIssuesMenu.StartClick(Sender: TObject);
var
  mMode: TAtlasIssueStart;
begin
  if FOwner.CanStart and (FTarget.LocksIn(FOwner.View).Start = '') then
  begin
    mMode := TAtlasIssueStart.Branch;
    if Sender = FStartRememberItem then
    begin
      mMode := TAtlasIssueStart.Remember;
    end;
    SendMenuItem(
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
  MenuRow := FOwner.HitTest(mPosition.X, mPosition.Y).Index;
  UpdateItems;
end;

procedure TAtlasTrackerIssuesMenu.UpdateItems;
var
  mView: TAtlasIssuesView;
  mLocks: TAtlasIssueRowLocks;
  mBranching, mConfigured: Boolean;
begin
  mView := FOwner.View.ForRow(FTarget.Row);
  mLocks := FTarget.LocksIn(FOwner.View);
  mBranching := TAtlasTrackerIssuesText.CanBranch(mView);
  mConfigured := mView.Status <> TAtlasIssuesStatus.NotConfigured;
  FPreviewItem.Visible := FTarget.HasItem and mView.Options.Preview;
  FPreviewItem.Default := FPreviewItem.Visible;
  FBrowseItem.Visible := FTarget.HasItem;
  FBrowsePullItem.Visible := FTarget.HasItem and (FTarget.Item.PullRequest.Number > 0);
  FStartBranchItem.Visible := FTarget.HasItem and mBranching;
  LockItem(FStartBranchItem, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStartBranch),
    mLocks.Start);
  FStartRememberItem.Visible := FTarget.HasItem;
  LockItem(FStartRememberItem, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStartRemember),
    mLocks.Start);
  FReviewItem.Visible := FTarget.HasItem and mBranching and not SameText(FTarget.Item.Key, mView.Active.Key);
  LockItem(FReviewItem, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewCommand), mLocks.Review);
  FQueryItem.Visible := mConfigured;
  FQueryItem.Enabled := not mView.Querying;
  FVotesItem.Visible := mConfigured and FOwner.View.OffersVotes and not FOwner.View.Together.Active;
  FVotesItem.Checked := FOwner.View.Together.Order = TAtlasMergeOrder.Votes;
  FCredentialsItem.Visible := mConfigured and (FOwner.Source <> nil) and FOwner.Source.CanEnterCredentials;
  // „Beenden“ gilt dem Issue des gezeigten Projekts, auch bei „Alle zusammen“.
  FEndItem.Visible := FOwner.View.Active.Active;
end;

procedure TAtlasTrackerIssuesMenu.PreviewClick(Sender: TObject);
begin
  SendMenuItem(
    procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
    begin
      ASource.Preview(AIssue);
    end);
end;

procedure TAtlasTrackerIssuesMenu.BrowseClick(Sender: TObject);
begin
  SendMenuItem(
    procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
    begin
      ASource.Browse(AIssue);
    end);
end;

procedure TAtlasTrackerIssuesMenu.BrowsePullClick(Sender: TObject);
begin
  SendMenuItem(
    procedure(const ASource: IAtlasIssuesSource; const AIssue: TAtlasTrackerIssue)
    begin
      ASource.BrowsePullRequest(AIssue);
    end);
end;

procedure TAtlasTrackerIssuesMenu.ReviewClick(Sender: TObject);
begin
  if FOwner.CanStart and (FTarget.LocksIn(FOwner.View).Review = '') then
  begin
    SendMenuItem(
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

procedure TAtlasTrackerIssuesMenu.VotesClick(Sender: TObject);
var
  mOrder: TAtlasMergeOrder;
begin
  mOrder := TAtlasMergeOrder.Votes;
  if FOwner.View.Together.Order = TAtlasMergeOrder.Votes then
  begin
    mOrder := TAtlasMergeOrder.Updated;
  end;
  FOwner.Queries.TogetherChanged(mOrder, FOwner.View.Together.Filter);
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
  FMenu := TAtlasIssuesQueryMenu.Create(AOwner, MenuActions);
  FLabel := TLabel.Create(AOwner);
  FLabel.ShowAccelChar := False;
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
  FNarrow := TAtlasIssuesNarrowBar.Create(AOwner, AOwner, NarrowActions);
  FPick := TAtlasIssuesPickBar.Create(AOwner, FBar, PickActions);
end;

destructor TAtlasTrackerIssuesQueries.Destroy;
begin
  // Beschriftungen und Menüs gehören der Ansicht (Owner).
  FPick.Free;
  FNarrow.Free;
  FTogether.Free;
  FProjects.Free;
  FMenu.Free;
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
  if FNarrow.Bar.Visible then
  begin
    Inc(Result, FNarrow.Bar.Height);
  end;
  Inc(Result, FPick.Height);
end;

procedure TAtlasTrackerIssuesQueries.LabelClick(Sender: TObject);
begin
  Fill;
  TAtlasMenus.PopupBelow(FMenu.Menu, FLabel);
end;

function TAtlasTrackerIssuesQueries.GetMenu: TPopupMenu;
begin
  Result := FMenu.Menu;
end;

function TAtlasTrackerIssuesQueries.MenuActions: TAtlasIssuesQueryActions;
begin
  Result.Select :=
    procedure(AKey: string)
    begin
      FOwner.Send(
        procedure(const ASource: IAtlasIssuesSource)
        begin
          ASource.SelectQuery(AKey);
        end);
    end;
  Result.TakeOver :=
    procedure(AKey: string)
    begin
      FOwner.Send(
        procedure(const ASource: IAtlasIssuesSource)
        begin
          ASource.Tools.TakeOver(AKey);
        end);
    end;
  Result.Narrow :=
    procedure
    begin
      FNarrow.Open;
    end;
  Result.Edit :=
    procedure
    begin
      FOwner.Send(
        procedure(const ASource: IAtlasIssuesSource)
        begin
          ASource.Tools.EditQueries;
        end);
    end;
end;

function TAtlasTrackerIssuesQueries.CurrentTools: IAtlasIssuesTools;
begin
  Result := nil;
  if FOwner.Source <> nil then
  begin
    Result := FOwner.Source.Tools;
  end;
end;

function TAtlasTrackerIssuesQueries.NarrowActions: TAtlasIssuesNarrowActions;
begin
  Result.Apply :=
    procedure(AText: string)
    begin
      FOwner.Send(
        procedure(const ASource: IAtlasIssuesSource)
        begin
          ASource.Tools.Narrow(AText);
        end);
    end;
  Result.Tools :=
    function: IAtlasIssuesTools
    begin
      Result := CurrentTools;
    end;
  Result.Changed :=
    procedure
    begin
      FOwner.UpdateContent;
    end;
end;

/// <summary>Arbeit AWork der Auswahl als Aktion der Quelle.</summary>
function PickAction(const AWork: TAtlasIssuesPickWork): TAtlasIssuesAction;
var
  mWork: TAtlasIssuesPickWork;
begin
  mWork := AWork;
  Result :=
    procedure(const ASource: IAtlasIssuesSource)
    begin
      mWork(ASource.Tools.Bulk);
    end;
end;

function TAtlasTrackerIssuesQueries.PickActions: TAtlasIssuesPickActions;
begin
  Result.Tools :=
    function: IAtlasIssuesTools
    begin
      Result := CurrentTools;
    end;
  Result.Later :=
    procedure(AWork: TAtlasIssuesPickWork)
    begin
      FOwner.Send(PickAction(AWork));
    end;
  Result.Changed :=
    procedure
    begin
      FOwner.UpdateContent;
    end;
end;

procedure TAtlasTrackerIssuesQueries.Update;
var
  mView: TAtlasIssuesView;
  mCount: Integer;
begin
  mView := FOwner.View;
  FLabel.Visible := TAtlasTrackerIssuesText.ShowsQueryPicker(mView);
  FProjects.Update(mView, FOwner.HasWindow);
  FPick.Update(mView);
  FBar.Visible := FLabel.Visible or FProjects.Visible or FPick.Parts.Choose.Visible;
  FTogether.Update(mView, FBar, FOwner.HasWindow);
  FNarrow.Update(mView, FBar);
  FPick.Place(Height - FPick.Height);
  // Die Beschriftung misst ihren Text: erst mit Fenster (CreateWnd holt UpdateContent nach).
  if FLabel.Visible and FOwner.HasWindow then
  begin
    mCount := -1;
    if mView.QueryIndex <= High(mView.QueryCounts) then
    begin
      mCount := mView.QueryCounts[mView.QueryIndex];
    end;
    FLabel.Caption := TAtlasTrackerIssuesText.QueryCaption(mView.Queries[mView.QueryIndex].Name, mCount,
      mView.QueryCountsExact) + ' ' + #$25BE;
  end;
end;

procedure TAtlasTrackerIssuesQueries.Fill;
begin
  FMenu.Fill(FOwner.View);
end;

{ TAtlasTrackerIssuesView }

constructor TAtlasTrackerIssuesView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FView := Default(TAtlasIssuesView);
  FPainter := TAtlasTrackerIssuesPainter.Create(Self);
  // Klappliste der Abfragen (#1262) über der Liste.
  FQueries := TAtlasTrackerIssuesQueries.Create(Self);
  FBox := TAtlasPickCanvas.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.ShowHint := True;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseMove := BoxMouseMove;
  FBox.OnMouseUp := BoxMouseUp;
  FMenus := TAtlasTrackerIssuesMenu.Create(Self);
  FBox.PopupMenu := FMenus.Menu;
  FQueries.Pick.Canvas := FBox;
  TAtlasAvatarPainter.Listen(Self,
    procedure
    begin
      AvatarsChanged;
    end);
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
    Result := FRules.Fields(FView, AIssue);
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
  FShownHeight := BodyHeight;
  if mOldHeight <> FShownHeight then
  begin
    HeightChanged;
  end;
end;

procedure TAtlasTrackerIssuesView.ReportHeight;
begin
  if BodyHeight <> FShownHeight then
  begin
    FShownHeight := BodyHeight;
    HeightChanged;
  end;
end;

procedure TAtlasTrackerIssuesView.AvatarsChanged;
begin
  // Ohne Fenster holt UpdateContent alles nach.
  if HasWindow then
  begin
    FBox.Invalidate;
    ReportHeight;
  end;
end;

procedure TAtlasTrackerIssuesView.Resize;
begin
  inherited Resize;
  // Auch im geerbten Konstruktor gerufen: Da gibt es die Teile noch nicht.
  if (FQueries <> nil) and HandleAllocated then
  begin
    ReportHeight;
  end;
end;

procedure TAtlasTrackerIssuesView.BoxPaint(Sender: TObject);
begin
  FPainter.Paint(FBox.Canvas);
end;

procedure TAtlasTrackerIssuesView.BoxMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
var
  mHit: TAtlasIssuesHit;
  mKey, mHint: string;
  mClickable: Boolean;
begin
  mHit := HitTest(AX, AY);
  if FQueries.Pick.Takes(mHit) then
  begin
    mHint := FQueries.Pick.LockText(mHit.Index);
    mClickable := mHint = '';
  end
  else
  begin
    mHint := TAtlasTrackerIssuesText.HintAt(FRules, FView, mHit);
    mClickable := TAtlasTrackerIssuesText.Clickable(FRules, FView, mHit);
  end;
  if mClickable then
  begin
    FBox.Cursor := crHandPoint;
  end
  else
  begin
    FBox.Cursor := crDefault;
  end;
  mKey := Format(cHintKeyFormat, [Ord(mHit.Kind), mHit.Index, mHit.Tag], TFormatSettings.Invariant);
  if mKey <> FHintKey then
  begin
    FHintKey := mKey;
    FBox.Hint := mHint;
    Application.CancelHint;
  end;
end;

procedure TAtlasTrackerIssuesView.BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX,
  AY: Integer);
var
  mHit: TAtlasIssuesHit;
begin
  mHit := HitTest(AX, AY);
  if (Button = mbLeft) and not FQueries.Pick.Click(mHit, Shift) then
  begin
    ClickAt(mHit, ssCtrl in Shift);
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

procedure TAtlasTrackerIssuesView.ClickTag(const AHit: TAtlasIssuesHit);
var
  mView: TAtlasIssuesView;
  mHit: TAtlasIssuesHit;
begin
  // Der Stand beim Klick: Bis die Aktion drankommt, kann die Liste neu sein.
  mView := FView;
  mHit := AHit;
  Send(
    procedure(const ASource: IAtlasIssuesSource)
    begin
      TAtlasIssuesTagChips.Filter(ASource, mView, mHit);
    end);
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
    TAtlasIssuesHitKind.Tag:
      ClickTag(AHit);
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
begin
  if (AIndex >= 0) and (AIndex <= High(FView.Items)) then
  begin
    SendItem(FView.Items[AIndex], AAction);
  end;
end;

procedure TAtlasTrackerIssuesView.SendItem(const AIssue: TAtlasTrackerIssue; const AAction: TAtlasIssuesItemAction);
var
  mItem: TAtlasTrackerIssue;
  mAction: TAtlasIssuesItemAction;
begin
  mItem := AIssue;
  mAction := AAction;
  Send(
    procedure(const ASource: IAtlasIssuesSource)
    begin
      mAction(ASource, mItem);
    end);
end;

end.
