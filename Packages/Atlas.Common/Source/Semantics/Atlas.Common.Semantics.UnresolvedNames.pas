/// <summary>Bezeichner, die sich nicht auflösen lassen, vorsichtig bestimmt.</summary>
/// <remarks>
/// Bezeichner, die sich nicht auflösen lassen (#178), für das MCP-Werkzeug
/// check_code und die Prüfregeln zu unbekannten Namen. Bewusst vorsichtig, weil die Namensauflösung nur die
/// Grundstufe kennt:
/// - geprüft wird der erste Name einer Kette (A in A.B.C) in Anweisungen,
///   nicht in Deklarationen; ein weiterer Name (B) nur, wenn der Typ davor
///   sicher und vollständig bekannt ist (Klasse, object, Record, Interface
///   oder Aufzählung aus dem Index, nicht generisch, Vorfahren bekannt) und
///   er ihn auch unsichtbar nicht hat (#2309, wie E2003);
/// - with-Blöcke und asm werden übersprungen; in anonymen Methoden zählt
///   nur der Rumpf (Kopf, Parameter und lokale Deklarationen nicht, #2309);
/// - Compiler-Intrinsics (Length, Inc, Exit, …) gelten als bekannt;
/// - ohne Unit System im Index wird gar nichts gemeldet, weil dann jeder
///   RTL-Name fehlen würde.
/// Alte object-Syntax (#1382): In New(P, Init) und Dispose(P, Done) ist das
/// zweite Argument ein Konstruktor bzw. Destruktor des object-Typs hinter P,
/// kein eigener Bezeichner. Fehlt er in diesem Typ (samt bekannten Vorfahren),
/// lautet der Befund wie E2601 bzw. E2602; Fail außerhalb eines Konstruktors
/// wie E2078. Ist der Typ hinter P kein object-Typ oder unbekannt, bleibt der
/// Name still (E2467 und E2019 gehören zu anderen Regeln).</remarks>
unit Atlas.Common.Semantics.UnresolvedNames;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  TUnresolvedName = record
    Name: string;
    Range: TTextRange;
    /// <summary>Gemeinter Name, z. B. TState.Error für einen Wert unter {$SCOPEDENUMS ON} (#849); sonst ''.
    /// </summary>
    Suggestion: string;
    /// <summary>'' für einen nicht deklarierten Namen (E2003); E2601 bzw. E2602 für einen fehlenden Konstruktor
    /// bzw. Destruktor in New/Dispose, E2078 für Fail außerhalb eines Konstruktors (#1382), E2003 für ein
    /// Mitglied A.B, das der sicher bekannte Typ von A nicht hat (#2309).</summary>
    Code: string;
    /// <summary>Bei E2601 und E2602 der object-Typ hinter dem Zeiger, bei E2003 der Typ des Empfängers.</summary>
    Owner: string;
  end;

  TUnresolvedNames = class
  public const
    cMaxNames = 100;
  public
    /// <summary>True, wenn der Index die Unit System kennt und die Prüfung damit aussagekräftig ist.</summary>
    class function Available(const AIndex: ISymbolIndex): Boolean; static;
    /// <summary>Kennt der Index (oder AEnsureUnit) alle Units aus AUnits, auch über ANamespaces? Sonst kann ein
    /// Name aus einer unbekannten Unit stammen, und die Prüfung schweigt.</summary>
    class function UsesKnown(const AIndex: ISymbolIndex; const AUnits, ANamespaces: TArray<string>;
      const AEnsureUnit: TEnsureUnitFunc): Boolean; static;
    /// <summary>Nicht auflösbare Namen in ATree, höchstens cMaxNames.</summary>
    class function Find(AResolver: TNameResolver; ATree: TSyntaxTree;
      const AFileName: string): TArray<TUnresolvedName>; static;
    /// <summary>Vom Compiler eingebaute Routinen und Konstanten ohne Deklaration in System.pas.</summary>
    class function IsIntrinsic(const AName: string): Boolean; static;
    /// <summary>Meldung zu einem Eintrag mit Code (E2003, E2601, E2602, E2078); '' ohne Code.</summary>
    class function Describe(const AName: TUnresolvedName): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.SystemIntrinsics,
  Atlas.Common.Localization.Texts,
  System.Generics.Collections;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TUnresolvedNamesText = (IsNotAConstructorOf, IsNotADestructorOf, FailIsOnlyAllowedIn, IsNotAMemberOf);

