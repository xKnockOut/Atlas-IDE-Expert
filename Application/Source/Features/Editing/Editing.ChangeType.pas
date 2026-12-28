/// <summary>Typ ändern über den Datenfluss.</summary>
/// <remarks>
/// Typ ändern über den Datenfluss (#2153): Ein Feld, eine Variable, eine Inline-Variable, ein Parameter, ein
/// Rückgabetyp oder eine Property bekommt einen neuen Typ, und jede Deklaration, die denselben Wert hält, zieht mit.
///   - Ausbreitung: Von der Deklaration aus folgt der Lauf dem Datenfluss in beide Richtungen (Woher und Wohin,
///     TChangeTypeFlow). Eine verbundene Deklaration des Projekts mit genau dem alten Typ wird geändert und breitet
///     sich weiter aus; jede Deklaration nur einmal, damit Zyklen enden. Parameter und Rückgabetypen ziehen alle
///     Köpfe der Routine mit (Deklaration, Rumpf, Überschreibungen, Interfaces; TChangeTypeHeaders).
///   - Abgewählt (Excluded): Die Deklaration bleibt, und die Ausbreitung endet dort.
///   - Prüfen, nicht geändert: Ziele außerhalb des Projekts, Deklarationen mit anderem Typ, Typumwandlungen,
///     unsichere Kanten (Zeiger, absolute, Move) und Werte, die das Projekt verlassen, stehen mit Grund in Issues.
///     Meldet die Prüfung nach der Änderung (TChangeTypeCheck) einen Befund, steht die Regel dabei.
///   - Ändern: Nur der Typ der Deklaration wird ersetzt; steht der Name mit anderen in einer Deklaration
///     (A, B: Integer), wird sie geteilt. Units des neuen Typs (TChangeTypeUnits) kommen ins uses.
/// Ausdrücke werden nicht umgeschrieben (aus IntToStr(X) wird nicht GUIDToString(X)).</remarks>
unit Editing.ChangeType;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.References;

type
  {$SCOPEDENUMS ON}
  TChangeTypeSlotKind = (Field, Variable, InlineVariable, Parameter, FunctionResult, PropertyType);
  /// <summary>Art einer Kante: Symbol des Projekts, Symbol außerhalb, unsichere Kante, Wert verlässt das
  /// Projekt.</summary>
  TChangeTypeLinkKind = (Symbol, Outside, Unsafe, Leaves);
  {$SCOPEDENUMS OFF}

  TChangeTypePlace = record
    FileName: string;
    Position: TTextPosition;
    /// <summary>Zeile ohne Einrückung.</summary>
    LineText: string;
    /// <summary>Stelle APosition in AFileName mit dem Text ALineText ihrer Zeile.</summary>
    class function Create(const AFileName: string; const APosition: TTextPosition;
      const ALineText: string): TChangeTypePlace; static;
  end;

  /// <summary>Eine Kante des Datenflusses: das verbundene Symbol (Deklaration) und die Stelle, an der der Wert
  /// übergeht.</summary>
  TChangeTypeLink = record
    Kind: TChangeTypeLinkKind;
    Name: string;
    FileName: string;
    /// <summary>Name der Deklaration.</summary>
    Position: TTextPosition;
    /// <summary>Aufgerufener, Typumwandlung oder Property, über die der Wert geht; '' ohne.</summary>
    Via: string;
    /// <summary>Grund einer unsicheren Kante.</summary>
    Reason: string;
    Place: TChangeTypePlace;
  end;

  /// <summary>Kanten des Symbols, dessen Deklarationsname an APosition steht, in beide Richtungen.</summary>
  TChangeTypeFlow = reference to function(const AFileName: string;
    const APosition: TTextPosition): TArray<TChangeTypeLink>;
  /// <summary>Namen aller Köpfe der Routine, deren Name an APosition steht (auch dieser); nil ohne.</summary>
  TChangeTypeHeaders = reference to function(const AFileName: string;
    const APosition: TTextPosition): TArray<TChangeTypePlace>;

  TChangeTypeFinding = record
    /// <summary>Zeile ab 0.</summary>
    Line: Integer;
    Rule: string;
    Message: string;
  end;

  /// <summary>Befunde, die AFileName mit ANewText hat und mit AOldText nicht hatte.</summary>
  TChangeTypeCheck = reference to function(const AFileName, AOldText, ANewText: string): TArray<TChangeTypeFinding>;
  /// <summary>Units, die den Typ ATypeName (ohne Typargumente) deklarieren; nil, wenn unbekannt oder eingebaut.
  /// </summary>
  TChangeTypeUnits = reference to function(const ATypeName: string): TArray<string>;

  TChangeTypeContext = record
    ReadText: TReferenceReadText;
    Flow: TChangeTypeFlow;
    /// <summary>nil: Parameter und Rückgabetypen nur in ihrem eigenen Kopf.</summary>
    Headers: TChangeTypeHeaders;
    /// <summary>nil: keine Prüfung nach der Änderung.</summary>
    Check: TChangeTypeCheck;
    /// <summary>nil: keine uses ergänzen.</summary>
    UnitsOf: TChangeTypeUnits;
    Namespaces: TArray<string>;
  end;

  TChangeTypeDeclaration = record
    /// <summary>"DATEI|Zeile:Zeichen" des Namens.</summary>
    Key: string;
    Name: string;
    Kind: TChangeTypeSlotKind;
    FileName: string;
    Position: TTextPosition;
    /// <summary>Deklaration einzeilig wie im Quelltext.</summary>
    LineText: string;
    /// <summary>Stelle, über die der Wert hierher kommt; leer bei der Ausgangsdeklaration.</summary>
    Via: TChangeTypePlace;
    /// <summary>Schlüssel der Deklaration, der sie als weiterer Kopf derselben Routine folgt; '' sonst.</summary>
    Follows: string;
    Checked: Boolean;
  end;

  TChangeTypeIssue = record
    Place: TChangeTypePlace;
    Reason: string;
    /// <summary>Regel, die dort nach der Änderung anschlägt; '' ohne.</summary>
    Rule: string;
  end;

  TChangeTypeFileChange = record
    FileName: string;
    OldText: string;
    NewText: string;
  end;

  TChangeTypeRequest = record
    FileName: string;
    Position: TTextPosition;
    /// <summary>'' sammelt nur (Vorschau ohne Änderungen).</summary>
    NewType: string;
    /// <summary>Schlüssel abgewählter Deklarationen.</summary>
    Excluded: TArray<string>;
  end;

  TChangeTypePlan = record
    Name: string;
    Kind: TChangeTypeSlotKind;
    OldType: string;
    NewType: string;
    Declarations: TArray<TChangeTypeDeclaration>;
    Issues: TArray<TChangeTypeIssue>;
    Files: TArray<TChangeTypeFileChange>;
    Warnings: TArray<string>;
    /// <summary>Anzahl der geänderten Deklarationen.</summary>
    function CheckedCount: Integer;
  end;

  TChangeType = class
  public const
    cKind = 'refactor.rewrite';
    /// <summary>Höchstzahl der Deklarationen einer Ausbreitung.</summary>
    cMaxDeclarations = 200;
  public
    /// <summary>Steht an APosition eine Deklaration mit benanntem Typ? Name und Typ.</summary>
    class function Offer(ATree: TSyntaxTree; const AText: string; const APosition: TTextPosition;
      out AName, AType: string): Boolean; static;
    /// <summary>Deklarationen, Prüfstellen und mit ARequest.NewType die geänderten Dateien; False mit Grund, wenn
    /// es nicht geht.</summary>
    class function Plan(const ARequest: TChangeTypeRequest; const AContext: TChangeTypeContext;
      out APlan: TChangeTypePlan; out AReason: string): Boolean; static;
    /// <summary>Typ ohne Leerraum und System.-Präfix in Kleinschreibung, zum Vergleichen.</summary>
    class function Normalized(const AType: string): string; static;
    /// <summary>Kennung der Art im Protokoll ("field", "parameter" …).</summary>
    class function KindName(AKind: TChangeTypeSlotKind): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.Signatures,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Index.Extractor.TypeText,
  Atlas.Common.Documents.TextChanges,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TChangeTypeText = (NoDeclaration, UnnamedType, InferredType, NoNewType, SameType, BadType, OtherType, Outside,
    Leaves, LeavesVia, Unsafe, Cast, TooMany, AfterChange, Unreadable, UsesMissing);

