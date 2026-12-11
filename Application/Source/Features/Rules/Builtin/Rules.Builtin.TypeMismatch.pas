unit Rules.Builtin.TypeMismatch;

// Inkompatible Typen schon beim Tippen (#1369, Gruppe „Compiler vorab“, Stufe
// T): Zuweisung, Argument, var-Parameter, Operator, Typumwandlung und
// prozedurale Typen. Die Typen kommen aus TExpressionTypes (#689) und der
// Namensauflösung über TTypedScope; gemeldet wird nur, wenn beide Seiten sicher
// bekannt sind, ihre Deklarationen immer mit der Stelle übersetzt werden und
// TTypeCompatibility die Kombination sicher ablehnt. Nicht strenger als dcc
// (#1328): Records (class operator Implicit), Variant, Zeiger, Teilbereiche,
// Generics, überladene Routinen und with-Blöcke bleiben still.
//   type-mismatch
//                     - Zuweisung und Standardwert eines Parameters mit
//                       unverträglichem Typ: Integer := 'abc', TObject = 0,
//                       array[0..2] of Integer := nil (wie E2010); eine
//                       Prozedur ohne Ergebnis als Wert (wie E2010).
//                     - Argument eines Wertparameters bzw. Index einer
//                       Array-Property mit unverträglichem Typ (wie E2010),
//                       var-Argument mit anderem Typ als der Parameter (wie
//                       E2033); nur bei genau einer Routine ohne Überladungen.
//                     - Operator, der für einen Operanden nicht definiert ist:
//                       string - Char, Double div 2, not 'a', X is Integer (wie
//                       E2015); string + Integer und [1] + ['a'] (wie E2010).
//                     - Typumwandlung Byte(S) eines langen Strings in eine
//                       kleinere Ganzzahl und einer Gleitkommazahl in einen
//                       Ordinaltyp (wie E2089).
//                     - Inc/Dec mit einer Gleitkommazahl oder einem String als
//                       Schrittweite und Ptr(S) (wie E2008).
//                     - Routine an einen prozeduralen Typ mit anderer
//                       Parameterliste bzw. Methode an einen Typ ohne of object
//                       und umgekehrt (wie E2009); von Überladungen passt keine
//                       (wie E2010). Auch als Argument eines Parameters von
//                       prozeduralem Typ.
//                     - Routine an eine Methodenreferenz (reference to, auch
//                       generisch wie TFunc<string, TArray<string>>) mit anderer
//                       Zahl, Art (const, var, out) oder anderen Typen der
//                       Parameter (#1897, wie E2010), als Zuweisung und als
//                       Argument.
//                     - Parameterlose Funktion, deren Ergebnis genau den
//                       prozeduralen Typ des Ziels hat, ohne () zugewiesen oder
//                       übergeben (#1899, wie E2010): Delphi nimmt dann die
//                       Funktion selbst. Korrektur: () ergänzen. Auch als
//                       Argument einer Variablen, eines Felds oder einer
//                       Property von prozeduralem Typ (FOnTree(A, Refresh),
//                       #2309).
//                     - Variable, Parameter, Feld oder Property eines
//                       benannten Methodenreferenztyps an einen anderen
//                       benannten Methodenreferenztyp (TProc an
//                       TThreadProcedure): Delphi 12 nimmt das auch bei
//                       gleicher Signatur nicht an (wie E2010), Delphi 13 und
//                       FPC schon. Gemeldet wird nur bei verschiedenen
//                       Grundnamen; Aliase (TX = TProc) bleiben still.
//                     TProc, TFunc und TPredicate aus System.SysUtils und
//                     TThreadProcedure aus System.Classes gelten
//                     auch ohne RTL im Index (Cloud, CI; #2309), wenn die Unit
//                     des Typs dessen Unit einbindet und keine Unit
//                     dahinter einen gleichnamigen Typ deklarieren kann (jede
//                     ist im Index oder eine Unit von Embarcadero).
//                     Sonst keine Korrektur: Welche Seite falsch ist, weiß nur
//                     der Entwickler.

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cTypeMismatchRuleId = 'type-mismatch';

type
  TTypeMismatchRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

procedure RegisterTypeMismatchRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.TypedScope,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.ExpressionTypes,
  Atlas.Common.Semantics.ExpressionTypes.Contract,
  Atlas.Common.Semantics.TypeCompatibility,
  Atlas.Common.Semantics.TypeIdentity,
  Atlas.Common.Semantics.RtlMethodReferences,
  Atlas.Common.Pascal.Signatures,
  Atlas.Common.Localization.Texts,
  Rules.Builtin.Conversions,
  Rules.Builtin.Conversions.StringLengthLimit,
  Rules.Builtin.TypeMismatch.ProcShapes,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TTypeMismatchText = (Incompatible, MethodVsProc, ProcVsMethod, ParamList, IncStep, PtrArg, InvalidCast,
    VarParamTypes, IsNeedsClass, OperatorBinary, OperatorUnary, ReferenceParams, NotCalled, AddParens, Title,
    ReferenceTwins);

const
  cTexts: array[TTypeMismatchText] of TAtlasText = (
    (De: 'Inkompatible Typen: ''%s'' und ''%s'' (wie E2010).';
     En: 'Incompatible types: ''%s'' and ''%s'' (like E2010).'),
    (De: 'Inkompatible Typen: ''Methodenzeiger und reguläre Prozedur''; %s ist keine Methode eines Objekts (wie ' +
      'E2009).';
     En: 'Incompatible types: ''method pointer and regular procedure''; %s is not a method of an object (like E2009).'),
    (De: 'Inkompatible Typen: ''Reguläre Prozedur und Methodenzeiger''; %s ist eine Methode, der Typ hat kein of ' +
      'object (wie E2009).';
     En: 'Incompatible types: ''regular procedure and method pointer''; %s is a method, the type has no of object ' +
      '(like E2009).'),
    (De: 'Inkompatible Typen: ''Liste der Parameter ist unterschiedlich''; %s passt nicht zum prozeduralen Typ (wie ' +
      'E2009).';
     En: 'Incompatible types: ''parameter lists differ''; %s does not fit the procedural type (like E2009).'),
    (De: 'Inkompatible Typen: %s erwartet als Schrittweite eine Ganzzahl, %s ist %s (wie E2008).';
     En: 'Incompatible types: %s expects an integer as step, %s is %s (like E2008).'),
    (De: 'Inkompatible Typen: Ptr erwartet eine Adresse als Ganzzahl, %s ist %s (wie E2008).';
     En: 'Incompatible types: Ptr expects an address as integer, %s is %s (like E2008).'),
    (De: 'Ungültige Typumwandlung: %s nach %s (wie E2089).'; En: 'Invalid typecast: %s to %s (like E2089).'),
    (De: 'Die Typen der tatsächlichen und formalen var-Parameter müssen übereinstimmen: %s und %s (wie E2033).';
     En: 'Types of actual and formal var parameters must be identical: %s and %s (like E2033).'),
    (De: 'Der Operator is braucht rechts eine Klasse; %s ist keine (wie E2015).';
     En: 'The operator is needs a class on the right; %s is none (like E2015).'),
    (De: 'Der Operator %s ist auf %s und %s nicht anwendbar (wie E2015).';
     En: 'The operator %s is not applicable to %s and %s (like E2015).'),
    (De: 'Der Operator %s ist auf %s nicht anwendbar (wie E2015).';
     En: 'The operator %s is not applicable to %s (like E2015).'),
    (De: 'Inkompatible Typen: ''%s'' und ''Procedure''; die Parameter von %s passen nicht zur Methodenreferenz ' +
      '(Zahl, const/var/out oder Typ, wie E2010).';
     En: 'Incompatible types: ''%s'' and ''Procedure''; the parameters of %s do not fit the method reference ' +
      '(count, const/var/out or type, like E2010).'),
    (De: 'Inkompatible Typen: ''%s'' und ''Procedure''; %s liefert %s, ohne () steht der Name aber für die ' +
      'Funktion selbst (wie E2010).';
     En: 'Incompatible types: ''%s'' and ''Procedure''; %s returns %s, but without () the name stands for the ' +
      'function itself (like E2010).'),
    (De: '() ergänzen'; En: 'Add ()'),
    (De: 'Inkompatible Typen'; En: 'Incompatible types'),
    (De: 'Inkompatible Typen: ''%s'' und ''%s''; zwei Methodenreferenztypen sind unter Delphi 12 auch bei ' +
      'gleicher Signatur verschiedene Typen (wie E2010).';
     En: 'Incompatible types: ''%s'' and ''%s''; under Delphi 12 two method reference types are distinct types ' +
      'even with the same signature (like E2010).'));

{$SCOPEDENUMS OFF}

const
  cMaxDepth = 64;
  // Eingebaute Routinen, deren Ergebnistyp nicht von den Argumenten abhängt.
  cTypedIntrinsics: array[0..18] of string = ('Length', 'Pos', 'Ord', 'Round', 'Trunc', 'Chr', 'UpCase', 'Assigned',
    'Odd', 'Sqrt', 'Sin', 'Cos', 'Exp', 'Ln', 'ArcTan', 'Frac', 'Int', 'Pi', 'Concat');
  cNoResultName = 'procedure, untyped pointer or untyped parameter';

