unit Atlas.IDE.Editor.Outline.Hosting.Frame;

// Inhalt des Seitenfensters „Gliederung“ (#537), reine VCL: oben das
// Suchfeld (unscharf wie die Vervollständigung) und die Knöpfe
// „Sichtbarkeit“, „Art“ (Menüs zum Ankreuzen) und Ordnung (Menü:
// Quelltextreihenfolge, alphabetisch oder Aufrufe #2580), darunter die Gliederung als
// selbst gezeichnete Liste mit Einrückung und Pfeil zum Auf- und Zuklappen.
// Je Zeile: Zeichen der Sichtbarkeit (− # + ◆), Name, gedämpft die Art des
// Typs bzw. „class“, „override“, „virtual“, „abstract“, und in Warnfarbe
// „nicht implementiert“ (Name und Marke kursiv). Eltern, die nur als Rahmen
// eines Treffers stehen, sind gedämpft.
// Fehlende Rümpfe (#2577): Kontextmenü „Rumpf anlegen“ an einem Mitglied ohne
// Rumpf, „Alle fehlenden Rümpfe anlegen (n)“ am Typ bzw. an seinen
// Mitgliedern; unter der Liste der Knopf „Alle fehlenden anlegen (n)“ für den
// Typ am Cursor (CursorAt). Beides meldet OnCreateBodies mit der Anfrage aus
// TAtlasOutlineBodyPlan; ohne CanCreateBodies fehlen Einträge und Knopf.
// Ordnung „Aufrufe“ (#2580): Zeilen aus TAtlasOutlineCallPlan mit den Aufrufen
// aus SetCalls; Verweise „↗ Name (oben)“ wählen bei Klick den Eintrag, auf den
// sie zeigen; die Kopfzeile „Daten“ lässt sich zuklappen.
// Mehrfachauswahl (#2578): Strg+Klick, Umschalt+Klick und Umschalt+↑/↓ wählen
// mehrere Mitglieder derselben Klasse (TAtlasOutlineMemberPlan.Restrict); das
// Kontextmenü zeigt dann „n Mitglieder ausgewählt“ und die Umbauten, die der
// Server für sie anbietet (OnMemberActions), ein Klick meldet OnRefactor. Neu
// aufgebaute Zeilen (Filter, Zuklappen, neuer Stand) beginnen mit einer Auswahl.
// Umordnen (#2373): Ein Mitglied einer Klasse lässt sich ziehen; eine Linie
// zeigt die Einfügestelle, ein Hinweis, was geschieht (TAtlasOutlineReorderPlan).
// Loslassen meldet OnReorder (mit Strg: nur die Deklaration), Strg+Alt+↑/↓
// ebenso, Esc bricht ab. Nur mit CanDragMembers, in Quelltextreihenfolge und
// ohne Suchtext; sonst nennt der Hinweis den Grund.
// Bedienung: Klick oder Enter springt zur Deklaration, Doppelklick oder
// Strg+Enter zur Implementierung (OnOpen); Klick auf den Pfeil, ← und →
// klappen. Im Suchfeld führt ↓ in die Liste, Enter springt zum ersten
// Treffer, Esc leert die Suche. Kontextmenü: Zur Deklaration, Zur
// Implementierung, Cursor folgen. HighlightAt wählt den Eintrag am Cursor,
// ohne zu springen. Mit Suchtext ist alles aufgeklappt.
// Die IDE-Schicht bettet den Frame in ein andockbares Fenster ein und ruft
// SetNodes bzw. SetMessage. Die DFM ist leer, weil TCustomFrame.Create für
// abgeleitete Frames eine Ressource verlangt; aufgebaut wird im Code.

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.Forms,
  Atlas.Plugin.Outline.Model,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Outline.Hosting.BodyPlan,
  Atlas.IDE.Editor.Outline.Hosting.CallPlan,
  Atlas.IDE.Editor.Outline.Hosting.InheritedPlan,
  Atlas.IDE.Editor.Outline.Hosting.MemberPlan,
  Atlas.IDE.Editor.Outline.Hosting.ReorderPlan,
  Atlas.IDE.Editor.Outline.Hosting.DragGesture;

