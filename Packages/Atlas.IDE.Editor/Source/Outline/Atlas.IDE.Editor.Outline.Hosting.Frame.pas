unit Atlas.IDE.Editor.Outline.Hosting.Frame;

// Inhalt des Seitenfensters „Gliederung“ (#537), reine VCL: oben das
// Suchfeld (unscharf wie die Vervollständigung) und die Knöpfe
// „Sichtbarkeit“, „Art“ (Menüs zum Ankreuzen) und Sortierung
// (Quelltextreihenfolge oder alphabetisch), darunter die Gliederung als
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
  Atlas.IDE.Editor.Outline.Hosting.BodyPlan;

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
    FListMenu: TPopupMenu;
    FFollowItem: TMenuItem;
    FBodyItem: TMenuItem;
    FAllBodiesItem: TMenuItem;
    /// <summary>Unter der Liste: alle fehlenden Rümpfe des Typs am Cursor anlegen (#2577).</summary>
    FBodiesButton: TButton;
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
    FAlphabetical: Boolean;
    FShowConditions: Boolean;
    /// <summary>Pfade zugeklappter Knoten ("interface/TForm1"); bleiben über SetNodes erhalten.</summary>
    FCollapsed: TStringList;
    FMessageText: string;
    function PathOf(ANode: Integer): string;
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
    procedure SetShowConditions(AValue: Boolean);
    procedure SetAlphabetical(AValue: Boolean);
  protected
    procedure CreateWnd; override;
    /// <summary>Neue Knoten oder Hinweis (SetNodes, SetMessage); Ableitungen setzen ihren Stand zurück.</summary>
    procedure NodesChanged; virtual;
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
    property Alphabetical: Boolean read FAlphabetical write SetAlphabetical;
  end;

  /// <summary>Stelle der Schreibmarke und Anlegen fehlender Rümpfe (#2577).</summary>
  TAtlasOutlineFrameBodies = class(TAtlasOutlineFrameRows)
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

  TAtlasOutlineFrame = class(TAtlasOutlineFrameBodies)
  private
    FFollowCursor: Boolean;
    /// <summary>Der letzte Mausklick traf den Pfeil, nicht den Namen.</summary>
    FExpanderClick: Boolean;
    /// <summary>Linksklick auf einen Namen: der folgende OnClick springt (Pfeiltasten melden auch OnClick).</summary>
    FMouseOpen: Boolean;
    FOnOpen: TProc<Integer, Boolean>;
    FOnCreateBodies: TProc<TAtlasOutlineBodyRequest>;
    FOnSortChanged: TProc<Boolean>;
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
    /// <summary>Menüeinträge „Rumpf anlegen“ und „Alle fehlenden Rümpfe anlegen (n)“ für ANode.</summary>
    procedure UpdateBodyItems(ANode: Integer);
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
    /// <summary>Sortierknopf gedrückt: neuer Wert von Alphabetical.</summary>
    property OnSortChanged: TProc<Boolean> read FOnSortChanged write FOnSortChanged;
    /// <summary>„Cursor folgen“ im Kontextmenü umgeschaltet.</summary>
    property OnFollowChanged: TProc<Boolean> read FOnFollowChanged write FOnFollowChanged;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Service,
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
  /// <summary>Top eines alBottom-Steuerelements, das unter allen anderen liegen soll.</summary>
  cBelowAll = 10000;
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
  FMessageText := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineEmpty);
  UpdateButtons;
  UpdateMessage;
end;

procedure TAtlasOutlineFrame.SetFollowCursor(AValue: Boolean);
begin
  FFollowCursor := AValue;
  FFollowItem.Checked := AValue;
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
begin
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

procedure TAtlasOutlineFrameRows.SetAlphabetical(AValue: Boolean);
begin
  if FAlphabetical = AValue then
  begin
    Exit;
  end;
  FAlphabetical := AValue;
  UpdateButtons;
  Refill;
end;

procedure TAtlasOutlineFrameRows.CreateWnd;
begin
  inherited CreateWnd;
  FList.Style := lbVirtualOwnerDraw;
  FList.Count := Length(FRows);
end;

function TAtlasOutlineFrameRows.PathOf(ANode: Integer): string;
begin
  Result := '';
  while ANode >= 0 do
  begin
    Result := FNodes[ANode].Name + '/' + Result;
    ANode := FNodes[ANode].Parent;
  end;
end;

function TAtlasOutlineFrameRows.SelectedPath: string;
begin
  Result := '';
  if SelectedNode >= 0 then
  begin
    Result := PathOf(SelectedNode);
  end;
end;