type
  /// <summary>Eine Prüfung einer Datei: Namensauflösung, Ausdruckstypen und gemerkte Typen je Knoten.</summary>
  TTypeMismatchCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FScope: TTypedScope;
    FTypes: TExpressionTypes;
    FLocal: TUnitIndex;
    FValues: TDictionary<TSyntaxNode, TValueType>;
    FDepth: Integer;
    function IsIntrinsic(ACallee: TSyntaxNode): Boolean;
    function BuiltinCast(ACallee: TSyntaxNode; out AType: TResolvedSymbol): Boolean;
    function HiddenMember(ANode: TSyntaxNode; const ASymbol: TResolvedSymbol): Boolean;
    function SameResultType(ACallee: TSyntaxNode): Boolean;
    function ValueOfType(const AType: TResolvedSymbol): TValueType;
    function DeclaredShort(const ASymbol: TResolvedSymbol): Boolean;
    function ValueOfSymbol(const ASymbol, AType: TResolvedSymbol): TValueType;
    /// <summary>Wert des Typs ATypeText, wie er in AUnit gemeint ist; im Typ von AOwner (Methode, Property)
    /// verschachtelte Typen zuerst.</summary>
    function TypeValueFrom(const AUnit: TUnitIndex; const AOwner: TResolvedSymbol;
      const ATypeText: string): TValueType;
    function DescribedValue(ANode: TSyntaxNode): TValueType;
    function LeafValue(ANode: TSyntaxNode): TValueType;
    function ComputeValue(ANode: TSyntaxNode): TValueType;
    function ValueOf(ANode: TSyntaxNode): TValueType;
    function TargetValue(ANode: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): TValueType;
    function IsProcedure(ANode: TSyntaxNode): Boolean;
    function ProceduralText(const ASymbol, AType: TResolvedSymbol): string;
    function ProceduralTarget(const ASymbol, AType: TResolvedSymbol; out AShape: TProcShape;
      out AName: string): Boolean;
    /// <summary>ATypeText als Typ aus System.SysUtils (TProc&lt;string&gt;), wenn der Index ihn aus AFrom nicht
    /// auflöst, AFrom System.SysUtils einbindet und keine Unit dahinter ihn verdecken kann (#2309).</summary>
    function RtlType(const AFrom: TUnitIndex; const ATypeText: string; out AType: TResolvedSymbol): Boolean;
    /// <summary>Typ der Variablen, des Felds bzw. der Property ASymbol; aus System.SysUtils, wenn der Index ihn
    /// nicht kennt. AUnit: die Unit, aus der seine Parametertypen aufzulösen sind.</summary>
    function DeclaredType(const ASymbol: TResolvedSymbol; var AType: TResolvedSymbol; out AUnit: TUnitIndex): Boolean;
    function NotCalled(ASource: TSyntaxNode; const ATargetName: string): Boolean;
    /// <summary>Meldet eine Variable (Parameter, Feld, Property) ASource eines anderen benannten
    /// Methodenreferenztyps als ATargetName (TProc an TThreadProcedure, wie E2010 unter Delphi 12).</summary>
    function OtherReferenceType(ASource: TSyntaxNode; const ATarget: TProcShape; const ATargetName: string): Boolean;
    function RoutineCandidates(ANode: TSyntaxNode; out ACandidates: TArray<TResolvedSymbol>): Boolean;
    procedure Mismatch(ANode: TSyntaxNode; const ATarget, ASource: string);
    procedure CheckAssignment(ANode: TSyntaxNode);
    procedure CheckProcedural(ASource: TSyntaxNode; const ATarget: TProcShape; const ATargetName: string);
    /// <summary>Anonyme Methode an eine Methodenreferenz: Zahl, const/var/out und Typen der Parameter müssen
    /// passen (wie E2010, #1345).</summary>
    procedure CheckAnonymous(ASource: TSyntaxNode; const ATarget: TProcShape; const ATargetName: string);
    procedure CheckDefault(ANode: TSyntaxNode);
    procedure CheckCall(ANode: TSyntaxNode);
    procedure CheckIntrinsic(ANode: TSyntaxNode; const AName: string);
    procedure CheckCast(ANode: TSyntaxNode; const AType: TResolvedSymbol);
    procedure CheckVarArgument(AArgument: TSyntaxNode; const AFormal: TValueType);
    procedure CheckIndexer(ANode: TSyntaxNode);
    procedure CheckBinary(ANode: TSyntaxNode);
    procedure CheckUnary(ANode: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;


function IsStaticArrayText(const AText: string): Boolean;
var
  mText: string;
  mBracket, mOf: Integer;
begin
  mText := LowerCase(Trim(AText));
  if StartsStr('packed ', mText) then
  begin
    mText := Trim(Copy(mText, 8, MaxInt));
  end;
  mBracket := Pos('[', mText);
  mOf := Pos(' of ', mText);
  Result := StartsStr('array', mText) and (mBracket > 0) and (mOf > mBracket);
end;

function IsDataCategory(const AValue: TValueType): Boolean;
begin
  Result := (AValue.Kind = TValueKind.Builtin) and (AValue.Category in [TExpressionCategory.Integer_,
    TExpressionCategory.Float, TExpressionCategory.Currency_, TExpressionCategory.Boolean_, TExpressionCategory.Char_,
    TExpressionCategory.String_]);
end;

/// <summary>Name eines Werts in der Meldung: nil heißt bei dcc Pointer, Mengen aus Literalen nennen ihr Element.
/// </summary>
function ShownName(const AValue: TValueType): string;
var
  mElement: TValueType;
begin
  Result := AValue.Name;
  if AValue.Category = TExpressionCategory.Nil_ then
  begin
    Exit('Pointer');
  end;
  if AValue.Category = TExpressionCategory.Set_ then
  begin
    mElement := TValueType.FromBuiltin(TTypeCompatibility.SetElement(AValue.Name));
    if mElement.Category = TExpressionCategory.Integer_ then
    begin
      Result := 'Integer';
    end
    else if mElement.Category = TExpressionCategory.Char_ then
    begin
      Result := 'AnsiChar';
    end;
  end;
end;

/// <summary>Eingebauter Typ AName als aufgelöstes Symbol.</summary>
function BuiltinSymbol(const AName: string): TResolvedSymbol;
begin
  Result := Default(TResolvedSymbol);
  Result.Kind := TResolvedKind.Symbol;
  Result.Name := AName;
  Result.Builtin := True;
end;

/// <summary>AText mit den gebundenen Typparametern ABindings ("T=string") eingesetzt, je ganzes Wort.</summary>
function BoundText(const AText: string; const ABindings: TArray<string>): string;
var
  mIndex, mStart: Integer;
  mWord, mBinding: string;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    if not CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '_']) then
    begin
      Result := Result + AText[mIndex];
      Inc(mIndex);
      Continue;
    end;
    mStart := mIndex;
    while (mIndex <= Length(AText)) and CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '_', '0'..'9', '.']) do
    begin
      Inc(mIndex);
    end;
    mWord := Copy(AText, mStart, mIndex - mStart);
    for mBinding in ABindings do
    begin
      if SameText(Copy(mBinding, 1, Pos('=', mBinding) - 1), mWord) then
      begin
        mWord := Copy(mBinding, Pos('=', mBinding) + 1, MaxInt);
        Break;
      end;
    end;
    Result := Result + mWord;
  end;
end;

/// <summary>Name des Typs wie bei dcc: TFunc&lt;string,TArray&lt;string&gt;&gt; mit den gebundenen Typargumenten.
/// </summary>
function BoundName(const AType: TResolvedSymbol): string;
var
  mBinding: string;
  mArguments: TArray<string>;
begin
  Result := AType.Name;
  mArguments := nil;
  for mBinding in AType.Bindings do
  begin
    // Ohne Unit-Qualifizierer wie bei dcc: System.TArray<string> → TArray<string>.
    mArguments := mArguments + [TRegEx.Replace(StringReplace(Copy(mBinding, Pos('=', mBinding) + 1, MaxInt), ' ', '',
      [rfReplaceAll]), '\b[A-Za-z_][A-Za-z0-9_]*\.', '')];
  end;
  if mArguments <> nil then
  begin
    Result := Result + '<' + string.Join(',', mArguments) + '>';
  end;
end;

/// <summary>Gleicher Typ als Text, Leerraum zwischen Typargumenten nicht mitgezählt.</summary>
function SameTypeText(const ALeft, ARight: string): Boolean;
begin
  Result := TTypeIdentity.Same(StringReplace(ALeft, ' ', '', [rfReplaceAll]),
    StringReplace(ARight, ' ', '', [rfReplaceAll]));
end;

{ TTypeMismatchCheck }