const
  cTexts: array[TChangeTypeText] of TAtlasText = (
    (De: 'An dieser Stelle steht keine Deklaration mit Typ'; En: 'There is no declaration with a type here'),
    (De: 'Nur benannte Typen lassen sich ändern (hier: %s)'; En: 'Only named types can be changed (here: %s)'),
    (De: '%s hat einen abgeleiteten Typ und bleibt so'; En: '%s has an inferred type and stays as it is'),
    (De: 'Der neue Typ fehlt'; En: 'The new type is missing'),
    (De: 'Der neue Typ ist der alte'; En: 'The new type is the old one'),
    (De: '"%s" ist kein Typ'; En: '"%s" is not a type'),
    (De: '%s hat den Typ %s'; En: '%s has the type %s'),
    (De: '%s liegt außerhalb des Projekts'; En: '%s is outside the project'),
    (De: 'Der Wert verlässt das Projekt'; En: 'The value leaves the project'),
    (De: 'Der Wert geht über %s weiter'; En: 'The value continues through %s'),
    (De: 'Unsichere Kante (%s)'; En: 'Unsafe edge (%s)'),
    (De: 'Typumwandlung %s'; En: 'Type cast %s'),
    (De: 'Ausbreitung nach %d Deklarationen beendet'; En: 'Propagation stopped after %d declarations'),
    (De: 'Nach der Änderung: %s'; En: 'After the change: %s'),
    (De: '%s lässt sich nicht lesen'; En: '%s cannot be read'),
    (De: 'uses für %s lässt sich in %s nicht ergänzen'; En: 'Cannot add %s to the uses of %s'));

  cKindNames: array[TChangeTypeSlotKind] of string = ('field', 'variable', 'inlineVariable', 'parameter', 'result',
    'property');

{$SCOPEDENUMS OFF}

const
  cDeclarationKinds = [TSyntaxKind.VarDecl, TSyntaxKind.Field, TSyntaxKind.Parameter, TSyntaxKind.PropertyDecl,
    TSyntaxKind.InlineVar, TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl];
  cTypeKinds = [TSyntaxKind.TypeReference, TSyntaxKind.ArrayType, TSyntaxKind.SetType, TSyntaxKind.PointerType,
    TSyntaxKind.ProcedureType, TSyntaxKind.FileType, TSyntaxKind.SubrangeType, TSyntaxKind.ClassOfType,
    TSyntaxKind.RecordType, TSyntaxKind.EnumType];

