/// <summary>Aufklappbarer Wert im Debug-Hover ohne IDE: Änderungen seit früheren Halten und Baum der Felder.</summary>
/// <remarks>
/// Aufklappbarer Wert im Debug-Hover (#895) ohne IDE:
///   - TAtlasValueChanges merkt sich je Ausdruck den Wert früherer Halte, getrennt nach Kontext (Thread und
///     Methode). Observe meldet den alten Wert, wenn er sich seitdem geändert hat. Das Variablenfenster (#853)
///     kann denselben Kern nutzen.
///   - TAtlasHoverTree ist der Baum zum Ausdruck im Hover. Die Wurzel wird beim Aufklappen mit Feldnamen
///     ausgewertet („Ausdruck,r“); ihre Kinder sind die Teile des Ergebnisses (Felder bzw. Elemente „[0]“).
///     Ein Kind mit zusammengesetztem Wert klappt aus seinen Teilen auf, ein Zeiger oder Objekt („$1A2B“) über
///     eine eigene Auswertung. Ist der Wert zu lang für den Debugger (gekürzt, etwa ein Array mit 1000 Elementen),
///     fragt der Baum „Length(Ausdruck)“ und wertet die sichtbaren Elemente einzeln aus; Knoten entstehen nur für
///     sie. „Low(Ausdruck)“ nennt den Index des ersten Elements. Eigenschaften kommen aus dem Atlas-Index und sind
///     Getter: erst „auswerten“, dann mit erlaubten Nebenwirkungen ausgewertet. Höchstens MaxChildren Kinder je
///     Ebene, dann „weitere N …“.
///   - Auswertungen holt die IDE-Schicht der Reihe nach über NextRequest und gibt das Ergebnis mit SetResult bzw.
///     SetProperties zurück; Rows liefert die sichtbaren Zeilen für den Tooltip.
///   - Aufgeklappte Ausdrücke bleiben über Halte aufgeklappt, bis Clear (Ende der Sitzung) sie vergisst.
///   - AllowCalls (#3110): Der Wert im Hover kam aus einem Ausdruck mit Aufruf (FieldByName('Name').AsString), der
///     mit Erlaubnis ausgewertet wurde; Kinder, deren Ausdruck den Aufruf enthält, werten dann ebenfalls mit
///     Nebenwirkungen aus.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.HoverTree;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract.HoverTree;

{$SCOPEDENUMS ON}