constructor TTypeMismatchCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mOptions: TExpressionTypeOptions;
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FScope := TTypedScope.Create(AContext);
  mOptions := TExpressionTypeOptions.Default;
  mOptions.Conversions := False;
  mOptions.ConstValue := False;
  FTypes := TExpressionTypes.Create(FScope.Resolver, AContext.Tree, FScope.FileName, AContext.Text, AContext.Index,
    mOptions);
  FLocal := FScope.Resolver.ExtractedUnit(AContext.Tree, FScope.FileName);
  FValues := TDictionary<TSyntaxNode, TValueType>.Create;
end;

destructor TTypeMismatchCheck.Destroy;
begin
  FValues.Free;
  FTypes.Free;
  FScope.Free;
  inherited;
end;

/// <summary>Bezeichner oder Memberzugriff ohne generische Argumente.</summary>
function IsPlainCallee(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    (ANode.FindChild(TSyntaxKind.GenericArgs) = nil);
end;

/// <summary>Quelltext von ANode, gekürzt auf die Länge, die Meldungen zeigen.</summary>
function ShortText(AScope: TTypedScope; ANode: TSyntaxNode): string;
begin
  Result := AScope.Text(ANode);
  if Length(Result) > TExpressionTypes.cMaxExpressionLength then
  begin
    Result := Copy(Result, 1, TExpressionTypes.cMaxExpressionLength - 1) + #$2026;
  end;
end;

/// <summary>Innerste Deklaration in ATree, die APosition enthält; nil ohne.</summary>
function DeclarationAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;

  function Covers(ANode: TSyntaxNode): Boolean;
  begin
    Result := ((ANode.StartPos.Line < APosition.Line) or ((ANode.StartPos.Line = APosition.Line) and
      (ANode.StartPos.Character <= APosition.Character))) and ((ANode.EndPos.Line > APosition.Line) or
      ((ANode.EndPos.Line = APosition.Line) and (ANode.EndPos.Character >= APosition.Character)));
  end;

begin
  Result := nil;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); nur in Knoten absteigen, die die Stelle enthalten. Der innerste
  // gewinnt.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ATree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if not Covers(mNode) then
      begin
        Continue;
      end;
      if mNode.Kind in [TSyntaxKind.VarDecl, TSyntaxKind.Parameter, TSyntaxKind.Field, TSyntaxKind.TypeDecl,
        TSyntaxKind.ConstDecl, TSyntaxKind.InlineVar] then
      begin
        Result := mNode;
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

/// <summary>Typangabe der Deklaration von ASymbol im Baum ATree, wenn sie in dieser Datei steht; sonst ''.
/// </summary>
function DeclaredText(AScope: TTypedScope; ATree: TSyntaxTree; const ASymbol: TResolvedSymbol): string;
var
  mDecl, mChild: TSyntaxNode;
  mIndex: Integer;
begin
  Result := '';
  if not SameText(ASymbol.FileName, AScope.FileName) and (ASymbol.Kind <> TResolvedKind.Local) then
  begin
    Exit;
  end;
  mDecl := DeclarationAt(ATree, ASymbol.SelectionRange.StartPos);
  if mDecl = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mDecl.ChildCount - 1 do
  begin
    mChild := mDecl[mIndex];
    if mChild.Kind in [TSyntaxKind.TypeReference, TSyntaxKind.ArrayType, TSyntaxKind.ProcedureType,
      TSyntaxKind.PointerType, TSyntaxKind.SetType, TSyntaxKind.SubrangeType, TSyntaxKind.RecordType,
      TSyntaxKind.EnumType, TSyntaxKind.FileType] then
    begin
      Exit(AScope.Text(mChild));
    end;
  end;
end;

function TTypeMismatchCheck.IsIntrinsic(ACallee: TSyntaxNode): Boolean;
var
  mCandidates: TArray<TResolvedSymbol>;
begin
  Result := False;
  if (ACallee = nil) or (ACallee.Kind <> TSyntaxKind.Identifier) then
  begin
    Exit;
  end;
  mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ACallee);
  Result := (Length(mCandidates) = 0) or mCandidates[0].Builtin or SameText(mCandidates[0].UnitName, 'System');
end;

function TTypeMismatchCheck.BuiltinCast(ACallee: TSyntaxNode; out AType: TResolvedSymbol): Boolean;
begin
  // Byte(X), wenn System nicht im Index steht.
  AType := Default(TResolvedSymbol);
  Result := (ACallee <> nil) and (ACallee.Kind = TSyntaxKind.Identifier) and
    TResolverText.IsBuiltinTypeName(ACallee.Name) and
    (Length(FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ACallee)) = 0);
  if Result then
  begin
    AType := BuiltinSymbol(ACallee.Name);
  end;
end;

function TTypeMismatchCheck.HiddenMember(ANode: TSyntaxNode; const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Identifier) and
    FScope.Resolver.MayBeHiddenMember(FContext.Tree, FScope.FileName, ANode, ASymbol);
end;

function TTypeMismatchCheck.SameResultType(ACallee: TSyntaxNode): Boolean;
var
  mCandidates: TArray<TResolvedSymbol>;
  mCandidate: TResolvedSymbol;
begin
  // Überladungen mit verschiedenen Ergebnistypen: Welche gilt, entscheiden die Argumente.
  mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ACallee);
  for mCandidate in mCandidates do
  begin
    if not TTypeIdentity.Same(mCandidate.TypeName, mCandidates[0].TypeName) then
    begin
      Exit(False);
    end;
    // Freie Routinen mit overload führt dcc über alle eingebundenen Units zusammen (IfThen aus System.Math und
    // System.StrUtils); die Kandidaten kommen nur aus einer Unit, der Ergebnistyp ist also offen.
    if (mCandidate.Container = '') and (MatchText('overload', mCandidate.Directives) or
      ContainsText(mCandidate.Signature, 'overload')) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TTypeMismatchCheck.ValueOfType(const AType: TResolvedSymbol): TValueType;

  /// <summary>Nächstes Glied der Alias-Kette hinter ACurrent mit dem Rumpf ABody (auch eingebaut ohne System im
  /// Index).</summary>
  function NextInChain(const ACurrent: TResolvedSymbol; const ABody: string; out ANext: TResolvedSymbol): Boolean;
  var
    mUnit: TUnitIndex;
  begin
    Result := FScope.Resolver.DeclaringUnit(ACurrent, mUnit) and (Pos('.', ABody) = 0) and
      (FScope.Resolver.MemberNestedType(ACurrent, ABody, ANext) or
      FScope.Resolver.ResolveNameFrom(mUnit, ABody, ANext)) and ANext.IsType;
    if not Result and TResolverText.IsBuiltinTypeName(ABody) then
    begin
      ANext := BuiltinSymbol(ABody);
      Result := True;
    end;
  end;

  // Kette TA = TB, TB = Single Glied für Glied: Steht ein Glied in einem bedingten Zweig (TDimension = Single bzw.
  // Integer je nach {$IFDEF}), ist der Typ offen.
  function AliasValue: TValueType;
  var
    mCurrent, mNext: TResolvedSymbol;
    mBody: string;
    mDepth: Integer;
  begin
    Result := Default(TValueType);
    mCurrent := AType;
    for mDepth := 0 to cMaxDepth do
    begin
      if not TProcShapes.AliasBody(mCurrent, mBody) then
      begin
        Exit;
      end;
      if IsStaticArrayText(mBody) then
      begin
        Exit(TValueType.Create(AType.Name, TExpressionCategory.Other, TValueKind.StaticArray));
      end;
      // type Integer: eigener Typ, für Zuweisungen aber wie Integer.
      if StartsText('type ', mBody) then
      begin
        mBody := Trim(Copy(mBody, 6, MaxInt));
      end;
      if not NextInChain(mCurrent, mBody, mNext) then
      begin
        Exit;
      end;
      if mNext.Builtin or (mNext.SymbolKind <> TIndexSymbolKind.TypeAlias) then
      begin
        Result := ValueOfType(mNext);
        // TZahl = Integer rechnet wie Integer; der Name bleibt der des Alias.
        if Result.Known then
        begin
          Result.Name := AType.Name;
        end;
        Break;
      end;
      mCurrent := mNext;
    end;
  end;

begin
  Result := Default(TValueType);
  if (AType.Name = '') or (AType.Condition <> '') then
  begin
    Exit;
  end;
  if AType.Builtin then
  begin
    Result := TValueType.FromBuiltin(AType.Name);
    if Result.Kind <> TValueKind.Builtin then
    begin
      Result := Default(TValueType);
    end;
    Exit;
  end;
  case AType.SymbolKind of
    TIndexSymbolKind.ClassType, TIndexSymbolKind.InterfaceType:
      Result := TValueType.Create(AType.Name, TExpressionCategory.Other, TValueKind.ClassLike);
    TIndexSymbolKind.EnumType:
      Result := TValueType.Create(AType.Name, TExpressionCategory.Other, TValueKind.Enum);
    TIndexSymbolKind.TypeAlias:
      Result := AliasValue;
  else
    // Records, Objekte, Helfer: offen.
  end;
end;