const
  cTexts: array[TUnresolvedNamesText] of TAtlasText = (
    (De: '"%s" ist kein Konstruktor von %s; New braucht einen Konstruktor des object-Typs (wie E2601).';
     En: '"%s" is not a constructor of %s; New needs a constructor of the object type (like E2601).'),
    (De: '"%s" ist kein Destruktor von %s; Dispose braucht einen Destruktor des object-Typs (wie E2602).';
     En: '"%s" is not a destructor of %s; Dispose needs a destructor of the object type (like E2602).'),
    (De: 'Fail ist nur im Konstruktor eines object-Typs erlaubt (wie E2078).';
     En: 'Fail is only allowed in the constructor of an object type (like E2078).'),
    (De: '"%s" ist kein Mitglied von %s (wie E2003).'; En: '"%s" is not a member of %s (like E2003).'));

const
  // Sonderfälle zusätzlich zu TSystemIntrinsics (dort die Bezeichner von System ohne Quelltext, #880).
  cIntrinsics: array[0..63] of string = (
    'Abs', 'Addr', 'Assert', 'Assigned', 'AtomicCmpExchange', 'AtomicDecrement', 'AtomicExchange',
    'AtomicIncrement', 'Break', 'Chr', 'Concat', 'Continue', 'Copy', 'Dec', 'Default',
    'Delete', 'Dispose', 'Exclude', 'Exit', 'False', 'FillChar', 'Finalize', 'GetTypeKind', 'Halt', 'HasWeakRef',
    'Hi', 'High', 'Inc', 'Include', 'Initialize', 'Insert', 'IsConstValue', 'IsManagedType', 'Length', 'Lo', 'Low',
    'Move', 'NameOf', 'New', 'nil', 'Odd', 'Ord', 'Pred', 'Ptr', 'Read', 'ReadLn', 'Result', 'Round', 'Self',
    'SetLength',
    'SetString', 'SizeOf', 'Slice', 'Str', 'Succ', 'Swap', 'True', 'Trunc', 'TypeInfo', 'Write', 'WriteLn',
    // Konstanten aus System.pas, die im Index fehlen können (Ursache nicht geprüft, #647).
    'MaxInt', 'MaxLongint',
    // Aus SysInit, das der Compiler immer einbindet.
    'HInstance');

{ TUnresolvedNames }

class function TUnresolvedNames.Available(const AIndex: ISymbolIndex): Boolean;
var
  mSystemUnit: TUnitIndex;
begin
  Result := (AIndex <> nil) and AIndex.FindUnit('System', mSystemUnit);
end;

class function TUnresolvedNames.UsesKnown(const AIndex: ISymbolIndex; const AUnits, ANamespaces: TArray<string>;
  const AEnsureUnit: TEnsureUnitFunc): Boolean;
var
  mName, mNamespace: string;
  mFound: TUnitIndex;
  mKnown: Boolean;
begin
  for mName in AUnits do
  begin
    mKnown := AIndex.FindUnit(mName, mFound);
    for mNamespace in ANamespaces do
    begin
      if not mKnown then
      begin
        mKnown := AIndex.FindUnit(mNamespace + '.' + mName, mFound);
      end;
    end;
    if not mKnown and Assigned(AEnsureUnit) then
    begin
      mKnown := AEnsureUnit(mName);
    end;
    if not mKnown then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Name hinter "^" in der Signatur eines Zeigertyps (PAltObjekt = ^TAltObjekt); False ohne gültigen Namen.