type
  /// <summary>Steuerelemente des Seitenfensters „Gliederung“; Grundlage von TAtlasOutlineFrame.</summary>
  TAtlasOutlineFrameParts = class(TFrame)
  private
    FTop: TFlowPanel;
    FSearch: TEdit;
    FVisibilityButton: TButton;
    FKindButton: TButton;
    FSortButton: TButton;
    FList: TListBox;
    FMessage: TLabel;
    FVisibilityMenu: TPopupMenu;
    FKindMenu: TPopupMenu;
    /// <summary>Menü des Knopfs „Ordnung“ (#2580).</summary>
    FSortMenu: TPopupMenu;
    FListMenu: TPopupMenu;
    FFollowItem: TMenuItem;
    FBodyItem: TMenuItem;
    FAllBodiesItem: TMenuItem;
    /// <summary>Unter der Liste: alle fehlenden Rümpfe des Typs am Cursor anlegen (#2577).</summary>
    FBodiesButton: TButton;
    /// <summary>„Geerbte zeigen“ im Menü „Art“ und „Überschreiben“ im Kontextmenü (#2581).</summary>
    FInheritedItem: TMenuItem;
    FOverrideItem: TMenuItem;
    function NewButton(AWidth: Integer): TButton;
    function Scale(AValue: Integer): Integer;
    /// <summary>Die Liste hat ein Fenster oder kann eins bekommen (Formular darüber).</summary>
    function ListCanHaveHandle: Boolean;
  public
    property Search: TEdit read FSearch;
    property List: TListBox read FList;
    property MessageLabel: TLabel read FMessage;
    property VisibilityMenu: TPopupMenu read FVisibilityMenu;
    property KindMenu: TPopupMenu read FKindMenu;
    property SortMenu: TPopupMenu read FSortMenu;
    property ListMenu: TPopupMenu read FListMenu;
    property BodiesButton: TButton read FBodiesButton;
  end;

  /// <summary>Gliederung, Filter, Zugeklapptes und die gezeigten Zeilen.</summary>
  TAtlasOutlineFrameRows = class(TAtlasOutlineFrameParts)
  private
    FNodes: TAtlasOutlineNodes;
    /// <summary>Alle Zeilen nach Filter und Sortierung, ohne Rücksicht auf Zugeklapptes.</summary>
    FAllRows: TArray<TAtlasOutlineRow>;
    /// <summary>Gezeigte Zeilen (Zugeklapptes ausgelassen).</summary>
    FRows: TArray<TAtlasOutlineRow>;
    FFilter: TAtlasOutlineFilter;
    FSort: TAtlasOutlineSort;
    /// <summary>Beschreibungen der Zeilen der Art Extra (geerbte Mitglieder, #2581).</summary>
    FExtras: TAtlasOutlineExtraRows;
    FShowConditions: Boolean;
    /// <summary>Pfade zugeklappter Knoten ("interface/TForm1"); bleiben über SetNodes erhalten.</summary>
    FCollapsed: TStringList;
    FMessageText: string;
    function SelectedPath: string;
    function RowHasChildren(AIndex: Integer): Boolean;
    /// <summary>Ist die gezeigte Zeile AIndex zugeklappt?</summary>
    function IsCollapsed(AIndex: Integer): Boolean;
    function ExpanderRect(AIndex: Integer; const ARect: TRect): TRect;
    procedure Refill; overload;
    procedure Refill(const ASelectedPath: string); overload;
    procedure UpdateButtons;
    procedure UpdateMessage;
    procedure ListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    /// <summary>Zeichen, Name und Marken der Zeile ARow ab AX (Verweis und Kopfzeile „Daten“ eigens).</summary>
    procedure DrawRowText(ACanvas: TCanvas; AX: Integer; const ARect: TRect; const ARow: TAtlasOutlineRow;
      const AColors: TAtlasColors);
    procedure SetShowConditions(AValue: Boolean);
    procedure SetSort(AValue: TAtlasOutlineSort);
    /// <summary>Ist Zeile AIndex ein Verweis, deren Ziel wählen; False sonst.</summary>
    function SelectReferenced(AIndex: Integer): Boolean;
  protected
    procedure CreateWnd; override;
    /// <summary>Neue Knoten oder Hinweis (SetNodes, SetMessage); Ableitungen setzen ihren Stand zurück.</summary>
    procedure NodesChanged; virtual;
    /// <summary>Zeilen nach Filter und Ordnung umbauen (Aufrufe, Geerbtes); setzt dabei FExtras.</summary>
    function ExtendRows(const ARows: TArray<TAtlasOutlineRow>): TArray<TAtlasOutlineRow>; virtual;
  public
    destructor Destroy; override;
    /// <summary>Neue Gliederung; Filter, Zugeklapptes und Auswahl (nach Pfad) bleiben.</summary>
    procedure SetNodes(const ANodes: TAtlasOutlineNodes);
    /// <summary>Statt der Gliederung ein Hinweis (kein Editor, kein Server); leert die Knoten.</summary>
    procedure SetMessage(const AText: string);
    /// <summary>Eintrag an der Stelle (0-basiert) wählen, ohne zu springen; klappt Eltern auf. False, wenn
    /// dort kein gezeigter Eintrag steht.</summary>
    function HighlightAt(ALine, ACharacter: Integer): Boolean;
    /// <summary>Knoten der gewählten Zeile; -1 ohne Auswahl.</summary>
    function SelectedNode: Integer;
    /// <summary>Zeile wählen (Index in Rows).</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Zeile auf- oder zuklappen.</summary>
    procedure ToggleRow(AIndex: Integer);
    /// <summary>Sichtbarkeitsfilter setzen (leer = alle).</summary>
    procedure SetVisibilities(const AVisibilities: TAtlasOutlineVisibilities);
    /// <summary>Artfilter setzen (leer = alle).</summary>
    procedure SetCategories(const ACategories: TAtlasOutlineCategories);
    /// <summary>Text der Zeile, wie gezeichnet: Zeichen, Name und Marken (für Tests und Bildschirmleser).</summary>
    function RowText(AIndex: Integer): string;
    property Nodes: TAtlasOutlineNodes read FNodes;
    property Rows: TArray<TAtlasOutlineRow> read FRows;
    property Filter: TAtlasOutlineFilter read FFilter;
    /// <summary>Bedingung des aktiven {$IFDEF}-Zweigs hinter dem Eintrag zeigen (#845).</summary>
    property ShowConditions: Boolean read FShowConditions write SetShowConditions;
    property Sort: TAtlasOutlineSort read FSort write SetSort;
  end;

  /// <summary>Zeilen aus den Plänen: Ordnung „Aufrufe“ (#2580) und geerbte Mitglieder (#2581).</summary>
  TAtlasOutlineFramePlans = class(TAtlasOutlineFrameRows)
  private
    /// <summary>Aufrufe je Methode für die Ordnung „Aufrufe“ (#2580).</summary>
    FCalls: TAtlasOutlineCalls;
    FInherited: TAtlasOutlineInheritedSet;
    FShowInherited: Boolean;
    FOnOpenLocation: TProc<string, Integer, Integer>;
    FOnOverride: TProc<TAtlasOutlineExtraRow>;
    FOnInheritedChanged: TProc<Boolean>;
    procedure SetShowInherited(AValue: Boolean);
  protected
    function ExtendRows(const ARows: TArray<TAtlasOutlineRow>): TArray<TAtlasOutlineRow>; override;
    /// <summary>Beschreibung der gewählten Zeile, wenn sie geerbt ist.</summary>
    function SelectedExtra(out AExtra: TAtlasOutlineExtraRow): Boolean;
    /// <summary>„Überschreiben“ nur an abstrakten, nicht überschriebenen Mitgliedern.</summary>
    procedure UpdateOverrideItem;
    procedure InheritedItemClick(Sender: TObject);
    procedure OverrideItemClick(Sender: TObject);
  public
    /// <summary>Aufrufe je Methode (atlas.server.unitCalls) für die Ordnung „Aufrufe“; zeichnet neu.</summary>
    procedure SetCalls(const ACalls: TAtlasOutlineCalls);
    /// <summary>Geerbte Mitglieder je Typ (atlas.server.inheritedMembers); zeichnet neu.</summary>
    procedure SetInherited(const AInherited: TAtlasOutlineInheritedSet);
    /// <summary>Gewählte Zeile ist geerbt: ihre Deklaration im Vorfahr öffnen (OnOpenLocation). False sonst.
    /// </summary>
    function OpenExtra: Boolean;
    /// <summary>Geerbte Mitglieder unter den Typen zeigen (#2581).</summary>
    property ShowInherited: Boolean read FShowInherited write SetShowInherited;
    /// <summary>Datei, Zeile und Zeichen (0-basiert) einer geerbten Deklaration öffnen.</summary>
    property OnOpenLocation: TProc<string, Integer, Integer> read FOnOpenLocation write FOnOpenLocation;
    /// <summary>„Überschreiben“ an einem abstrakten Mitglied; ohne Zuweisung fehlt der Eintrag.</summary>
    property OnOverride: TProc<TAtlasOutlineExtraRow> read FOnOverride write FOnOverride;
    /// <summary>„Geerbte zeigen“ im Menü umgeschaltet.</summary>
    property OnInheritedChanged: TProc<Boolean> read FOnInheritedChanged write FOnInheritedChanged;
  end;

  /// <summary>Stelle der Schreibmarke und Anlegen fehlender Rümpfe (#2577).</summary>
  TAtlasOutlineFrameBodies = class(TAtlasOutlineFramePlans)
  private
    /// <summary>Knoten am Cursor (CursorAt); -1 ohne.</summary>
    FCursorNode: Integer;
    /// <summary>Fehlende Rümpfe dürfen angelegt werden (OnCreateBodies ist verdrahtet).</summary>
    FCanCreateBodies: Boolean;
    /// <summary>Knopf „Alle fehlenden anlegen (n)“ für den Typ am Cursor zeigen oder verbergen.</summary>
    procedure UpdateBodiesButton;
    procedure SetCanCreateBodies(AValue: Boolean);
  protected
    procedure NodesChanged; override;
    /// <summary>Menüeinträge „Rumpf anlegen“ und „Alle fehlenden Rümpfe anlegen (n)“ für ANode.</summary>
    procedure UpdateBodyItems(ANode: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Stelle der Schreibmarke (0-basiert) für den Knopf „Alle fehlenden anlegen“, ohne Auswahl.
    /// </summary>
    procedure CursorAt(ALine, ACharacter: Integer);
    /// <summary>Anfrage für alle fehlenden Rümpfe des Typs am Cursor; leer ohne.</summary>
    function CursorBodies: TAtlasOutlineBodyRequest;
    /// <summary>Einträge und Knopf zum Anlegen fehlender Rümpfe zeigen.</summary>
    property CanCreateBodies: Boolean read FCanCreateBodies write SetCanCreateBodies;
  end;

  /// <summary>Mehrfachauswahl von Mitgliedern einer Klasse und ihre Umbauten im Kontextmenü (#2578); Umordnen durch
  /// Ziehen und Strg+Alt+↑/↓ (#2373).</summary>
  TAtlasOutlineFrameMembers = class(TAtlasOutlineFrameBodies)
  private
    /// <summary>Einträge, die UpdateRefactorItems ins Kontextmenü gesetzt hat.</summary>
    FRefactorItems: TArray<TMenuItem>;
    /// <summary>Umbauten zu FRefactorItems (Tag = Index).</summary>
    FActions: TAtlasOutlineRefactorActions;
    FOnMemberActions: TAtlasOutlineMemberActionsFunc;
    FOnRefactor: TAtlasOutlineRefactorProc;
    /// <summary>Ziehen zum Umordnen (#2373); mit WireDrag angelegt.</summary>
    FDrag: TAtlasOutlineDragGesture;
    FCanDragMembers: Boolean;
    FOnReorder: TAtlasOutlineReorderProc;
    procedure ClearRefactorItems;
    function AddRefactorItem(const ACaption: string; ATag: Integer): TMenuItem;
    procedure RefactorItemClick(Sender: TObject);
    /// <summary>Ist Zeile AIndex gewählt (braucht das Fenster der Liste)?</summary>
    function RowSelected(AIndex: Integer): Boolean;
    function DragState: TAtlasOutlineDragState;
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  protected
    procedure NodesChanged; override;
    /// <summary>Ziehen anlegen und die Mausereignisse der Liste setzen (aus BuildList).</summary>
    procedure WireDrag;
    /// <summary>Linke Maustaste ohne Strg und Umschalt auf der gezeigten Zeile AIndex an AX, AY.</summary>
    procedure StartDragAt(AIndex, AX, AY: Integer);
    /// <summary>Strg+Alt+↑/↓ und Esc während des Ziehens (#2373); True, wenn die Taste verbraucht ist.</summary>
    function ReorderKey(AKey: Word; AShift: TShiftState): Boolean;
    /// <summary>Auswahl auf Mitglieder der Klasse der Zeile mit der Schreibmarke beschränken.</summary>
    procedure RestrictSelection;
    /// <summary>Kopfzeile „n Mitglieder ausgewählt“ und die Umbauten für die Auswahl ins Kontextmenü.</summary>
    procedure UpdateRefactorItems;
  public
    /// <summary>Knoten der gewählten Zeilen (ohne Verweise, Kopfzeilen und Geerbtes), in Reihenfolge der Liste.
    /// </summary>
    function SelectedNodes: TArray<Integer>;
    /// <summary>Gewählte Mitglieder einer Klasse; leer, wenn keine gewählt sind.</summary>
    function SelectedMembers: TAtlasOutlineMembers;
    /// <summary>Zeile AIndex zusätzlich wählen bzw. abwählen (Strg+Klick).</summary>
    procedure SetRowSelected(AIndex: Integer; ASelected: Boolean);
    /// <summary>Umbauten, die der Server für die gewählten Mitglieder anbietet; ohne Zuweisung keine.</summary>
    property OnMemberActions: TAtlasOutlineMemberActionsFunc read FOnMemberActions write FOnMemberActions;
    /// <summary>Umbau im Kontextmenü gewählt.</summary>
    property OnRefactor: TAtlasOutlineRefactorProc read FOnRefactor write FOnRefactor;
    /// <summary>Mitglieder durch Ziehen umordnen (outline.dragMembers, #2373).</summary>
    property CanDragMembers: Boolean read FCanDragMembers write FCanDragMembers;
    /// <summary>Mitglied umordnen; ohne Zuweisung ist Ziehen aus.</summary>
    property OnReorder: TAtlasOutlineReorderProc read FOnReorder write FOnReorder;
  end;

  TAtlasOutlineFrame = class(TAtlasOutlineFrameMembers)
  private
    FFollowCursor: Boolean;
    /// <summary>Der letzte Mausklick traf den Pfeil, nicht den Namen.</summary>
    FExpanderClick: Boolean;
    /// <summary>Linksklick auf einen Namen: der folgende OnClick springt (Pfeiltasten melden auch OnClick).</summary>
    FMouseOpen: Boolean;
    FOnOpen: TProc<Integer, Boolean>;
    FOnCreateBodies: TProc<TAtlasOutlineBodyRequest>;
    FOnSortChanged: TProc<TAtlasOutlineSort>;
    FOnFollowChanged: TProc<Boolean>;
    procedure BuildBar;
    procedure BuildMenus;
    procedure BuildList;
    procedure SearchChange(Sender: TObject);
    procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SearchKeyPress(Sender: TObject; var Key: Char);
    procedure VisibilityClick(Sender: TObject);
    procedure KindClick(Sender: TObject);
    procedure SortClick(Sender: TObject);
    procedure SortItemClick(Sender: TObject);
    procedure VisibilityItemClick(Sender: TObject);
    procedure KindItemClick(Sender: TObject);
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ListClick(Sender: TObject);
    procedure ListDblClick(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>← in der Liste: Zeile AIndex zuklappen oder zum Elternknoten.</summary>
    procedure KeyLeft(AIndex: Integer);
    procedure ListMenuPopup(Sender: TObject);
    procedure DeclarationClick(Sender: TObject);
    procedure ImplementationClick(Sender: TObject);
    procedure FollowClick(Sender: TObject);
    procedure BodyClick(Sender: TObject);
    procedure AllBodiesClick(Sender: TObject);
    procedure BodiesButtonClick(Sender: TObject);
    procedure SetFollowCursor(AValue: Boolean);
    procedure FireCreateBodies(const ARequest: TAtlasOutlineBodyRequest);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>OnOpen für die gewählte Zeile: Deklaration oder Implementierung.</summary>
    procedure OpenSelected(AImplementation: Boolean);
    property FollowCursor: Boolean read FFollowCursor write SetFollowCursor;
    /// <summary>Knoten und ob zur Implementierung.</summary>
    property OnOpen: TProc<Integer, Boolean> read FOnOpen write FOnOpen;
    /// <summary>Fehlende Rümpfe anlegen (#2577): Knoten und Bereich für den Server.</summary>
    property OnCreateBodies: TProc<TAtlasOutlineBodyRequest> read FOnCreateBodies write FOnCreateBodies;
    /// <summary>Ordnung im Menü gewählt: neuer Wert von Sort.</summary>
    property OnSortChanged: TProc<TAtlasOutlineSort> read FOnSortChanged write FOnSortChanged;
    /// <summary>„Cursor folgen“ im Kontextmenü umgeschaltet.</summary>
    property OnFollowChanged: TProc<Boolean> read FOnFollowChanged write FOnFollowChanged;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.Menus;

{$R *.dfm}

const
  cIndentPx = 14;
  cExpanderPx = 14;
  cRowPx = 20;
  /// <summary>Einzug der ersten Ebene bei 96 dpi.</summary>
  cRowIndentPx = 4;
  /// <summary>Schlüsselwörter hinter dem Namen; Delphi-Syntax, daher nicht übersetzt.</summary>
  cMarkClass = ' · class';
  cMarkOverride = ' · override';
  cMarkVirtual = ' · virtual';
  cMarkAbstract = ' · abstract';
  /// <summary>Feste Breite des Suchfelds bei 96 dpi; in der fließenden Leiste bricht es um.</summary>
  cButtonWidth = 92;
  cSortButtonWidth = 150;
  /// <summary>Höhe der Knöpfe der Leiste bei 96 dpi.</summary>
  cButtonHeight = 24;
  /// <summary>Tag der Menüeinträge „Alle zeigen“.</summary>
  cTagAll = -1;
  /// <summary>Tags der Einträge „Rumpf anlegen“ und „Alle fehlenden Rümpfe anlegen“ im Kontextmenü.</summary>
  cTagBody = 3;
  cTagAllBodies = 4;
  /// <summary>Tag des Eintrags „Überschreiben“ (#2581).</summary>
  cTagOverride = 5;
  /// <summary>Top eines alBottom-Steuerelements, das unter allen anderen liegen soll.</summary>
  cBelowAll = 10000;
  cSortTexts: array[TAtlasOutlineSort] of TAtlasOutlineWindowTextId = (TAtlasOutlineWindowTextId.OutlineSortSource,
    TAtlasOutlineWindowTextId.OutlineSortAlphabetical, TAtlasOutlineWindowTextId.OutlineSortCalls);
  cKindTexts: array[0..7] of TAtlasOutlineWindowTextId = (TAtlasOutlineWindowTextId.OutlineKindTypes,
    TAtlasOutlineWindowTextId.OutlineKindFields, TAtlasOutlineWindowTextId.OutlineKindMethods,
    TAtlasOutlineWindowTextId.OutlineKindProperties, TAtlasOutlineWindowTextId.OutlineKindConstants,
    TAtlasOutlineWindowTextId.OutlineKindVariables, TAtlasOutlineWindowTextId.OutlineKindRoutines,
    TAtlasOutlineWindowTextId.OutlineKindEnumMembers);
  cKindCategories: array[0..7] of TAtlasOutlineCategory = (TAtlasOutlineCategory.TypeDecl,
    TAtlasOutlineCategory.Field, TAtlasOutlineCategory.Method, TAtlasOutlineCategory.PropertyDecl,
    TAtlasOutlineCategory.Constant, TAtlasOutlineCategory.Variable, TAtlasOutlineCategory.Routine,
    TAtlasOutlineCategory.EnumMember);
  cVisibilityTexts: array[0..3] of TAtlasOutlineWindowTextId = (TAtlasOutlineWindowTextId.OutlineVisPrivate,
    TAtlasOutlineWindowTextId.OutlineVisProtected, TAtlasOutlineWindowTextId.OutlineVisPublic,
    TAtlasOutlineWindowTextId.OutlineVisPublished);

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

/// <summary>Farben aus dem Stil von AControl: Die IDE themt je Formular; der globale Stil liefert im dunklen
/// Thema Weiß (Gliederung hell im dunklen Thema). Fläche und Schrift wie die Fenster der IDE, nicht die
/// feste Atlas-Palette (sonst dunkler als der Objektinspektor).</summary>
function StyleColors(AControl: TControl): TAtlasColors;
begin
  Result := TAtlasUiTheme.WindowColors(AControl);
end;

{ TAtlasOutlineFrame }

constructor TAtlasOutlineFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FFilter := TAtlasOutlineFilter.All;
  FFollowCursor := True;
  FShowConditions := True;
  FCollapsed := TStringList.Create;
  FCollapsed.Sorted := True;
  FCollapsed.Duplicates := dupIgnore;
  FCollapsed.CaseSensitive := False;
  BuildBar;
  BuildMenus;
  BuildList;
  CustomizeOutlineBar(Self);
  FMessageText := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineEmpty);
  UpdateButtons;
  UpdateMessage;
end;

procedure TAtlasOutlineFrame.SetFollowCursor(AValue: Boolean);
begin
  FFollowCursor := AValue;
  FFollowItem.Checked := AValue;
end;

/// <summary>Leiste anpassen (#3546): Suchfeld, Sichtbarkeit, Art und Sortierung einzeln ausblenden; auch im
/// Kontextmenü der Liste. Sichtbarkeit, Art und Sortierung behalten ihre Wahl, die Suche wird geleert.</summary>
procedure CustomizeOutlineBar(AFrame: TAtlasOutlineFrame);
var
  mBars: TAtlasBarCustomizer;
  mSearch: TEdit;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'editor.outline');
  mSearch := AFrame.FSearch;
  mBars.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [mSearch]);
  mBars.SetOnHide('search',
    procedure
    begin
      mSearch.Text := '';
    end);
  mBars.EndGroup;
  mBars.Add('visibility', TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineVisibilityButton),
    [AFrame.FVisibilityButton]);
  mBars.Add('kind', TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineKindButton),
    [AFrame.FKindButton]);
  mBars.Add('sort', TAtlasBarCustomizer.Text(TAtlasBarTextId.Sorting), [AFrame.FSortButton]);
  mBars.AddBars([AFrame.FTop]);
  mBars.AddToMenu(AFrame.FListMenu, -1);
  mBars.Load;
