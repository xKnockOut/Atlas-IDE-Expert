/// <summary>Gliederung im Seitenfenster: Knoten, Filter, Zugeklapptes, die gezeigten Zeilen und ihr Zeichnen.</summary>
/// <remarks>
/// Gliederung im Seitenfenster (#537, #3096): Knoten, Filter, Zugeklapptes,
/// die gezeigten Zeilen und ihr Zeichnen.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Frame.Rows;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.Plugin.Outline.Model,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Outline.Hosting.InheritedPlan,
  Atlas.IDE.Editor.Outline.Hosting.Frame.Parts;

type
  /// <summary>Gliederung, Filter, Zugeklapptes und die gezeigten Zeilen.</summary>
  TAtlasOutlineFrameRows = class(TAtlasOutlineFrameParts)
  private
    /// <summary>Alle Zeilen nach Filter und Sortierung, ohne Rücksicht auf Zugeklapptes.</summary>
    FAllRows: TArray<TAtlasOutlineRow>;
    /// <summary>Zeilen aus Knoten, Filter und Zugeklapptem aufbauen; danach ist nichts gewählt.</summary>
    procedure FillRows;
    /// <summary>Zeichen, Name und Marken der Zeile ARow ab AX (Verweis und Kopfzeile „Daten“ eigens).</summary>
    procedure DrawRowText(ACanvas: TCanvas; AX: Integer; const ARect: TRect; const ARow: TAtlasOutlineRow;
      const AColors: TAtlasColors);
    /// <summary>Bedingungen der Einträge zeigen?</summary>
    procedure SetShowConditions(AValue: Boolean);
    /// <summary>Ordnung der Liste; füllt sie neu.</summary>
    procedure SetSort(AValue: TAtlasOutlineSort);
  protected
    FNodes: TAtlasOutlineNodes;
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
    /// <summary>Hat die Zeile AIndex Kinder, also einen Knopf zum Auf- und Zuklappen?</summary>
    function RowHasChildren(AIndex: Integer): Boolean;
    /// <summary>Ist die gezeigte Zeile AIndex zugeklappt?</summary>
    function IsCollapsed(AIndex: Integer): Boolean;
    /// <summary>Rechteck des Knopfs zum Auf- und Zuklappen in der Zeile AIndex mit dem Rechteck ARect.</summary>
    function ExpanderRect(AIndex: Integer; const ARect: TRect): TRect;
    /// <summary>Liste neu füllen; die Auswahl bleibt beim selben Knoten.</summary>
    procedure Refill; overload;
    /// <summary>Liste neu füllen und den Knoten mit dem Pfad ASelectedPath wählen.</summary>
    procedure Refill(const ASelectedPath: string); overload;
    /// <summary>Beschriftung des Ordnungsknopfs und die Häkchen der Menüs nachziehen.</summary>
    procedure UpdateButtons;
    /// <summary>Hinweis zeigen, wenn die Liste leer ist.</summary>
    procedure UpdateMessage;
    /// <summary>Zeile AIndex der Liste zeichnen.</summary>
    procedure ListDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
    /// <summary>Ist Zeile AIndex ein Verweis, deren Ziel wählen; False sonst.</summary>
    function SelectReferenced(AIndex: Integer): Boolean;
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
    /// <summary>Knoten der Gliederung.</summary>
    property Nodes: TAtlasOutlineNodes read FNodes;
    /// <summary>Gezeigte Zeilen.</summary>
    property Rows: TArray<TAtlasOutlineRow> read FRows;
    /// <summary>Filter aus Suchtext, Sichtbarkeiten und Arten.</summary>
    property Filter: TAtlasOutlineFilter read FFilter;
    /// <summary>Bedingung des aktiven {$IFDEF}-Zweigs hinter dem Eintrag zeigen (#845).</summary>
    property ShowConditions: Boolean read FShowConditions write SetShowConditions;
    /// <summary>Ordnung der Liste.</summary>
    property Sort: TAtlasOutlineSort read FSort write SetSort;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Vcl.Theme.Service;

const
  cIndentPx = 14;
  cExpanderPx = 14;
  /// <summary>Einzug der ersten Ebene bei 96 dpi.</summary>
  cRowIndentPx = 4;
  /// <summary>Schlüsselwörter hinter dem Namen; Delphi-Syntax, daher nicht übersetzt.</summary>
  cMarkClass = ' · class';
  cMarkOverride = ' · override';
  cMarkVirtual = ' · virtual';
  cMarkAbstract = ' · abstract';
  /// <summary>Punkt vor einem neuen oder geänderten Eintrag (#2576).</summary>
  cChangeDot = '● ';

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

