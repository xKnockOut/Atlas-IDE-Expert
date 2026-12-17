/// <summary>Inhalt des Fensters „Atlas-Struktur“ ohne VCL und Windows: Zeilen, Gruppen, Verknüpfungen, Befunde, freie
/// Stellen, Ausblenden der Symbole und Abgleich des Baums.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Struktur“ (#609), ohne VCL und Windows.
/// - Zeilen als flache Liste mit Ebene (Level), die Oberfläche baut daraus
///   den Baum:
///     Steuerelemente (n)               Ebene 0
///       Formular, darunter nach Parent  Ebene 1 ff.
///     Nichtvisuelle Komponenten (n)    Ebene 0
///       Gruppe „TSQLQuery (2)“          Ebene 1
///         SQLQuery1                     Ebene 2
///           → SQLConnection (leer)      Ebene 3
///           ← DataSet dsKunden          Ebene 3
/// - Gruppen nach Klasse (sortiert nach Klassennamen) oder nach Art: Daten
///   (TDataSet-Nachfahren, TDataSource, Verbindungen), Aktionen und Menüs,
///   Dialoge, Bilder, Sonstiges. Gesucht wird die Klasse, dann ihre Vorfahren;
///   bekannte Klassen (TFDQuery, TOpenDialog …) stehen auch ohne Vorfahren in
///   der Tabelle. In der Gruppe nach Namen.
/// - Verknüpfungen einer nichtvisuellen Komponente: → ihre Verweise auf andere
///   Komponenten (Eigenschaft und Ziel), ← Verweise anderer Komponenten auf
///   sie. Ein leerer Verweis erscheint nur bei Pflichtverweisen (Connection,
///   SQLConnection, DataSet, DataSource) und trägt den Befund Empty. Popup-
///   Menüs, Bildlisten und DataSources, auf die nichts verweist, tragen den
///   Befund Unused.
/// - Filter: Name oder Klasse enthält den Text, ohne Groß-/Kleinschreibung;
///   gefilterte Steuerelemente stehen ohne Baum direkt unter dem Bereich.
/// - Freie Stelle für ein neues Symbol: am unteren Rand des Formulars von
///   links, dann Reihe für Reihe darüber; belegt ist eine Stelle, deren Symbol
///   ein vorhandenes überdeckt. Alles in Pixeln der DFM (Left/Top).
/// - Symbole auf der Formularfläche ausblenden (TAtlasStructureHide): Der
///   Befehl der IDE schaltet eine Umgebungsoption für alle Designer um. Er
///   läuft nur, solange ein visuelles Formular fertig im Designer steht; sonst
///   wartet der Schritt (Wait). Hat der Benutzer selbst ausgeblendet, bleibt
///   es dabei; hat er selbst wieder eingeblendet, gibt Atlas nichts zurück.
/// - Baum anpassen statt neu aufbauen (TAtlasStructurePatch): Bei über 1 500
///   Komponenten kostete das Leeren und Neufüllen des Baums bei jeder Änderung
///   spürbar Zeit. Eine Zeile bleibt stehen, wenn es sie vorher mit gleichem
///   Schlüssel, gleicher Ebene, gleicher Art und gleicher Elternzeile gab, ihre
///   Elternzeile bleibt und sie in der Reihenfolge der bleibenden Zeilen nicht
///   springt (längste aufsteigende Folge der alten Positionen). Gelöscht wird
///   nur die oberste nicht bleibende Zeile (ihre Kinder gehen mit), neue Zeilen
///   kommen vor ihr nächstes Geschwister oder ans Ende ihrer Elternzeile.
///   Eine Änderung trifft oft zwei Stellen (Steuerelement und Verknüpfung unter
///   seinem Popup-Menü); beide bleiben klein.</remarks>
unit Atlas.IDE.Designer.Forms.Structure;

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Structure;