/// </summary>
function PointerTarget(const ASignature: string; out ATarget: string): Boolean;
begin
  ATarget := '';
  if Pos('^', ASignature) > 0 then
  begin
    ATarget := Trim(Copy(ASignature, Pos('^', ASignature) + 1, MaxInt));
  end;
  if EndsStr(';', ATarget) then
  begin
    ATarget := Trim(Copy(ATarget, 1, Length(ATarget) - 1));
  end;
  Result := (ATarget <> '') and IsValidIdent(ATarget, True);
end;

/// <summary>Object-Typ hinter dem Zeiger APointer (Variable oder Zeigertyp wie PAltObjekt = ^TAltObjekt).
/// </summary>
function ObjectTarget(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string; APointer: TSyntaxNode;
  out AType: TResolvedSymbol): Boolean;
var
  mPointer: TResolvedSymbol;
  mTarget: string;
begin
  AType := Default(TResolvedSymbol);
  if APointer.Kind <> TSyntaxKind.Identifier then
  begin
    Exit(False);
  end;
  mPointer := AResolver.ResolveType(ATree, AFileName, APointer.StartPos);
  if not mPointer.Found then
  begin
    Exit(False);
  end;
  if mPointer.SymbolKind = TIndexSymbolKind.ObjectType then
  begin
    AType := mPointer;
    Exit(True);
  end;
  if not PointerTarget(mPointer.Signature, mTarget) then
  begin
    Exit(False);
  end;
  AType := AResolver.ResolveChain(ATree, AFileName, mTarget.Split(['.']), APointer.StartOffset);
  Result := AType.Found and (AType.SymbolKind = TIndexSymbolKind.ObjectType);
end;