type
  /// <inheritdoc/>
  TAtlasValueChanges = class(TInterfacedObject, IAtlasValueChanges)
  private
    FContext: string;
    /// <summary>Zuletzt gesehener Wert vor diesem Halt, Schlüssel Kontext #0 Ausdruck.</summary>
    FLast: TDictionary<string, string>;
    /// <summary>Werte dieses Halts.</summary>
    FCurrent: TDictionary<string, string>;
  public
    /// <summary>Leere Ablage früherer Werte.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure BeginStop(const AContext: string);
    /// <inheritdoc/>
    function Observe(const AExpression, AText: string): string;
    /// <inheritdoc/>
    procedure Clear;
  end;

  /// <summary>Value: Wert steht fest; Pending: Getter wird ausgewertet; Lazy: Getter, noch nicht ausgewertet;
  /// Queued: Element, wird ohne Nebenwirkungen ausgewertet, sobald es sichtbar ist; Failed: Auswertung
  /// gescheitert (Text ist die Meldung).</summary>
  TAtlasHoverTreeState = (Value, Pending, Lazy, Queued, Failed);

  TAtlasHoverTreeNode = class
  private
    FParent: TAtlasHoverTreeNode;
    FChildren: TObjectList<TAtlasHoverTreeNode>;
    FName: string;
    FExpression: string;
    FDepth: Integer;
    FText: string;
    FOldText: string;
    FState: TAtlasHoverTreeState;
    FExpanded: Boolean;
    FLoaded: Boolean;
    FWantsValue: Boolean;
    FWantsProperties: Boolean;
    FWantsLength: Boolean;
    FWantsLow: Boolean;
    FBase: Integer;
    FElementCount: Integer;
    FLimit: Integer;
    /// <summary>Lesezugriff für Children.</summary>
    function GetChild(AIndex: Integer): TAtlasHoverTreeNode;
    /// <summary>Lesezugriff für ChildCount.</summary>
    function GetChildCount: Integer;
  public
    /// <summary>Knoten unter AParent (nil an der Wurzel) mit Namen und Ausdruck; Tiefe aus dem Elternknoten.</summary>
    constructor Create(AParent: TAtlasHoverTreeNode; const AName, AExpression: string);
    destructor Destroy; override;
    /// <summary>Neues Kind mit Namen und Ausdruck; gehört dem Knoten.</summary>
    function AddChild(const AName, AExpression: string): TAtlasHoverTreeNode;
    /// <summary>Gibt alle Kinder frei.</summary>
    procedure ClearChildren;
    /// <summary>Gesamtzahl der Kinder samt den Elementen, für die es noch keinen Knoten gibt.</summary>
    function TotalCount: Integer;
    /// <summary>So viele Kinder zeigt der Knoten (Limit, höchstens alle).</summary>
    function ShownCount: Integer;
    /// <summary>Legt die Knoten der Elemente an, die gezeigt werden und noch fehlen.</summary>
    procedure CreateShown;
    /// <summary>Element AIndex (ab 0) nach der Untergrenze Base benennen.</summary>
    procedure NameElement(AIndex: Integer);
    /// <summary>Lässt sich aufklappen: Wert steht fest und ist weder Zahl, String, nil noch Aufzählungswert;
    /// geladen mit mindestens einem Kind.</summary>
    function CanExpand: Boolean;
    /// <summary>Hat ein Kind mit Namen AName.</summary>
    function HasChild(const AName: string): Boolean;
    /// <summary>Elternknoten; nil an der Wurzel.</summary>
    property Parent: TAtlasHoverTreeNode read FParent;
    /// <summary>Angezeigter Name (Ausdruck an der Wurzel, Feldname darunter).</summary>
    property Name: string read FName;
    /// <summary>Ausdruck, mit dem der Wert ausgewertet wird.</summary>
    property Expression: string read FExpression;
    /// <summary>Tiefe im Baum; 0 an der Wurzel.</summary>
    property Depth: Integer read FDepth;
    /// <summary>Anzahl der angelegten Kinder.</summary>
    property ChildCount: Integer read GetChildCount;
    /// <summary>Kind AIndex (ab 0).</summary>
    property Children[AIndex: Integer]: TAtlasHoverTreeNode read GetChild;
    /// <summary>Wert als Text, wie der Debugger ihn liefert.</summary>
    property Text: string read FText write FText;
    /// <summary>Wert beim früheren Halt, wenn er sich geändert hat; '' sonst.</summary>
    property OldText: string read FOldText write FOldText;
    /// <summary>Stand des Knotens (offen, ausgewertet, Fehler).</summary>
    property State: TAtlasHoverTreeState read FState write FState;
    /// <summary>Im Hover aufgeklappt.</summary>
    property Expanded: Boolean read FExpanded write FExpanded;
    /// <summary>Kinder geholt; ohne Kinder ist der Knoten danach ein Blatt.</summary>
    property Loaded: Boolean read FLoaded write FLoaded;
    /// <summary>Auswertung für die Kinder läuft bzw. steht an (Wert mit Feldnamen, dann Eigenschaften).</summary>
    property WantsValue: Boolean read FWantsValue write FWantsValue;
    /// <summary>Sollen zum Typ die Eigenschaften aus dem Index geholt werden (zusätzlich zu den Feldern des
    /// Debuggers)?</summary>
    property WantsProperties: Boolean read FWantsProperties write FWantsProperties;
    /// <summary>Wert zu lang (gekürzt): Anzahl der Elemente erfragen, dann einzeln auswerten.</summary>
    property WantsLength: Boolean read FWantsLength write FWantsLength;
    /// <summary>Array: Untergrenze erfragen, nach der die Elemente benannt werden.</summary>
    property WantsLow: Boolean read FWantsLow write FWantsLow;
    /// <summary>Untergrenze des Arrays; 0, solange sie nicht bekannt ist.</summary>
    property Base: Integer read FBase write FBase;
    /// <summary>Anzahl der Elemente eines langen Arrays; ihre Knoten entstehen erst beim Anzeigen.</summary>
    property ElementCount: Integer read FElementCount write FElementCount;
    /// <summary>So viele Kinder sind sichtbar; der Rest steht hinter „weitere …“.</summary>
    property Limit: Integer read FLimit write FLimit;
  end;

  TAtlasHoverTree = class(TInterfacedObject, IAtlasHoverTree)
  public const
    cDefaultMaxChildren = 100;
  private
    FRoot: TAtlasHoverTreeNode;
    FChanges: IAtlasValueChanges;
    FMaxChildren: Integer;
    FTexts: TAtlasHoverTreeTexts;
    FShowChanges: Boolean;
    FAllowCalls: Boolean;
    /// <summary>Aufgeklappte Ausdrücke; gelten über Halte hinweg.</summary>
    FExpanded: TDictionary<string, Boolean>;
    /// <summary>Knoten je Zeile aus Rows; More: Zeile „weitere …“ dieses Knotens.</summary>
    FRowNodes: TArray<TAtlasHoverTreeNode>;
    FRowMore: TArray<Boolean>;
    /// <summary>Setzt den Wert AText an ANode und den Stand auf ausgewertet.</summary>
    procedure SetValue(ANode: TAtlasHoverTreeNode; const AText: string);
    /// <summary>Klappt ANode auf oder zu; beim Aufklappen werden die Kinder bei Bedarf angefordert.</summary>
    procedure SetExpanded(ANode: TAtlasHoverTreeNode; AExpanded: Boolean);
    /// <summary>Kinder aus den Teilen von AText; False, wenn AText keine hat.</summary>
    function LoadParts(ANode: TAtlasHoverTreeNode; const AText: string): Boolean;
    /// <summary>Beim Aufklappen: Kinder aus Teilen oder eine Auswertung anfordern.</summary>
    procedure Load(ANode: TAtlasHoverTreeNode);
    /// <summary>Knoten mit dem Ausdruck AKey unter ANode (einschließlich); nil ohne.</summary>
    function FindNode(ANode: TAtlasHoverTreeNode; const AKey: string): TAtlasHoverTreeNode;
    /// <summary>Nächste offene Anfrage unter ANode; False, wenn alles ausgewertet ist.</summary>
    function FindRequest(ANode: TAtlasHoverTreeNode; out ARequest: TAtlasHoverTreeRequest): Boolean;
    /// <summary>Anfrage für die Kinder von ANode selbst (Wert, Anzahl, Eigenschaften); False ohne.</summary>
    class function OwnRequest(ANode: TAtlasHoverTreeNode; var ARequest: TAtlasHoverTreeRequest): Boolean; static;
    /// <summary>Antwort auf „Length(…)“: so viele Elemente, je einzeln auszuwerten, sobald sie gezeigt werden.</summary>
    procedure SetCount(ANode: TAtlasHoverTreeNode; AOk: Boolean; const AText: string);
    /// <summary>Antwort auf „Low(…)“: benennt die Elemente ab dieser Untergrenze; ohne Zahl ab 0.</summary>
    procedure SetLow(ANode: TAtlasHoverTreeNode; AOk: Boolean; const AText: string);
    /// <summary>Antwort für ein Kind selbst (Getter, Element).</summary>
    procedure SetOwnValue(ANode: TAtlasHoverTreeNode; AOk: Boolean; const AText: string);
    /// <summary>Hängt die Zeilen der aufgeklappten Kinder von ANode an ARows an.</summary>
    procedure AddRows(ANode: TAtlasHoverTreeNode; var ARows: TArray<TAtlasDebugValueRow>);
    /// <summary>Zeile ARow für ANode anhängen; AMore: „weitere …“ von ANode.</summary>
    procedure AddRow(var ARows: TArray<TAtlasDebugValueRow>; const ARow: TAtlasDebugValueRow;
      ANode: TAtlasHoverTreeNode; AMore: Boolean);
    /// <summary>Zeile ohne Knoten („…“, „weitere …“) unter ANode.</summary>
    class function PlainRow(ANode: TAtlasHoverTreeNode; const AText: string): TAtlasDebugValueRow; static;
    /// <summary>Zeile des Hovers zu ANode (Ausdruck, Name, Wert, Tiefe, Zustand).</summary>
    function RowOf(ANode: TAtlasHoverTreeNode): TAtlasDebugValueRow;
  public
    /// <summary>AChanges vergleicht mit früheren Halten (nil = ohne).</summary>
    constructor Create(const AChanges: IAtlasValueChanges);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Bind(const AExpression, AText: string);
    /// <inheritdoc/>
    function Decorate(const AValue: TAtlasDebugValue): TAtlasDebugValue;
    /// <inheritdoc/>
    function Rows: TArray<TAtlasDebugValueRow>;
    /// <inheritdoc/>
    function Click(ARow: Integer): Boolean;
    /// <inheritdoc/>
    function NextRequest(out ARequest: TAtlasHoverTreeRequest): Boolean;
    /// <inheritdoc/>
    procedure SetResult(const AKey: string; AOk: Boolean; const AText: string);
    /// <inheritdoc/>
    procedure SetMaxChildren(AValue: Integer);
    /// <inheritdoc/>
    procedure SetTexts(const AValue: TAtlasHoverTreeTexts);
    /// <inheritdoc/>
    procedure SetShowChanges(AValue: Boolean);
    /// <inheritdoc/>
    procedure SetAllowCalls(AValue: Boolean);
    /// <inheritdoc/>
    procedure SetProperties(const AKey: string; const ANames: TArray<string>);
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    procedure Clear;
    /// <summary>Parameter für atlas/expressionCompletion auf AExpression („Kunde.“) in AUri, Zeile ALine
    /// (0-basiert).</summary>
    class function CompletionParams(const AUri: string; ALine: Integer; const AExpression: string): string; static;
    /// <summary>Namen der Eigenschaften (ohne Felder) aus der Antwort von atlas/expressionCompletion; nil, wenn sie
    /// fehlt oder kein JSON ist.</summary>
    class function PropertiesOf(const AAnswer: string): TArray<string>; static;
  end;