type
  /// <summary>Wann Atlas die Symbole auf der Formularfläche ausblendet oder wieder einblendet.</summary>
  TAtlasStructureHide = class
  public
    /// <summary>Schritt für den Stand AState; ohne Settled nie Execute.</summary>
    class function Step(const AState: TAtlasStructureHideState): TAtlasStructureHideStep; static;
  end;

  /// <summary>Zeilen, Verknüpfungen, Befunde und freie Stellen des Fensters „Atlas-Struktur“.</summary>
  TAtlasStructure = class
  public const
    /// <summary>Kantenlänge eines Symbols im Designer in Pixeln der DFM.</summary>
    cIconSize = 28;
    /// <summary>Abstand zwischen zwei Symbolen bei der Suche nach einer freien Stelle, in Pixeln der DFM.</summary>
    cGap = 8;
  public
    /// <summary>Art nach Klasse und Vorfahren.</summary>
    class function KindOf(const AClassChain: TArray<string>): TAtlasStructureKind; static;
    /// <summary>Kurzer Schlüssel der Art (data, actions, dialogs, images, other).</summary>
    class function KindKey(AKind: TAtlasStructureKind): string; static;
    /// <summary>Zeilen des Fensters. ARoot: Name des Formulars in AItems; AByKind: Gruppen nach Art statt Klasse.
    /// </summary>
    class function Nodes(const AItems: TArray<TAtlasStructureItem>; const ARoot: string; AByKind: Boolean;
      const AFilter: string): TArray<TAtlasStructureNode>; static;
    /// <summary>Verknüpfungen der Komponente AName (Ebene ALevel).</summary>
    class function Links(const AItems: TArray<TAtlasStructureItem>; const AName: string;
      ALevel: Integer): TArray<TAtlasStructureNode>; static;
    /// <summary>Befund der Komponente AName: Unused, wenn ein Popup-Menü, eine Bildliste oder DataSource von
    /// niemandem verwendet wird.</summary>
    class function FindingOf(const AItems: TArray<TAtlasStructureItem>; const AName: string): TAtlasStructureFinding;
      static;
    /// <summary>Freie Stelle für ein neues Symbol im Client AClient neben den Symbolen AOccupied.</summary>
    class function FreePosition(const AOccupied: TArray<TPoint>; const AClient: TSize): TPoint; static;
    /// <summary>Abgleich der Zeilen AOld nach ANew für den Baum.</summary>
    class function PatchOf(const AOld, ANew: TArray<TAtlasStructureNode>): TAtlasStructurePatch; static;
    /// <summary>Zeilen, die Kinder haben (die folgende Zeile liegt eine Ebene tiefer), aufsteigend.</summary>
    class function RowsWithChildren(const ANodes: TArray<TAtlasStructureNode>): TArray<Integer>; static;
    /// <summary>Erste Zeile der Komponente AName (keine Verknüpfung, Groß-/Kleinschreibung egal); -1 ohne.</summary>
    class function IndexOfName(const ANodes: TArray<TAtlasStructureNode>; const AName: string): Integer; static;
  end;

  /// <summary>Stand des Formulars für das Fenster: Signatur, Namen und Lage der Symbole.</summary>
  TAtlasStructureModel = class
  public
    /// <summary>Signatur von Namen, Klassen, Elternelementen und Verweisen: Neu füllen nur bei Änderung.</summary>
    class function Signature(const AItems: TArray<TAtlasStructureItem>; const ARootName: string): string; static;
    /// <summary>Name als Ziel eines Verweises: aus einem eingebetteten Frame (AForeign, AOwnerName nicht leer)
    /// mit dem Frame davor („Frame1.Button1“).</summary>
    class function QualifiedName(const AName, AOwnerName: string; AForeign: Boolean): string; static;
    /// <summary>Lagen der Symbole aller nichtvisuellen Komponenten.</summary>
    class function Occupied(const AItems: TArray<TAtlasStructureItem>): TArray<TPoint>; static;
    /// <summary>Lage des Symbols aus TComponent.DesignInfo (Left im unteren, Top im oberen Wort, mit
    /// Vorzeichen).</summary>
    class function PositionOf(ADesignInfo: Integer): TPoint; static;
    /// <summary>DesignInfo für die Lage APoint (Gegenstück zu PositionOf).</summary>
    class function DesignInfoOf(const APoint: TPoint): Integer; static;
  end;

  /// <summary>IAtlasStructure über die Klassenmethoden von TAtlasStructure (für das Hosting).</summary>
  TAtlasStructureService = class(TInterfacedObject, IAtlasStructure)
  public
    /// <inheritdoc/>
    function Nodes(const AItems: TArray<TAtlasStructureItem>; const ARoot: string; AByKind: Boolean;
      const AFilter: string): TArray<TAtlasStructureNode>;
    /// <inheritdoc/>
    function FreePosition(const AOccupied: TArray<TPoint>; const AClient: TSize): TPoint;
    /// <inheritdoc/>
    function PatchOf(const AOld, ANew: TArray<TAtlasStructureNode>): TAtlasStructurePatch;
    /// <inheritdoc/>
    function RowsWithChildren(const ANodes: TArray<TAtlasStructureNode>): TArray<Integer>;
    /// <inheritdoc/>
    function IndexOfName(const ANodes: TArray<TAtlasStructureNode>; const AName: string): Integer;
  end;

  /// <summary>IAtlasStructureHide über die Klassenmethoden von TAtlasStructureHide (für das Hosting).</summary>
  TAtlasStructureHideService = class(TInterfacedObject, IAtlasStructureHide)
  public
    /// <inheritdoc/>
    function Step(const AState: TAtlasStructureHideState): TAtlasStructureHideStep;
  end;

  /// <summary>IAtlasStructureModel über die Klassenmethoden von TAtlasStructureModel (für das Hosting).</summary>
  TAtlasStructureModelService = class(TInterfacedObject, IAtlasStructureModel)
  public
    /// <inheritdoc/>
    function Signature(const AItems: TArray<TAtlasStructureItem>; const ARootName: string): string;
    /// <inheritdoc/>
    function QualifiedName(const AName, AOwnerName: string; AForeign: Boolean): string;
    /// <inheritdoc/>
    function Occupied(const AItems: TArray<TAtlasStructureItem>): TArray<TPoint>;
    /// <inheritdoc/>
    function PositionOf(ADesignInfo: Integer): TPoint;
    /// <inheritdoc/>
    function DesignInfoOf(const APoint: TPoint): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections;

type
  TKindClass = record
    ClassName: string;
    Kind: TAtlasStructureKind;
  end;