end;

/// <summary>Obere Leiste: Suchfeld und die Knöpfe Sichtbarkeit, Art, Sortierung (fließend).</summary>
procedure TAtlasOutlineFrame.BuildBar;
begin
  // Suchfeld oben über die ganze Breite, darunter die Knöpfe in einer fließenden Leiste (brechen bei schmalem
  // Fenster um). Mit fester Breite in der Leiste schnitte das Suchfeld den Sortierknopf ab.
  FSearch := TEdit.Create(Self);
  FSearch.Top := 0;
  FSearch.Align := alTop;
  FSearch.AlignWithMargins := True;
  FSearch.Parent := Self;
  FSearch.TextHint := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineSearchHint);
  FSearch.OnChange := SearchChange;
  FSearch.OnKeyDown := SearchKeyDown;
  FSearch.OnKeyPress := SearchKeyPress;

  FTop := TFlowPanel.Create(Self);
  FTop.Top := FSearch.Top + FSearch.Height + 1;
  FTop.Align := alTop;
  FTop.Parent := Self;
  FTop.BevelOuter := bvNone;
  FTop.ShowCaption := False;
  FTop.ParentBackground := True;
  FTop.AutoWrap := True;
  FTop.AutoSize := True;

  FVisibilityButton := NewButton(cButtonWidth);
  FVisibilityButton.Caption :=
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineVisibilityButton) + ' ▾';
  FVisibilityButton.OnClick := VisibilityClick;
  FKindButton := NewButton(cButtonWidth);
  FKindButton.Caption := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineKindButton) + ' ▾';
  FKindButton.OnClick := KindClick;
  // Breiter: „Quelltextreihenfolge“ passte in 92 px nicht.
  FSortButton := NewButton(cSortButtonWidth);
  FSortButton.OnClick := SortClick;
end;

/// <summary>Menüs der Knöpfe Sichtbarkeit und Art und das Kontextmenü der Liste.</summary>
procedure TAtlasOutlineFrame.BuildMenus;
var
  mIndex: Integer;
  mSort: TAtlasOutlineSort;
begin
  FSortMenu := TPopupMenu.Create(Self);
  for mSort := Low(TAtlasOutlineSort) to High(TAtlasOutlineSort) do
  begin
    TAtlasMenus.Add(FSortMenu, TAtlasOutlineWindowStrings.Text(cSortTexts[mSort]), Ord(mSort),
      SortItemClick).RadioItem := True;
  end;
  FVisibilityMenu := TPopupMenu.Create(Self);
  TAtlasMenus.Add(FVisibilityMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineShowAll), cTagAll,
    VisibilityItemClick);
  FVisibilityMenu.Items.Add(NewLine);
  for mIndex := 0 to High(cVisibilityTexts) do
  begin
    TAtlasMenus.Add(FVisibilityMenu, TAtlasOutlineWindowStrings.Text(cVisibilityTexts[mIndex]), mIndex,
      VisibilityItemClick).Checked := True;
  end;

  FKindMenu := TPopupMenu.Create(Self);
  TAtlasMenus.Add(FKindMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineShowAll), cTagAll,
    KindItemClick);
  FKindMenu.Items.Add(NewLine);
  for mIndex := 0 to High(cKindTexts) do
  begin
    TAtlasMenus.Add(FKindMenu, TAtlasOutlineWindowStrings.Text(cKindTexts[mIndex]), mIndex,
      KindItemClick).Checked := True;
  end;
  FKindMenu.Items.Add(NewLine);
  FInheritedItem := TAtlasMenus.Add(FKindMenu,
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineShowInherited), cTagAll, InheritedItemClick);

  FListMenu := TPopupMenu.Create(Self);
  FListMenu.OnPopup := ListMenuPopup;
  TAtlasMenus.Add(FListMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineGoToDeclaration), 0,
    DeclarationClick).Default :=
    True;
  TAtlasMenus.Add(FListMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineGoToImplementation), 1,
    ImplementationClick);
  FBodyItem := TAtlasMenus.Add(FListMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineCreateBody),
    cTagBody, BodyClick);
  FAllBodiesItem := TAtlasMenus.Add(FListMenu,
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineCreateAllBodies, [0]), cTagAllBodies,
    AllBodiesClick);
  FOverrideItem := TAtlasMenus.Add(FListMenu,
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineOverride), cTagOverride, OverrideItemClick);
  FListMenu.Items.Add(NewLine);
  FFollowItem := TAtlasMenus.Add(FListMenu,
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineFollowCursor), 2,
    FollowClick);
  FFollowItem.Checked := FFollowCursor;