implementation

uses
  System.Math,
  System.JSON,
  System.StrUtils,
  Atlas.IDE.Debugger.Debug.Internals.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

{ TAtlasValueChanges }

constructor TAtlasValueChanges.Create;
begin
  inherited Create;
  FLast := TDictionary<string, string>.Create;
  FCurrent := TDictionary<string, string>.Create;
end;

destructor TAtlasValueChanges.Destroy;
begin
  FCurrent.Free;
  FLast.Free;
  inherited Destroy;
end;

procedure TAtlasValueChanges.BeginStop(const AContext: string);
var
  mPair: TPair<string, string>;
begin
  for mPair in FCurrent do
  begin
    FLast.AddOrSetValue(mPair.Key, mPair.Value);
  end;
  FCurrent.Clear;
  FContext := AContext;
end;

function TAtlasValueChanges.Observe(const AExpression, AText: string): string;
var
  mKey, mOld: string;
begin
  Result := '';
  mKey := FContext + #0 + AExpression;
  FCurrent.AddOrSetValue(mKey, AText);
  if FLast.TryGetValue(mKey, mOld) and (mOld <> AText) then
  begin
    Result := mOld;
  end;
end;

procedure TAtlasValueChanges.Clear;
begin
  FLast.Clear;
  FCurrent.Clear;
  FContext := '';