const
  cMargin = 8;
  cMaxDepth = 64;
  /// <summary>Ebene der Verknüpfungen unter einer nichtvisuellen Komponente.</summary>
  cLinkLevel = 3;
  cKindKeys: array[TAtlasStructureKind] of string = ('data', 'actions', 'dialogs', 'images', 'other');
  cRequired: array[0..3] of string = ('Connection', 'SQLConnection', 'DataSet', 'DataSource');
  cUsedByOthers: array[0..2] of string = ('TPopupMenu', 'TCustomImageList', 'TDataSource');
  cKindClasses: array[0..33] of TKindClass = (
    // Vorfahren
    (ClassName: 'TDataSet'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TDataSource'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TCustomConnection'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TFDCustomManager'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TFDCustomTransaction'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TBasicAction'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TCustomActionList'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TCustomActionManager'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TMenu'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TMenuItem'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TCommonDialog'; Kind: TAtlasStructureKind.Dialogs),
    (ClassName: 'TCustomImageList'; Kind: TAtlasStructureKind.Images),
    (ClassName: 'TCustomImageCollection'; Kind: TAtlasStructureKind.Images),
    // Bekannte Klassen, falls die Vorfahren fehlen (Text der DFM)
    (ClassName: 'TFDQuery'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TFDTable'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TFDMemTable'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TFDStoredProc'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TFDConnection'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TFDTransaction'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TClientDataSet'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TADOQuery'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TADOConnection'; Kind: TAtlasStructureKind.Data),
    (ClassName: 'TActionList'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TActionManager'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TMainMenu'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TPopupMenu'; Kind: TAtlasStructureKind.Actions),
    (ClassName: 'TOpenDialog'; Kind: TAtlasStructureKind.Dialogs),
    (ClassName: 'TSaveDialog'; Kind: TAtlasStructureKind.Dialogs),
    (ClassName: 'TFontDialog'; Kind: TAtlasStructureKind.Dialogs),
    (ClassName: 'TColorDialog'; Kind: TAtlasStructureKind.Dialogs),
    (ClassName: 'TFileOpenDialog'; Kind: TAtlasStructureKind.Dialogs),
    (ClassName: 'TImageList'; Kind: TAtlasStructureKind.Images),
    (ClassName: 'TVirtualImageList'; Kind: TAtlasStructureKind.Images),
    (ClassName: 'TImageCollection'; Kind: TAtlasStructureKind.Images));

{ TAtlasStructureItem }

{ Hilfen }

function InList(const AList: array of string; const AText: string): Boolean;
var
  mEntry: string;
begin
  for mEntry in AList do
  begin
    if SameText(mEntry, AText) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function Matches(const AItem: TAtlasStructureItem; const AFilter: string): Boolean;
begin
  Result := (AFilter = '') or AItem.Name.ToLower.Contains(AFilter) or AItem.ClassName.ToLower.Contains(AFilter);
end;

type
  /// <summary>Verweis AItems[Item].Refs[Ref].</summary>
  TRefAt = record
    Item: Integer;
    Ref: Integer;
  end;

  /// <summary>Nachschlagetabellen über die Zeilen eines Formulars, einmal je Aufruf von Nodes angelegt: Name →
  /// Zeile, Elternelement → Kinder, Ziel → Verweise darauf. Ohne sie suchte jede Zeile die ganze Liste ab
  /// (quadratisch, bei einigen tausend Komponenten Sekunden).</summary>
  TItemIndex = class
  private
    FItems: TArray<TAtlasStructureItem>;
    FNames: TDictionary<string, Integer>;
    FChildren: TObjectDictionary<string, TList<Integer>>;
    FIncoming: TObjectDictionary<string, TList<TRefAt>>;
    procedure AddChild(AIndex: Integer);
    procedure AddRefs(AIndex: Integer);
  public
    constructor Create(const AItems: TArray<TAtlasStructureItem>);
    destructor Destroy; override;
    /// <summary>Erste Zeile mit dem Namen AName (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Steuerelemente mit dem Elternelement AParent in der Reihenfolge der Zeilen; nil ohne.</summary>
    function ChildrenOf(const AParent: string): TList<Integer>;
    /// <summary>Verweise auf AName in der Reihenfolge der Zeilen und ihrer Verweise; nil ohne.</summary>
    function RefsTo(const AName: string): TList<TRefAt>;
    property Items: TArray<TAtlasStructureItem> read FItems;
  end;

constructor TItemIndex.Create(const AItems: TArray<TAtlasStructureItem>);
var
  mIndex: Integer;
begin
  inherited Create;
  FItems := AItems;
  FNames := TDictionary<string, Integer>.Create(Length(AItems));
  FChildren := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FIncoming := TObjectDictionary<string, TList<TRefAt>>.Create([doOwnsValues]);
  for mIndex := 0 to High(AItems) do
  begin
    // Der erste Eintrag eines Namens gilt, wie bei der Suche von vorn.
    FNames.TryAdd(AItems[mIndex].Name.ToLower, mIndex);
    if AItems[mIndex].IsControl then
    begin
      AddChild(mIndex);
    end;
    AddRefs(mIndex);
  end;
end;

procedure TItemIndex.AddChild(AIndex: Integer);
var
  mKey: string;
  mChildren: TList<Integer>;
begin
  mKey := FItems[AIndex].Parent.ToLower;
  if not FChildren.TryGetValue(mKey, mChildren) then
  begin
    mChildren := TList<Integer>.Create;
    FChildren.Add(mKey, mChildren);
  end;
  mChildren.Add(AIndex);
end;

procedure TItemIndex.AddRefs(AIndex: Integer);
var
  mRef: Integer;
  mKey: string;
  mIncoming: TList<TRefAt>;
  mAt: TRefAt;
begin
  for mRef := 0 to High(FItems[AIndex].Refs) do
  begin
    mKey := FItems[AIndex].Refs[mRef].Target.ToLower;
    if mKey = '' then
    begin
      Continue;
    end;
    if not FIncoming.TryGetValue(mKey, mIncoming) then
    begin
      mIncoming := TList<TRefAt>.Create;
      FIncoming.Add(mKey, mIncoming);
    end;
    mAt.Item := AIndex;
    mAt.Ref := mRef;
    mIncoming.Add(mAt);
  end;
end;

destructor TItemIndex.Destroy;
begin
  FIncoming.Free;
  FChildren.Free;
  FNames.Free;
  FItems := nil;
  inherited Destroy;
end;

function TItemIndex.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if FNames.TryGetValue(AName.ToLower, mIndex) then
  begin
    Result := mIndex;
  end;
end;

function TItemIndex.ChildrenOf(const AParent: string): TList<Integer>;
var
  mChildren: TList<Integer>;
begin
  Result := nil;
  if FChildren.TryGetValue(AParent.ToLower, mChildren) then
  begin
    Result := mChildren;
  end;
end;

function TItemIndex.RefsTo(const AName: string): TList<TRefAt>;
var
  mIncoming: TList<TRefAt>;
begin
  Result := nil;
  if FIncoming.TryGetValue(AName.ToLower, mIncoming) then
  begin
    Result := mIncoming;
  end;
end;

function NewNode(AKind: TAtlasStructureNodeKind; ALevel: Integer; const AKey: string): TAtlasStructureNode;
begin
  Result := Default(TAtlasStructureNode);
  Result.Kind := AKind;
  Result.Level := ALevel;
  Result.Key := AKey;
end;

function ItemNode(AKind: TAtlasStructureNodeKind; ALevel: Integer;
  const AItem: TAtlasStructureItem): TAtlasStructureNode;
begin
  Result := NewNode(AKind, ALevel, 'item:' + AItem.Name.ToLower);
  Result.Name := AItem.Name;
  Result.ClassName := AItem.ClassName;
end;

/// <summary>Steuerelemente unter AParent, rekursiv; ohne Formular.</summary>
procedure AddChildren(AIndex: TItemIndex; const AParent: string; ALevel: Integer;
  ANodes: TList<TAtlasStructureNode>; var ACount: Integer);
var
  mChildren: TList<Integer>;
  mChild: Integer;
begin
  if ALevel > cMaxDepth then
  begin
    Exit;
  end;
  mChildren := AIndex.ChildrenOf(AParent);
  if mChildren = nil then
  begin
    Exit;
  end;
  for mChild in mChildren do
  begin
    if SameText(AIndex.Items[mChild].Name, AParent) then
    begin
      Continue;
    end;
    ANodes.Add(ItemNode(TAtlasStructureNodeKind.Control, ALevel, AIndex.Items[mChild]));
    Inc(ACount);
    AddChildren(AIndex, AIndex.Items[mChild].Name, ALevel + 1, ANodes, ACount);
  end;
end;

procedure AddControlNodes(AIndex: TItemIndex; const ARoot, AFilter: string; ANodes: TList<TAtlasStructureNode>;
  out ACount: Integer);
var
  mItem: TAtlasStructureItem;
  mRoot: Integer;
begin
  ACount := 0;
  if AFilter <> '' then
  begin
    // Gefiltert: Treffer ohne Baum.
    for mItem in AIndex.Items do
    begin
      if mItem.IsControl and not SameText(mItem.Name, ARoot) and Matches(mItem, AFilter) then
      begin
        ANodes.Add(ItemNode(TAtlasStructureNodeKind.Control, 1, mItem));
        Inc(ACount);
      end;
    end;
    Exit;
  end;
  mRoot := AIndex.IndexOf(ARoot);
  if mRoot >= 0 then
  begin
    ANodes.Add(ItemNode(TAtlasStructureNodeKind.Control, 1, AIndex.Items[mRoot]));
  end;
  AddChildren(AIndex, ARoot, 2, ANodes, ACount);
end;

function GroupKeyOf(const AItem: TAtlasStructureItem; AByKind: Boolean): string;
begin
  if AByKind then
  begin
    Result := 'kind:' + TAtlasStructure.KindKey(TAtlasStructure.KindOf(AItem.ClassChain));
  end
  else
  begin
    Result := 'class:' + AItem.ClassName.ToLower;
  end;
end;

/// <summary>Nichtvisuelle Komponenten nach Gruppe und Name (Indizes in AItems).</summary>
function SortedNonVisual(const AItems: TArray<TAtlasStructureItem>; AByKind: Boolean;
  const AFilter: string): TArray<Integer>;
var
  mIndex, mCount: Integer;
  mKinds: TArray<TAtlasStructureKind>;
begin
  Result := nil;
  SetLength(Result, Length(AItems));
  SetLength(mKinds, Length(AItems));
  mCount := 0;
  for mIndex := 0 to High(AItems) do
  begin
    if not AItems[mIndex].IsControl and Matches(AItems[mIndex], AFilter) then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
      if AByKind then
      begin
        mKinds[mIndex] := TAtlasStructure.KindOf(AItems[mIndex].ClassChain);
      end;
    end;
  end;
  SetLength(Result, mCount);
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      if AByKind then
      begin
        Result := Ord(mKinds[ALeft]) - Ord(mKinds[ARight]);
      end
      else
      begin
        Result := CompareText(AItems[ALeft].ClassName, AItems[ARight].ClassName);
      end;
      if Result = 0 then
      begin
        Result := CompareText(AItems[ALeft].Name, AItems[ARight].Name);
      end;
      if Result = 0 then
      begin
        // Sortieren ist nicht stabil: bei gleichem Namen nach der Reihenfolge im Formular.
        Result := ALeft - ARight;
      end;
    end));