/// <summary>Ist ASymbol als string[N] deklariert? Bei Symbolen aus dem Index steht die Länge in der Signatur, bei
/// lokalen im Text der Deklaration.</summary>
function TTypeMismatchCheck.DeclaredShort(const ASymbol: TResolvedSymbol): Boolean;
var
  mDecl: TSyntaxNode;
begin
  Result := TStringLengthLimitRule.ShortStringLength(ASymbol.Signature) > 0;
  if not Result and (ASymbol.Kind = TResolvedKind.Local) and (FContext.Tree <> nil) then
  begin
    mDecl := DeclarationAt(FContext.Tree, ASymbol.SelectionRange.StartPos);
    Result := (mDecl <> nil) and (TStringLengthLimitRule.ShortStringLength(Copy(FContext.Text, mDecl.StartOffset + 1,
      mDecl.EndOffset - mDecl.StartOffset)) > 0);
  end;
end;

function TTypeMismatchCheck.ValueOfSymbol(const ASymbol, AType: TResolvedSymbol): TValueType;
var
  mText: string;
  mUnit: TUnitIndex;
  mDeclared: TResolvedSymbol;
begin
  // AType ist schon über alle Aliase verfolgt; ob ein Glied der Kette bedingt ist, zeigt erst der deklarierte Name.
  mText := TTypeIdentity.Clean(ASymbol.TypeName);
  if (mText <> '') and not TResolverText.IsBuiltinTypeName(mText) then
  begin
    Result := Default(TValueType);
    if ASymbol.Kind = TResolvedKind.Local then
    begin
      mUnit := FLocal;
    end
    else if not FScope.Resolver.DeclaringUnit(ASymbol, mUnit) then
    begin
      Exit;
    end;
    // ResolveNameFrom liefert den Alias selbst, ResolveTypeFrom schon sein Ziel. Ein im Typ des Felds
    // verschachtelter Typ verdeckt einen gleichnamigen der Unit-Ebene.
    if (Pos('.', mText) > 0) or (not FScope.Resolver.MemberNestedType(ASymbol, mText, mDeclared) and
      not FScope.Resolver.ResolveNameFrom(mUnit, mText, mDeclared)) or not mDeclared.IsType then
    begin
      Exit;
    end;
    Result := ValueOfType(mDeclared);
  end
  else if SameText(mText, 'string') and DeclaredShort(ASymbol) then
  begin
    // string[N]: Der Index führt den Typ als string, die Länge steht nur in der Deklaration.
    Result := ValueOfType(BuiltinSymbol('ShortString'));
  end
  else
  begin
    Result := ValueOfType(AType);
  end;
  // Untypisierte Konstante 'a' ist auch ein Zeichen.
  if (ASymbol.SymbolKind = TIndexSymbolKind.Constant) and (ASymbol.TypeName = '') then
  begin
    Result.UntypedText := True;
  end;
end;

function TTypeMismatchCheck.TypeValueFrom(const AUnit: TUnitIndex; const AOwner: TResolvedSymbol;
  const ATypeText: string): TValueType;
var
  mType: TResolvedSymbol;
  mText: string;
begin
  Result := Default(TValueType);
  mText := TTypeIdentity.Clean(ATypeText);
  if (mText = '') or (Pos(' ', mText) > 0) or (Pos('<', mText) > 0) or (Pos('^', mText) > 0) or
    (Pos('.', mText) > 0) then
  begin
    Exit;
  end;
  // Den Alias selbst (ResolveNameFrom), damit ValueOfType bedingte Glieder der Kette sieht.
  if (FScope.Resolver.MemberNestedType(AOwner, mText, mType) or
    FScope.Resolver.ResolveNameFrom(AUnit, mText, mType)) and mType.IsType then
  begin
    Result := ValueOfType(mType);
  end
  else if TResolverText.IsBuiltinTypeName(mText) then
  begin
    // Ohne System im Index.
    Result := ValueOfType(BuiltinSymbol(mText));
  end;
end;

function TTypeMismatchCheck.DescribedValue(ANode: TSyntaxNode): TValueType;
var
  mInfo: TExpressionTypeInfo;
begin
  Result := Default(TValueType);
  mInfo := FTypes.Describe(ANode);
  if not mInfo.Found then
  begin
    Exit;
  end;
  Result := TValueType.FromBuiltin(mInfo.TypeName);
  if Result.Kind <> TValueKind.Builtin then
  begin
    Result := Default(TValueType);
  end;
end;

function TTypeMismatchCheck.LeafValue(ANode: TSyntaxNode): TValueType;

  /// <summary>Wert eines Aufrufs einer Typumwandlung oder eingebauten Routine; False bei anderen Aufrufen.
  /// </summary>
  function CallValue(out AValue: TValueType): Boolean;
  var
    mType: TResolvedSymbol;
  begin
    AValue := Default(TValueType);
    Result := True;
    if ANode.ChildCount = 0 then
    begin
      Exit;
    end;
    if BuiltinCast(ANode[0], mType) then
    begin
      if ANode.ChildCount = 2 then
      begin
        AValue := ValueOfType(mType);
      end;
    end
    else if IsIntrinsic(ANode[0]) then
    begin
      if MatchText(ANode[0].Name, cTypedIntrinsics) then
      begin
        AValue := DescribedValue(ANode);
      end;
    end
    else
    begin
      Result := False;
    end;
  end;

  /// <summary>Lässt sich ACallee über die Namensauflösung bestimmen (keine generischen Mitglieder)?</summary>
  function Resolvable(ACallee: TSyntaxNode): Boolean;
  begin
    Result := (ACallee.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
      (ANode.Kind = TSyntaxKind.IndexAccess);
    Result := Result and not ((ACallee.Kind = TSyntaxKind.MemberAccess) and
      (ACallee.FindChild(TSyntaxKind.GenericArgs) <> nil));
  end;

  /// <summary>Typname als Wert: S[1] ist ein Zeichen, Byte(X) ein Byte.</summary>
  function TypeNameValue(const ASymbol: TResolvedSymbol): TValueType;
  begin
    Result := Default(TValueType);
    if ((ANode.Kind = TSyntaxKind.IndexAccess) and ASymbol.Builtin) or
      ((ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2)) then
    begin
      Result := ValueOfType(ASymbol);
    end;
  end;

  /// <summary>Ist ASymbol sicher deklariert, nicht verdeckt, kein Konstruktor und hat als Routine einen
  /// eindeutigen Ergebnistyp?</summary>
  function UsableSymbol(ACallee: TSyntaxNode; const ASymbol: TResolvedSymbol; AFound: Boolean): Boolean;
  begin
    Result := AFound and FScope.DeclarationSure(ASymbol, ANode) and not HiddenMember(ACallee, ASymbol);
    Result := Result and (ASymbol.SymbolKind <> TIndexSymbolKind.Constructor_);
    if Result and (ASymbol.SymbolKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine]) then
    begin
      Result := SameResultType(ACallee);
    end;
  end;

var
  mSymbol, mType: TResolvedSymbol;
  mFound: Boolean;
  mCallee: TSyntaxNode;
begin
  mCallee := ANode;
  if ANode.Kind = TSyntaxKind.Call then
  begin
    if CallValue(Result) then
    begin
      Exit;
    end;
    mCallee := ANode[0];
  end;
  Result := Default(TValueType);
  if not Resolvable(mCallee) or
    not FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ANode, mSymbol, mType, mFound) or
    (mSymbol.Kind = TResolvedKind.UnitName) then
  begin
    Exit;
  end;
  if mSymbol.IsType then
  begin
    Result := TypeNameValue(mSymbol);
  end
  else if UsableSymbol(mCallee, mSymbol, mFound) then
  begin
    Result := ValueOfSymbol(mSymbol, mType);
  end;
end;

function TTypeMismatchCheck.ComputeValue(ANode: TSyntaxNode): TValueType;

  /// <summary>Menge: nur, wenn jedes Element (bei Bereichen der Anfang) einen bekannten Wert hat.</summary>
  function SetValue(ANode: TSyntaxNode): TValueType;
  var
    mIndex: Integer;
    mElement: TSyntaxNode;
  begin
    Result := Default(TValueType);
    for mIndex := 0 to ANode.ChildCount - 1 do
    begin
      mElement := ANode[mIndex];
      if mElement.Kind = TSyntaxKind.RangeExpr then
      begin
        if mElement.ChildCount = 0 then
        begin
          Exit;
        end;
        mElement := mElement[0];
      end;
      if not ValueOf(mElement).Known then
      begin
        Exit;
      end;
    end;
    Result := DescribedValue(ANode);
  end;

  function BinaryValue(ANode: TSyntaxNode): TValueType;
  var
    mOperator: string;
    mLeft: TValueType;
  begin
    Result := Default(TValueType);
    if ANode.ChildCount <> 2 then
    begin
      Exit;
    end;
    mOperator := LowerCase(ANode.Name);
    mLeft := ValueOf(ANode[0]);
    if MatchStr(mOperator, ['=', '<>', '<', '>', '<=', '>=', 'in', 'is']) then
    begin
      if mLeft.Known and ((mOperator = 'is') or ValueOf(ANode[1]).Known) then
      begin
        Result := TValueType.FromBuiltin('Boolean');
      end;
    end
    else if TTypeCompatibility.OperatorFit(mOperator, mLeft, ValueOf(ANode[1])) = TOperatorFit.Fits then
    begin
      Result := DescribedValue(ANode);
    end;
  end;

  function UnaryValue(ANode: TSyntaxNode): TValueType;
  var
    mOperand: TValueType;
  begin
    Result := Default(TValueType);
    if (ANode.ChildCount <> 1) or (ANode.Name = '@') then
    begin
      Exit;
    end;
    mOperand := ValueOf(ANode[0]);
    if mOperand.Known and not TTypeCompatibility.UnaryNotApplicable(ANode.Name, mOperand) and
      (mOperand.Kind = TValueKind.Builtin) then
    begin
      Result := DescribedValue(ANode);
    end;
  end;