end;

{ TAtlasOutlineFrameRows }

destructor TAtlasOutlineFrameRows.Destroy;
begin
  FCollapsed.Free;
  inherited Destroy;
end;

{ TAtlasOutlineFrameParts }

function TAtlasOutlineFrameParts.NewButton(AWidth: Integer): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := FTop;
  Result.AlignWithMargins := True;
  Result.Width := Scale(AWidth);
  Result.Height := Scale(cButtonHeight);
end;

procedure TAtlasOutlineFrameRows.SetShowConditions(AValue: Boolean);
begin
  if FShowConditions = AValue then
  begin
    Exit;
  end;
  FShowConditions := AValue;
  if FList.HandleAllocated then
  begin
    FList.Invalidate;
  end;
end;

function TAtlasOutlineFrameParts.Scale(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

function TAtlasOutlineFrameParts.ListCanHaveHandle: Boolean;
begin
  Result := FList.HandleAllocated or (GetParentForm(FList) <> nil);
end;

procedure TAtlasOutlineFrameRows.SetSort(AValue: TAtlasOutlineSort);
begin
  if FSort = AValue then
  begin
    Exit;
  end;
  FSort := AValue;
  UpdateButtons;
  Refill;
end;

procedure TAtlasOutlineFrameRows.CreateWnd;
begin
  inherited CreateWnd;
  FList.Style := lbVirtualOwnerDraw;
  FList.Count := Length(FRows);
end;

/// <summary>Pfad des Knotens ANode ("interface/TForm1/"): Schlüssel für Zugeklapptes und Auswahl.</summary>
function NodePath(const ANodes: TAtlasOutlineNodes; ANode: Integer): string;
begin
  Result := '';
  while ANode >= 0 do
  begin
    Result := ANodes[ANode].Name + '/' + Result;
    ANode := ANodes[ANode].Parent;
  end;
end;

/// <summary>Schlüssel der Zeile ARow für Zugeklapptes; leer bei Verweisen (nie zugeklappt). Geerbte Zeilen
/// (#2581) tragen ihren Schlüssel in AExtras.</summary>
function RowPath(const ANodes: TAtlasOutlineNodes; const AExtras: TAtlasOutlineExtraRows;
  const ARow: TAtlasOutlineRow): string;
begin
  Result := '';
  case ARow.Kind of
    TAtlasOutlineRowKind.Node:
      Result := NodePath(ANodes, ARow.Node);
    TAtlasOutlineRowKind.Data:
      Result := NodePath(ANodes, ARow.Node) + '#data';
    TAtlasOutlineRowKind.Extra:
      Result := NodePath(ANodes, ARow.Node) + AExtras[ARow.Extra].Path;
    TAtlasOutlineRowKind.Reference:
      // Verweise klappen nie zu.
      Result := '';
  end;
end;

/// <summary>Ist ARow zugeklappt? ACollapsed hält die umgeschalteten Schlüssel; Vorfahren aus Bibliotheken
/// beginnen zugeklappt (#2581), dort öffnet der Eintrag.</summary>
function RowCollapsed(ACollapsed: TStringList; const ANodes: TAtlasOutlineNodes;
  const AExtras: TAtlasOutlineExtraRows; const ARow: TAtlasOutlineRow): Boolean;
var
  mPath: string;
  mStarts: Boolean;
begin
  mPath := RowPath(ANodes, AExtras, ARow);
  mStarts := (ARow.Kind = TAtlasOutlineRowKind.Extra) and AExtras[ARow.Extra].StartsCollapsed;
  Result := (mPath <> '') and ((ACollapsed.IndexOf(mPath) >= 0) <> mStarts);
end;

/// <summary>Erste Zeile des Knotens ANode selbst (kein Verweis) in ARows; -1 ohne.</summary>
function NodeRowIn(const ARows: TArray<TAtlasOutlineRow>; ANode: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ARows) do
  begin
    if (ARows[mIndex].Node = ANode) and (ARows[mIndex].Kind = TAtlasOutlineRowKind.Node) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasOutlineFrameRows.SelectedPath: string;
begin
  Result := '';
  if SelectedNode >= 0 then
  begin
    Result := NodePath(FNodes, SelectedNode);
  end;
end;

{ TAtlasOutlineFramePlans }

procedure TAtlasOutlineFramePlans.SetCalls(const ACalls: TAtlasOutlineCalls);
begin
  FCalls := ACalls;
  if FSort = TAtlasOutlineSort.Calls then
  begin
    Refill;
  end;
end;

procedure TAtlasOutlineFramePlans.SetInherited(const AInherited: TAtlasOutlineInheritedSet);
begin
  FInherited := AInherited;
  if FShowInherited then
  begin
    Refill;
  end;
end;

procedure TAtlasOutlineFramePlans.SetShowInherited(AValue: Boolean);
begin
  FInheritedItem.Checked := AValue;
  if FShowInherited = AValue then
  begin
    Exit;
  end;
  FShowInherited := AValue;
  Refill;
end;

function TAtlasOutlineFramePlans.ExtendRows(const ARows: TArray<TAtlasOutlineRow>): TArray<TAtlasOutlineRow>;
begin
  Result := ARows;
  if FSort = TAtlasOutlineSort.Calls then
  begin
    Result := TAtlasOutlineCallPlan.Rows(FNodes, Result, FCalls);
  end;
  // Mit Suchtext nur die eigenen Treffer.
  if FShowInherited and (FFilter.Text = '') then
  begin
    Result := TAtlasOutlineInheritedPlan.Rows(FNodes, Result, FInherited, FExtras);
  end;
end;

function TAtlasOutlineFramePlans.SelectedExtra(out AExtra: TAtlasOutlineExtraRow): Boolean;
var
  mIndex: Integer;
begin
  AExtra := Default(TAtlasOutlineExtraRow);
  Result := False;
  if not FList.HandleAllocated then
  begin
    Exit;
  end;
  mIndex := FList.ItemIndex;
  Result := (mIndex >= 0) and (mIndex <= High(FRows)) and (FRows[mIndex].Kind = TAtlasOutlineRowKind.Extra);
  if Result then
  begin
    AExtra := FExtras[FRows[mIndex].Extra];
  end;
end;

function TAtlasOutlineFramePlans.OpenExtra: Boolean;
var
  mExtra: TAtlasOutlineExtraRow;
begin
  Result := SelectedExtra(mExtra);
  if Result and (mExtra.FileName <> '') and Assigned(FOnOpenLocation) then
  begin
    FOnOpenLocation(mExtra.FileName, mExtra.Line, mExtra.Character);
  end;
end;

procedure TAtlasOutlineFramePlans.UpdateOverrideItem;
var
  mExtra: TAtlasOutlineExtraRow;
begin
  FOverrideItem.Visible := Assigned(FOnOverride) and SelectedExtra(mExtra) and
    (mExtra.Style = TAtlasOutlineExtraStyle.Open);
end;

procedure TAtlasOutlineFramePlans.InheritedItemClick(Sender: TObject);
begin
  ShowInherited := not FShowInherited;
  if Assigned(FOnInheritedChanged) then
  begin
    FOnInheritedChanged(FShowInherited);
  end;
end;

procedure TAtlasOutlineFramePlans.OverrideItemClick(Sender: TObject);
var
  mExtra: TAtlasOutlineExtraRow;
begin
  if SelectedExtra(mExtra) and Assigned(FOnOverride) then
  begin
    FOnOverride(mExtra);
  end;
end;

function TAtlasOutlineFrameRows.ExtendRows(const ARows: TArray<TAtlasOutlineRow>): TArray<TAtlasOutlineRow>;
begin
  Result := ARows;
end;

function TAtlasOutlineFrameRows.RowHasChildren(AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if FRows[AIndex].Kind = TAtlasOutlineRowKind.Reference then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FAllRows) do
  begin
    if (FAllRows[mIndex].Node = FRows[AIndex].Node) and (FAllRows[mIndex].Kind = FRows[AIndex].Kind) and
      (FAllRows[mIndex].Extra = FRows[AIndex].Extra) then
    begin
      Exit((mIndex < High(FAllRows)) and (FAllRows[mIndex + 1].Depth > FAllRows[mIndex].Depth));
    end;
  end;
end;

function TAtlasOutlineFrameRows.IsCollapsed(AIndex: Integer): Boolean;
begin
  Result := RowCollapsed(FCollapsed, FNodes, FExtras, FRows[AIndex]);
end;

function TAtlasOutlineFrameRows.ExpanderRect(AIndex: Integer; const ARect: TRect): TRect;
begin
  Result := ARect;
  Result.Left := ARect.Left + Scale(cRowIndentPx) + FRows[AIndex].Depth * Scale(cIndentPx);
  Result.Right := Result.Left + Scale(cExpanderPx);
end;

procedure TAtlasOutlineFrameRows.Refill;
begin
  Refill(SelectedPath);
end;

/// <summary>Zahl der Zeilen der virtuellen Liste AList setzen; legt ihr Fenster an.</summary>
procedure SetListCount(AList: TListBox; ACount: Integer);
begin
  AList.HandleNeeded;
  AList.Count := ACount;
  // Neue Zeilen beginnen mit einer Auswahl (#2578): nichts Weggefiltertes geht unbemerkt mit.
  if AList.MultiSelect then
  begin
    SendMessage(AList.Handle, LB_SETSEL, 0, -1);
  end;
end;

procedure TAtlasOutlineFrameRows.Refill(const ASelectedPath: string);
var
  mIndex, mSkip: Integer;
  mRow: TAtlasOutlineRow;
begin
  FExtras := nil;
  FAllRows := ExtendRows(TAtlasOutline.Rows(FNodes, FFilter, FSort));
  FRows := nil;
  // Zugeklapptes auslassen; mit Suchtext ist alles offen.
  mSkip := -1;
  for mIndex := 0 to High(FAllRows) do
  begin
    mRow := FAllRows[mIndex];
    if (mSkip >= 0) and (mRow.Depth > mSkip) then
    begin
      Continue;
    end;
    mSkip := -1;
    FRows := FRows + [mRow];
    if (FFilter.Text = '') and RowCollapsed(FCollapsed, FNodes, FExtras, mRow) then
    begin
      mSkip := mRow.Depth;
    end;
  end;
  // Count braucht das Fenster; ohne Formular setzt CreateWnd die Zahl nach.
  if ListCanHaveHandle then
  begin
    SetListCount(FList, Length(FRows));
  end;
  if ASelectedPath <> '' then
  begin
    for mIndex := 0 to High(FRows) do
    begin
      if SameText(NodePath(FNodes, FRows[mIndex].Node), ASelectedPath) then
      begin
        SelectRow(mIndex);
        Break;
      end;
    end;
  end;
  FList.Invalidate;
  UpdateMessage;
end;

procedure TAtlasOutlineFrameRows.UpdateButtons;
var
  mItem: TMenuItem;
begin
  FSortButton.Caption := TAtlasOutlineWindowStrings.Text(cSortTexts[FSort]) + ' ▾';
  for mItem in FSortMenu.Items do
  begin
    mItem.Checked := mItem.Tag = Ord(FSort);
  end;
  for mItem in FVisibilityMenu.Items do
  begin
    if mItem.Tag >= 0 then
    begin
      mItem.Checked := TAtlasOutline.cFilterVisibilities[mItem.Tag] in FFilter.Visibilities;
    end;
  end;
  for mItem in FKindMenu.Items do
  begin
    if mItem.Tag >= 0 then
    begin
      mItem.Checked := cKindCategories[mItem.Tag] in FFilter.Categories;
    end;
  end;
  // Ein aktiver Filter ist am Knopf zu sehen.
  FVisibilityButton.Font.Style := [];
  if not FFilter.AllVisibilities then
  begin
    FVisibilityButton.Font.Style := [fsBold];
  end;
  FKindButton.Font.Style := [];
  if not FFilter.AllCategories then
  begin
    FKindButton.Font.Style := [fsBold];
  end;
end;

procedure TAtlasOutlineFrameRows.UpdateMessage;
begin
  FMessage.Caption := FMessageText;
  FMessage.Visible := Length(FRows) = 0;
  FList.Visible := not FMessage.Visible;
end;

{ TAtlasOutlineFrameBodies }

constructor TAtlasOutlineFrameBodies.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FCursorNode := -1;
end;

procedure TAtlasOutlineFrameBodies.NodesChanged;
begin
  inherited NodesChanged;
  FCursorNode := -1;
  UpdateBodiesButton;
end;

procedure TAtlasOutlineFrameBodies.SetCanCreateBodies(AValue: Boolean);
begin
  FCanCreateBodies := AValue;
  UpdateBodiesButton;
end;

function TAtlasOutlineFrameBodies.CursorBodies: TAtlasOutlineBodyRequest;
begin
  Result := TAtlasOutlineBodyPlan.ForType(FNodes, FCursorNode);
end;

procedure TAtlasOutlineFrameBodies.UpdateBodiesButton;
var
  mRequest: TAtlasOutlineBodyRequest;
begin
  mRequest := CursorBodies;
  FBodiesButton.Visible := FCanCreateBodies and not mRequest.IsEmpty;
  if FBodiesButton.Visible then
  begin
    FBodiesButton.Caption := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineCreateAllMissing,
      [Length(mRequest.Nodes)]);
  end;