end;

function GroupNode(const AItem: TAtlasStructureItem; AByKind: Boolean): TAtlasStructureNode;
begin
  Result := NewNode(TAtlasStructureNodeKind.Group, 1, GroupKeyOf(AItem, AByKind));
  Result.StructureKind := TAtlasStructure.KindOf(AItem.ClassChain);
  if not AByKind then
  begin
    Result.ClassName := AItem.ClassName;
  end;
end;

function LinkNode(const AOwner: string; ALevel: Integer; const ARef: TAtlasStructureRef; AIncoming: Boolean;
  const ASource: string): TAtlasStructureNode;
const
  cDirections: array[Boolean] of string = ('>', '<');
begin
  Result := NewNode(TAtlasStructureNodeKind.Link, ALevel, 'link:' + AOwner.ToLower + ':' + cDirections[AIncoming] +
    ARef.Prop.ToLower + ':' + ASource.ToLower);
  Result.Name := ASource;
  Result.Prop := ARef.Prop;
  Result.Incoming := AIncoming;
  if ASource = '' then
  begin
    Result.Finding := TAtlasStructureFinding.Empty;
  end;
end;

/// <summary>Verweist eine andere Zeile als AName selbst auf AName?</summary>
function IsUsed(AIndex: TItemIndex; const AName: string): Boolean;
var
  mIncoming: TList<TRefAt>;
  mAt: TRefAt;