type
  /// <summary>Eine gelesene Datei mit Baum und den Änderungen (Offsets ab 0).</summary>
  TTypeSource = class
  public
    FileName: string;
    Text: string;
    Tree: TSyntaxTree;
    Lines: TLineTable;
    Edits: TArray<TTextEdit>;
    /// <summary>Kleinster Offset einer Änderung; -1 ohne.</summary>
    FirstEdit: Integer;
    /// <summary>Gibt Tree frei.</summary>
    OwnsTree: Boolean;
    constructor Create(const AFileName, AText: string); overload;
    /// <summary>Mit dem Baum ATree des Aufrufers.</summary>
    constructor Create(const AFileName, AText: string; ATree: TSyntaxTree); overload;
    destructor Destroy; override;
    function Slice(AStart, AStop: Integer): string;
    function LineOf(const APosition: TTextPosition): string;
    procedure Replace(AStart, AStop: Integer; const ANewText: string);
  end;

  /// <summary>Eine Deklaration mit Typ im Baum: Knoten, Typknoten, Namen und der eine Name dieser Stelle.</summary>
  TTypeSlot = record
    Source: TTypeSource;
    Kind: TChangeTypeSlotKind;
    Node: TSyntaxNode;
    TypeNode: TSyntaxNode;
    Names: TArray<string>;
    NameIndex: Integer;
    NamePos: TTextPosition;
    /// <summary>Name der Routine bei Parameter und Rückgabetyp; Line -1 ohne.</summary>
    RoutinePos: TTextPosition;
    /// <summary>Stelle des Parameters in der Liste ab 0 (Namen einzeln gezählt).</summary>
    ParamIndex: Integer;
    function Name: string;
    function Key: string;
    function TypeText: string;
    function IsRoutinePart: Boolean;
  end;

  TTypeMigration = class
  private
    FRequest: TChangeTypeRequest;
    FContext: TChangeTypeContext;
    FSources: TObjectDictionary<string, TTypeSource>;
    FKeys: TDictionary<string, Integer>;
    FIssueKeys: TDictionary<string, Boolean>;
    FSlots: TList<TTypeSlot>;
    FPlan: TChangeTypePlan;
    FOldKey: string;
    function Source(const AFileName: string): TTypeSource;
    function Excluded(const AKey: string): Boolean;
    procedure AddIssue(const APlace: TChangeTypePlace; const AReason: string);
    function AddSlot(const ASlot: TTypeSlot; const AVia: TChangeTypePlace; const AFollows: string): Boolean;
    /// <summary>Stelle derselben Art wie ASlot im Kopf an APlace (Rückgabetyp bzw. Parameter an gleicher Stelle).
    /// </summary>
    function HeaderSlot(const ASlot: TTypeSlot; const APlace: TChangeTypePlace; out AHeaderSlot: TTypeSlot): Boolean;
    procedure AddHeaders(const ASlot: TTypeSlot; const AVia: TChangeTypePlace);
    procedure Follow(const ALink: TChangeTypeLink);
    procedure FollowSymbol(const ALink: TChangeTypeLink);
    procedure Spread;
    procedure EditNode(const ASlots: TArray<TTypeSlot>);
    function UnitsOfType: TArray<string>;
    procedure AddUses(ASource: TTypeSource);
    procedure ApplyChecks(const AChange: TChangeTypeFileChange);
    procedure BuildEdits;
    /// <summary>Grund, warum der neue Typ nicht geht; '' ohne neuen Typ oder wenn er passt.</summary>
    function NewTypeIssue: string;
  public
    constructor Create(const ARequest: TChangeTypeRequest; const AContext: TChangeTypeContext);
    destructor Destroy; override;
    function Run(out AReason: string): Boolean;
    property Plan: TChangeTypePlan read FPlan;
  end;

function SamePosition(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line = B.Line) and (A.Character = B.Character);
end;

function KeyOf(const AFileName: string; const APosition: TTextPosition): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + '|' + IntToStr(APosition.Line) + ':' + IntToStr(APosition.Character);
end;

/// <summary>Ende des Kopfs: bei einer Routine mit Rumpf der Anfang des Blocks.</summary>
function HeadEnd(ANode: TSyntaxNode): Integer;
var
  mBlock: TSyntaxNode;
begin
  Result := ANode.EndOffset;
  if ANode.Kind = TSyntaxKind.RoutineDecl then
  begin
    mBlock := ANode.FindChild(TSyntaxKind.Block);
    if mBlock <> nil then
    begin
      Result := mBlock.StartOffset;
    end;
  end;
end;

/// <summary>Tiefste Deklaration, deren Kopf AOffset enthält; nil ohne.</summary>
function DeclarationAt(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    if (mNode.Kind in cDeclarationKinds) and (AOffset >= mNode.StartOffset) and (AOffset < HeadEnd(mNode)) then
    begin
      Result := mNode;
    end;
  end;
end;

function TypeNodeOf(ANode: TSyntaxNode): TSyntaxNode;
var
  mIndex: Integer;
begin
  if ANode.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl] then
  begin
    Exit(TIndexTypeText.DeclaredTypeNode(ANode));
  end;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if ANode[mIndex].Kind in cTypeKinds then
    begin
      Exit(ANode[mIndex]);
    end;
  end;
  Result := nil;
end;

function SlotKindOf(ANode: TSyntaxNode): TChangeTypeSlotKind;
begin
  case ANode.Kind of
    TSyntaxKind.Field:
      Result := TChangeTypeSlotKind.Field;
    TSyntaxKind.Parameter:
      Result := TChangeTypeSlotKind.Parameter;
    TSyntaxKind.PropertyDecl:
      Result := TChangeTypeSlotKind.PropertyType;
    TSyntaxKind.InlineVar:
      Result := TChangeTypeSlotKind.InlineVariable;
    TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl:
      Result := TChangeTypeSlotKind.FunctionResult;
  else
    Result := TChangeTypeSlotKind.Variable;
  end;
end;

/// <summary>Kopf der Routine, zu der der Parameter ANode gehört; nil bei prozeduralen Typen.</summary>
function RoutineOfParameter(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode.Parent;
  while (Result <> nil) and not (Result.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl,
    TSyntaxKind.ProcedureType, TSyntaxKind.PropertyDecl]) do
  begin
    Result := Result.Parent;
  end;
  if (Result <> nil) and not (Result.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl]) then
  begin
    Result := nil;
  end;
end;