function TAtlasOutlineFrameRows.RowHasChildren(AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(FAllRows) do
  begin
    if FAllRows[mIndex].Node = FRows[AIndex].Node then
    begin
      Exit((mIndex < High(FAllRows)) and (FAllRows[mIndex + 1].Depth > FAllRows[mIndex].Depth));
    end;
  end;
end;

function TAtlasOutlineFrameRows.IsCollapsed(AIndex: Integer): Boolean;
begin
  Result := FCollapsed.IndexOf(PathOf(FRows[AIndex].Node)) >= 0;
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

procedure TAtlasOutlineFrameRows.Refill(const ASelectedPath: string);
var
  mIndex, mSkip: Integer;
  mRow: TAtlasOutlineRow;
  mSort: TAtlasOutlineSort;
begin
  mSort := TAtlasOutlineSort.Source;
  if FAlphabetical then
  begin
    mSort := TAtlasOutlineSort.Alphabetical;
  end;
  FAllRows := TAtlasOutline.Rows(FNodes, FFilter, mSort);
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
    if (FFilter.Text = '') and (FCollapsed.IndexOf(PathOf(mRow.Node)) >= 0) then
    begin
      mSkip := mRow.Depth;
    end;
  end;
  // Count braucht das Fenster; ohne Formular setzt CreateWnd die Zahl nach.
  if ListCanHaveHandle then
  begin
    FList.HandleNeeded;
    FList.Count := Length(FRows);
  end;
  if ASelectedPath <> '' then
  begin
    for mIndex := 0 to High(FRows) do
    begin
      if SameText(PathOf(FRows[mIndex].Node), ASelectedPath) then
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
  if FAlphabetical then
  begin
    FSortButton.Caption := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineSortAlphabetical);
  end
  else
  begin
    FSortButton.Caption := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineSortSource);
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
  FList.OnDrawItem := ListDrawItem;
  FList.OnMouseDown := ListMouseDown;
  FList.OnClick := ListClick;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;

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
    mIndex := FCollapsed.IndexOf(PathOf(mParent));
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
    for mIndex := 0 to High(FRows) do
    begin
      if FRows[mIndex].Node = mNode then
      begin
        if FList.ItemIndex <> mIndex then
        begin
          SelectRow(mIndex);
        end;
        Exit(True);
      end;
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
  if (FList.ItemIndex >= 0) and (FList.ItemIndex <= High(FRows)) then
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
  mPath := PathOf(FRows[AIndex].Node);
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

procedure TAtlasOutlineFrameRows.ListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
  State: TOwnerDrawState);
var
  mColors: TAtlasColors;
  mCanvas: TCanvas;
  mNode: TAtlasOutlineNode;
  mBox: TRect;
  X: Integer;
  mMark: string;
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
  mNode := FNodes[FRows[Index].Node];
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
  mMark := TAtlasOutline.VisibilityMark(mNode.Visibility);
  if mMark <> '' then
  begin
    PutText(mCanvas, X, Rect, mMark + ' ', mColors.Accent, []);
  end;
  PutName(mCanvas, X, Rect, mNode, FRows[Index].Matched, mColors);
  PutText(mCanvas, X, Rect, ExtraText(mNode), mColors.Muted, []);
  PutMarks(mCanvas, X, Rect, mNode, FShowConditions, mColors);
  if odFocused in State then
  begin
    mCanvas.DrawFocusRect(Rect);
  end;
end;

function TAtlasOutlineFrameRows.RowText(AIndex: Integer): string;
var
  mNode: TAtlasOutlineNode;
begin
  mNode := FNodes[FRows[AIndex].Node];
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
begin
  Alphabetical := not FAlphabetical;
  if Assigned(FOnSortChanged) then
  begin
    FOnSortChanged(FAlphabetical);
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
  FMouseOpen := True;
end;

procedure TAtlasOutlineFrame.ListClick(Sender: TObject);
begin
  // Auch Pfeiltasten melden OnClick; springen nur nach einem Mausklick auf einen Namen.
  if not FMouseOpen then
  begin
    Exit;
  end;
  FMouseOpen := False;
  OpenSelected(False);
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
begin
  mNode := SelectedNode;
  FListMenu.Items[0].Enabled := mNode >= 0;
  FListMenu.Items[1].Enabled := (mNode >= 0) and (FNodes[mNode].Body >= 0);
  UpdateBodyItems(mNode);
  FFollowItem.Checked := FFollowCursor;
end;

procedure TAtlasOutlineFrame.UpdateBodyItems(ANode: Integer);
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
  mNode := SelectedNode;
  if (mNode >= 0) and Assigned(FOnOpen) then
  begin
    FOnOpen(mNode, AImplementation);
  end;
end;

end.