/// <summary>Liegt ANode im Rumpf eines Konstruktors (nächste umgebende Routine)?</summary>
function InConstructor(ATree: TSyntaxTree; ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
  mToken: TPascalToken;
begin
  mNode := ANode.Parent;
  while (mNode <> nil) and (mNode.Kind <> TSyntaxKind.RoutineDecl) do
  begin
    mNode := mNode.Parent;
  end;
  if mNode = nil then
  begin
    Exit(False);
  end;
  for mToken in ATree.Tokens do
  begin
    if mToken.Offset >= mNode.StartOffset then
    begin
      if mToken.IsKeyword('constructor') then
      begin
        Exit(True);
      end;
      if not mToken.IsKeyword('class') and not (mToken.Kind in [TPascalTokenKind.Comment,
        TPascalTokenKind.Directive]) then
      begin
        Exit(False);
      end;
    end;
  end;
  Result := False;
end;

class function TUnresolvedNames.IsIntrinsic(const AName: string): Boolean;
var
  mName: string;
begin
  // Dieselbe Liste wie Hover und Namensauflösung: Sqr, Pi, Int … fehlten hier und galten als nicht deklariert.
  if TSystemIntrinsics.IsKnown(AName) then
  begin
    Exit(True);
  end;
  for mName in cIntrinsics do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

type
  /// <summary>Eintrag in TUnresolvedNames.Find: Knoten und ob er in Anweisungen liegt.</summary>
  TUnresolvedEntry = record
    Node: TSyntaxNode;
    InStatements: Boolean;
  end;

function UnresolvedEntry(ANode: TSyntaxNode; AInStatements: Boolean): TUnresolvedEntry;
begin
  Result.Node := ANode;
  Result.InStatements := AInStatements;
end;

type
  /// <summary>Ein Lauf von TUnresolvedNames.Find über einen Baum: Eingaben, gemerkte Namen und die gefundenen
  /// Einträge.</summary>
  TUnresolvedNamesScan = class
  private
    /// <summary>Löst die Namen auf; gehört dem Aufrufer.</summary>
    FResolver: TNameResolver;
    /// <summary>Geprüfter Baum; gehört dem Aufrufer.</summary>
    FTree: TSyntaxTree;
    /// <summary>Name der Datei zum Baum.</summary>
    FFileName: string;
    /// <summary>Gemerkte lokale Namen in Großschreibung. Nachschlagen statt Liste: bei vielen Inline-Variablen sonst
    /// ein Lauf je Bezeichner.</summary>
    FDeclared: TDictionary<string, Boolean>;
    /// <summary>Konstruktor- und Destruktornamen in New/Dispose (#1382): keine eigenen Bezeichner.</summary>
    FMembers: TDictionary<TSyntaxNode, Boolean>;
    /// <summary>Gefundene Einträge in der Reihenfolge des Texts.</summary>
    FFound: TArray<TUnresolvedName>;
    /// <summary>Steht AName unter den gemerkten Ausnahme- und Inline-Variablen und Sprungmarken?</summary>
    function IsDeclared(const AName: string): Boolean;
    /// <summary>Merkt Namen, die die Grundstufe nicht sicher als lokal kennt: Ausnahmevariablen, Inline-Variablen und
    /// Sprungmarken.</summary>
    procedure CollectDeclared(ARoot: TSyntaxNode);
    /// <summary>Aufruf New(P, Init) bzw. Dispose(P, Done) der Routine aus System: Init bzw. Done in AMember.</summary>
    function AllocationMember(ACall: TSyntaxNode; out AMember: TSyntaxNode): Boolean;
    /// <summary>Der object-Typ hinter APointer ist vollständig bekannt und hat kein Element AName.</summary>
    function MemberMissing(APointer: TSyntaxNode; const AName: string; out AType: TResolvedSymbol): Boolean;
    /// <summary>New(P, Init) bzw. Dispose(P, Done) mit der Routine aus System (#1382): Den Namen des Konstruktors bzw.
    /// Destruktors merken; fehlt er im object-Typ hinter P, Eintrag mit E2601 bzw. E2602.</summary>
    procedure CheckAllocation(ACall: TSyntaxNode);
    /// <summary>Fail aus System außerhalb eines Konstruktors (#1382, wie E2078).</summary>
    procedure CheckFail(ANode: TSyntaxNode);
    /// <summary>Kann der Bezeichner ANode ein fehlender Name sein? Typumwandlungen und Typhelfer (Integer(X),
    /// string.Join) sowie der Anfang eines Unit-Namens (Winapi in Winapi.Windows.TextOut) nicht (#647).</summary>
    function IsCandidate(ANode: TSyntaxNode): Boolean;
    /// <summary>Eintrag für den Bezeichner ANode, wenn er sich nicht auflösen lässt.</summary>
    procedure CheckIdentifier(ANode: TSyntaxNode);
    /// <summary>Ist der Typ des Empfängers ANode sicher bekannt und vollständig: Klasse, object, Record, Interface oder
    /// Aufzählung aus dem Index, nicht generisch, ohne Bedingung, Vorfahrenkette ohne unbekannten Typ? Zeiger,
    /// Klassenreferenzen (class of), eingebaute Typen (Helfer der RTL) und Units bleiben außen vor.</summary>
    function CheckableReceiver(ANode: TSyntaxNode; out AType: TResolvedSymbol): Boolean;
    /// <summary>Mitglied A.B (#2309), das es im sicher bekannten Typ von A samt Vorfahren und Helfern nicht gibt, auch
    /// nicht unsichtbar (das meldet inaccessible-member): wie E2003 (IOTAProcessModule.FileName, TAufzaehlung.None,
    /// Feld.Handle eines eigenen Typs ohne Handle).</summary>
    procedure CheckMember(ANode: TSyntaxNode);
    /// <summary>Anweisungen stehen in Blöcken von Routinen und in initialization/finalization.</summary>
    function InStatementsAt(ANode: TSyntaxNode; AInStatements: Boolean): Boolean;
    /// <summary>Prüfungen eines Knotens in den Anweisungen.</summary>
    procedure CheckNode(ANode: TSyntaxNode);
    /// <summary>Prüft die Anweisungen ab ARoot, bis MaxNames Einträge gefunden sind.</summary>
    procedure Visit(ARoot: TSyntaxNode);
  public
    /// <summary>Übernimmt die Eingaben und legt die Hilfsobjekte an.</summary>
    constructor Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string);
    /// <summary>Gibt die eigenen Hilfsobjekte frei.</summary>
    destructor Destroy; override;
    /// <summary>Prüft den ganzen Baum und liefert die Einträge.</summary>
    function Run: TArray<TUnresolvedName>;
  end;