var
  mNode: TSyntaxNode;
begin
  Result := Default(TValueType);
  mNode := TSyntaxNodes.Unparen(ANode);
  if mNode = nil then
  begin
    Exit;
  end;
  case mNode.Kind of
    TSyntaxKind.Literal:
      Result := DescribedValue(mNode);
    TSyntaxKind.Identifier:
      if MatchText(mNode.Name, ['nil', 'True', 'False']) then
      begin
        Result := DescribedValue(mNode);
      end
      else
      begin
        Result := LeafValue(mNode);
      end;
    TSyntaxKind.MemberAccess, TSyntaxKind.Call, TSyntaxKind.IndexAccess:
      Result := LeafValue(mNode);
    TSyntaxKind.AddressOf:
      Result := TValueType.FromBuiltin('Pointer');
    TSyntaxKind.SetConstructor:
      Result := SetValue(mNode);
    TSyntaxKind.BinaryExpr:
      Result := BinaryValue(mNode);
    TSyntaxKind.UnaryExpr:
      Result := UnaryValue(mNode);
  else
    // if-Ausdrücke, anonyme Methoden, Dereferenz, inherited: offen.
  end;
end;

function TTypeMismatchCheck.ValueOf(ANode: TSyntaxNode): TValueType;
begin
  Result := Default(TValueType);
  if (ANode = nil) or (FDepth > cMaxDepth) then
  begin
    Exit;
  end;
  if FValues.TryGetValue(ANode, Result) then
  begin
    Exit;
  end;
  Inc(FDepth);
  try
    Result := ComputeValue(ANode);
  finally
    Dec(FDepth);
  end;
  FValues.AddOrSetValue(ANode, Result);
end;

function TTypeMismatchCheck.TargetValue(ANode: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): TValueType;
var
  mFound: Boolean;
  mText: string;
begin
  Result := Default(TValueType);
  ASymbol := Default(TResolvedSymbol);
  AType := Default(TResolvedSymbol);
  if not (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess]) then
  begin
    Exit;
  end;
  if not FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ANode, ASymbol, AType, mFound) or
    (ASymbol.Kind = TResolvedKind.UnitName) or ASymbol.IsType then
  begin
    Exit;
  end;
  // Variablen, Felder, Properties und Parameter; Result zählt als Variable.
  if not (ASymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_]) then
  begin
    Exit;
  end;
  if not FScope.DeclarationSure(ASymbol, ANode) or HiddenMember(ANode, ASymbol) then
  begin
    Exit;
  end;
  if mFound then
  begin
    Result := ValueOfSymbol(ASymbol, AType);
  end
  else
  begin
    // array[0..2] of Integer ohne eigenen Typ.
    mText := DeclaredText(FScope, FContext.Tree, ASymbol);
    if IsStaticArrayText(mText) then
    begin
      Result := TValueType.Create(mText, TExpressionCategory.Other, TValueKind.StaticArray);
    end;
  end;
end;

function TTypeMismatchCheck.IsProcedure(ANode: TSyntaxNode): Boolean;
var
  mCandidates: TArray<TResolvedSymbol>;
  mCandidate: TResolvedSymbol;
  mShape: TProcShape;
begin
  Result := RoutineCandidates(ANode, mCandidates);
  if not Result then
  begin
    Exit;
  end;
  for mCandidate in mCandidates do
  begin
    if not TProcShapes.ParseShape(mCandidate.Signature, True, mShape) or mShape.IsFunction then
    begin
      Exit(False);
    end;
  end;
end;

function TTypeMismatchCheck.ProceduralText(const ASymbol, AType: TResolvedSymbol): string;
var
  mBody: string;
begin
  Result := '';
  if (AType.Name <> '') and not AType.Builtin and (Pos('=', AType.Signature) > 0) then
  begin
    mBody := Trim(Copy(AType.Signature, Pos('=', AType.Signature) + 1, MaxInt));
    if StartsText('procedure', mBody) or StartsText('function', mBody) or StartsText('reference', mBody) then
    begin
      Exit(mBody);
    end;
    Exit;
  end;
  if AType.Name <> '' then
  begin
    Exit;
  end;
  mBody := ASymbol.TypeName;
  if not (StartsText('procedure', mBody) or StartsText('function', mBody) or StartsText('reference', mBody)) then
  begin
    mBody := DeclaredText(FScope, FContext.Tree, ASymbol);
  end;
  if StartsText('procedure', mBody) or StartsText('function', mBody) or StartsText('reference', mBody) then
  begin
    Result := mBody;
  end;
end;

function TTypeMismatchCheck.ProceduralTarget(const ASymbol, AType: TResolvedSymbol; out AShape: TProcShape;
  out AName: string): Boolean;
var
  mText: string;
  mIndex: Integer;
begin
  AName := '';
  mText := ProceduralText(ASymbol, AType);
  Result := (mText <> '') and TProcShapes.ParseShape(mText, False, AShape);
  if not Result then
  begin
    Exit;
  end;
  // TFunc<string, TArray<string>>: Typparameter des generischen Typs einsetzen.
  for mIndex := 0 to High(AShape.Params) do
  begin
    AShape.Params[mIndex].TypeName := BoundText(AShape.Params[mIndex].TypeName, AType.Bindings);
  end;
  AShape.ResultType := BoundText(AShape.ResultType, AType.Bindings);
  AName := mText;
  if AType.Name <> '' then
  begin
    AName := BoundName(AType);
  end;
end;

/// <summary>Kann die Unit AUnitName, die nicht im Index steht, einen Typ TProc, TFunc oder TPredicate deklarieren?
/// Die Units von Embarcadero außer System.SysUtils tun es nicht; diese steht davor.</summary>
function MayDeclareRtlName(const AUnitName: string): Boolean;
const
  cPrefixes: array[0..11] of string = ('System.', 'Winapi.', 'Vcl.', 'FMX.', 'Data.', 'Xml.', 'Web.', 'Soap.',
    'REST.', 'FireDAC.', 'Datasnap.', 'IBX.');
  cUnits: array[0..4] of string = ('System', 'ToolsAPI', 'DesignIntf', 'DesignEditors', 'PaletteAPI');
var
  mPrefix: string;
begin
  Result := IndexText(AUnitName, cUnits) < 0;
  for mPrefix in cPrefixes do
  begin
    Result := Result and not StartsText(mPrefix, AUnitName);
  end;
end;

function TTypeMismatchCheck.RtlType(const AFrom: TUnitIndex; const ATypeText: string;
  out AType: TResolvedSymbol): Boolean;
var
  mReference: TRtlMethodReference;
  mKnown: TResolvedSymbol;
  mUnit: TUnitIndex;
  mUses: TArray<string>;
  mIndex, mHome: Integer;
begin
  AType := Default(TResolvedSymbol);
  Result := TRtlMethodReferences.Find(ATypeText, mReference) and
    not FScope.Resolver.ResolveTypeTextFrom(AFrom, ATypeText, mKnown);
  if not Result then
  begin
    Exit;
  end;
  // dcc sucht von hinten: Was nach System.SysUtils (System.Classes) eingebunden ist, verdeckt dessen Typen.
  mUses := AFrom.InterfaceUses + AFrom.ImplementationUses;
  mHome := -1;
  for mIndex := 0 to High(mUses) do
  begin
    if TRtlMethodReferences.IsUnit(mUses[mIndex], mReference.UnitName) then
    begin
      mHome := mIndex;
    end;
  end;
  Result := mHome >= 0;
  for mIndex := mHome + 1 to High(mUses) do
  begin
    Result := Result and (((FContext.Index <> nil) and FContext.Index.FindUnit(mUses[mIndex], mUnit)) or
      not MayDeclareRtlName(mUses[mIndex]));
  end;
  if not Result then
  begin
    Exit;
  end;
  AType.Kind := TResolvedKind.Symbol;
  AType.SymbolKind := TIndexSymbolKind.TypeAlias;
  AType.Name := mReference.Name;
  AType.Signature := mReference.Signature;
  AType.Bindings := mReference.Bindings;
end;

function TTypeMismatchCheck.DeclaredType(const ASymbol: TResolvedSymbol; var AType: TResolvedSymbol;
  out AUnit: TUnitIndex): Boolean;
var
  mTypeUnit: TUnitIndex;