destructor TAtlasOutlineFrameRows.Destroy;
begin
  FCollapsed.Free;
  inherited Destroy;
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

procedure TAtlasOutlineFrameRows.FillRows;
var
  mIndex, mSkip: Integer;
  mRow: TAtlasOutlineRow;
begin
  FExtras := nil;
  FAllRows := ExtendRows(TAtlasOutline.Rows(FNodes, FFilter, FSort));
  FRows := nil;
  // Zugeklapptes auslassen; mit Suchtext oder „Nur geänderte“ ist alles offen.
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
    if not FFilter.Narrows and RowCollapsed(FCollapsed, FNodes, FExtras, mRow) then
    begin
      mSkip := mRow.Depth;
    end;
  end;
  // Count braucht das Fenster; ohne Formular setzt CreateWnd die Zahl nach.
  if ListCanHaveHandle then
  begin
    SetListCount(FList, Length(FRows));
  end;
  FList.Invalidate;
  UpdateMessage;
end;

procedure TAtlasOutlineFrameRows.Refill;
var
  mNode: Integer;
begin
  // Nach der Nummer, nicht nach dem Pfad: Überladungen haben denselben.
  mNode := SelectedNode;
  FillRows;
  SelectRow(NodeRowIn(FRows, mNode));
end;

procedure TAtlasOutlineFrameRows.Refill(const ASelectedPath: string);
var
  mIndex: Integer;
begin
  FillRows;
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
end;

procedure TAtlasOutlineFrameRows.UpdateButtons;
var
  mItem: TMenuItem;
begin
  FSortButton.Caption := SortCaption(FSort) + ' ▾';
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
      mItem.Checked := KindCategory(mItem.Tag) in FFilter.Categories;
    end;
  end;
  // Ein aktiver Filter ist am Knopf zu sehen.
  FVisibilityButton.Font.Style := [];
  if not FFilter.AllVisibilities then
  begin
    FVisibilityButton.Font.Style := [fsBold];
  end;
  FKindButton.Font.Style := [];
  if not FFilter.AllCategories or (FFilter.Only <> nil) then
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

procedure TAtlasOutlineFrameRows.SetNodes(const ANodes: TAtlasOutlineNodes);
var
  mSelected: string;
begin
  // Pfad vor dem Wechsel: Die Indizes der alten Zeilen gelten für die neuen Knoten nicht.
  mSelected := NodePath(FNodes, SelectedNode);
  FRows := nil;
  FNodes := ANodes;
  NodesChanged;
  FMessageText := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineNoMatch);
  Refill(mSelected);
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
      // Nach dem Füllen kann die Schreibmarke schon dort stehen, ohne dass die Zeile gewählt ist.
      if (FList.ItemIndex <> mIndex) or (SelectedNode <> mNode) then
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

/// <summary>„neu“ bzw. „geändert“ (#2576); '' ohne Änderung und bei Typen, die nur den Punkt tragen.</summary>
function ChangeText(const ANode: TAtlasOutlineNode; AChange: TAtlasOutlineChange): string;
begin
  Result := '';
  if ANode.Category = TAtlasOutlineCategory.TypeDecl then
  begin
    Exit;
  end;
  case AChange of
    TAtlasOutlineChange.Added:
      Result := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineChangeNew);
    TAtlasOutlineChange.Modified:
      Result := TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineChangeModified);
  else
    // Unverändert: kein Text.
  end;
end;

/// <summary>Farbe der Änderung wie die Marke am Rand: neu grün, geändert in der Akzentfarbe.</summary>
function ChangeColor(AChange: TAtlasOutlineChange; const AColors: TAtlasColors): TAtlasColor;
begin
  Result := AColors.Accent;
  if AChange = TAtlasOutlineChange.Added then
  begin
    Result := AColors.Add;
  end;
end;

/// <summary>Punkt vor dem Eintrag; ohne Änderung bleibt sein Platz frei, damit die Namen untereinander stehen.
/// </summary>
procedure PutDot(ACanvas: TCanvas; var AX: Integer; const ARect: TRect; AChange: TAtlasOutlineChange;
  const AColors: TAtlasColors);
begin
  if AChange = TAtlasOutlineChange.None then
  begin
    ACanvas.Font.Style := [];
    Inc(AX, ACanvas.TextWidth(cChangeDot));
  end
  else
  begin
    PutText(ACanvas, AX, ARect, cChangeDot, ChangeColor(AChange, AColors), []);
  end;