begin
  mIncoming := AIndex.RefsTo(AName);
  if mIncoming <> nil then
  begin
    for mAt in mIncoming do
    begin
      if not SameText(AIndex.Items[mAt.Item].Name, AName) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Verknüpfungen der Zeile AName: zuerst ihre Verweise, dann die anderer Zeilen auf sie.</summary>
procedure AddLinks(AIndex: TItemIndex; const AName: string; ALevel: Integer; ANodes: TList<TAtlasStructureNode>);
var
  mIndex, mFirst, mTarget: Integer;
  mRef: TAtlasStructureRef;
  mIncoming: TList<TRefAt>;
  mAt: TRefAt;
  mNode: TAtlasStructureNode;
begin
  mIndex := AIndex.IndexOf(AName);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mFirst := ANodes.Count;
  for mRef in AIndex.Items[mIndex].Refs do
  begin
    if (mRef.Target <> '') or InList(cRequired, mRef.Prop) then
    begin
      ANodes.Add(LinkNode(AName, ALevel, mRef, False, mRef.Target));
    end;
  end;
  mIncoming := AIndex.RefsTo(AName);
  if mIncoming <> nil then
  begin
    for mAt in mIncoming do
    begin
      if not SameText(AIndex.Items[mAt.Item].Name, AName) then
      begin
        ANodes.Add(LinkNode(AName, ALevel, AIndex.Items[mAt.Item].Refs[mAt.Ref], True, AIndex.Items[mAt.Item].Name));
      end;
    end;
  end;
  for mIndex := mFirst to ANodes.Count - 1 do
  begin
    mTarget := AIndex.IndexOf(ANodes[mIndex].Name);
    if mTarget >= 0 then
    begin
      mNode := ANodes[mIndex];
      mNode.ClassName := AIndex.Items[mTarget].ClassName;
      ANodes[mIndex] := mNode;
    end;
  end;
end;

function FindingIn(AIndex: TItemIndex; const AName: string): TAtlasStructureFinding;
var
  mIndex: Integer;
  mClass: string;
begin
  Result := TAtlasStructureFinding.None;
  mIndex := AIndex.IndexOf(AName);
  if (mIndex < 0) or IsUsed(AIndex, AName) then
  begin
    Exit;
  end;
  for mClass in AIndex.Items[mIndex].ClassChain do
  begin
    if InList(cUsedByOthers, mClass) then
    begin
      Exit(TAtlasStructureFinding.Unused);
    end;
  end;
end;

procedure AddNonVisualNodes(AIndex: TItemIndex; AByKind: Boolean; const AFilter: string;
  ANodes: TList<TAtlasStructureNode>; out ACount: Integer);
var
  mSorted: Integer;
  mGroup: Integer;
  mGroupKey, mKey: string;
  mNode: TAtlasStructureNode;
  mItem: TAtlasStructureItem;
begin
  ACount := 0;
  mGroup := -1;
  mGroupKey := '';
  for mSorted in SortedNonVisual(AIndex.Items, AByKind, AFilter) do
  begin
    mItem := AIndex.Items[mSorted];
    mKey := GroupKeyOf(mItem, AByKind);
    if (mGroup < 0) or (mGroupKey <> mKey) then
    begin
      ANodes.Add(GroupNode(mItem, AByKind));
      mGroup := ANodes.Count - 1;
      mGroupKey := mKey;
    end;
    mNode := ANodes[mGroup];
    Inc(mNode.Count);
    ANodes[mGroup] := mNode;
    Inc(ACount);
    mNode := ItemNode(TAtlasStructureNodeKind.Component, 2, mItem);
    mNode.Finding := FindingIn(AIndex, mItem.Name);
    ANodes.Add(mNode);
    AddLinks(AIndex, mItem.Name, cLinkLevel, ANodes);
  end;
end;

{ TAtlasStructurePatch }

/// <summary>Elternzeile je Zeile (vorige Zeile eine Ebene höher); -1 auf oberster Ebene.</summary>
function ParentsOf(const ANodes: TArray<TAtlasStructureNode>): TArray<Integer>;
var
  mIndex, mLevel: Integer;
  mLast: TArray<Integer>;
begin
  Result := nil;
  SetLength(Result, Length(ANodes));
  mLast := nil;
  for mIndex := 0 to High(ANodes) do
  begin
    mLevel := Max(ANodes[mIndex].Level, 0);
    Result[mIndex] := -1;
    if (mLevel > 0) and (mLevel <= Length(mLast)) then
    begin
      Result[mIndex] := mLast[mLevel - 1];
    end;
    // Eine übersprungene Ebene hat keine Zeile: dort -1. Tiefere Ebenen sind mit dieser Zeile abgeschlossen.
    while Length(mLast) < mLevel do
    begin
      mLast := mLast + [-1];
    end;
    SetLength(mLast, mLevel + 1);
    mLast[mLevel] := mIndex;
  end;
end;

/// <summary>Nächstes Geschwister je Zeile (gleiche Elternzeile); -1 ohne.</summary>
function NextSiblings(const AParents: TArray<Integer>): TArray<Integer>;
var
  mIndex, mPrevious: Integer;
  mLastChild: TDictionary<Integer, Integer>;
begin
  Result := nil;
  SetLength(Result, Length(AParents));
  mLastChild := TDictionary<Integer, Integer>.Create;
  try
    for mIndex := 0 to High(AParents) do
    begin
      Result[mIndex] := -1;
      if mLastChild.TryGetValue(AParents[mIndex], mPrevious) then
      begin
        Result[mPrevious] := mIndex;
      end;
      mLastChild.AddOrSetValue(AParents[mIndex], mIndex);
    end;
  finally
    mLastChild.Free;
  end;
end;

function SameRow(const A, B: TAtlasStructureNode): Boolean;
begin
  Result := (A.Level = B.Level) and (A.Kind = B.Kind) and (A.Key = B.Key);