begin
  if not FScope.Resolver.DeclaringUnit(ASymbol, AUnit) then
  begin
    AUnit := FLocal;
  end;
  Result := AType.Name <> '';
  if Result then
  begin
    // Parametertypen eines eigenen prozeduralen Typs gelten aus dessen Unit.
    if FScope.Resolver.DeclaringUnit(AType, mTypeUnit) then
    begin
      AUnit := mTypeUnit;
    end;
    Exit;
  end;
  Result := (ProceduralText(ASymbol, AType) = '') and RtlType(AUnit, TResolverText.FullType(ASymbol.TypeName,
    ASymbol.TypeArgs), AType);
end;

function TTypeMismatchCheck.NotCalled(ASource: TSyntaxNode; const ATargetName: string): Boolean;
var
  mCandidates: TArray<TResolvedSymbol>;
  mCandidate: TResolvedSymbol;
  mShape: TProcShape;
  mFix: TRuleFix;
begin
  Result := RoutineCandidates(ASource, mCandidates);
  if not Result then
  begin
    Exit;
  end;
  // Jede Kandidatin ist eine Funktion ohne Pflichtparameter mit genau dem Typ des Ziels als Ergebnis (#1899).
  for mCandidate in mCandidates do
  begin
    if not TProcShapes.ParseShape(mCandidate.Signature, True, mShape) or not mShape.IsFunction or
      ((Length(mShape.Params) > 0) and (mShape.Params[0].DefaultValue = '')) or
      not SameTypeText(mShape.ResultType, ATargetName) then
    begin
      Exit(False);
    end;
  end;
  mFix := TRuleFix.Create(cTexts[TTypeMismatchText.AddParens].Text,
    [TTextEdit.Create(TTextRange.Create(ASource.EndPos, ASource.EndPos), '()')]);
  FReport.Add(TTextRange.Create(ASource.StartPos, ASource.EndPos), cTexts[TTypeMismatchText.NotCalled].Fmt(
    [ATargetName, ShortText(FScope, ASource), ATargetName]), TRuleConfidence.High, [mFix]);
end;

/// <summary>Grundname eines Typnamens ohne Typargumente und Unit: "System.SysUtils.TProc&lt;string&gt;" → "TProc";
/// '' bei einem Text, der kein Name ist ("reference to procedure").</summary>
function ReferenceBaseName(const ATypeName: string): string;
var
  mOpen: Integer;
begin
  Result := Trim(ATypeName);
  mOpen := Pos('<', Result);
  if mOpen > 0 then
  begin
    Result := Trim(Copy(Result, 1, mOpen - 1));
  end;
  if (Result = '') or (Pos(' ', Result) > 0) or (Pos('(', Result) > 0) then
  begin
    Exit('');
  end;
  Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
end;

function TTypeMismatchCheck.OtherReferenceType(ASource: TSyntaxNode; const ATarget: TProcShape;
  const ATargetName: string): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mUnit: TUnitIndex;
  mFound: Boolean;
  mTargetBase, mSourceBase: string;
begin
  Result := False;
  mTargetBase := ReferenceBaseName(ATargetName);
  if not ATarget.Reference or (mTargetBase = '') or
    not FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ASource, mSymbol, mType, mFound) or
    mSymbol.IsType or not (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field,
    TIndexSymbolKind.Property_]) or not FScope.DeclarationSure(mSymbol, ASource) or HiddenMember(ASource, mSymbol) or
    not DeclaredType(mSymbol, mType, mUnit) then
  begin
    Exit;
  end;
  // Nur zwei benannte Typen, die selbst reference to sind; ein Alias (TX = TProc) ist derselbe Typ.
  mSourceBase := ReferenceBaseName(mType.Name);
  Result := (mSourceBase <> '') and not SameText(mSourceBase, mTargetBase) and
    StartsText('reference', ProceduralText(mSymbol, mType));
  if Result then
  begin
    FReport.Add(TTextRange.Create(ASource.StartPos, ASource.EndPos),
      cTexts[TTypeMismatchText.ReferenceTwins].Fmt([ATargetName, BoundName(mType)]), TRuleConfidence.High);
  end;
end;

function TTypeMismatchCheck.RoutineCandidates(ANode: TSyntaxNode; out ACandidates: TArray<TResolvedSymbol>): Boolean;
var
  mCandidate: TResolvedSymbol;

  function Usable(const ACandidate: TResolvedSymbol): Boolean;
  begin
    Result := (ACandidate.SymbolKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine]) and
      not ACandidate.Builtin;
    Result := Result and (ACandidate.Signature <> '') and (ACandidate.TypeParams = '');
    Result := Result and FScope.DeclarationSure(ACandidate, ANode) and not HiddenMember(ANode, ACandidate);
  end;

begin
  ACandidates := nil;
  Result := False;
  if not IsPlainCallee(ANode) then
  begin
    Exit;
  end;
  ACandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ANode);
  if Length(ACandidates) = 0 then
  begin
    Exit;
  end;
  for mCandidate in ACandidates do
  begin
    if not Usable(mCandidate) then
    begin
      Exit;
    end;
  end;
  Result := True;
end;

procedure TTypeMismatchCheck.Mismatch(ANode: TSyntaxNode; const ATarget, ASource: string);
begin
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), cTexts[TTypeMismatchText.Incompatible].Fmt([ATarget,
    ASource]), TRuleConfidence.High);
end;