end;

/// <summary>Geerbte Zeile (#2581): Gruppen gedämpft fett, abstrakte offene in Fehlerfarbe, überschriebene
/// durchgestrichen, Ziel unbekannt kursiv; dahinter gedämpft das Detail. Gelöschte Zeilen (#2576) in
/// Fehlerfarbe.</summary>
procedure PutExtra(ACanvas: TCanvas; var AX: Integer; const ARect: TRect; const AExtra: TAtlasOutlineExtraRow;
  const AColors: TAtlasColors);
begin
  case AExtra.Style of
    TAtlasOutlineExtraStyle.Group:
      PutText(ACanvas, AX, ARect, AExtra.Text, AColors.Muted, [fsBold]);
    TAtlasOutlineExtraStyle.Open, TAtlasOutlineExtraStyle.Deleted:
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

procedure TAtlasOutlineFrameRows.ListDrawItem(AControl: TWinControl; // lsp-ignore: unused-parameter
  AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
var
  mColors: TAtlasColors;
  mCanvas: TCanvas;
  mBox: TRect;
  X: Integer;
begin
  if (AIndex < 0) or (AIndex > High(FRows)) then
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
  if odSelected in AState then
  begin
    mCanvas.Brush.Color := ToColor(mColors.Selection);
  end;
  mCanvas.FillRect(ARect);
  mCanvas.Brush.Style := bsClear;
  mCanvas.Font.Assign(FList.Font);
  mBox := ExpanderRect(AIndex, ARect);
  X := mBox.Left;
  if RowHasChildren(AIndex) and not FFilter.Narrows and IsCollapsed(AIndex) then
  begin
    PutText(mCanvas, X, ARect, '▸', mColors.Muted, []);
  end
  else if RowHasChildren(AIndex) then
  begin
    PutText(mCanvas, X, ARect, '▾', mColors.Muted, []);
  end;
  X := mBox.Right + Scale(2);
  DrawRowText(mCanvas, X, ARect, FRows[AIndex], mColors);
  if odFocused in AState then
  begin
    mCanvas.DrawFocusRect(ARect);
  end;
end;

procedure TAtlasOutlineFrameRows.DrawRowText(ACanvas: TCanvas; AX: Integer; const ARect: TRect;
  const ARow: TAtlasOutlineRow; const AColors: TAtlasColors);
var
  mNode: TAtlasOutlineNode;
  mMark, mChange: string;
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
    // Der Filter „Nur geänderte“ steht nur mit Vergleichsstand zur Wahl; ohne bleibt die Liste, wie sie war.
    if FOnlyChangedItem.Visible and (mNode.Category <> TAtlasOutlineCategory.Section) then
    begin
      PutDot(ACanvas, X, ARect, ARow.Change, AColors);
    end;
    mMark := TAtlasOutline.VisibilityMark(mNode.Visibility);
    if mMark <> '' then
    begin
      PutText(ACanvas, X, ARect, mMark + ' ', AColors.Accent, []);
    end;
    PutName(ACanvas, X, ARect, mNode, ARow.Matched, AColors);
    PutText(ACanvas, X, ARect, ExtraText(mNode), AColors.Muted, []);
    PutMarks(ACanvas, X, ARect, mNode, FShowConditions, AColors);
    mChange := ChangeText(mNode, ARow.Change);
    if mChange <> '' then
    begin
      PutText(ACanvas, X, ARect, '  ' + mChange, ChangeColor(ARow.Change, AColors), []);
    end;
  end;
end;

/// <summary>Text AText des Eintrags ANode mit Punkt und Änderung, wie gezeichnet (#2576).</summary>
function WithChange(const AText: string; const ANode: TAtlasOutlineNode; AChange: TAtlasOutlineChange): string;
var
  mChange: string;
begin
  Result := AText;
  if AChange <> TAtlasOutlineChange.None then
  begin
    Result := cChangeDot + Result;
  end;
  mChange := ChangeText(ANode, AChange);
  if mChange <> '' then
  begin
    Result := Result + ' · ' + mChange;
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
  Result := WithChange(Result, mNode, FRows[AIndex].Change);
end;

function TAtlasOutlineFrameRows.SelectReferenced(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FRows)) and (FRows[AIndex].Kind = TAtlasOutlineRowKind.Reference);
  if Result then
  begin
    SelectRow(NodeRowIn(FRows, FRows[AIndex].Node));
  end;
end;

end.