end;

{ TAtlasHoverTreeNode }

constructor TAtlasHoverTreeNode.Create(AParent: TAtlasHoverTreeNode; const AName, AExpression: string);
begin
  inherited Create;
  FParent := AParent;
  FName := AName;
  FExpression := AExpression;
  FChildren := TObjectList<TAtlasHoverTreeNode>.Create(True);
  if AParent <> nil then
  begin
    FDepth := AParent.Depth + 1;
  end;
end;

destructor TAtlasHoverTreeNode.Destroy;
begin
  FChildren.Free;
  inherited Destroy;
end;

function TAtlasHoverTreeNode.GetChildCount: Integer;
begin
  Result := FChildren.Count;
end;

function TAtlasHoverTreeNode.GetChild(AIndex: Integer): TAtlasHoverTreeNode;
begin
  Result := FChildren[AIndex];
end;

function TAtlasHoverTreeNode.AddChild(const AName, AExpression: string): TAtlasHoverTreeNode;
begin
  Result := TAtlasHoverTreeNode.Create(Self, AName, AExpression);
  FChildren.Add(Result);
end;

procedure TAtlasHoverTreeNode.ClearChildren;
begin
  FChildren.Clear;
  FElementCount := 0;
end;

function TAtlasHoverTreeNode.TotalCount: Integer;
begin
  Result := Max(FChildren.Count, FElementCount);
end;

function TAtlasHoverTreeNode.ShownCount: Integer;
begin
  Result := TotalCount;
  if (Limit > 0) and (Result > Limit) then
  begin
    Result := Limit;
  end;
end;

procedure TAtlasHoverTreeNode.CreateShown;
begin
  while FChildren.Count < ShownCount do
  begin
    AddChild('', '').State := TAtlasHoverTreeState.Queued;
    NameElement(FChildren.Count - 1);
  end;
end;

procedure TAtlasHoverTreeNode.NameElement(AIndex: Integer);
begin
  FChildren[AIndex].FName := '[' + IntToStr(Int64(Base) + AIndex) + ']';
  FChildren[AIndex].FExpression := Expression + FChildren[AIndex].FName;
end;