procedure TTypeMismatchCheck.CheckAssignment(ANode: TSyntaxNode);
var
  mTarget: TValueType;
  mSymbol, mType: TResolvedSymbol;
  mProcedural: string;
  mShape: TProcShape;
  mUnit: TUnitIndex;

  procedure CheckValue(ASource: TSyntaxNode);
  var
    mSource: TValueType;
  begin
    // Eine Prozedur hat keinen Wert (dcc: E2010 mit "procedure, untyped pointer or untyped parameter").
    if IsDataCategory(mTarget) and (ASource.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
      IsProcedure(ASource) then
    begin
      Mismatch(ASource, mTarget.Name, cNoResultName);
      Exit;
    end;
    mSource := ValueOf(ASource);
    if TTypeCompatibility.AssignIncompatible(mTarget, mSource) then
    begin
      Mismatch(ASource, mTarget.Name, ShownName(mSource));
    end;
  end;

begin
  if ANode.ChildCount <> 2 then
  begin
    Exit;
  end;
  mTarget := TargetValue(ANode[0], mSymbol, mType);
  if mSymbol.Name = '' then
  begin
    Exit;
  end;
  // TProc<string> ohne RTL im Index (#2309).
  DeclaredType(mSymbol, mType, mUnit);
  if ProceduralTarget(mSymbol, mType, mShape, mProcedural) then
  begin
    CheckProcedural(TSyntaxNodes.Unparen(ANode[1]), mShape, mProcedural);
  end
  else if (ProceduralText(mSymbol, mType) = '') and mTarget.Known then
  begin
    CheckValue(TSyntaxNodes.Unparen(ANode[1]));
  end;
end;

/// <summary>Text des Kopfs der anonymen Methode ANode: "procedure(const A: string)", "function: Integer".
/// </summary>
function AnonymousHeader(AScope: TTypedScope; ANode: TSyntaxNode): string;
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  Result := ANode.Name;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mChild := ANode[mIndex];
    if mChild.Kind = TSyntaxKind.Parameters then
    begin
      Result := Result + AScope.Text(mChild);
    end
    else if mChild.Kind = TSyntaxKind.TypeReference then
    begin
      Result := Result + ': ' + AScope.Text(mChild);
    end
    else
    begin
      Break;
    end;
  end;
end;

procedure TTypeMismatchCheck.CheckProcedural(ASource: TSyntaxNode; const ATarget: TProcShape;
  const ATargetName: string);
var
  mCandidates: TArray<TResolvedSymbol>;
  mVerdict: TProcVerdict;

  procedure ReportSingle;
  begin
    if ATarget.Reference and (mVerdict.First in [TProcMatch.Parameters, TProcMatch.ParameterType]) then
    begin
      FReport.Add(TTextRange.Create(ASource.StartPos, ASource.EndPos),
        cTexts[TTypeMismatchText.ReferenceParams].Fmt([ATargetName, ShortText(FScope, ASource)]),
        TRuleConfidence.High);
      Exit;
    end;
    case mVerdict.First of
      TProcMatch.MethodKind:
        if ATarget.OfObject then
        begin
          FReport.Add(TTextRange.Create(ASource.StartPos, ASource.EndPos), cTexts[TTypeMismatchText.MethodVsProc].Fmt(
            [ShortText(FScope, ASource)]), TRuleConfidence.High);
        end
        else
        begin
          FReport.Add(TTextRange.Create(ASource.StartPos, ASource.EndPos), cTexts[TTypeMismatchText.ProcVsMethod].Fmt(
            [ShortText(FScope, ASource)]), TRuleConfidence.High);
        end;
      TProcMatch.Parameters, TProcMatch.ParameterType:
        FReport.Add(TTextRange.Create(ASource.StartPos, ASource.EndPos),
          cTexts[TTypeMismatchText.ParamList].Fmt([ShortText(FScope, ASource)]),
          TRuleConfidence.High);
    else
      // Yes und Unsure sind oben ausgeschieden.
    end;
  end;

begin
  if ASource.Kind = TSyntaxKind.AnonymousMethod then
  begin
    CheckAnonymous(ASource, ATarget, ATargetName);
    Exit;
  end;
  if (ASource.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and (NotCalled(ASource, ATargetName) or
    OtherReferenceType(ASource, ATarget, ATargetName)) then
  begin
    Exit;
  end;
  if not RoutineCandidates(ASource, mCandidates) or
    not TProcShapes.AllCandidatesFail(ATarget, mCandidates, mVerdict) then
  begin
    Exit;
  end;
  if Length(mCandidates) = 1 then
  begin
    ReportSingle;
  end
  else if mVerdict.HasType then
  begin
    // Von den Überladungen passt keine: dcc nennt die Typen der ersten mit gleich vielen Parametern.
    Mismatch(ASource, mVerdict.Formal, mVerdict.Actual);
  end;
end;

procedure TTypeMismatchCheck.CheckAnonymous(ASource: TSyntaxNode; const ATarget: TProcShape;
  const ATargetName: string);
var
  mHeader, mFormal, mActual: string;
  mShape: TProcShape;
  mMatch: TProcMatch;
begin
  mHeader := AnonymousHeader(FScope, ASource);
  if not ATarget.Reference or not TProcShapes.ParseShape(mHeader, False, mShape) then
  begin
    Exit;
  end;
  mMatch := TProcShapes.ShapeKindMatch(ATarget, Default(TResolvedSymbol), mShape);
  if mMatch = TProcMatch.Yes then
  begin
    mMatch := TProcShapes.ParamTypesMatch(ATarget, mShape, mFormal, mActual);
  end;
  if mMatch in [TProcMatch.Parameters, TProcMatch.ParameterType] then
  begin
    FReport.Add(TTextRange.Create(ASource.StartPos, TTextPosition.Create(ASource.StartPos.Line,
      ASource.StartPos.Character + Length(ASource.Name))),
      cTexts[TTypeMismatchText.ReferenceParams].Fmt([ATargetName, mHeader]), TRuleConfidence.High);
  end;
end;

procedure TTypeMismatchCheck.CheckDefault(ANode: TSyntaxNode);
var
  mTypeNode, mValueNode: TSyntaxNode;
  mTarget, mSource: TValueType;
begin
  // Parameter: [Attribute] TypeReference Standardwert.
  if ANode.ChildCount < 2 then
  begin
    Exit;
  end;
  mTypeNode := ANode[ANode.ChildCount - 2];
  mValueNode := ANode[ANode.ChildCount - 1];
  if (mTypeNode.Kind <> TSyntaxKind.TypeReference) or not TExpressionTypes.IsExpression(mValueNode) then
  begin
    Exit;
  end;
  mTarget := TypeValueFrom(FLocal, Default(TResolvedSymbol), TIndexExtractor.TypeText(mTypeNode));
  if not mTarget.Known then
  begin
    Exit;
  end;
  mSource := ValueOf(mValueNode);
  if TTypeCompatibility.AssignIncompatible(mTarget, mSource) then
  begin
    Mismatch(mValueNode, mTarget.Name, ShownName(mSource));
  end;
end;

procedure TTypeMismatchCheck.CheckCall(ANode: TSyntaxNode);
var
  mCallee: TSyntaxNode;
  mCandidate: TResolvedSymbol;
  mShape: TProcShape;
  mUnit: TUnitIndex;
  mIndex: Integer;

  // Prüft Typumwandlungen und Intrinsics selbst; True mit dem einzigen Kandidaten einer Routine.
  function SingleRoutine(out ACandidate: TResolvedSymbol): Boolean;
  var
    mCandidates: TArray<TResolvedSymbol>;
  begin
    Result := False;
    if BuiltinCast(mCallee, ACandidate) then
    begin
      CheckCast(ANode, ACandidate);
      Exit;
    end;
    if IsIntrinsic(mCallee) then
    begin
      CheckIntrinsic(ANode, mCallee.Name);
      Exit;
    end;
    mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, mCallee);
    if (Length(mCandidates) > 0) and mCandidates[0].IsType then
    begin
      CheckCast(ANode, mCandidates[0]);
    end
    else if Length(mCandidates) = 1 then
    begin
      ACandidate := mCandidates[0];
      Result := TProcShapes.IsFixedRoutine(ACandidate) and FScope.DeclarationSure(ACandidate, mCallee) and
        not HiddenMember(mCallee, ACandidate);
    end;
  end;

  // Parameter von prozeduralem Typ (TProc<string>, TNotifyEvent): wie eine Zuweisung an ihn.
  function ProceduralArgument(AArgument: TSyntaxNode; const AParam: TSignatureParameter): Boolean;
  var
    mType: TResolvedSymbol;
    mTarget: TProcShape;
    mName: string;
  begin
    Result := FScope.Resolver.MemberNestedType(mCandidate, AParam.TypeName, mType) or
      FScope.Resolver.ResolveTypeTextFrom(mUnit, AParam.TypeName, mType);
    if not Result then
    begin
      // TProc<string> ohne RTL im Index (#2309).
      Result := RtlType(mUnit, AParam.TypeName, mType);
    end;
    Result := Result and ProceduralTarget(Default(TResolvedSymbol), mType, mTarget, mName);
    if Result and not MatchText(TProcShapes.NormalizedModifier(AParam.Modifier), ['var', 'out']) then
    begin
      CheckProcedural(TSyntaxNodes.Unparen(AArgument), mTarget, mName);
    end;
  end;

  // Variable, Feld oder Property von prozeduralem Typ (FOnTree(A, Refresh), #2309): Parameter aus dem Typ.
  function ProceduralCallee: Boolean;
  var
    mSymbol, mType: TResolvedSymbol;
    mFound: Boolean;
    mName: string;
  begin
    Result := FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, mCallee, mSymbol, mType, mFound) and
      not mSymbol.IsType and (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field,
      TIndexSymbolKind.Property_]);
    Result := Result and FScope.DeclarationSure(mSymbol, mCallee) and not HiddenMember(mCallee, mSymbol);
    Result := Result and DeclaredType(mSymbol, mType, mUnit) and ProceduralTarget(mSymbol, mType, mShape, mName);
    // Parametertypen gelten im prozeduralen Typ (auch dessen verschachtelte Nachbarn).
    mCandidate := mType;
  end;

  procedure CheckArgument(AArgument: TSyntaxNode; const AParam: TSignatureParameter);
  var
    mFormal, mActual: TValueType;
    mModifier: string;
  begin
    if (AParam.TypeName = '') or StartsText('array', Trim(AParam.TypeName)) or
      ProceduralArgument(AArgument, AParam) then
    begin
      Exit;
    end;
    mFormal := TypeValueFrom(mUnit, mCandidate, AParam.TypeName);
    if not mFormal.Known then
    begin
      Exit;
    end;
    mModifier := TProcShapes.NormalizedModifier(AParam.Modifier);
    if (mModifier = 'var') or (mModifier = 'out') then
    begin
      CheckVarArgument(AArgument, mFormal);
      Exit;
    end;
    mActual := ValueOf(AArgument);
    if TTypeCompatibility.AssignIncompatible(mFormal, mActual) then
    begin
      Mismatch(AArgument, mFormal.Name, ShownName(mActual));
    end;
  end;

begin
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  mCallee := ANode[0];
  mCandidate := Default(TResolvedSymbol);
  if not IsPlainCallee(mCallee) then
  begin
    Exit;
  end;
  if not ProceduralCallee then
  begin
    if not SingleRoutine(mCandidate) or not TProcShapes.ParseShape(StringReplace(mCandidate.Signature, 'constructor',
      'procedure', [rfIgnoreCase]), True, mShape) or not FScope.Resolver.DeclaringUnit(mCandidate, mUnit) then
    begin
      Exit;
    end;
  end;
  if ANode.ChildCount - 1 > Length(mShape.Params) then
  begin
    Exit;
  end;
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    CheckArgument(ANode[mIndex], mShape.Params[mIndex - 1]);
  end;
end;

procedure TTypeMismatchCheck.CheckIntrinsic(ANode: TSyntaxNode; const AName: string);
var
  mValue: TValueType;
begin
  if MatchText(AName, ['Inc', 'Dec']) and (ANode.ChildCount = 3) then
  begin
    mValue := ValueOf(ANode[2]);
    if (mValue.Kind = TValueKind.Builtin) and (mValue.Category in [TExpressionCategory.Float,
      TExpressionCategory.Currency_, TExpressionCategory.String_]) then
    begin
      FReport.Add(TTextRange.Create(ANode[2].StartPos, ANode[2].EndPos), cTexts[TTypeMismatchText.IncStep].Fmt([AName,
        ShortText(FScope, ANode[2]), mValue.Name]),
        TRuleConfidence.High);
    end;
  end
  else if SameText(AName, 'Ptr') and (ANode.ChildCount = 2) then
  begin
    mValue := ValueOf(ANode[1]);
    if (mValue.Kind = TValueKind.Builtin) and (mValue.Category = TExpressionCategory.String_) then
    begin
      FReport.Add(TTextRange.Create(ANode[1].StartPos, ANode[1].EndPos),
        cTexts[TTypeMismatchText.PtrArg].Fmt([ShortText(FScope, ANode[1]), mValue.Name]), TRuleConfidence.High);
    end;
  end;