end;

procedure TAtlasOutlineFrameBodies.CursorAt(ALine, ACharacter: Integer);
begin
  FCursorNode := TAtlasOutline.NodeAt(FNodes, ALine, ACharacter);
  UpdateBodiesButton;
end;

procedure TAtlasOutlineFrameRows.SetNodes(const ANodes: TAtlasOutlineNodes);
var
  mSelected: string;
begin
  // Pfad vor dem Wechsel: Die Indizes der alten Zeilen gelten für die neuen Knoten nicht.
  mSelected := SelectedPath;
  FRows := nil;
  FNodes := ANodes;
  NodesChanged;
  FMessageText := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineNoMatch);
  Refill(mSelected);
end;

/// <summary>Liste der Gliederung und der Hinweis an ihrer Stelle.</summary>
procedure TAtlasOutlineFrame.BuildList;
begin
  // Löscht nur die Fläche ohne Zeilen: Unter dem Thema der IDE blitzte die Liste beim Klick und nach der Auswahl
  // leer auf.
  FList := TAtlasListBox.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  // Style := lbVirtualOwnerDraw erst in CreateWnd: SetStyle leert die Einträge per
  // LB_RESETCONTENT und braucht dafür das Fenster, das ohne Parent fehlt.
  FList.ItemHeight := Scale(cRowPx);
  // Zeilen und Fläche darunter malt die Gliederung selbst in ihrer Farbe (ListDrawItem), nicht der Stil.
  FList.StyleElements := FList.StyleElements - [seClient];
  FList.PopupMenu := FListMenu;
  // Mehrere Mitglieder einer Klasse wählen (#2578): Strg und Umschalt wie im Explorer.
  FList.MultiSelect := True;
  FList.ExtendedSelect := True;
  FList.OnDrawItem := ListDrawItem;
  FList.OnMouseDown := ListMouseDown;
  FList.OnClick := ListClick;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  WireDrag;

  // Fehlende Rümpfe des Typs am Cursor (#2577); erst mit CanCreateBodies und einem solchen Typ sichtbar. Top unter
  // allem, damit es unten bleibt.
  FBodiesButton := TButton.Create(Self);
  FBodiesButton.Top := cBelowAll;
  FBodiesButton.Height := Scale(cButtonHeight);
  FBodiesButton.Align := alBottom;
  FBodiesButton.AlignWithMargins := True;
  FBodiesButton.Visible := False;
  FBodiesButton.Parent := Self;
  FBodiesButton.OnClick := BodiesButtonClick;

  // Ohne Gliederung oder ohne Treffer: Hinweis statt leerer Liste.
  FMessage := TAtlasWrapLabel.Create(Self);
  FMessage.Parent := Self;
  FMessage.Align := alClient;
  FMessage.AlignWithMargins := True;
  FMessage.ShowAccelChar := False;
  TAtlasUiTheme.UseFontColor(FMessage, clGrayText);
  FMessage.Visible := False;
end;

procedure TAtlasOutlineFrameRows.NodesChanged;
begin
  // Nur für Ableitungen.
end;

procedure TAtlasOutlineFrameRows.SetMessage(const AText: string);
begin
  FRows := nil;
  FNodes := nil;
  NodesChanged;
  FMessageText := AText;
  Refill('');
end;

function TAtlasOutlineFrameRows.HighlightAt(ALine, ACharacter: Integer): Boolean;
var
  mNode, mParent, mIndex: Integer;
  mOpened: Boolean;
begin
  Result := False;
  mNode := TAtlasOutline.NodeAt(FNodes, ALine, ACharacter);
  if mNode < 0 then
  begin
    Exit;
  end;
  // Eltern aufklappen, damit der Eintrag zu sehen ist.
  mOpened := False;
  mParent := FNodes[mNode].Parent;
  while mParent >= 0 do
  begin
    mIndex := FCollapsed.IndexOf(NodePath(FNodes, mParent));
    if mIndex >= 0 then
    begin
      FCollapsed.Delete(mIndex);
      mOpened := True;
    end;
    mParent := FNodes[mParent].Parent;
  end;
  if mOpened then
  begin
    Refill;
  end;
  // Ausgefiltert: der nächste gezeigte Elternknoten.
  while mNode >= 0 do
  begin
    mIndex := NodeRowIn(FRows, mNode);
    if mIndex >= 0 then
    begin
      if FList.ItemIndex <> mIndex then
      begin
        SelectRow(mIndex);
      end;
      Exit(True);
    end;
    mNode := FNodes[mNode].Parent;
  end;
end;

function TAtlasOutlineFrameRows.SelectedNode: Integer;
begin
  Result := -1;
  // ItemIndex fragt das Fenster ab; ohne Fenster gibt es keine Auswahl.
  if not FList.HandleAllocated then
  begin
    Exit;
  end;
  // Die Kopfzeile „Daten“ und geerbte Zeilen stehen für kein Element der Unit. Mit Mehrfachauswahl (#2578) ist
  // ItemIndex die Schreibmarke, auch ohne Auswahl.
  if (FList.ItemIndex >= 0) and (FList.ItemIndex <= High(FRows)) and
    not (FRows[FList.ItemIndex].Kind in [TAtlasOutlineRowKind.Data, TAtlasOutlineRowKind.Extra]) and
    (not FList.MultiSelect or FList.Selected[FList.ItemIndex]) then
  begin
    Result := FRows[FList.ItemIndex].Node;
  end;
end;

procedure TAtlasOutlineFrameRows.SelectRow(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FRows)) then
  begin
    Exit;
  end;
  // ItemIndex braucht das Fenster der Liste und damit ein Formular darüber.
  if not ListCanHaveHandle then
  begin
    Exit;
  end;
  if FList.MultiSelect then
  begin
    // Mehrfachauswahl (#2578): ItemIndex setzt dann nur die Schreibmarke; genau diese Zeile wählen.
    SendMessage(FList.Handle, LB_SETSEL, 0, -1);
    SendMessage(FList.Handle, LB_SETSEL, 1, AIndex);
  end;
  FList.ItemIndex := AIndex;
  if (AIndex < FList.TopIndex) or (AIndex >= FList.TopIndex + Max(1, FList.ClientHeight div FList.ItemHeight)) then
  begin
    FList.TopIndex := Max(0, AIndex - 2);
  end;