function TAtlasHoverTreeNode.CanExpand: Boolean;
begin
  if Loaded then
  begin
    Exit(TotalCount > 0);
  end;
  Result := (State = TAtlasHoverTreeState.Value) and not TAtlasEvalText.IsSimple(Text);
end;

function TAtlasHoverTreeNode.HasChild(const AName: string): Boolean;
var
  mChild: TAtlasHoverTreeNode;
begin
  for mChild in FChildren do
  begin
    if SameText(mChild.Name, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasHoverTree }

constructor TAtlasHoverTree.Create(const AChanges: IAtlasValueChanges);
begin
  inherited Create;
  FChanges := AChanges;
  FMaxChildren := cDefaultMaxChildren;
  FShowChanges := True;
  FExpanded := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasHoverTree.Destroy;
begin
  FRoot.Free;
  FExpanded.Free;
  inherited Destroy;
end;

procedure TAtlasHoverTree.SetMaxChildren(AValue: Integer);
begin
  FMaxChildren := AValue;
end;

procedure TAtlasHoverTree.SetTexts(const AValue: TAtlasHoverTreeTexts);
begin
  FTexts := AValue;
end;

procedure TAtlasHoverTree.SetShowChanges(AValue: Boolean);
begin
  FShowChanges := AValue;
end;

procedure TAtlasHoverTree.SetAllowCalls(AValue: Boolean);
begin
  FAllowCalls := AValue;
end;

procedure TAtlasHoverTree.SetValue(ANode: TAtlasHoverTreeNode; const AText: string);
begin
  ANode.Text := AText;
  ANode.State := TAtlasHoverTreeState.Value;
  ANode.OldText := '';
  if FChanges <> nil then
  begin
    ANode.OldText := FChanges.Observe(ANode.Expression, AText);
  end;
end;

procedure TAtlasHoverTree.SetExpanded(ANode: TAtlasHoverTreeNode; AExpanded: Boolean);
begin
  ANode.Expanded := AExpanded;
  if AExpanded then
  begin
    FExpanded.AddOrSetValue(ANode.Expression, True);
    Load(ANode);
  end
  else
  begin
    FExpanded.Remove(ANode.Expression);
  end;
end;

function TAtlasHoverTree.LoadParts(ANode: TAtlasHoverTreeNode; const AText: string): Boolean;
var
  mParts: TAtlasEvalParts;
  mPart: TAtlasEvalPart;
  mChild: TAtlasHoverTreeNode;
  mExpression: string;
begin
  mParts := TAtlasEvalText.Parts(AText);
  Result := Length(mParts) > 0;
  if not Result then
  begin
    Exit;
  end;
  ANode.ClearChildren;
  ANode.Limit := FMaxChildren;
  for mPart in mParts do
  begin
    if mPart.Indexed then
    begin
      mExpression := ANode.Expression + mPart.Name;
    end
    else
    begin
      mExpression := TAtlasEvalText.FieldExpression(ANode.Expression, mPart.Name);
    end;
    mChild := ANode.AddChild(mPart.Name, mExpression);
    if mPart.Indexed then
    begin
      // Verglichen wird erst unter dem richtigen Namen: SetLow.
      mChild.Text := mPart.Value;
      Continue;
    end;
    SetValue(mChild, mPart.Value);
    // Über Halte aufgeklappt: Kinder gleich wieder laden.
    if FExpanded.ContainsKey(mExpression) and mChild.CanExpand then
    begin
      SetExpanded(mChild, True);
    end;
  end;
  ANode.Loaded := True;
  // Elemente eines Arrays haben keine Eigenschaften; Felder eines Objekts oder Records vielleicht.
  ANode.WantsProperties := not mParts[0].Indexed;
  ANode.WantsLow := mParts[0].Indexed;
end;

procedure TAtlasHoverTree.Load(ANode: TAtlasHoverTreeNode);
begin
  if ANode.Loaded or ANode.WantsValue or (ANode.State <> TAtlasHoverTreeState.Value) then
  begin
    Exit;
  end;
  // Die Wurzel zeigt den Wert ohne Feldnamen; ein Kind ohne Teile ist ein Zeiger oder Objekt: neu auswerten.
  if (ANode = FRoot) or not LoadParts(ANode, ANode.Text) then
  begin
    ANode.WantsValue := True;
  end;
end;

function TAtlasHoverTree.FindNode(ANode: TAtlasHoverTreeNode; const AKey: string): TAtlasHoverTreeNode;
var
  mIndex: Integer;
begin
  if ANode.Expression = AKey then
  begin
    Exit(ANode);
  end;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    Result := FindNode(ANode.Children[mIndex], AKey);
    if Result <> nil then
    begin
      Exit;
    end;
  end;
  Result := nil;