end;

/// <summary>Bisherige Zeile je neue Zeile nach Schlüssel, Ebene, Art und Elternzeile; -1 ohne. Jede bisherige
/// Zeile höchstens einmal.</summary>
function MatchRows(const AOld, ANew: TArray<TAtlasStructureNode>; const AOldParents,
  ANewParents: TArray<Integer>): TArray<Integer>;
var
  mIndex, mOld, mParent: Integer;
  mByKey: TDictionary<string, Integer>;
begin
  Result := nil;
  SetLength(Result, Length(ANew));
  mByKey := TDictionary<string, Integer>.Create(Length(AOld));
  try
    for mIndex := 0 to High(AOld) do
    begin
      mByKey.TryAdd(AOld[mIndex].Key, mIndex);
    end;
    for mIndex := 0 to High(ANew) do
    begin
      Result[mIndex] := -1;
      if not mByKey.TryGetValue(ANew[mIndex].Key, mOld) or not SameRow(AOld[mOld], ANew[mIndex]) then
      begin
        Continue;
      end;
      // Elternzeile muss dieselbe sein: die neue Elternzeile entspricht der bisherigen.
      mParent := ANewParents[mIndex];
      if (mParent < 0) and (AOldParents[mOld] >= 0) then
      begin
        Continue;
      end;
      if (mParent >= 0) and (Result[mParent] <> AOldParents[mOld]) then
      begin
        Continue;
      end;
      mByKey.Remove(ANew[mIndex].Key);
      Result[mIndex] := mOld;
    end;
  finally
    mByKey.Free;
  end;
end;

/// <summary>Erste der ALength Folgen in ATails, deren letzter Wert nicht kleiner als AValue ist (binäre Suche).
/// </summary>
function FirstTailNotBelow(const AMatch, ATails: TArray<Integer>; ALength, AValue: Integer): Integer;
var
  mHigh, mMiddle: Integer;
begin
  Result := 0;
  mHigh := ALength;
  while Result < mHigh do
  begin
    mMiddle := (Result + mHigh) div 2;
    if AMatch[ATails[mMiddle]] < AValue then
    begin
      Result := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
end;

/// <summary>Treffer ab ALast rückwärts über APrevious behalten, alle anderen auf -1.</summary>
procedure KeepChain(var AMatch: TArray<Integer>; const APrevious: TArray<Integer>; ALast: Integer);
var
  mIndex: Integer;
  mKeep: TArray<Boolean>;
begin
  mKeep := nil;
  SetLength(mKeep, Length(AMatch));
  mIndex := ALast;
  while mIndex >= 0 do
  begin
    mKeep[mIndex] := True;
    mIndex := APrevious[mIndex];
  end;
  for mIndex := 0 to High(AMatch) do
  begin
    if not mKeep[mIndex] then
    begin
      AMatch[mIndex] := -1;
    end;
  end;
end;

/// <summary>Nur Treffer einer längsten aufsteigenden Folge der bisherigen Positionen behalten (Reihenfolge
/// bleibt), die übrigen auf -1.</summary>
procedure KeepIncreasing(var AMatch: TArray<Integer>);
var
  mIndex, mSlot, mLength, mLast: Integer;
  mTails, mPrevious: TArray<Integer>;
begin
  mTails := nil;
  SetLength(mTails, Length(AMatch));
  mPrevious := nil;
  SetLength(mPrevious, Length(AMatch));
  mLength := 0;
  for mIndex := 0 to High(AMatch) do
  begin
    mPrevious[mIndex] := -1;
    if AMatch[mIndex] >= 0 then
    begin
      mSlot := FirstTailNotBelow(AMatch, mTails, mLength, AMatch[mIndex]);
      if mSlot > 0 then
      begin
        mPrevious[mIndex] := mTails[mSlot - 1];
      end;
      mTails[mSlot] := mIndex;
      mLength := Max(mLength, mSlot + 1);
    end;
  end;
  mLast := -1;
  if mLength > 0 then
  begin
    mLast := mTails[mLength - 1];
  end;
  KeepChain(AMatch, mPrevious, mLast);
end;

/// <summary>Treffer ohne bleibende Elternzeile verwerfen; Elternzeilen stehen vorn, ein Durchlauf genügt.
/// Ergebnis: Zahl der bleibenden Zeilen.</summary>
function DropOrphans(var AOldIndex: TArray<Integer>; const AParents: TArray<Integer>): Integer;
var
  mIndex, mParent: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(AOldIndex) do
  begin
    mParent := AParents[mIndex];
    if (mParent >= 0) and (AOldIndex[mParent] < 0) then
    begin
      AOldIndex[mIndex] := -1;
    end;
    if AOldIndex[mIndex] >= 0 then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Oberste nicht bleibende bisherige Zeilen, aufsteigend; Elternzeilen bleibender Zeilen bleiben selbst.
/// </summary>
function DeletesOf(const AOldIndex, AOldParents: TArray<Integer>): TArray<Integer>;
var
  mKept: TArray<Boolean>;
  mIndex, mParent, mCount: Integer;
begin
  mKept := nil;
  SetLength(mKept, Length(AOldParents));
  for mIndex in AOldIndex do
  begin
    if mIndex >= 0 then
    begin
      mKept[mIndex] := True;
    end;
  end;
  Result := nil;
  SetLength(Result, Length(AOldParents));
  mCount := 0;
  for mIndex := 0 to High(AOldParents) do
  begin
    mParent := AOldParents[mIndex];
    if not mKept[mIndex] and ((mParent < 0) or mKept[mParent]) then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Je neue Zeile das bleibende Geschwister, vor das sie kommt; -1 = anhängen.</summary>
function BeforeOf(const AOldIndex, AParents: TArray<Integer>): TArray<Integer>;
var
  mNext: TArray<Integer>;
  mIndex: Integer;