/// <summary>Stelle des ersten Namens von AParameter in der Liste seiner Routine (Namen einzeln gezählt).</summary>
function ParameterIndexOf(AParameter: TSyntaxNode): Integer;
var
  mList: TSyntaxNode;
  mIndex: Integer;
begin
  Result := 0;
  mList := AParameter.Parent;
  for mIndex := 0 to mList.ChildCount - 1 do
  begin
    if mList[mIndex] = AParameter then
    begin
      Exit;
    end;
    if mList[mIndex].Kind = TSyntaxKind.Parameter then
    begin
      Inc(Result, Length(mList[mIndex].Name.Split([','])));
    end;
  end;
end;

/// <summary>Parameter mit der Stelle AIndex in der Liste des Kopfs AHeader samt Stelle des Namens darin; nil
/// ohne.</summary>
function ParameterAtIndex(AHeader: TSyntaxNode; AIndex: Integer; out ANameIndex: Integer): TSyntaxNode;
var
  mNode: TSyntaxNode;
  mCount: Integer;
begin
  Result := nil;
  ANameIndex := -1;
  mCount := 0;
  for mNode in TSyntaxNode.PreOrder(TIndexTypeText.HeaderOf(AHeader)) do
  begin
    if (mNode.Kind = TSyntaxKind.Parameter) and (RoutineOfParameter(mNode) <> nil) and
      (TIndexTypeText.HeaderOf(RoutineOfParameter(mNode)) = TIndexTypeText.HeaderOf(AHeader)) then
    begin
      if AIndex < mCount + Length(mNode.Name.Split([','])) then
      begin
        ANameIndex := AIndex - mCount;
        Exit(mNode);
      end;
      Inc(mCount, Length(mNode.Name.Split([','])));
    end;
  end;
end;

/// <summary>Token der Namen von ANode in Reihenfolge (vor dem Typ); -1, wo einer fehlt.</summary>
function NameTokens(ASource: TTypeSource; ANode: TSyntaxNode; const ANames: TArray<string>): TArray<Integer>;
var
  mTokens: TArray<TPascalToken>;
  mIndex, mName, mStop: Integer;
begin
  mTokens := ASource.Tree.Tokens;
  SetLength(Result, Length(ANames));
  for mName := 0 to High(Result) do
  begin
    Result[mName] := -1;
  end;
  mStop := HeadEnd(ANode);
  if TypeNodeOf(ANode) <> nil then
  begin
    mStop := TypeNodeOf(ANode).StartOffset;
  end;
  mName := 0;
  mIndex := TokenFrom(mTokens, ANode.StartOffset);
  while (mName <= High(ANames)) and (mIndex <= High(mTokens)) and (mTokens[mIndex].Offset < mStop) do
  begin
    if (mTokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(mTokens[mIndex].Text, ANames[mName]) then
    begin
      Result[mName] := mIndex;
      Inc(mName);
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Name der Routine im Kopf ANode und dessen Position; False ohne.</summary>
function RoutineName(ASource: TTypeSource; ANode: TSyntaxNode; out AName: string;
  out APosition: TTextPosition): Boolean;
var
  mToken: Integer;
begin
  mToken := TPascalSignatures.HeaderNameToken(ASource.Tree.Tokens, TIndexTypeText.HeaderOf(ANode).StartOffset);
  Result := mToken >= 0;
  if Result then
  begin
    AName := ASource.Tree.Tokens[mToken].Text;
    APosition := ASource.Tree.Tokens[mToken].StartPos;
  end;
end;

/// <summary>Rückgabetyp des Kopfs ANode als Stelle; False, wenn ANode keine Funktion ist.</summary>
function ResultSlot(ASource: TTypeSource; ANode: TSyntaxNode; out ASlot: TTypeSlot): Boolean;
var
  mName: string;
begin
  ASlot := Default(TTypeSlot);
  Result := (TypeNodeOf(ANode) <> nil) and RoutineName(ASource, ANode, mName, ASlot.NamePos);
  if Result then
  begin
    ASlot.Source := ASource;
    ASlot.Kind := TChangeTypeSlotKind.FunctionResult;
    ASlot.Node := ANode;
    ASlot.TypeNode := TypeNodeOf(ANode);
    ASlot.Names := TArray<string>.Create(mName);
    ASlot.RoutinePos := ASlot.NamePos;
  end;
end;

/// <summary>Stelle des Namens ANameIndex der Deklaration ANode (kein Kopf); False, wenn der Name fehlt.</summary>
function NamedSlot(ASource: TTypeSource; ANode: TSyntaxNode; ANameIndex: Integer; out ASlot: TTypeSlot): Boolean;
var
  mTokens: TArray<Integer>;
  mRoutine: TSyntaxNode;
  mName: string;
begin
  ASlot := Default(TTypeSlot);
  ASlot.Source := ASource;
  ASlot.Kind := SlotKindOf(ANode);
  ASlot.Node := ANode;
  ASlot.TypeNode := TypeNodeOf(ANode);
  ASlot.Names := ANode.Name.Split([',']);
  ASlot.NameIndex := ANameIndex;
  ASlot.RoutinePos.Line := -1;
  mTokens := NameTokens(ASource, ANode, ASlot.Names);
  Result := (ANameIndex >= 0) and (ANameIndex <= High(mTokens)) and (mTokens[ANameIndex] >= 0);
  if not Result then
  begin
    Exit;
  end;
  ASlot.NamePos := ASource.Tree.Tokens[mTokens[ANameIndex]].StartPos;
  if ASlot.Kind = TChangeTypeSlotKind.Parameter then
  begin
    mRoutine := RoutineOfParameter(ANode);
    if (mRoutine <> nil) and RoutineName(ASource, mRoutine, mName, ASlot.RoutinePos) then
    begin
      ASlot.ParamIndex := ParameterIndexOf(ANode) + ANameIndex;
    end;
  end;
end;

/// <summary>Stelle an APosition. AOnName: nur, wenn dort ein Name der Deklaration steht; sonst auch auf dem Typ
/// (bei einem Namen) bzw. im Kopf einer Funktion.</summary>
function SlotAt(ASource: TTypeSource; const APosition: TTextPosition; AOnName: Boolean; out ASlot: TTypeSlot): Boolean;
var
  mNode: TSyntaxNode;
  mToken, mIndex: Integer;
  mNames: TArray<string>;
  mName: string;
  mPosition: TTextPosition;
begin
  mNode := DeclarationAt(ASource.Tree, ASource.Lines.OffsetAt(APosition));
  if mNode = nil then
  begin
    Exit(False);
  end;
  mToken := IdentifierAt(ASource.Tree.Tokens, APosition);
  if mNode.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl] then
  begin
    Result := ResultSlot(ASource, mNode, ASlot) and (not AOnName or (mToken >= 0) and
      RoutineName(ASource, mNode, mName, mPosition) and SamePosition(ASource.Tree.Tokens[mToken].StartPos,
      mPosition));
    Exit;
  end;
  mNames := mNode.Name.Split([',']);
  for mIndex := 0 to High(mNames) do
  begin
    if (mToken >= 0) and SameText(ASource.Tree.Tokens[mToken].Text, mNames[mIndex]) and
      NamedSlot(ASource, mNode, mIndex, ASlot) and SamePosition(ASlot.NamePos, ASource.Tree.Tokens[mToken].StartPos) then
    begin
      Exit(True);
    end;
  end;
  Result := not AOnName and (Length(mNames) = 1) and NamedSlot(ASource, mNode, 0, ASlot);