end;

procedure TAtlasOutlineFrameRows.ToggleRow(AIndex: Integer);
var
  mPath: string;
  mPosition: Integer;
begin
  if (AIndex < 0) or (AIndex > High(FRows)) or not RowHasChildren(AIndex) then
  begin
    Exit;
  end;
  mPath := RowPath(FNodes, FExtras, FRows[AIndex]);
  mPosition := FCollapsed.IndexOf(mPath);
  if mPosition >= 0 then
  begin
    FCollapsed.Delete(mPosition);
  end
  else
  begin
    FCollapsed.Add(mPath);
  end;
  Refill;
end;

procedure TAtlasOutlineFrame.SearchChange(Sender: TObject);
begin
  FFilter.Text := Trim(FSearch.Text);
  Refill;
end;

procedure TAtlasOutlineFrameRows.SetVisibilities(const AVisibilities: TAtlasOutlineVisibilities);
begin
  // strict private zählt zu private, strict protected zu protected (TAtlasOutline.Rows).
  if AVisibilities = [] then
  begin
    FFilter.Visibilities := TAtlasOutlineFilter.All.Visibilities;
  end
  else
  begin
    FFilter.Visibilities := AVisibilities;
  end;
  UpdateButtons;
  Refill;
end;

procedure TAtlasOutlineFrameRows.SetCategories(const ACategories: TAtlasOutlineCategories);
begin
  if ACategories = [] then
  begin
    FFilter.Categories := TAtlasOutlineFilter.All.Categories;
  end
  else
  begin
    FFilter.Categories := ACategories + [TAtlasOutlineCategory.Section];
  end;
  UpdateButtons;
  Refill;
end;

/// <summary>AText ab AX in der Zeile ARect, AX danach hinter dem Text; leer zeichnet nichts.</summary>
procedure PutText(ACanvas: TCanvas; var AX: Integer; const ARect: TRect; const AText: string; AColor: TAtlasColor;
  AStyle: TFontStyles);
begin
  if AText = '' then
  begin
    Exit;
  end;
  ACanvas.Font.Color := ToColor(AColor);
  ACanvas.Font.Style := AStyle;
  ACanvas.TextOut(AX, ARect.Top + (ARect.Height - ACanvas.TextHeight('Ag')) div 2, AText);
  Inc(AX, ACanvas.TextWidth(AText));
end;

/// <summary>Gedämpfte Marken hinter dem Namen: Art des Typs, class, override, virtual, abstract.</summary>
function ExtraText(const ANode: TAtlasOutlineNode): string;
begin
  Result := '';
  if (ANode.Category = TAtlasOutlineCategory.TypeDecl) and (ANode.Detail <> '') then
  begin
    Result := Result + '  ' + ANode.Detail;
  end;
  if ANode.ClassMember then
  begin
    Result := Result + '  class';
  end;
  if ANode.IsOverride then
  begin
    Result := Result + '  override';
  end;
  if ANode.IsVirtual and not ANode.IsOverride then
  begin
    Result := Result + '  virtual';
  end;
  if ANode.IsAbstract then
  begin
    Result := Result + '  abstract';
  end;
end;

/// <summary>Name des Knotens: Abschnitte fett, Treffer in Textfarbe, bloße Rahmen gedämpft; ohne Rumpf kursiv
/// (#2577).</summary>
procedure PutName(ACanvas: TCanvas; var AX: Integer; const ARect: TRect; const ANode: TAtlasOutlineNode;
  AMatched: Boolean; const AColors: TAtlasColors);
var
  mStyle: TFontStyles;
begin
  mStyle := [];
  if ANode.Unimplemented then
  begin
    mStyle := [fsItalic];
  end;
  if ANode.Category = TAtlasOutlineCategory.Section then
  begin
    PutText(ACanvas, AX, ARect, ANode.Name, AColors.Keyword, [fsBold]);
  end
  else if AMatched then
  begin
    PutText(ACanvas, AX, ARect, ANode.Name, AColors.Text, mStyle);
  end
  else
  begin
    PutText(ACanvas, AX, ARect, ANode.Name, AColors.Muted, mStyle);
  end;
end;

/// <summary>Marken hinter dem Namen: „nicht implementiert“ und mit AShowConditions der aktive Zweig der bedingten
/// Kompilierung (#845).</summary>
procedure PutMarks(ACanvas: TCanvas; var AX: Integer; const ARect: TRect; const ANode: TAtlasOutlineNode;
  AShowConditions: Boolean; const AColors: TAtlasColors);
begin
  if ANode.Unimplemented then
  begin
    PutText(ACanvas, AX, ARect, '  ' + TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineUnimplemented),
      AColors.Warn, [fsItalic]);
  end;
  if AShowConditions and (ANode.Condition <> '') then
  begin
    PutText(ACanvas, AX, ARect, '  ' + ANode.Condition, AColors.Accent, []);
  end;
end;

/// <summary>Geerbte Zeile (#2581): Gruppen gedämpft fett, abstrakte offene in Fehlerfarbe, überschriebene
/// durchgestrichen, Ziel unbekannt kursiv; dahinter gedämpft das Detail.</summary>
procedure PutExtra(ACanvas: TCanvas; var AX: Integer; const ARect: TRect; const AExtra: TAtlasOutlineExtraRow;
  const AColors: TAtlasColors);
begin
  case AExtra.Style of
    TAtlasOutlineExtraStyle.Group:
      PutText(ACanvas, AX, ARect, AExtra.Text, AColors.Muted, [fsBold]);
    TAtlasOutlineExtraStyle.Open:
      PutText(ACanvas, AX, ARect, AExtra.Text, AColors.Error, []);
    TAtlasOutlineExtraStyle.Overridden:
      PutText(ACanvas, AX, ARect, AExtra.Text, AColors.Muted, [fsStrikeOut]);
    TAtlasOutlineExtraStyle.Missing:
      PutText(ACanvas, AX, ARect, AExtra.Text, AColors.Warn, [fsItalic]);
  else
    PutText(ACanvas, AX, ARect, AExtra.Text, AColors.Muted, []);
  end;
  if AExtra.Detail <> '' then
  begin
    PutText(ACanvas, AX, ARect, '  ' + AExtra.Detail, AColors.Muted, []);
  end;
end;

/// <summary>Text einer geerbten Zeile wie gezeichnet.</summary>
function ExtraRowText(const AExtra: TAtlasOutlineExtraRow): string;
begin
  Result := AExtra.Text;
  if AExtra.Detail <> '' then
  begin
    Result := Result + ' · ' + AExtra.Detail;
  end;
end;

procedure TAtlasOutlineFrameRows.ListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
  State: TOwnerDrawState);
var
  mColors: TAtlasColors;
  mCanvas: TCanvas;
  mBox: TRect;
  X: Integer;
begin
  if (Index < 0) or (Index > High(FRows)) then
  begin
    Exit;
  end;
  mColors := StyleColors(FList);
  // Fläche unter den Zeilen in derselben Farbe wie die Zeilen.
  if FList.Color <> ToColor(mColors.Surface) then
  begin
    FList.Color := ToColor(mColors.Surface);
  end;
  mCanvas := FList.Canvas;
  mCanvas.Brush.Style := bsSolid;
  mCanvas.Brush.Color := ToColor(mColors.Surface);
  if odSelected in State then
  begin
    mCanvas.Brush.Color := ToColor(mColors.Selection);
  end;
  mCanvas.FillRect(Rect);
  mCanvas.Brush.Style := bsClear;
  mCanvas.Font.Assign(FList.Font);
  mBox := ExpanderRect(Index, Rect);
  X := mBox.Left;
  if RowHasChildren(Index) and (FFilter.Text = '') and IsCollapsed(Index) then
  begin
    PutText(mCanvas, X, Rect, '▸', mColors.Muted, []);
  end
  else if RowHasChildren(Index) then
  begin
    PutText(mCanvas, X, Rect, '▾', mColors.Muted, []);
  end;
  X := mBox.Right + Scale(2);
  DrawRowText(mCanvas, X, Rect, FRows[Index], mColors);
  if odFocused in State then
  begin
    mCanvas.DrawFocusRect(Rect);
  end;
end;

procedure TAtlasOutlineFrameRows.DrawRowText(ACanvas: TCanvas; AX: Integer; const ARect: TRect;
  const ARow: TAtlasOutlineRow; const AColors: TAtlasColors);
var
  mNode: TAtlasOutlineNode;
  mMark: string;
  X: Integer;
begin
  X := AX;
  mNode := FNodes[ARow.Node];
  case ARow.Kind of
    // Verweis auf einen Eintrag weiter oben (#2580): gedämpft, ohne Marken.
    TAtlasOutlineRowKind.Reference:
      PutText(ACanvas, X, ARect, TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineReferenceAbove,
        [mNode.Name]), AColors.Muted, [fsItalic]);
    TAtlasOutlineRowKind.Data:
      PutText(ACanvas, X, ARect, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineDataGroup),
        AColors.Muted, [fsBold]);
    TAtlasOutlineRowKind.Extra:
      PutExtra(ACanvas, X, ARect, FExtras[ARow.Extra], AColors);
  else
    mMark := TAtlasOutline.VisibilityMark(mNode.Visibility);
    if mMark <> '' then
    begin
      PutText(ACanvas, X, ARect, mMark + ' ', AColors.Accent, []);
    end;
    PutName(ACanvas, X, ARect, mNode, ARow.Matched, AColors);
    PutText(ACanvas, X, ARect, ExtraText(mNode), AColors.Muted, []);
    PutMarks(ACanvas, X, ARect, mNode, FShowConditions, AColors);
  end;
end;

function TAtlasOutlineFrameRows.RowText(AIndex: Integer): string;
var
  mNode: TAtlasOutlineNode;