end;

function TAtlasHoverTree.FindRequest(ANode: TAtlasHoverTreeNode; out ARequest: TAtlasHoverTreeRequest): Boolean;
var
  mIndex: Integer;
begin
  ARequest := Default(TAtlasHoverTreeRequest);
  ARequest.Key := ANode.Expression;
  if OwnRequest(ANode, ARequest) then
  begin
    // Ohne Nebenwirkungen wertet der Debugger keinen Aufruf aus (#3110).
    if FAllowCalls and not ARequest.Properties and (Pos('(', ANode.Expression) > 0) then
    begin
      ARequest.SideEffects := True;
    end;
    Exit(True);
  end;
  if not ANode.Expanded then
  begin
    Exit(False);
  end;
  // Nur sichtbare Kinder: Elemente hinter „weitere …“ warten.
  for mIndex := 0 to Min(ANode.ShownCount, ANode.ChildCount) - 1 do
  begin
    if FindRequest(ANode.Children[mIndex], ARequest) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasHoverTree.OwnRequest(ANode: TAtlasHoverTreeNode; var ARequest: TAtlasHoverTreeRequest): Boolean;
begin
  Result := True;
  if ANode.State in [TAtlasHoverTreeState.Pending, TAtlasHoverTreeState.Queued] then
  begin
    ARequest.Expression := ANode.Expression;
    ARequest.SideEffects := ANode.State = TAtlasHoverTreeState.Pending;
  end
  else if ANode.Expanded and ANode.WantsValue then
  begin
    ARequest.Expression := TAtlasEvalText.WithFieldNames(ANode.Expression);
  end
  else if ANode.Expanded and ANode.WantsLength then
  begin
    ARequest.Expression := 'Length(' + ANode.Expression + ')';
  end
  else if ANode.Expanded and ANode.WantsLow then
  begin
    ARequest.Expression := 'Low(' + ANode.Expression + ')';
  end
  else if ANode.Expanded and ANode.WantsProperties then
  begin
    ARequest.Expression := ANode.Expression + '.';
    ARequest.Properties := True;
  end
  else
  begin
    Result := False;
  end;
end;

procedure TAtlasHoverTree.SetCount(ANode: TAtlasHoverTreeNode; AOk: Boolean; const AText: string);
var
  mCount: Integer;
begin
  ANode.WantsLength := False;
  ANode.Loaded := True;
  ANode.ClearChildren;
  if not AOk or not TryStrToInt(Trim(AText), mCount) then
  begin
    Exit;
  end;
  ANode.Limit := FMaxChildren;
  ANode.ElementCount := mCount;
  ANode.WantsLow := mCount > 0;
end;

procedure TAtlasHoverTree.SetLow(ANode: TAtlasHoverTreeNode; AOk: Boolean; const AText: string);
var
  mBase, mIndex: Integer;
  mChild: TAtlasHoverTreeNode;
begin
  ANode.WantsLow := False;
  if AOk and TryStrToInt(Trim(AText), mBase) then
  begin
    ANode.Base := mBase;
  end;
  // Elemente aus den Teilen des Werts: jetzt unter dem richtigen Namen vergleichen und wieder aufklappen.
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    ANode.NameElement(mIndex);
    mChild := ANode.Children[mIndex];
    SetValue(mChild, mChild.Text);
    if FExpanded.ContainsKey(mChild.Expression) and mChild.CanExpand then
    begin
      SetExpanded(mChild, True);
    end;
  end;
  ANode.CreateShown;
end;

procedure TAtlasHoverTree.SetOwnValue(ANode: TAtlasHoverTreeNode; AOk: Boolean; const AText: string);
begin
  // Getter bzw. Element ausgewertet: Wert oder Meldung, aufklappbar wie jedes andere Kind.
  if AOk then
  begin
    SetValue(ANode, AText);
    if FExpanded.ContainsKey(ANode.Expression) and ANode.CanExpand then
    begin
      SetExpanded(ANode, True);
    end;
  end
  else
  begin
    ANode.Text := AText;
    ANode.State := TAtlasHoverTreeState.Failed;
  end;
end;

procedure TAtlasHoverTree.AddRows(ANode: TAtlasHoverTreeNode; var ARows: TArray<TAtlasDebugValueRow>);
var
  mIndex, mShown: Integer;
  mRow: TAtlasDebugValueRow;