{ TUnresolvedNamesScan }

constructor TUnresolvedNamesScan.Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string);
begin
  inherited Create;
  FResolver := AResolver;
  FTree := ATree;
  FFileName := AFileName;
  FDeclared := TDictionary<string, Boolean>.Create;
  FMembers := TDictionary<TSyntaxNode, Boolean>.Create;
end;

destructor TUnresolvedNamesScan.Destroy;
begin
  FMembers.Free;
  FDeclared.Free;
  inherited;
end;

function TUnresolvedNamesScan.IsDeclared(const AName: string): Boolean;
begin
  Result := FDeclared.ContainsKey(UpperCase(AName));
end;

procedure TUnresolvedNamesScan.CollectDeclared(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ mit eigenem Stapel.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind in [TSyntaxKind.ExceptionHandler, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst,
        TSyntaxKind.LabeledStatement, TSyntaxKind.GotoStatement]) and (mNode.Name <> '') then
      begin
        FDeclared.AddOrSetValue(UpperCase(mNode.Name), True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TUnresolvedNamesScan.AllocationMember(ACall: TSyntaxNode; out AMember: TSyntaxNode): Boolean;
begin
  AMember := nil;
  if (ACall.ChildCount < 3) or (ACall[0].Kind <> TSyntaxKind.Identifier) or
    not MatchText(ACall[0].Name, ['New', 'Dispose']) or IsDeclared(ACall[0].Name) or
    FResolver.ResolveChain(FTree, FFileName, [ACall[0].Name], ACall[0].StartOffset).Found then
  begin
    Exit(False);
  end;
  AMember := ACall[2];
  if (AMember.Kind = TSyntaxKind.Call) and (AMember.ChildCount > 0) then
  begin
    AMember := AMember[0];
  end;
  Result := (AMember.Kind = TSyntaxKind.Identifier) and (AMember.Name <> '');
end;

function TUnresolvedNamesScan.MemberMissing(APointer: TSyntaxNode; const AName: string;
  out AType: TResolvedSymbol): Boolean;
var
  mFound: TResolvedSymbol;
  mComplete: Boolean;
begin
  Result := False;
  if ObjectTarget(FResolver, FTree, FFileName, APointer, AType) then
  begin
    FResolver.Queries.AncestorNames(AType, mComplete);
    Result := mComplete and not FResolver.FindMember(AType, AName, mFound);
  end;
end;

procedure TUnresolvedNamesScan.CheckAllocation(ACall: TSyntaxNode);
var
  mMember: TSyntaxNode;
  mType: TResolvedSymbol;
  mItem: TUnresolvedName;
begin
  if not AllocationMember(ACall, mMember) then
  begin
    Exit;
  end;
  FMembers.AddOrSetValue(mMember, True);
  if not MemberMissing(ACall[1], mMember.Name, mType) then
  begin
    Exit;
  end;
  mItem := Default(TUnresolvedName);
  mItem.Name := mMember.Name;
  mItem.Range := TTextRange.Create(mMember.StartPos, mMember.EndPos);
  mItem.Owner := mType.Name;
  if SameText(ACall[0].Name, 'Dispose') then
  begin
    mItem.Code := 'E2602';
  end
  else
  begin
    mItem.Code := 'E2601';
  end;
  FFound := FFound + [mItem];
end;

procedure TUnresolvedNamesScan.CheckFail(ANode: TSyntaxNode);
var
  mItem: TUnresolvedName;
begin
  if not SameText(ANode.Name, 'Fail') or IsDeclared(ANode.Name) or InConstructor(FTree, ANode) or
    FResolver.ResolveChain(FTree, FFileName, [ANode.Name], ANode.StartOffset).Found then
  begin
    Exit;
  end;
  mItem := Default(TUnresolvedName);
  mItem.Name := ANode.Name;
  mItem.Range := TTextRange.Create(ANode.StartPos, ANode.EndPos);
  mItem.Code := 'E2078';
  FFound := FFound + [mItem];
end;

function TUnresolvedNamesScan.IsCandidate(ANode: TSyntaxNode): Boolean;
begin
  Result := not TUnresolvedNames.IsIntrinsic(ANode.Name) and not IsDeclared(ANode.Name) and
    not TResolverText.IsBuiltinTypeName(ANode.Name) and not FMembers.ContainsKey(ANode);
end;

procedure TUnresolvedNamesScan.CheckIdentifier(ANode: TSyntaxNode);
var
  mResolved: TResolvedSymbol;
  mItem: TUnresolvedName;
begin
  if not IsCandidate(ANode) then
  begin
    Exit;
  end;
  // IsUnitPrefix erst danach: ResolveChain legt die Unit und den Abschnitt fest.
  mResolved := FResolver.ResolveChain(FTree, FFileName, [ANode.Name], ANode.StartOffset);
  if not mResolved.Found and not FResolver.IsUnitPrefix(ANode.Name) and not FResolver.HasUnknownAncestor then
  begin
    mItem := Default(TUnresolvedName);
    mItem.Name := ANode.Name;
    mItem.Range := TTextRange.Create(ANode.StartPos, ANode.EndPos);
    FResolver.Queries.ScopedEnumValue(FTree, FFileName, ANode.Name, ANode.StartOffset, mItem.Suggestion);
    FFound := FFound + [mItem];
  end;
end;

function TUnresolvedNamesScan.CheckableReceiver(ANode: TSyntaxNode; out AType: TResolvedSymbol): Boolean;
const
  cKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType];