end;

{ TChangeTypePlace }

class function TChangeTypePlace.Create(const AFileName: string; const APosition: TTextPosition;
  const ALineText: string): TChangeTypePlace;
begin
  Result.FileName := AFileName;
  Result.Position := APosition;
  Result.LineText := ALineText;
end;

{ TChangeTypePlan }

function TChangeTypePlan.CheckedCount: Integer;
var
  mDeclaration: TChangeTypeDeclaration;
begin
  Result := 0;
  for mDeclaration in Declarations do
  begin
    if mDeclaration.Checked then
    begin
      Inc(Result);
    end;
  end;
end;

{ TTypeSource }

constructor TTypeSource.Create(const AFileName, AText: string);
begin
  Create(AFileName, AText, TSyntaxTreeCache.Parse(AText));
  OwnsTree := True;
end;

constructor TTypeSource.Create(const AFileName, AText: string; ATree: TSyntaxTree);
begin
  inherited Create;
  FileName := AFileName;
  Text := AText;
  Tree := ATree;
  Lines := TLineTable.Build(AText);
  FirstEdit := -1;
end;

destructor TTypeSource.Destroy;
begin
  if OwnsTree then
  begin
    Tree.Free;
  end;
  inherited Destroy;
end;

function TTypeSource.Slice(AStart, AStop: Integer): string;
begin
  Result := Copy(Text, AStart + 1, AStop - AStart);
end;

function TTypeSource.LineOf(const APosition: TTextPosition): string;
begin
  Result := Trim(Slice(Lines.LineStart(APosition.Line), Lines.LineContentEnd(APosition.Line)));
end;

procedure TTypeSource.Replace(AStart, AStop: Integer; const ANewText: string);
begin
  Edits := Edits + [TTextEdit.Create(TTextRange.Create(Lines.PositionAt(AStart), Lines.PositionAt(AStop)),
    ANewText)];
  if (FirstEdit < 0) or (AStart < FirstEdit) then
  begin
    FirstEdit := AStart;
  end;
end;

{ TTypeSlot }

function TTypeSlot.Name: string;
begin
  Result := Names[NameIndex];
end;

function TTypeSlot.Key: string;
begin
  Result := KeyOf(Source.FileName, NamePos);
end;

function TTypeSlot.TypeText: string;
begin
  Result := Source.Slice(TypeNode.StartOffset, TypeNode.EndOffset);
end;

function TTypeSlot.IsRoutinePart: Boolean;
begin
  Result := (Kind in [TChangeTypeSlotKind.Parameter, TChangeTypeSlotKind.FunctionResult]) and (RoutinePos.Line >= 0);
end;

{ TTypeMigration }

constructor TTypeMigration.Create(const ARequest: TChangeTypeRequest; const AContext: TChangeTypeContext);
begin
  inherited Create;
  FRequest := ARequest;
  FContext := AContext;
  FSources := TObjectDictionary<string, TTypeSource>.Create([doOwnsValues]);
  FKeys := TDictionary<string, Integer>.Create;
  FIssueKeys := TDictionary<string, Boolean>.Create;
  FSlots := TList<TTypeSlot>.Create;
end;

destructor TTypeMigration.Destroy;
begin
  FSlots.Free;
  FIssueKeys.Free;
  FKeys.Free;
  FSources.Free;
  inherited Destroy;
end;

function TTypeMigration.Source(const AFileName: string): TTypeSource;
var
  mText: string;
begin
  if FSources.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Exit;
  end;
  Result := nil;
  if Assigned(FContext.ReadText) and FContext.ReadText(AFileName, mText) then
  begin
    Result := TTypeSource.Create(AFileName, mText);
    FSources.Add(TPathKeys.KeyOf(AFileName), Result);
  end;
end;

function TTypeMigration.Excluded(const AKey: string): Boolean;
var
  mKey: string;
begin
  for mKey in FRequest.Excluded do
  begin
    if SameText(mKey, AKey) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TTypeMigration.AddIssue(const APlace: TChangeTypePlace; const AReason: string);
var
  mIssue: TChangeTypeIssue;
  mKey: string;