end;

procedure TTypeMismatchCheck.CheckCast(ANode: TSyntaxNode; const AType: TResolvedSymbol);
var
  mTarget, mSource: TValueType;
  mWidth: Integer;
  mSigned, mInvalid: Boolean;
begin
  if (ANode.ChildCount <> 2) or not AType.Builtin then
  begin
    Exit;
  end;
  mTarget := TValueType.FromBuiltin(AType.Name);
  mSource := ValueOf(ANode[1]);
  if (mTarget.Kind <> TValueKind.Builtin) or (mSource.Kind <> TValueKind.Builtin) then
  begin
    Exit;
  end;
  TExpressionTypes.CategoryOf(mTarget.Name, mWidth, mSigned);
  // Ein langer String ist ein Zeiger: in Byte oder Word passt er auf keiner Plattform.
  mInvalid := (mTarget.Category = TExpressionCategory.Integer_) and (mWidth in [1, 2]) and
    TTypeCompatibility.IsLongString(mSource.Name);
  // Gleitkomma nach Ordinal geht nur über Round oder Trunc.
  mInvalid := mInvalid or ((mTarget.Category in [TExpressionCategory.Integer_, TExpressionCategory.Char_,
    TExpressionCategory.Boolean_]) and (mSource.Category = TExpressionCategory.Float));
  if mInvalid then
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
      cTexts[TTypeMismatchText.InvalidCast].Fmt([mSource.Name, mTarget.Name]), TRuleConfidence.High);
  end;
end;

procedure TTypeMismatchCheck.CheckVarArgument(AArgument: TSyntaxNode; const AFormal: TValueType);
var
  mArgument, mDecl: TSyntaxNode;
  mSymbol, mType: TResolvedSymbol;
  mFound: Boolean;
  mActual: TValueType;
begin
  mArgument := TSyntaxNodes.Unparen(AArgument);
  if not (mArgument.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) then
  begin
    Exit;
  end;
  if not FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, mArgument, mSymbol, mType, mFound) or not mFound or
    not (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field]) or
    not FScope.DeclarationSure(mSymbol, mArgument) or HiddenMember(mArgument, mSymbol) then
  begin
    Exit;
  end;
  // const-Parameter meldet invalid-var-argument (wie E2197).
  if mSymbol.IsParameter and (mSymbol.Kind = TResolvedKind.Local) then
  begin
    mDecl := DeclarationAt(FContext.Tree, mSymbol.SelectionRange.StartPos);
    if (mDecl = nil) or (mDecl.Kind <> TSyntaxKind.Parameter) or
      (mDecl.Modifier in [TParameterModifier.ConstParam, TParameterModifier.ConstRefParam]) then
    begin
      Exit;
    end;
  end;
  mActual := ValueOfSymbol(mSymbol, mType);
  if TTypeCompatibility.VarParamDiffers(AFormal, mActual) then
  begin
    FReport.Add(TTextRange.Create(mArgument.StartPos, mArgument.EndPos),
      cTexts[TTypeMismatchText.VarParamTypes].Fmt([AFormal.Name, mActual.Name]),
      TRuleConfidence.High);
  end;
end;

procedure TTypeMismatchCheck.CheckIndexer(ANode: TSyntaxNode);
var
  mSymbol, mType: TResolvedSymbol;
  mFound: Boolean;
  mUnit: TUnitIndex;
  mIndex: Integer;
  mFormal, mActual: TValueType;

  function Indexable: Boolean;
  begin
    Result := (ANode.ChildCount >= 2) and
      FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ANode, mSymbol, mType, mFound);
    Result := Result and (mSymbol.SymbolKind = TIndexSymbolKind.Property_) and (mSymbol.MaxArgs <> 0);
    Result := Result and (Length(mSymbol.ParamTypes) >= ANode.ChildCount - 1) and (Length(mSymbol.Overloads) = 0);
    Result := Result and FScope.DeclarationSure(mSymbol, ANode) and FScope.Resolver.DeclaringUnit(mSymbol, mUnit);
  end;

  // Überladene Array-Properties (zwei default-Properties bzw. gleiche Namen) wählt dcc nach den Argumenten.
  function SameIndexers: Integer;
  var
    mIndexSymbol: TIndexSymbol;
  begin
    Result := 0;
    for mIndexSymbol in mUnit.Symbols do
    begin
      if (mIndexSymbol.Kind = TIndexSymbolKind.Property_) and SameText(mIndexSymbol.Container, mSymbol.Container) and
        (SameText(mIndexSymbol.Name, mSymbol.Name) or (mSymbol.IsDefault and mIndexSymbol.IsDefault)) then
      begin
        Inc(Result);
      end;
    end;
  end;

begin
  if not Indexable or (SameIndexers <> 1) then
  begin
    Exit;
  end;
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    mFormal := TypeValueFrom(mUnit, mSymbol, mSymbol.ParamTypes[mIndex - 1]);
    mActual := ValueOf(ANode[mIndex]);
    if TTypeCompatibility.AssignIncompatible(mFormal, mActual) then
    begin
      Mismatch(ANode[mIndex], mFormal.Name, ShownName(mActual));
    end;
  end;
end;

procedure TTypeMismatchCheck.CheckBinary(ANode: TSyntaxNode);
var
  mOperator: string;
  mLeft, mRight: TValueType;
  mSymbol, mType: TResolvedSymbol;
  mFound: Boolean;
  mRightNode: TSyntaxNode;
begin
  if ANode.ChildCount <> 2 then
  begin
    Exit;
  end;
  mOperator := LowerCase(ANode.Name);
  if mOperator = 'is' then
  begin
    // X is Integer: rechts muss eine Klasse stehen.
    mRightNode := TSyntaxNodes.Unparen(ANode[1]);
    if (mRightNode.Kind = TSyntaxKind.Identifier) and not BuiltinCast(mRightNode, mSymbol) and
      not (FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, mRightNode, mSymbol, mType, mFound) and
      mSymbol.IsType) then
    begin
      Exit;
    end;
    if mSymbol.Builtin and IsDataCategory(TValueType.FromBuiltin(mSymbol.Name)) then
    begin
      FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
        cTexts[TTypeMismatchText.IsNeedsClass].Fmt([mSymbol.Name]), TRuleConfidence.High);
    end;
    Exit;
  end;
  mLeft := ValueOf(ANode[0]);
  mRight := ValueOf(ANode[1]);
  case TTypeCompatibility.OperatorFit(mOperator, mLeft, mRight) of
    TOperatorFit.NotApplicable:
      FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
        cTexts[TTypeMismatchText.OperatorBinary].Fmt([ANode.Name, mLeft.Name, mRight.Name]), TRuleConfidence.High);
    TOperatorFit.Incompatible:
      Mismatch(ANode, ShownName(mLeft), ShownName(mRight));
  else
    // Fits und Unknown: still.
  end;
end;

procedure TTypeMismatchCheck.CheckUnary(ANode: TSyntaxNode);
var
  mOperand: TValueType;
begin
  if (ANode.ChildCount <> 1) or (ANode.Name = '@') then
  begin
    Exit;
  end;
  mOperand := ValueOf(ANode[0]);
  if TTypeCompatibility.UnaryNotApplicable(ANode.Name, mOperand) then
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
      cTexts[TTypeMismatchText.OperatorUnary].Fmt([ANode.Name, mOperand.Name]), TRuleConfidence.High);
  end;
end;

procedure TTypeMismatchCheck.Run;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(FContext.Tree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      case mNode.Kind of
        // with verdeckt Namen über den Typ des Objekts; Assembler hat keine Pascal-Typen.
        TSyntaxKind.WithStatement, TSyntaxKind.AsmBlock:
          Continue;
        TSyntaxKind.AssignStatement:
          CheckAssignment(mNode);
        TSyntaxKind.Parameter:
          CheckDefault(mNode);
        TSyntaxKind.Call:
          CheckCall(mNode);
        TSyntaxKind.IndexAccess:
          CheckIndexer(mNode);
        TSyntaxKind.BinaryExpr:
          CheckBinary(mNode);
        TSyntaxKind.UnaryExpr:
          CheckUnary(mNode);
      else
        // Übrige Knoten nur durchlaufen.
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

{ TTypeMismatchRule }

function TTypeMismatchRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cTypeMismatchRuleId, TRuleSeverity.Error, cTexts[TTypeMismatchText.Title].Text);
end;

procedure TTypeMismatchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TTypeMismatchCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mCheck := TTypeMismatchCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterTypeMismatchRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TTypeMismatchRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.TypeMismatch', cTexts);

end.