var
  mReceiver: TResolvedSymbol;
  mTypeFound, mComplete: Boolean;
begin
  Result := (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    FResolver.NodeType(FTree, FFileName, ANode, mReceiver, AType, mTypeFound) and mTypeFound;
  Result := Result and (mReceiver.Kind <> TResolvedKind.UnitName) and not AType.Builtin and
    not AType.IsTypeParameter and (AType.TypeParams = '') and (AType.TypeArgs = '') and (AType.Condition = '') and
    (AType.SymbolKind in cKinds) and not ContainsText(AType.Signature, 'class of');
  if Result and (AType.SymbolKind <> TIndexSymbolKind.EnumType) then
  begin
    FResolver.Queries.AncestorNames(AType, mComplete);
    Result := mComplete and not FResolver.HasUnknownAncestor;
  end;
end;

procedure TUnresolvedNamesScan.CheckMember(ANode: TSyntaxNode);
var
  mSymbol, mType, mReceiverType, mFound: TResolvedSymbol;
  mTypeFound: Boolean;
  mItem: TUnresolvedName;
begin
  if (ANode.ChildCount <> 1) or (ANode.Name = '') or
    FResolver.NodeType(FTree, FFileName, ANode, mSymbol, mType, mTypeFound) or
    not CheckableReceiver(ANode[0], mReceiverType) then
  begin
    Exit;
  end;
  if FResolver.FindMember(mReceiverType, ANode.Name, mFound) or
    FResolver.DeclaredMember(mReceiverType, ANode.Name, mFound) then
  begin
    Exit;
  end;
  mItem := Default(TUnresolvedName);
  mItem.Name := ANode.Name;
  mItem.Range := TTextRange.Create(ANode.EndPos, ANode.EndPos);
  mItem.Range.StartPos.Character := ANode.EndPos.Character - Length(ANode.Name);
  mItem.Code := 'E2003';
  mItem.Owner := mReceiverType.Name;
  FFound := FFound + [mItem];
end;

function TUnresolvedNamesScan.InStatementsAt(ANode: TSyntaxNode; AInStatements: Boolean): Boolean;
begin
  Result := AInStatements;
  if ANode.Kind in [TSyntaxKind.Block, TSyntaxKind.InitializationSection, TSyntaxKind.FinalizationSection] then
  begin
    Result := True;
  end
  else if ANode.Kind in [TSyntaxKind.VarSection, TSyntaxKind.ConstSection, TSyntaxKind.TypeSection,
    TSyntaxKind.RoutineHeader, TSyntaxKind.Parameters, TSyntaxKind.GenericArgs, TSyntaxKind.AnonymousMethod] then
  begin
    Result := False;
  end;
end;

procedure TUnresolvedNamesScan.CheckNode(ANode: TSyntaxNode);
begin
  if ANode.Kind = TSyntaxKind.Call then
  begin
    CheckAllocation(ANode);
  end
  else if ANode.Kind = TSyntaxKind.MemberAccess then
  begin
    CheckMember(ANode);
  end
  else if (ANode.Kind = TSyntaxKind.Identifier) and (ANode.Name <> '') then
  begin
    CheckFail(ANode);
    CheckIdentifier(ANode);
  end;
end;

procedure TUnresolvedNamesScan.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TUnresolvedEntry>;
  mEntry: TUnresolvedEntry;
  mInStatements: Boolean;
  mIndex: Integer;
begin
  // Iterativ mit eigenem Stapel; die Kinder rückwärts darauf, damit Reihenfolge und Grenze
  // MaxNames dieselben bleiben wie in der früheren Rekursion.
  mPending := TStack<TUnresolvedEntry>.Create;
  try
    mPending.Push(UnresolvedEntry(ARoot, False));
    while (mPending.Count > 0) and (Length(FFound) < TUnresolvedNames.cMaxNames) do
    begin
      mEntry := mPending.Pop;
      if mEntry.Node.Kind in [TSyntaxKind.WithStatement, TSyntaxKind.AsmBlock, TSyntaxKind.Error] then
      begin
        Continue;
      end;
      mInStatements := InStatementsAt(mEntry.Node, mEntry.InStatements);
      if mInStatements then
      begin
        CheckNode(mEntry.Node);
      end;
      for mIndex := mEntry.Node.ChildCount - 1 downto 0 do
      begin
        mPending.Push(UnresolvedEntry(mEntry.Node[mIndex], mInStatements));
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TUnresolvedNamesScan.Run: TArray<TUnresolvedName>;
begin
  FFound := nil;
  CollectDeclared(FTree.Root);
  FResolver.PinTree(FTree, FFileName);
  try
    Visit(FTree.Root);
  finally
    FResolver.UnpinTree;
  end;
  Result := FFound;
end;

{ TUnresolvedNames }

class function TUnresolvedNames.Find(AResolver: TNameResolver; ATree: TSyntaxTree;
  const AFileName: string): TArray<TUnresolvedName>;
var
  mScan: TUnresolvedNamesScan;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TUnresolvedNamesScan.Create(AResolver, ATree, AFileName);
  try
    Result := mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TUnresolvedNames.Describe(const AName: TUnresolvedName): string;
begin
  if AName.Code = 'E2601' then
  begin
    Result := cTexts[TUnresolvedNamesText.IsNotAConstructorOf].Fmt([AName.Name, AName.Owner]);
  end
  else if AName.Code = 'E2602' then
  begin
    Result := cTexts[TUnresolvedNamesText.IsNotADestructorOf].Fmt([AName.Name, AName.Owner]);
  end
  else if AName.Code = 'E2078' then
  begin
    Result := cTexts[TUnresolvedNamesText.FailIsOnlyAllowedIn].Text;
  end
  else if AName.Code = 'E2003' then
  begin
    Result := cTexts[TUnresolvedNamesText.IsNotAMemberOf].Fmt([AName.Name, AName.Owner]);
  end
  else
  begin
    Result := '';
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.UnresolvedNames', cTexts);

end.