begin
  mKey := KeyOf(APlace.FileName, APlace.Position) + '|' + AReason;
  if FIssueKeys.ContainsKey(mKey) then
  begin
    Exit;
  end;
  FIssueKeys.Add(mKey, True);
  mIssue := Default(TChangeTypeIssue);
  mIssue.Place := APlace;
  mIssue.Reason := AReason;
  FPlan.Issues := FPlan.Issues + [mIssue];
end;

function TTypeMigration.AddSlot(const ASlot: TTypeSlot; const AVia: TChangeTypePlace; const AFollows: string): Boolean;
var
  mDeclaration: TChangeTypeDeclaration;
begin
  Result := not FKeys.ContainsKey(ASlot.Key);
  if not Result then
  begin
    Exit;
  end;
  mDeclaration := Default(TChangeTypeDeclaration);
  mDeclaration.Key := ASlot.Key;
  mDeclaration.Name := ASlot.Name;
  mDeclaration.Kind := ASlot.Kind;
  mDeclaration.FileName := ASlot.Source.FileName;
  mDeclaration.Position := ASlot.NamePos;
  mDeclaration.LineText := ASlot.Source.LineOf(ASlot.NamePos);
  mDeclaration.Via := AVia;
  mDeclaration.Follows := AFollows;
  if AFollows <> '' then
  begin
    mDeclaration.Checked := FPlan.Declarations[FKeys[AFollows]].Checked;
  end
  else
  begin
    mDeclaration.Checked := not Excluded(ASlot.Key);
  end;
  FKeys.Add(ASlot.Key, Length(FPlan.Declarations));
  FPlan.Declarations := FPlan.Declarations + [mDeclaration];
  if mDeclaration.Checked then
  begin
    FSlots.Add(ASlot);
  end;
end;

function TTypeMigration.HeaderSlot(const ASlot: TTypeSlot; const APlace: TChangeTypePlace;
  out AHeaderSlot: TTypeSlot): Boolean;
var
  mSource: TTypeSource;
  mHeader, mNode: TSyntaxNode;
  mNameIndex: Integer;
begin
  Result := False;
  mSource := Source(APlace.FileName);
  if mSource = nil then
  begin
    Exit;
  end;
  mHeader := DeclarationAt(mSource.Tree, mSource.Lines.OffsetAt(APlace.Position));
  if (mHeader = nil) or not (mHeader.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.RoutineDecl]) then
  begin
    Exit;
  end;
  if ASlot.Kind = TChangeTypeSlotKind.FunctionResult then
  begin
    Exit(ResultSlot(mSource, mHeader, AHeaderSlot));
  end;
  mNode := ParameterAtIndex(mHeader, ASlot.ParamIndex, mNameIndex);
  Result := (mNode <> nil) and NamedSlot(mSource, mNode, mNameIndex, AHeaderSlot) and (AHeaderSlot.TypeNode <> nil);
end;

procedure TTypeMigration.AddHeaders(const ASlot: TTypeSlot; const AVia: TChangeTypePlace);
var
  mPlace: TChangeTypePlace;
  mSlot: TTypeSlot;
begin
  if not ASlot.IsRoutinePart or not Assigned(FContext.Headers) then
  begin
    Exit;
  end;
  for mPlace in FContext.Headers(ASlot.Source.FileName, ASlot.RoutinePos) do
  begin
    if HeaderSlot(ASlot, mPlace, mSlot) then
    begin
      AddSlot(mSlot, AVia, ASlot.Key);
    end;
  end;
end;

procedure TTypeMigration.FollowSymbol(const ALink: TChangeTypeLink);
var
  mSource: TTypeSource;
  mSlot: TTypeSlot;
begin
  mSource := Source(ALink.FileName);
  if (mSource = nil) or not SlotAt(mSource, ALink.Position, True, mSlot) or FKeys.ContainsKey(mSlot.Key) then
  begin
    Exit;
  end;
  if mSlot.TypeNode = nil then
  begin
    AddIssue(ALink.Place, cTexts[TChangeTypeText.InferredType].Fmt([mSlot.Name]));
  end
  else if (ALink.Via <> '') and (TChangeType.Normalized(ALink.Via) = FOldKey) then
  begin
    AddIssue(ALink.Place, cTexts[TChangeTypeText.Cast].Fmt([ALink.Via]));
  end
  else if TChangeType.Normalized(mSlot.TypeText) <> FOldKey then
  begin
    AddIssue(ALink.Place, cTexts[TChangeTypeText.OtherType].Fmt([mSlot.Name, mSlot.TypeText]));
  end
  else if Length(FPlan.Declarations) >= TChangeType.cMaxDeclarations then
  begin
    AddIssue(ALink.Place, cTexts[TChangeTypeText.TooMany].Fmt([TChangeType.cMaxDeclarations]));
  end
  else if AddSlot(mSlot, ALink.Place, '') and FPlan.Declarations[FKeys[mSlot.Key]].Checked then
  begin
    AddHeaders(mSlot, ALink.Place);
  end;
end;

procedure TTypeMigration.Follow(const ALink: TChangeTypeLink);
begin
  case ALink.Kind of
    TChangeTypeLinkKind.Symbol:
      FollowSymbol(ALink);
    TChangeTypeLinkKind.Outside:
      AddIssue(ALink.Place, cTexts[TChangeTypeText.Outside].Fmt([ALink.Name]));
    TChangeTypeLinkKind.Unsafe:
      AddIssue(ALink.Place, cTexts[TChangeTypeText.Unsafe].Fmt([ALink.Reason]));
    TChangeTypeLinkKind.Leaves:
      if ALink.Via <> '' then
      begin
        AddIssue(ALink.Place, cTexts[TChangeTypeText.LeavesVia].Fmt([ALink.Via]));
      end
      else
      begin
        AddIssue(ALink.Place, cTexts[TChangeTypeText.Leaves].Text);
      end;
  end;
end;