begin
  if not ANode.Expanded then
  begin
    Exit;
  end;
  if ANode.WantsLow or ((ANode.WantsValue or ANode.WantsLength) and (ANode.ChildCount = 0)) then
  begin
    // Kinder kommen noch oder kennen ihren Index noch nicht: eine Zeile „…“.
    mRow := PlainRow(ANode, FTexts.Pending);
    mRow.Pending := True;
    AddRow(ARows, mRow, ANode, False);
    Exit;
  end;
  mShown := Min(ANode.ShownCount, ANode.ChildCount);
  for mIndex := 0 to mShown - 1 do
  begin
    AddRow(ARows, RowOf(ANode.Children[mIndex]), ANode.Children[mIndex], False);
    AddRows(ANode.Children[mIndex], ARows);
  end;
  if mShown < ANode.TotalCount then
  begin
    mRow := PlainRow(ANode, Format(FTexts.More, [Min(FMaxChildren, ANode.TotalCount - mShown)]));
    mRow.More := True;
    AddRow(ARows, mRow, ANode, True);
  end;
end;

procedure TAtlasHoverTree.AddRow(var ARows: TArray<TAtlasDebugValueRow>; const ARow: TAtlasDebugValueRow;
  ANode: TAtlasHoverTreeNode; AMore: Boolean);
begin
  SetLength(ARows, Length(ARows) + 1);
  ARows[High(ARows)] := ARow;
  SetLength(FRowNodes, Length(FRowNodes) + 1);
  FRowNodes[High(FRowNodes)] := ANode;
  SetLength(FRowMore, Length(FRowMore) + 1);
  FRowMore[High(FRowMore)] := AMore;
end;

class function TAtlasHoverTree.PlainRow(ANode: TAtlasHoverTreeNode; const AText: string): TAtlasDebugValueRow;
begin
  Result := Default(TAtlasDebugValueRow);
  Result.Text := AText;
  Result.Depth := ANode.Depth;
end;

function TAtlasHoverTree.RowOf(ANode: TAtlasHoverTreeNode): TAtlasDebugValueRow;
begin
  Result := Default(TAtlasDebugValueRow);
  Result.Expression := ANode.Expression;
  Result.Name := ANode.Name;
  Result.Text := ANode.Text;
  Result.Depth := ANode.Depth - 1;
  Result.Expandable := ANode.CanExpand;
  Result.Expanded := ANode.Expanded and Result.Expandable;
  if FShowChanges then
  begin
    Result.OldText := ANode.OldText;
  end;
  // Wert bzw. Meldung stehen in Text; ausstehende Werte und Getter tragen einen eigenen Text.
  if ANode.State in [TAtlasHoverTreeState.Pending, TAtlasHoverTreeState.Queued] then
  begin
    Result.Pending := True;
    Result.Text := FTexts.Pending;
  end
  else if ANode.State = TAtlasHoverTreeState.Lazy then
  begin
    Result.Lazy := True;
    Result.Text := FTexts.Evaluate;
  end;
end;

procedure TAtlasHoverTree.Bind(const AExpression, AText: string);
begin
  if (FRoot <> nil) and (FRoot.Expression = AExpression) and (FRoot.Text = AText) then
  begin
    Exit;
  end;
  FreeAndNil(FRoot);
  FRoot := TAtlasHoverTreeNode.Create(nil, '', AExpression);
  SetValue(FRoot, AText);
  if FExpanded.ContainsKey(AExpression) and FRoot.CanExpand then
  begin
    SetExpanded(FRoot, True);
  end;
end;

function TAtlasHoverTree.Decorate(const AValue: TAtlasDebugValue): TAtlasDebugValue;
begin
  Result := AValue;
  if (FRoot = nil) or (FRoot.Expression <> AValue.Expression) then
  begin
    Exit;
  end;
  Result.Expandable := FRoot.CanExpand;
  Result.Expanded := FRoot.Expanded and Result.Expandable;
  if FShowChanges then
  begin
    Result.OldText := FRoot.OldText;
  end;
  Result.Rows := Rows;
end;

function TAtlasHoverTree.Rows: TArray<TAtlasDebugValueRow>;
begin
  Result := nil;
  FRowNodes := nil;
  FRowMore := nil;
  if FRoot <> nil then
  begin
    AddRows(FRoot, Result);
  end;
end;

function TAtlasHoverTree.Click(ARow: Integer): Boolean;
var
  mNode: TAtlasHoverTreeNode;