begin
  mNext := NextSiblings(AParents);
  Result := nil;
  SetLength(Result, Length(AOldIndex));
  // Von hinten: Ein neues Geschwister wird selbst vor dem nächsten bleibenden eingefügt.
  for mIndex := High(AOldIndex) downto 0 do
  begin
    Result[mIndex] := -1;
    if (AOldIndex[mIndex] < 0) and (mNext[mIndex] >= 0) then
    begin
      if AOldIndex[mNext[mIndex]] < 0 then
      begin
        Result[mIndex] := Result[mNext[mIndex]];
      end
      else
      begin
        Result[mIndex] := mNext[mIndex];
      end;
    end;
  end;
end;

class function TAtlasStructure.PatchOf(const AOld, ANew: TArray<TAtlasStructureNode>): TAtlasStructurePatch;
var
  mOldParents: TArray<Integer>;
  mCount: Integer;
begin
  Result := Default(TAtlasStructurePatch);
  mOldParents := ParentsOf(AOld);
  Result.Parents := ParentsOf(ANew);
  Result.OldIndex := MatchRows(AOld, ANew, mOldParents, Result.Parents);
  KeepIncreasing(Result.OldIndex);
  mCount := DropOrphans(Result.OldIndex, Result.Parents);
  Result.Rebuild := (Length(AOld) = 0) or (Length(ANew) = 0) or (2 * mCount < Length(ANew));
  if not Result.Rebuild then
  begin
    Result.Deletes := DeletesOf(Result.OldIndex, mOldParents);
    Result.Before := BeforeOf(Result.OldIndex, Result.Parents);
  end;
end;

{ TAtlasStructure }

class function TAtlasStructure.KindOf(const AClassChain: TArray<string>): TAtlasStructureKind;
var
  mClass: string;
  mEntry: TKindClass;
begin
  // Die Klasse vor ihren Vorfahren: TActionManager steht vor TComponent.
  for mClass in AClassChain do
  begin
    for mEntry in cKindClasses do
    begin
      if SameText(mEntry.ClassName, mClass) then
      begin
        Exit(mEntry.Kind);
      end;
    end;
  end;
  Result := TAtlasStructureKind.Other;
end;

class function TAtlasStructure.KindKey(AKind: TAtlasStructureKind): string;
begin
  Result := cKindKeys[AKind];
end;

class function TAtlasStructure.Nodes(const AItems: TArray<TAtlasStructureItem>; const ARoot: string;
  AByKind: Boolean; const AFilter: string): TArray<TAtlasStructureNode>;
var
  mFilter: string;
  mIndex: TItemIndex;
  mNodes: TList<TAtlasStructureNode>;
  mCount, mSection: Integer;
  mNode: TAtlasStructureNode;
begin
  mFilter := AFilter.Trim.ToLower;
  mIndex := TItemIndex.Create(AItems);
  mNodes := TList<TAtlasStructureNode>.Create;
  try
    mNodes.Capacity := 2 * Length(AItems) + 2;
    mNodes.Add(NewNode(TAtlasStructureNodeKind.Controls, 0, 'section:controls'));
    AddControlNodes(mIndex, ARoot, mFilter, mNodes, mCount);
    mNode := mNodes[0];
    mNode.Count := mCount;
    mNodes[0] := mNode;
    mSection := mNodes.Add(NewNode(TAtlasStructureNodeKind.NonVisual, 0, 'section:nonvisual'));
    AddNonVisualNodes(mIndex, AByKind, mFilter, mNodes, mCount);
    mNode := mNodes[mSection];
    mNode.Count := mCount;
    mNodes[mSection] := mNode;
    Result := mNodes.ToArray;
  finally
    mNodes.Free;
    mIndex.Free;
  end;
end;

class function TAtlasStructure.Links(const AItems: TArray<TAtlasStructureItem>; const AName: string;
  ALevel: Integer): TArray<TAtlasStructureNode>;
var
  mIndex: TItemIndex;
  mNodes: TList<TAtlasStructureNode>;
begin
  mIndex := TItemIndex.Create(AItems);
  mNodes := TList<TAtlasStructureNode>.Create;
  try
    AddLinks(mIndex, AName, ALevel, mNodes);
    Result := mNodes.ToArray;
  finally
    mNodes.Free;
    mIndex.Free;
  end;
end;

class function TAtlasStructure.FindingOf(const AItems: TArray<TAtlasStructureItem>;
  const AName: string): TAtlasStructureFinding;
var
  mIndex: TItemIndex;
begin
  mIndex := TItemIndex.Create(AItems);
  try
    Result := FindingIn(mIndex, AName);
  finally
    mIndex.Free;
  end;
end;

function Occupied(const AOccupied: TArray<TPoint>; const APoint: TPoint): Boolean;
var
  mPoint: TPoint;
begin
  for mPoint in AOccupied do
  begin
    if (Abs(mPoint.X - APoint.X) < TAtlasStructure.cIconSize) and
      (Abs(mPoint.Y - APoint.Y) < TAtlasStructure.cIconSize) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasStructure.FreePosition(const AOccupied: TArray<TPoint>; const AClient: TSize): TPoint;
var
  mX, mY, mStep: Integer;
begin
  mStep := cIconSize + cGap;
  mY := AClient.cy - cIconSize - cMargin;
  while mY >= cMargin do
  begin
    mX := cMargin;
    while mX + cIconSize <= AClient.cx - cMargin do
    begin
      Result := TPoint.Create(mX, mY);
      if not Occupied(AOccupied, Result) then
      begin
        Exit;
      end;
      Inc(mX, mStep);
    end;
    Dec(mY, mStep);
  end;
  // Kein Platz (sehr kleines oder volles Formular): links oben.
  Result := TPoint.Create(cMargin, cMargin);
end;