procedure TTypeMigration.Spread;
var
  mIndex: Integer;
  mLink: TChangeTypeLink;
begin
  mIndex := 0;
  while mIndex < FSlots.Count do
  begin
    for mLink in FContext.Flow(FSlots[mIndex].Source.FileName, FSlots[mIndex].NamePos) do
    begin
      Follow(mLink);
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Neuer Text der Deklaration ASlots[0].Node ab dem ersten Namen bis zum Ende des Typs: geänderte und
/// übrige Namen in eigenen Teilen.</summary>
function SplitText(const ASlots: TArray<TTypeSlot>; const ANewType: string; const AChanged: TArray<Boolean>;
  const APrefix: string): string;
var
  mIndex: Integer;
  mPart: string;
begin
  Result := '';
  mPart := '';
  for mIndex := 0 to High(AChanged) do
  begin
    if mPart <> '' then
    begin
      mPart := mPart + ', ';
    end;
    mPart := mPart + ASlots[0].Names[mIndex];
    if (mIndex = High(AChanged)) or (AChanged[mIndex + 1] <> AChanged[mIndex]) then
    begin
      if Result <> '' then
      begin
        Result := Result + '; ' + APrefix;
      end;
      Result := Result + mPart + ': ' + IfThen(AChanged[mIndex], ANewType, ASlots[0].TypeText);
      mPart := '';
    end;
  end;
end;

procedure TTypeMigration.EditNode(const ASlots: TArray<TTypeSlot>);
var
  mSlot: TTypeSlot;
  mChanged: TArray<Boolean>;
  mTokens: TArray<Integer>;
  mSource: TTypeSource;
  mFirst: Integer;
begin
  mSource := ASlots[0].Source;
  if Length(ASlots) = Length(ASlots[0].Names) then
  begin
    mSource.Replace(ASlots[0].TypeNode.StartOffset, ASlots[0].TypeNode.EndOffset, FRequest.NewType);
    Exit;
  end;
  SetLength(mChanged, Length(ASlots[0].Names));
  for mSlot in ASlots do
  begin
    mChanged[mSlot.NameIndex] := True;
  end;
  mTokens := NameTokens(mSource, ASlots[0].Node, ASlots[0].Names);
  mFirst := mSource.Tree.Tokens[mTokens[0]].Offset;
  mSource.Replace(mFirst, ASlots[0].TypeNode.EndOffset, SplitText(ASlots, FRequest.NewType, mChanged,
    mSource.Slice(ASlots[0].Node.StartOffset, mFirst)));
end;

function TTypeMigration.UnitsOfType: TArray<string>;
var
  mName, mUnit: string;
begin
  Result := nil;
  for mName in FRequest.NewType.Split(['<', '>', ',', ' ', '[', ']'], TStringSplitOptions.ExcludeEmpty) do
  begin
    for mUnit in FContext.UnitsOf(mName) do
    begin
      if IndexText(mUnit, Result) < 0 then
      begin
        Result := Result + [mUnit];
      end;
    end;
  end;
end;

procedure TTypeMigration.AddUses(ASource: TTypeSource);
var
  mUnit: string;
  mUsed: TArray<string>;
  mEdit: TTextEdit;
begin
  if not Assigned(FContext.UnitsOf) or (ASource.FirstEdit < 0) then
  begin
    Exit;
  end;
  mUsed := TPascalUses.UsedUnits(ASource.Tree.Tokens);
  for mUnit in UnitsOfType do
  begin
    if SameText(mUnit, TPascalUses.OwnName(ASource.Tree.Tokens)) or
      TPascalUses.IsUsed(mUsed, mUnit, FContext.Namespaces) then
    begin
      Continue;
    end;
    if TPascalUsesEdits.AddUnit(ASource.Tree.Tokens, ASource.FirstEdit, mUnit, TTextLines.LineBreakOf(ASource.Text),
      mEdit) then
    begin
      ASource.Edits := ASource.Edits + [mEdit];
      mUsed := mUsed + [mUnit];
    end
    else
    begin
      FPlan.Warnings := FPlan.Warnings + [cTexts[TChangeTypeText.UsesMissing].Fmt([mUnit,
        ExtractFileName(ASource.FileName)])];
    end;
  end;
end;

procedure TTypeMigration.ApplyChecks(const AChange: TChangeTypeFileChange);
var
  mFinding: TChangeTypeFinding;
  mIndex: Integer;
  mFound: Boolean;
  mLines: TLineTable;
  mPosition: TTextPosition;
begin
  if not Assigned(FContext.Check) then
  begin
    Exit;
  end;
  mLines := TLineTable.Build(AChange.NewText);
  for mFinding in FContext.Check(AChange.FileName, AChange.OldText, AChange.NewText) do
  begin
    mFound := False;
    for mIndex := 0 to High(FPlan.Issues) do
    begin
      if TPathKeys.Same(FPlan.Issues[mIndex].Place.FileName, AChange.FileName) and
        (FPlan.Issues[mIndex].Place.Position.Line = mFinding.Line) then
      begin
        FPlan.Issues[mIndex].Rule := mFinding.Rule;
        mFound := True;
      end;
    end;
    if not mFound then
    begin
      mPosition := TTextPosition.Create(mFinding.Line, 0);
      AddIssue(TChangeTypePlace.Create(AChange.FileName, mPosition, Trim(Copy(AChange.NewText,
        mLines.LineStart(mFinding.Line) + 1, mLines.LineContentEnd(mFinding.Line) - mLines.LineStart(mFinding.Line)))),
        cTexts[TChangeTypeText.AfterChange].Fmt([mFinding.Message]));
      FPlan.Issues[High(FPlan.Issues)].Rule := mFinding.Rule;
    end;
  end;
end;