begin
  mNode := FNodes[FRows[AIndex].Node];
  if FRows[AIndex].Kind = TAtlasOutlineRowKind.Reference then
  begin
    Exit(TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineReferenceAbove, [mNode.Name]));
  end;
  if FRows[AIndex].Kind = TAtlasOutlineRowKind.Data then
  begin
    Exit(TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineDataGroup));
  end;
  if FRows[AIndex].Kind = TAtlasOutlineRowKind.Extra then
  begin
    Exit(ExtraRowText(FExtras[FRows[AIndex].Extra]));
  end;
  Result := TAtlasOutline.VisibilityMark(mNode.Visibility);
  if Result <> '' then
  begin
    Result := Result + ' ';
  end;
  Result := Result + mNode.Name;
  if (mNode.Category = TAtlasOutlineCategory.TypeDecl) and (mNode.Detail <> '') then
  begin
    Result := Result + ' · ' + mNode.Detail;
  end;
  if mNode.ClassMember then
  begin
    Result := Result + cMarkClass;
  end;
  if mNode.IsOverride then
  begin
    Result := Result + cMarkOverride;
  end;
  if mNode.IsVirtual and not mNode.IsOverride then
  begin
    Result := Result + cMarkVirtual;
  end;
  if mNode.IsAbstract then
  begin
    Result := Result + cMarkAbstract;
  end;
  if mNode.Unimplemented then
  begin
    Result := Result + ' · ' + TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineUnimplemented);
  end;
  if FShowConditions and (mNode.Condition <> '') then
  begin
    Result := Result + ' · ' + mNode.Condition;
  end;
end;

procedure TAtlasOutlineFrame.SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mIndex: Integer;
begin
  case Key of
    VK_DOWN:
      if Length(FRows) > 0 then
      begin
        FList.SetFocus;
        if FList.ItemIndex < 0 then
        begin
          SelectRow(0);
        end;
        Key := 0;
      end;
    VK_RETURN:
      begin
        // Erster Treffer, nicht der erste Rahmen.
        for mIndex := 0 to High(FRows) do
        begin
          if FRows[mIndex].Matched then
          begin
            SelectRow(mIndex);
            OpenSelected(ssCtrl in Shift);
            Break;
          end;
        end;
        Key := 0;
      end;
    VK_ESCAPE:
      begin
        FSearch.Text := '';
        Key := 0;
      end;
  end;
end;

procedure TAtlasOutlineFrame.SearchKeyPress(Sender: TObject; var Key: Char);
begin
  TAtlasControls.SuppressBeep(Key);
end;

procedure TAtlasOutlineFrame.VisibilityClick(Sender: TObject);
var
  mOrigin: TPoint;
begin
  mOrigin := FVisibilityButton.ClientToScreen(Point(0, FVisibilityButton.Height));
  FVisibilityMenu.Popup(mOrigin.X, mOrigin.Y);
end;

procedure TAtlasOutlineFrame.KindClick(Sender: TObject);
var
  mOrigin: TPoint;
begin
  mOrigin := FKindButton.ClientToScreen(Point(0, FKindButton.Height));
  FKindMenu.Popup(mOrigin.X, mOrigin.Y);
end;

procedure TAtlasOutlineFrame.SortClick(Sender: TObject);
var
  mOrigin: TPoint;
begin
  mOrigin := FSortButton.ClientToScreen(Point(0, FSortButton.Height));
  FSortMenu.Popup(mOrigin.X, mOrigin.Y);
end;

procedure TAtlasOutlineFrame.SortItemClick(Sender: TObject);
begin
  Sort := TAtlasOutlineSort((Sender as TMenuItem).Tag);
  if Assigned(FOnSortChanged) then
  begin
    FOnSortChanged(FSort);
  end;
end;

procedure TAtlasOutlineFrame.VisibilityItemClick(Sender: TObject);
var
  mItem: TMenuItem;
  mVisibility: TAtlasOutlineVisibility;
  mNext: TAtlasOutlineVisibilities;
begin
  mItem := TMenuItem(Sender);
  if mItem.Tag = cTagAll then
  begin
    SetVisibilities([]);
    Exit;
  end;
  mVisibility := TAtlasOutline.cFilterVisibilities[mItem.Tag];
  // Aus „alle“ heraus wählt ein Klick genau diese Sichtbarkeit, sonst schaltet er sie um.
  if FFilter.AllVisibilities then
  begin
    mNext := [mVisibility];
  end
  else
  begin
    mNext := FFilter.Visibilities * [TAtlasOutlineVisibility.Private, TAtlasOutlineVisibility.Protected,
      TAtlasOutlineVisibility.Public, TAtlasOutlineVisibility.Published];
    if mVisibility in mNext then
    begin
      Exclude(mNext, mVisibility);
    end
    else
    begin
      Include(mNext, mVisibility);
    end;
  end;
  SetVisibilities(mNext);
end;

procedure TAtlasOutlineFrame.KindItemClick(Sender: TObject);
var
  mItem: TMenuItem;
  mCategory: TAtlasOutlineCategory;
  mNext: TAtlasOutlineCategories;
begin
  mItem := TMenuItem(Sender);
  if mItem.Tag = cTagAll then
  begin
    SetCategories([]);
    Exit;
  end;
  mCategory := cKindCategories[mItem.Tag];
  if FFilter.AllCategories then
  begin
    mNext := [mCategory];
  end
  else
  begin
    mNext := FFilter.Categories - [TAtlasOutlineCategory.Section];
    if mCategory in mNext then
    begin
      Exclude(mNext, mCategory);
    end
    else
    begin
      Include(mNext, mCategory);
    end;
  end;
  SetCategories(mNext);
end;

procedure TAtlasOutlineFrame.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
var
  mIndex: Integer;
begin
  FExpanderClick := False;
  FMouseOpen := False;
  mIndex := FList.ItemAtPos(Point(X, Y), True);
  if (mIndex < 0) or (Button <> mbLeft) then
  begin
    Exit;
  end;
  if RowHasChildren(mIndex) and (X < ExpanderRect(mIndex, FList.ItemRect(mIndex)).Right) then
  begin
    FExpanderClick := True;
    ToggleRow(mIndex);
    Exit;
  end;
  // Strg und Umschalt wählen nur (#2578), ohne zu springen.
  FMouseOpen := Shift * [ssCtrl, ssShift] = [];
  if FMouseOpen then
  begin
    StartDragAt(mIndex, X, Y);
  end;
end;

procedure TAtlasOutlineFrame.ListClick(Sender: TObject);
begin
  RestrictSelection;
  // Auch Pfeiltasten melden OnClick; springen nur nach einem Mausklick auf einen Namen.
  if not FMouseOpen then
  begin
    Exit;
  end;
  FMouseOpen := False;
  // Verweis „↗ Name (oben)“: den Eintrag wählen, auf den er zeigt (#2580).
  if SelectReferenced(FList.ItemIndex) then
  begin
    Exit;
  end;
  OpenSelected(False);
end;

function TAtlasOutlineFrameRows.SelectReferenced(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FRows)) and (FRows[AIndex].Kind = TAtlasOutlineRowKind.Reference);
  if Result then
  begin
    SelectRow(NodeRowIn(FRows, FRows[AIndex].Node));
  end;
end;

procedure TAtlasOutlineFrame.ListDblClick(Sender: TObject);
begin
  if FExpanderClick then
  begin
    Exit;
  end;
  OpenSelected(True);
end;

procedure TAtlasOutlineFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mIndex: Integer;
begin
  if ReorderKey(Key, Shift) then
  begin
    Key := 0;
    Exit;
  end;
  mIndex := FList.ItemIndex;
  case Key of
    VK_RETURN:
      begin
        OpenSelected(ssCtrl in Shift);
        Key := 0;
      end;
    VK_LEFT:
      begin
        KeyLeft(mIndex);
        Key := 0;
      end;
    VK_RIGHT:
      begin
        if (mIndex >= 0) and IsCollapsed(mIndex) then
        begin
          ToggleRow(mIndex);
        end;
        Key := 0;
      end;
  end;
end;

procedure TAtlasOutlineFrame.KeyLeft(AIndex: Integer);
var
  mIndex: Integer;
begin
  if AIndex < 0 then
  begin
    Exit;
  end;
  if RowHasChildren(AIndex) and not IsCollapsed(AIndex) then
  begin
    ToggleRow(AIndex);
    Exit;
  end;
  if FNodes[FRows[AIndex].Node].Parent < 0 then
  begin
    Exit;
  end;
  for mIndex := AIndex - 1 downto 0 do
  begin
    if FRows[mIndex].Depth < FRows[AIndex].Depth then
    begin
      SelectRow(mIndex);
      Exit;
    end;
  end;
end;

procedure TAtlasOutlineFrame.ListMenuPopup(Sender: TObject);
var
  mNode: Integer;
  mExtra: TAtlasOutlineExtraRow;
begin
  mNode := SelectedNode;
  // Geerbte Zeilen springen mit „Zur Deklaration“ in den Vorfahr (#2581).
  FListMenu.Items[0].Enabled := (mNode >= 0) or SelectedExtra(mExtra);
  FListMenu.Items[1].Enabled := (mNode >= 0) and (FNodes[mNode].Body >= 0);
  UpdateBodyItems(mNode);
  UpdateOverrideItem;
  UpdateRefactorItems;
  FFollowItem.Checked := FFollowCursor;
end;

procedure TAtlasOutlineFrameBodies.UpdateBodyItems(ANode: Integer);
var
  mAll: TAtlasOutlineBodyRequest;
begin
  FBodyItem.Visible := FCanCreateBodies and not TAtlasOutlineBodyPlan.ForMember(FNodes, ANode).IsEmpty;
  mAll := TAtlasOutlineBodyPlan.ForType(FNodes, ANode);
  // Fehlt nur dieser eine Rumpf, genügt „Rumpf anlegen“.
  FAllBodiesItem.Visible := FCanCreateBodies and not mAll.IsEmpty and not (FBodyItem.Visible and
    (Length(mAll.Nodes) = 1));
  FAllBodiesItem.Caption := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineCreateAllBodies,
    [Length(mAll.Nodes)]);
end;