begin
  Result := False;
  if (ARow < -1) or (ARow > High(FRowNodes)) or (FRoot = nil) then
  begin
    Exit;
  end;
  if ARow = -1 then
  begin
    mNode := FRoot;
  end
  else
  begin
    mNode := FRowNodes[ARow];
  end;
  if (ARow >= 0) and FRowMore[ARow] then
  begin
    mNode.Limit := mNode.Limit + FMaxChildren;
    mNode.CreateShown;
    Exit(True);
  end;
  if mNode.State = TAtlasHoverTreeState.Lazy then
  begin
    // Getter erst auf Klick: Nebenwirkungen sind möglich.
    mNode.State := TAtlasHoverTreeState.Pending;
    Exit(True);
  end;
  Result := mNode.CanExpand;
  if Result then
  begin
    SetExpanded(mNode, not mNode.Expanded);
  end;
end;

function TAtlasHoverTree.NextRequest(out ARequest: TAtlasHoverTreeRequest): Boolean;
begin
  ARequest := Default(TAtlasHoverTreeRequest);
  Result := (FRoot <> nil) and FindRequest(FRoot, ARequest);
end;

procedure TAtlasHoverTree.SetResult(const AKey: string; AOk: Boolean; const AText: string);
var
  mNode: TAtlasHoverTreeNode;
begin
  if FRoot = nil then
  begin
    Exit;
  end;
  mNode := FindNode(FRoot, AKey);
  if mNode = nil then
  begin
    Exit;
  end;
  if mNode.State in [TAtlasHoverTreeState.Pending, TAtlasHoverTreeState.Queued] then
  begin
    SetOwnValue(mNode, AOk, AText);
  end
  else if mNode.WantsValue then
  begin
    mNode.WantsValue := False;
    if AOk and LoadParts(mNode, AText) then
    begin
      Exit;
    end;
    // Gekürzt (zu lang für den Debugger): Elemente einzeln. Sonst (Fehler, nil) ein Blatt.
    mNode.WantsLength := AOk and AText.StartsWith('(') and not TAtlasEvalText.IsStructured(AText);
    mNode.Loaded := not mNode.WantsLength;
    mNode.ClearChildren;
    mNode.WantsProperties := False;
  end
  else if mNode.WantsLength then
  begin
    SetCount(mNode, AOk, AText);
  end
  else if mNode.WantsLow then
  begin
    SetLow(mNode, AOk, AText);
  end;
end;

procedure TAtlasHoverTree.SetProperties(const AKey: string; const ANames: TArray<string>);
var
  mNode, mChild: TAtlasHoverTreeNode;
  mName: string;
begin
  if FRoot = nil then
  begin
    Exit;
  end;
  mNode := FindNode(FRoot, AKey);
  if (mNode = nil) or not mNode.WantsProperties then
  begin
    Exit;
  end;
  mNode.WantsProperties := False;
  for mName in ANames do
  begin
    if not mNode.HasChild(mName) then
    begin
      mChild := mNode.AddChild(mName, TAtlasEvalText.FieldExpression(mNode.Expression, mName));
      mChild.State := TAtlasHoverTreeState.Lazy;
    end;
  end;
end;

procedure TAtlasHoverTree.Reset;
begin
  FreeAndNil(FRoot);
  FRowNodes := nil;
  FRowMore := nil;
end;

procedure TAtlasHoverTree.Clear;
begin
  Reset;
  FExpanded.Clear;
end;

class function TAtlasHoverTree.CompletionParams(const AUri: string; ALine: Integer;
  const AExpression: string): string;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('textDocument', TJSONObject.Create(TJSONPair.Create('uri', AUri)));
    mParams.AddPair('position', TJSONObject.Create.AddPair('line', TJSONNumber.Create(ALine))
      .AddPair('character', TJSONNumber.Create(0)));
    mParams.AddPair('expression', AExpression);
    mParams.AddPair('character', TJSONNumber.Create(Length(AExpression)));
    Result := mParams.ToJSON([]);
  finally
    mParams.Free;
  end;
end;

class function TAtlasHoverTree.PropertiesOf(const AAnswer: string): TArray<string>;
var
  mAnswer: TJSONValue;
  mFields: TArray<string>;
  mName: string;
begin
  Result := nil;
  mAnswer := TJSONObject.ParseJSONValue(AAnswer);
  try
    mFields := TAtlasEvalText.FieldsOf(mAnswer, False);
    for mName in TAtlasEvalText.FieldsOf(mAnswer, True) do
    begin
      if IndexText(mName, mFields) < 0 then
      begin
        Result := Result + [mName];
      end;
    end;
  finally
    mAnswer.Free;
  end;
end;

end.