procedure TTypeMigration.BuildEdits;
var
  mGroups: TDictionary<TSyntaxNode, TArray<TTypeSlot>>;
  mSlot: TTypeSlot;
  mSlots: TArray<TTypeSlot>;
  mSource: TTypeSource;
  mChange: TChangeTypeFileChange;
begin
  mGroups := TDictionary<TSyntaxNode, TArray<TTypeSlot>>.Create;
  try
    for mSlot in FSlots do
    begin
      if not mGroups.TryGetValue(mSlot.Node, mSlots) then
      begin
        mSlots := nil;
      end;
      mGroups.AddOrSetValue(mSlot.Node, mSlots + [mSlot]);
    end;
    for mSlots in mGroups.Values do
    begin
      EditNode(mSlots);
    end;
  finally
    mGroups.Free;
  end;
  for mSource in FSources.Values do
  begin
    if mSource.Edits = nil then
    begin
      Continue;
    end;
    AddUses(mSource);
    mChange.FileName := mSource.FileName;
    mChange.OldText := mSource.Text;
    mChange.NewText := TTextChanges.Apply(mSource.Text, mSource.Edits);
    FPlan.Files := FPlan.Files + [mChange];
    ApplyChecks(mChange);
  end;
end;

/// <summary>Ist ANewType ein Typ? Probe als Typdeklaration ohne Syntaxfehler.</summary>
function IsTypeText(const ANewType: string): Boolean;
var
  mTree: TSyntaxTree;
begin
  if (Pos(';', ANewType) > 0) or (Pos('=', ANewType) > 0) then
  begin
    Exit(False);
  end;
  mTree := TSyntaxTreeCache.Parse('unit P;' + sLineBreak + 'interface' + sLineBreak + 'type' + sLineBreak +
    '  T = ' + ANewType + ';' + sLineBreak + 'implementation' + sLineBreak + 'end.');
  try
    Result := mTree.Diagnostics = nil;
  finally
    mTree.Free;
  end;
end;

function TTypeMigration.NewTypeIssue: string;
begin
  Result := '';
  if FPlan.NewType = '' then
  begin
    Exit;
  end;
  if TChangeType.Normalized(FPlan.NewType) = FOldKey then
  begin
    Result := cTexts[TChangeTypeText.SameType].Text;
  end
  else if not IsTypeText(FPlan.NewType) then
  begin
    Result := cTexts[TChangeTypeText.BadType].Fmt([FPlan.NewType]);
  end;
end;

function TTypeMigration.Run(out AReason: string): Boolean;
var
  mSource: TTypeSource;
  mSlot: TTypeSlot;
  mExcluded: TArray<string>;
begin
  AReason := '';
  mSource := Source(FRequest.FileName);
  if mSource = nil then
  begin
    AReason := cTexts[TChangeTypeText.Unreadable].Fmt([ExtractFileName(FRequest.FileName)]);
    Exit(False);
  end;
  if not SlotAt(mSource, FRequest.Position, False, mSlot) or (mSlot.TypeNode = nil) then
  begin
    AReason := cTexts[TChangeTypeText.NoDeclaration].Text;
    Exit(False);
  end;
  if mSlot.TypeNode.Kind <> TSyntaxKind.TypeReference then
  begin
    AReason := cTexts[TChangeTypeText.UnnamedType].Fmt([mSlot.TypeText]);
    Exit(False);
  end;
  FPlan.Name := mSlot.Name;
  FPlan.Kind := mSlot.Kind;
  FPlan.OldType := mSlot.TypeText;
  FPlan.NewType := Trim(FRequest.NewType);
  FRequest.NewType := FPlan.NewType;
  FOldKey := TChangeType.Normalized(FPlan.OldType);
  AReason := NewTypeIssue;
  if AReason <> '' then
  begin
    Exit(False);
  end;
  mExcluded := FRequest.Excluded;
  FRequest.Excluded := nil;
  AddSlot(mSlot, Default(TChangeTypePlace), '');
  FRequest.Excluded := mExcluded;
  AddHeaders(mSlot, Default(TChangeTypePlace));
  Spread;
  if FPlan.NewType <> '' then
  begin
    BuildEdits;
  end;
  Result := True;
end;

{ TChangeType }

class function TChangeType.Offer(ATree: TSyntaxTree; const AText: string; const APosition: TTextPosition;
  out AName, AType: string): Boolean;
var
  mSource: TTypeSource;
  mSlot: TTypeSlot;
begin
  AName := '';
  AType := '';
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit(False);
  end;
  mSource := TTypeSource.Create('', AText, ATree);
  try
    Result := SlotAt(mSource, APosition, False, mSlot) and (mSlot.TypeNode <> nil) and
      (mSlot.TypeNode.Kind = TSyntaxKind.TypeReference);
    if Result then
    begin
      AName := mSlot.Name;
      AType := mSlot.TypeText;
    end;
  finally
    mSource.Free;
  end;
end;

class function TChangeType.Plan(const ARequest: TChangeTypeRequest; const AContext: TChangeTypeContext;
  out APlan: TChangeTypePlan; out AReason: string): Boolean;
var
  mMigration: TTypeMigration;
begin
  mMigration := TTypeMigration.Create(ARequest, AContext);
  try
    Result := mMigration.Run(AReason);
    APlan := mMigration.Plan;
  finally
    mMigration.Free;
  end;
end;

class function TChangeType.Normalized(const AType: string): string;
begin
  Result := LowerCase(AType.Replace(' ', '').Replace(#9, '').Replace(#13, '').Replace(#10, ''));
  if StartsText('system.', Result) then
  begin
    Result := Copy(Result, Length('system.') + 1, MaxInt);
  end;
end;

class function TChangeType.KindName(AKind: TChangeTypeSlotKind): string;
begin
  Result := cKindNames[AKind];
end;

initialization
  TAtlasTextTables.Add('Editing.ChangeType', cTexts);

end.