class function TAtlasStructure.RowsWithChildren(const ANodes: TArray<TAtlasStructureNode>): TArray<Integer>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANodes));
  mCount := 0;
  for mIndex := 0 to High(ANodes) - 1 do
  begin
    if ANodes[mIndex + 1].Level > ANodes[mIndex].Level then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasStructure.IndexOfName(const ANodes: TArray<TAtlasStructureNode>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  mIndex := 0;
  while (Result < 0) and (mIndex <= High(ANodes)) do
  begin
    if (ANodes[mIndex].Kind <> TAtlasStructureNodeKind.Link) and SameText(ANodes[mIndex].Name, AName) then
    begin
      Result := mIndex;
    end;
    Inc(mIndex);
  end;
end;

{ TAtlasStructureHide }

class function TAtlasStructureHide.Step(const AState: TAtlasStructureHideState): TAtlasStructureHideStep;
begin
  if AState.Wanted = AState.Hid then
  begin
    Result := TAtlasStructureHideStep.None;
  end
  else if not AState.Settled then
  begin
    Result := TAtlasStructureHideStep.Wait;
  end
  else if AState.Wanted and AState.Checked then
  begin
    // Schon ausgeblendet (vom Benutzer): nichts tun und beim Schließen nichts zurückstellen.
    Result := TAtlasStructureHideStep.None;
  end
  else if not AState.Wanted and not AState.Checked then
  begin
    // Der Benutzer hat selbst wieder eingeblendet.
    Result := TAtlasStructureHideStep.Forget;
  end
  else if not AState.Enabled then
  begin
    Result := TAtlasStructureHideStep.Wait;
  end
  else
  begin
    Result := TAtlasStructureHideStep.Execute;
  end;
end;

{ TAtlasStructureModel }

class function TAtlasStructureModel.Signature(const AItems: TArray<TAtlasStructureItem>;
  const ARootName: string): string;
var
  mItem: TAtlasStructureItem;
  mRef: TAtlasStructureRef;
  mBuilder: TStringBuilder;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(ARootName);
    for mItem in AItems do
    begin
      mBuilder.Append('|').Append(mItem.Name).Append(':').Append(mItem.ClassName).Append('<').Append(mItem.Parent);
      for mRef in mItem.Refs do
      begin
        mBuilder.Append(',').Append(mRef.Prop).Append('=').Append(mRef.Target);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasStructureModel.QualifiedName(const AName, AOwnerName: string; AForeign: Boolean): string;
begin
  Result := AName;
  if AForeign and (AOwnerName <> '') then
  begin
    Result := AOwnerName + '.' + AName;
  end;
end;

class function TAtlasStructureModel.Occupied(const AItems: TArray<TAtlasStructureItem>): TArray<TPoint>;
var
  mItem: TAtlasStructureItem;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AItems));
  mCount := 0;
  for mItem in AItems do
  begin
    if not mItem.IsControl then
    begin
      Result[mCount] := mItem.Position;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasStructureModel.PositionOf(ADesignInfo: Integer): TPoint;
begin
  Result := TPoint.Create(SmallInt(LongRec(ADesignInfo).Lo), SmallInt(LongRec(ADesignInfo).Hi));
end;

class function TAtlasStructureModel.DesignInfoOf(const APoint: TPoint): Integer;
var
  mValue: LongRec;
begin
  mValue.Lo := Word(APoint.X);
  mValue.Hi := Word(APoint.Y);
  Result := Integer(mValue);
end;

{ TAtlasStructureService }

function TAtlasStructureService.Nodes(const AItems: TArray<TAtlasStructureItem>; const ARoot: string;
    AByKind: Boolean; const AFilter: string): TArray<TAtlasStructureNode>;
begin
  Result := TAtlasStructure.Nodes(AItems, ARoot, AByKind, AFilter);
end;

function TAtlasStructureService.FreePosition(const AOccupied: TArray<TPoint>; const AClient: TSize): TPoint;
begin
  Result := TAtlasStructure.FreePosition(AOccupied, AClient);
end;

function TAtlasStructureService.PatchOf(const AOld, ANew: TArray<TAtlasStructureNode>): TAtlasStructurePatch;
begin
  Result := TAtlasStructure.PatchOf(AOld, ANew);
end;

function TAtlasStructureService.RowsWithChildren(const ANodes: TArray<TAtlasStructureNode>): TArray<Integer>;
begin
  Result := TAtlasStructure.RowsWithChildren(ANodes);
end;

function TAtlasStructureService.IndexOfName(const ANodes: TArray<TAtlasStructureNode>; const AName: string): Integer;
begin
  Result := TAtlasStructure.IndexOfName(ANodes, AName);
end;

{ TAtlasStructureHideService }

function TAtlasStructureHideService.Step(const AState: TAtlasStructureHideState): TAtlasStructureHideStep;
begin
  Result := TAtlasStructureHide.Step(AState);
end;

{ TAtlasStructureModelService }

function TAtlasStructureModelService.Signature(const AItems: TArray<TAtlasStructureItem>;
    const ARootName: string): string;
begin
  Result := TAtlasStructureModel.Signature(AItems, ARootName);
end;

function TAtlasStructureModelService.QualifiedName(const AName, AOwnerName: string; AForeign: Boolean): string;
begin
  Result := TAtlasStructureModel.QualifiedName(AName, AOwnerName, AForeign);
end;

function TAtlasStructureModelService.Occupied(const AItems: TArray<TAtlasStructureItem>): TArray<TPoint>;
begin
  Result := TAtlasStructureModel.Occupied(AItems);
end;

function TAtlasStructureModelService.PositionOf(ADesignInfo: Integer): TPoint;
begin
  Result := TAtlasStructureModel.PositionOf(ADesignInfo);
end;

function TAtlasStructureModelService.DesignInfoOf(const APoint: TPoint): Integer;
begin
  Result := TAtlasStructureModel.DesignInfoOf(APoint);
end;

end.