procedure TAtlasOutlineFrame.FireCreateBodies(const ARequest: TAtlasOutlineBodyRequest);
begin
  if not ARequest.IsEmpty and Assigned(FOnCreateBodies) then
  begin
    FOnCreateBodies(ARequest);
  end;
end;

procedure TAtlasOutlineFrame.BodyClick(Sender: TObject);
begin
  FireCreateBodies(TAtlasOutlineBodyPlan.ForMember(FNodes, SelectedNode));
end;

procedure TAtlasOutlineFrame.AllBodiesClick(Sender: TObject);
begin
  FireCreateBodies(TAtlasOutlineBodyPlan.ForType(FNodes, SelectedNode));
end;

procedure TAtlasOutlineFrame.BodiesButtonClick(Sender: TObject);
begin
  FireCreateBodies(CursorBodies);
end;

procedure TAtlasOutlineFrame.DeclarationClick(Sender: TObject);
begin
  OpenSelected(False);
end;

procedure TAtlasOutlineFrame.ImplementationClick(Sender: TObject);
begin
  OpenSelected(True);
end;

procedure TAtlasOutlineFrame.FollowClick(Sender: TObject);
begin
  FollowCursor := not FFollowCursor;
  if Assigned(FOnFollowChanged) then
  begin
    FOnFollowChanged(FFollowCursor);
  end;
end;

procedure TAtlasOutlineFrame.OpenSelected(AImplementation: Boolean);
var
  mNode: Integer;
begin
  // Geerbte Zeile: Deklaration im Vorfahr (#2581).
  if OpenExtra then
  begin
    Exit;
  end;
  mNode := SelectedNode;
  if (mNode >= 0) and Assigned(FOnOpen) then
  begin
    FOnOpen(mNode, AImplementation);
  end;
end;

{ TAtlasOutlineFrameMembers }

procedure TAtlasOutlineFrameMembers.WireDrag;
begin
  FDrag := TAtlasOutlineDragGesture.CreateFor(Self, FList, Scale(2));
  FList.OnMouseMove := ListMouseMove;
  FList.OnMouseUp := ListMouseUp;
end;

function TAtlasOutlineFrameMembers.DragState: TAtlasOutlineDragState;
begin
  Result.Nodes := FNodes;
  Result.Rows := FRows;
  Result.CanReorder := FCanDragMembers and Assigned(FOnReorder) and TAtlasOutlineReorderPlan.CanDrag(FSort,
    FFilter.Text);
end;

procedure TAtlasOutlineFrameMembers.NodesChanged;
begin
  inherited;
  // Neue Knoten: Der gezogene Index stimmt nicht mehr.
  if FDrag <> nil then
  begin
    FDrag.Stop;
  end;
end;

procedure TAtlasOutlineFrameMembers.StartDragAt(AIndex, AX, AY: Integer);
begin
  if (FDrag <> nil) and FCanDragMembers then
  begin
    FDrag.Start(DragState, AIndex, AX, AY);
  end;
end;

procedure TAtlasOutlineFrameMembers.ListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if FDrag.Armed then
  begin
    FDrag.Move(DragState, X, Y, Shift);
  end;
end;

procedure TAtlasOutlineFrameMembers.ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
var
  mReorder: TAtlasOutlineReorder;
begin
  if FDrag.Armed and FDrag.Finish(DragState, Button, Shift, Point(X, Y), mReorder) and Assigned(FOnReorder) then
  begin
    FOnReorder(mReorder);
  end;
end;

function TAtlasOutlineFrameMembers.ReorderKey(AKey: Word; AShift: TShiftState): Boolean;
var
  mReorder: TAtlasOutlineReorder;
begin
  Result := (AKey = VK_ESCAPE) and (FDrag <> nil) and FDrag.Armed;
  if Result then
  begin
    FDrag.Stop;
    Exit;
  end;
  // Strg+Alt+↑/↓ gehört dem Umordnen, auch wenn es gerade nicht geht.
  Result := ((AKey = VK_UP) or (AKey = VK_DOWN)) and (AShift * [ssCtrl, ssAlt, ssShift] = [ssCtrl, ssAlt]);
  if Result and Assigned(FOnReorder) and DragState.CanReorder and TAtlasOutlineReorderPlan.Step(FNodes, FRows,
    FList.ItemIndex, AKey = VK_DOWN, mReorder) then
  begin
    FOnReorder(mReorder);
  end;
end;

function TAtlasOutlineFrameMembers.RowSelected(AIndex: Integer): Boolean;
begin
  Result := FList.HandleAllocated and (AIndex >= 0) and (AIndex <= High(FRows)) and (AIndex < FList.Count) and
    FList.Selected[AIndex];
end;

procedure TAtlasOutlineFrameMembers.SetRowSelected(AIndex: Integer; ASelected: Boolean);
begin
  if FList.MultiSelect and ListCanHaveHandle and (AIndex >= 0) and (AIndex <= High(FRows)) then
  begin
    FList.HandleNeeded;
    FList.Selected[AIndex] := ASelected;
  end;
end;

function TAtlasOutlineFrameMembers.SelectedNodes: TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  if not FList.MultiSelect then
  begin
    if SelectedNode >= 0 then
    begin
      Result := [SelectedNode];
    end;
    Exit;
  end;
  for mIndex := 0 to High(FRows) do
  begin
    if (FRows[mIndex].Kind = TAtlasOutlineRowKind.Node) and RowSelected(mIndex) then
    begin
      Result := Result + [FRows[mIndex].Node];
    end;
  end;
end;

function TAtlasOutlineFrameMembers.SelectedMembers: TAtlasOutlineMembers;
var
  mAnchor: Integer;
begin
  mAnchor := SelectedNode;
  if mAnchor < 0 then
  begin
    // Schreibmarke auf einer abgewählten Zeile: das erste gewählte Mitglied ist der Anker.
    Result := TAtlasOutlineMemberPlan.Members(FNodes, SelectedNodes);
    if Result <> nil then
    begin
      mAnchor := Result[0].Node;
    end;
  end;
  Result := TAtlasOutlineMemberPlan.Members(FNodes, TAtlasOutlineMemberPlan.Restrict(FNodes, mAnchor,
    SelectedNodes));
end;

procedure TAtlasOutlineFrameMembers.RestrictSelection;
var
  mCaret, mIndex: Integer;
  mKeep: TArray<Integer>;
  mKeepRow: Boolean;
begin
  if not FList.MultiSelect or not FList.HandleAllocated or (FList.SelCount <= 1) then
  begin
    Exit;
  end;
  mCaret := FList.ItemIndex;
  if (mCaret < 0) or (mCaret > High(FRows)) then
  begin
    Exit;
  end;
  mKeep := nil;
  if FRows[mCaret].Kind = TAtlasOutlineRowKind.Node then
  begin
    mKeep := TAtlasOutlineMemberPlan.Restrict(FNodes, FRows[mCaret].Node, SelectedNodes);
  end;
  for mIndex := 0 to High(FRows) do
  begin
    // Verweise, Kopfzeilen und Geerbtes gehen nie mit; ist die Schreibmarke dort, nur sie.
    mKeepRow := (mIndex = mCaret) or ((FRows[mIndex].Kind = TAtlasOutlineRowKind.Node) and
      TAtlasOutlineMemberPlan.Contains(mKeep, FRows[mIndex].Node));
    if not mKeepRow and RowSelected(mIndex) then
    begin
      FList.Selected[mIndex] := False;
    end;
  end;
end;

procedure TAtlasOutlineFrameMembers.ClearRefactorItems;
var
  mItem: TMenuItem;
begin
  for mItem in FRefactorItems do
  begin
    mItem.Free;
  end;
  FRefactorItems := nil;
  FActions := nil;
end;

function TAtlasOutlineFrameMembers.AddRefactorItem(const ACaption: string; ATag: Integer): TMenuItem;
begin
  Result := TMenuItem.Create(FListMenu);
  Result.Caption := ACaption;
  Result.Tag := ATag;
  if ATag >= 0 then
  begin
    Result.OnClick := RefactorItemClick;
  end
  else
  begin
    Result.Enabled := False;
  end;
  FListMenu.Items.Add(Result);
  FRefactorItems := FRefactorItems + [Result];
end;

procedure TAtlasOutlineFrameMembers.UpdateRefactorItems;
const
  cTexts: array[TAtlasOutlineRefactoring] of TAtlasOutlineWindowTextId = (TAtlasOutlineWindowTextId.OutlineMoveUp,
    TAtlasOutlineWindowTextId.OutlineMoveDown, TAtlasOutlineWindowTextId.OutlineExtractInterface,
    TAtlasOutlineWindowTextId.OutlineExtractSuperclass, TAtlasOutlineWindowTextId.OutlineSafeDelete);
  /// <summary>Tag der Kopfzeile und der Trennlinie: kein Umbau.</summary>
  cNoAction = -1;
var
  mMembers: TAtlasOutlineMembers;
  mActions: TAtlasOutlineRefactorActions;
  mIndex: Integer;
begin
  ClearRefactorItems;
  mMembers := SelectedMembers;
  if (mMembers = nil) or not Assigned(FOnMemberActions) then
  begin
    Exit;
  end;
  mActions := FOnMemberActions(mMembers);
  if mActions = nil then
  begin
    Exit;
  end;
  AddRefactorItem(cLineCaption, cNoAction);
  if Length(mMembers) > 1 then
  begin
    AddRefactorItem(TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineMembersSelected,
      [Length(mMembers)]), cNoAction);
  end;
  for mIndex := 0 to High(mActions) do
  begin
    AddRefactorItem(TAtlasOutlineWindowStrings.Text(cTexts[mActions[mIndex].Refactoring]), mIndex);
  end;
  FActions := mActions;
end;

procedure TAtlasOutlineFrameMembers.RefactorItemClick(Sender: TObject);
var
  mIndex: Integer;
  mMembers: TAtlasOutlineMembers;
begin
  mIndex := TMenuItem(Sender).Tag;
  mMembers := SelectedMembers;
  if (mIndex < 0) or (mIndex > High(FActions)) or (mMembers = nil) or not Assigned(FOnRefactor) then
  begin
    Exit;
  end;
  FOnRefactor(FActions[mIndex], mMembers);
end;

end.
