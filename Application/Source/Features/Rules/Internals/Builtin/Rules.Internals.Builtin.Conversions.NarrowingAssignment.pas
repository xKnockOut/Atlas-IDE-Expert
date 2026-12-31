/// <summary>Regel narrowing-assignment: Zuweisung an einen schmaleren Zahltyp.</summary>
/// <remarks>
/// Regel narrowing-assignment aus Rules.Internals.Builtin.Conversions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Conversions.NarrowingAssignment;

interface

uses
  System.SysUtils,
  Rules.Contract;

const
  cNarrowingAssignmentRuleId = 'narrowing-assignment';

type
  TNarrowingAssignmentRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Einheitlicher Name eines eingebauten Zahltyps (LongInt → integer, DWORD → cardinal, Real →
    /// double); sonst der Name in Kleinbuchstaben ohne "System.".</summary>
    class function CanonicalTypeName(const ATypeName: string): string; static;
    /// <summary>Vorgabe der Option types: Int64>Integer und NativeInt>Integer.</summary>
    class function DefaultTypes: TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Rules.Internals.Registry,
  System.StrUtils,
  Rules.Internals.Derived,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Conversions.Shared,
  System.Generics.Collections,
  Atlas.Common.Semantics.OrdinalConstants,
  Rules.Internals.Builtin.Constants.Types,
  Atlas.Common.Severity.Contract;

{ TNarrowingAssignmentRule }
function TNarrowingAssignmentRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cNarrowingAssignmentRuleId, TRuleSeverity.Warning,
    cTexts[TConstantsConversionsText.LossTitle].Text);
end;

class function TNarrowingAssignmentRule.CanonicalTypeName(const ATypeName: string): string;
begin
  Result := Rules.Internals.Builtin.Constants.Types.CanonicalTypeName(ATypeName);
end;

class function TNarrowingAssignmentRule.DefaultTypes: TArray<string>;
begin
  Result := ['Int64>Integer', 'NativeInt>Integer'];
end;

/// <summary>Ist der einheitliche Typname ein Gleitkommatyp?</summary>
function IsFloatName(const ACanonical: string): Boolean;
begin
  Result := (ACanonical = 'single') or (ACanonical = 'double') or (ACanonical = 'extended') or
    (ACanonical = 'real48') or (ACanonical = 'comp') or (ACanonical = 'currency');
end;

/// <summary>Breite eines ganzzahligen Typs für Rechnungen: 0 = kein ganzzahliger Typ, 32 = bis 32 Bit,
/// 48 = NativeInt/NativeUInt (plattformabhängig), 64 = Int64/UInt64.</summary>
function IntegerWidth(const ACanonical: string): Integer;
begin
  Result := 0;
  if (ACanonical = 'int64') or (ACanonical = 'uint64') then
  begin
    Result := 64;
  end
  else if (ACanonical = 'nativeint') or (ACanonical = 'nativeuint') then
  begin
    Result := 48;
  end
  else if IntegerKindOf(ACanonical).Bits > 0 then
  begin
    Result := 32;
  end;
end;

type
  /// <summary>Typ eines Ausdrucks: einheitlicher Name und Name wie deklariert.</summary>
  TNumericType = record
    Canonical: string;
    Display: string;
  end;

/// <summary>Hängt der Typ von ANode von seinen Operanden ab (Klammer, Vorzeichen, ganzzahlige Rechnung)?</summary>
function TypeFollowsOperands(ANode: TSyntaxNode): Boolean;
begin
  case ANode.Kind of
    TSyntaxKind.ParenExpr:
      Result := ANode.ChildCount = 1;
    TSyntaxKind.UnaryExpr:
      Result := (ANode.ChildCount = 1) and MatchStr(ANode.Name, ['-', '+']);
    TSyntaxKind.BinaryExpr:
      Result := (ANode.ChildCount = 2) and MatchText(ANode.Name, ['+', '-', '*', 'div', 'mod', 'and', 'or', 'xor']);
  else
    Result := False;
  end;
end;

/// <summary>Typ einer ganzzahligen Rechnung aus den bekannten Typen der Operanden; die breitere Seite bestimmt
/// ihn.</summary>
function ArithmeticType(ANode: TSyntaxNode; AKnown: TDictionary<TSyntaxNode, TNumericType>;
  out AType: TNumericType): Boolean;
var
  mLeft, mRight: TNumericType;
begin
  AType := Default(TNumericType);
  Result := TypeFollowsOperands(ANode) and AKnown.TryGetValue(ANode[0], mLeft) and
    AKnown.TryGetValue(ANode[1], mRight) and (IntegerWidth(mLeft.Canonical) > 0) and
    (IntegerWidth(mRight.Canonical) > 0);
  if not Result then
  begin
    Exit;
  end;
  AType := mLeft;
  if IntegerWidth(mRight.Canonical) > IntegerWidth(mLeft.Canonical) then
  begin
    AType := mRight;
  end;
end;

/// <summary>Paare "quelle>ziel" aus APairs in einheitlichen Namen nach ATarget; liefert die Quelltypen.</summary>
function ReadPairs(const APairs: TArray<string>; ATarget: TDictionary<string, Boolean>): TArray<string>;
var
  mPair, mSourceName, mTargetName: string;
  mSeparator, mCount: Integer;
begin
  SetLength(Result, Length(APairs));
  mCount := 0;
  for mPair in APairs do
  begin
    mSeparator := Pos('>', mPair);
    mSourceName := CanonicalTypeName(Copy(mPair, 1, mSeparator - 1));
    mTargetName := CanonicalTypeName(Copy(mPair, mSeparator + 1, MaxInt));
    if (mSeparator > 0) and (mSourceName <> '') and (mTargetName <> '') then
    begin
      ATarget.AddOrSetValue(mSourceName + '>' + mTargetName, True);
      Result[mCount] := mSourceName;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

const
  cMaxValueText = 30;

type
  /// <summary>Ein Lauf von TNarrowingAssignmentRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TNarrowingAssignmentScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FFileName: string;
    FResolver: TNameResolver;
    FCache: IRuleDerivedCache;
    FSources: TTypedNames;
    FPairs: TDictionary<string, Boolean>;
    function NodeText(ANode: TSyntaxNode): string;
    procedure EnsureResolver;
    function Canonical(const ATypeName: string; const ATypeInfo: TResolvedSymbol; ATypeFound: Boolean): string;
    function NamedType(ANode: TSyntaxNode; out AType: TNumericType): Boolean;
    function LiteralType(ANode: TSyntaxNode; out AType: TNumericType): Boolean;
    function KnownType(ANode: TSyntaxNode; AKnown: TDictionary<TSyntaxNode, TNumericType>;
      out AType: TNumericType): Boolean;
    function ExpressionType(ANode: TSyntaxNode; out ACanonical, ADisplay: string): Boolean;
    function MaySource(ANode: TSyntaxNode): Boolean;
    function DeclarationTypeNode(const ASymbol: TResolvedSymbol): TSyntaxNode;
    procedure Report(AValue: TSyntaxNode; const ATargetDisplay, ATargetCanonical: string;
      ATargetTypeNode: TSyntaxNode);
    procedure CheckAssignment(ANode: TSyntaxNode);
    procedure CheckInlineVar(ANode: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TNarrowingAssignmentScan }
constructor TNarrowingAssignmentScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TNarrowingAssignmentScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

procedure TNarrowingAssignmentScan.EnsureResolver;
begin
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  TRuleDerived.EnsurePinnedResolver(FCache, FResolver, FContext, FFileName);
end;

/// <summary>Einheitlicher Name des Typs ATypeName; eigene Aliase über den aufgelösten Typ
/// (ATypeInfo aus NodeType bzw. ResolveType).</summary>
function TNarrowingAssignmentScan.Canonical(const ATypeName: string; const ATypeInfo: TResolvedSymbol;
  ATypeFound: Boolean): string;
var
  mBody: string;
begin
  Result := TNarrowingAssignmentRule.CanonicalTypeName(ATypeName);
  if (IntegerWidth(Result) > 0) or IsFloatName(Result) or not ATypeFound then
  begin
    Exit;
  end;
  // Aufgelöst ist entweder der Zieltyp selbst (Integer) oder der Alias mit Signatur (TZahl = Integer).
  mBody := TNarrowingAssignmentRule.CanonicalTypeName(ATypeInfo.Name);
  if (IntegerWidth(mBody) = 0) and not IsFloatName(mBody) then
  begin
    mBody := TNarrowingAssignmentRule.CanonicalTypeName(TypeBodyOf(ATypeInfo.Signature));
  end;
  if (IntegerWidth(mBody) > 0) or IsFloatName(mBody) then
  begin
    Result := mBody;
  end;
end;

/// <summary>Typ eines Namens, Aufrufs oder Elements mit sicher bekanntem Zahltyp.</summary>
function TNarrowingAssignmentScan.NamedType(ANode: TSyntaxNode; out AType: TNumericType): Boolean;
var
  mSymbol, mTypeInfo: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  AType := Default(TNumericType);
  EnsureResolver;
  Result := FResolver.NodeType(FContext.Tree, FFileName, ANode, mSymbol, mTypeInfo, mTypeFound) and
    (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_,
    TIndexSymbolKind.Method, TIndexSymbolKind.Routine, TIndexSymbolKind.Constant]) and (mSymbol.TypeName <> '');
  if Result then
  begin
    AType.Canonical := Canonical(mSymbol.TypeName, mTypeInfo, mTypeFound);
    AType.Display := mSymbol.TypeName;
    Result := (IntegerWidth(AType.Canonical) > 0) or IsFloatName(AType.Canonical);
  end;
end;

/// <summary>Kleine ganze Zahl innerhalb einer Rechnung: Integer, sie ändert die Breite nicht.</summary>
function TNarrowingAssignmentScan.LiteralType(ANode: TSyntaxNode; out AType: TNumericType): Boolean;
var
  mValue: Int64;
begin
  AType := Default(TNumericType);
  Result := TOrdinalConstants.Evaluate(NodeText(ANode), nil, mValue) and (mValue >= Low(Integer)) and
    (mValue <= High(Integer));
  if Result then
  begin
    AType.Canonical := 'integer';
    AType.Display := 'Integer';
  end;
end;

/// <summary>Typ von ANode, wenn die Typen der Operanden schon in AKnown stehen.</summary>
function TNarrowingAssignmentScan.KnownType(ANode: TSyntaxNode; AKnown: TDictionary<TSyntaxNode, TNumericType>;
  out AType: TNumericType): Boolean;
begin
  AType := Default(TNumericType);
  case ANode.Kind of
    TSyntaxKind.ParenExpr, TSyntaxKind.UnaryExpr:
      Result := TypeFollowsOperands(ANode) and AKnown.TryGetValue(ANode[0], AType);
    TSyntaxKind.Literal:
      Result := LiteralType(ANode, AType);
    TSyntaxKind.BinaryExpr:
      Result := ArithmeticType(ANode, AKnown, AType);
    TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.Call, TSyntaxKind.IndexAccess:
      Result := NamedType(ANode, AType);
  else
    Result := False;
  end;
end;

/// <summary>Typ des Ausdrucks ANode: Operand mit sicher bekanntem Typ oder ganzzahlige Rechnung daraus.
/// ADisplay ist der Typ wie deklariert; False, wenn er nicht sicher bekannt ist.</summary>
function TNarrowingAssignmentScan.ExpressionType(ANode: TSyntaxNode; out ACanonical, ADisplay: string): Boolean;
var
  mEntry: TSyntaxPostOrderEntry;
  mType: TNumericType;
  mPending: TStack<TSyntaxPostOrderEntry>;
  mKnown: TDictionary<TSyntaxNode, TNumericType>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Nachordnung, die Operanden zuerst; lange Rechenketten ergeben
  // sehr tiefe Bäume. Bekannte Typen stehen in mKnown, unbekannte fehlen dort.
  mPending := TStack<TSyntaxPostOrderEntry>.Create;
  mKnown := TDictionary<TSyntaxNode, TNumericType>.Create;
  try
    mPending.Push(TSyntaxPostOrderEntry.Create(ANode, False));
    while mPending.Count > 0 do
    begin
      mEntry := mPending.Pop;
      if not mEntry.Done then
      begin
        PushPostOrder(mPending, mEntry.Node, TypeFollowsOperands(mEntry.Node));
      end
      else if KnownType(mEntry.Node, mKnown, mType) then
      begin
        mKnown.AddOrSetValue(mEntry.Node, mType);
      end;
    end;
    Result := mKnown.TryGetValue(ANode, mType);
    ACanonical := mType.Canonical;
    ADisplay := mType.Display;
  finally
    mKnown.Free;
    mPending.Free;
  end;
end;

/// <summary>Kann der Ausdruck einen Quelltyp aus den Paaren haben (Vorfilter ohne Namensauflösung)?</summary>
function TNarrowingAssignmentScan.MaySource(ANode: TSyntaxNode): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.Call,
        TSyntaxKind.IndexAccess] then
      begin
        if FSources.Suspect(OperandName(mNode)) then
        begin
          Exit(True);
        end;
      end
      else if mNode.Kind in [TSyntaxKind.ParenExpr, TSyntaxKind.UnaryExpr, TSyntaxKind.BinaryExpr] then
      begin
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Typknoten der Deklaration des Ziels in dieser Datei (einzelne Variable oder einzelnes Feld);
/// nil, wenn die Deklaration woanders steht oder mehrere Namen teilt.</summary>
function TNarrowingAssignmentScan.DeclarationTypeNode(const ASymbol: TResolvedSymbol): TSyntaxNode;
var
  mFound: TSyntaxNode;

  procedure Search(ARoot: TSyntaxNode);
  var
    mIndex: Integer;
    mNode: TSyntaxNode;
    mPending: TStack<TSyntaxNode>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ARoot);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if (mNode.Kind in [TSyntaxKind.VarDecl, TSyntaxKind.Field, TSyntaxKind.InlineVar]) and
          (mNode.ChildCount > 0) and SameText(mNode.Name, ASymbol.Name) and
          (mNode.StartPos.Line = ASymbol.SelectionRange.StartPos.Line) and
          (mNode[0].Kind = TSyntaxKind.TypeReference) then
        begin
          mFound := mNode[0];
          Exit;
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

begin
  mFound := nil;
  if (ASymbol.FileName = '') or TPathKeys.Same(ASymbol.FileName, FFileName) or
    SameText(ExtractFileName(ASymbol.FileName), ExtractFileName(FFileName)) then
  begin
    Search(FContext.Tree.Root);
  end;
  Result := mFound;
end;

procedure TNarrowingAssignmentScan.Report(AValue: TSyntaxNode; const ATargetDisplay, ATargetCanonical: string;
  ATargetTypeNode: TSyntaxNode);
var
  mSourceCanonical, mSourceDisplay, mValueText, mCodeSuffix, mMessage: string;
  mFixes: TArray<TRuleFix>;
begin
  if not MaySource(AValue) or not ExpressionType(AValue, mSourceCanonical, mSourceDisplay) or
    not FPairs.ContainsKey(mSourceCanonical + '>' + ATargetCanonical) then
  begin
    Exit;
  end;
  mCodeSuffix := '';
  if IsFloatName(ATargetCanonical) then
  begin
    if (mSourceCanonical = 'extended') and (ATargetCanonical = 'double') then
    begin
      mCodeSuffix := cTexts[TConstantsConversionsText.LikeW1066].Text;
    end
    else
    begin
      mCodeSuffix := cTexts[TConstantsConversionsText.LikeW1072].Text;
    end;
  end;
  mValueText := NodeText(AValue);
  if (Length(mValueText) > cMaxValueText) or (Pos(#10, mValueText) > 0) then
  begin
    mValueText := cTexts[TConstantsConversionsText.TheValue].Text;
  end;
  mMessage := cTexts[TConstantsConversionsText.MayLose].Fmt([mValueText, mSourceDisplay, ATargetDisplay,
    mCodeSuffix]);
  mFixes := [TRuleFix.Create(cTexts[TConstantsConversionsText.CastExplicitly].Fmt([ATargetDisplay]),
    [TTextEdit.Create(TTextRange.Create(AValue.StartPos, AValue.EndPos),
    ATargetDisplay + '(' + NodeText(AValue) + ')')])];
  if ATargetTypeNode <> nil then
  begin
    mFixes := mFixes + [TRuleFix.Create(cTexts[TConstantsConversionsText.WidenTarget].Fmt([mSourceDisplay]),
      [TTextEdit.Create(TTextRange.Create(ATargetTypeNode.StartPos, ATargetTypeNode.EndPos), mSourceDisplay)])];
  end;
  FReport.Add(TTextRange.Create(AValue.StartPos, AValue.EndPos), mMessage, TRuleConfidence.Medium, mFixes);
end;

procedure TNarrowingAssignmentScan.CheckAssignment(ANode: TSyntaxNode);
var
  mSymbol, mTypeInfo: TResolvedSymbol;
  mTypeFound: Boolean;
  mTarget: string;
begin
  if (ANode.ChildCount <> 2) or not MaySource(ANode[1]) then
  begin
    Exit;
  end;
  EnsureResolver;
  if not (ANode[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess]) or
    not FResolver.NodeType(FContext.Tree, FFileName, ANode[0], mSymbol, mTypeInfo, mTypeFound) or
    not (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field,
    TIndexSymbolKind.Property_]) or (mSymbol.TypeName = '') then
  begin
    Exit;
  end;
  mTarget := Canonical(mSymbol.TypeName, mTypeInfo, mTypeFound);
  if (ANode[0].Kind = TSyntaxKind.Identifier) and not mSymbol.IsParameter then
  begin
    Report(ANode[1], mSymbol.TypeName, mTarget, DeclarationTypeNode(mSymbol));
  end
  else
  begin
    Report(ANode[1], mSymbol.TypeName, mTarget, nil);
  end;
end;

procedure TNarrowingAssignmentScan.CheckInlineVar(ANode: TSyntaxNode);
var
  mTypeInfo: TResolvedSymbol;
  mTypeName: string;
begin
  if (ANode.ChildCount <> 2) or (ANode[0].Kind <> TSyntaxKind.TypeReference) or (Pos(',', ANode.Name) > 0) or
    not MaySource(ANode[1]) then
  begin
    Exit;
  end;
  EnsureResolver;
  mTypeName := NodeText(ANode[0]);
  mTypeInfo := FResolver.ResolveType(FContext.Tree, FFileName, ANode[0].StartPos);
  Report(ANode[1], mTypeName, Canonical(mTypeName, mTypeInfo, mTypeInfo.Found), ANode[0]);
end;

procedure TNarrowingAssignmentScan.Visit(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.AssignStatement then
      begin
        CheckAssignment(mNode);
      end
      else if mNode.Kind = TSyntaxKind.InlineVar then
      begin
        CheckInlineVar(mNode);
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

procedure TNarrowingAssignmentScan.Run;
var
  mSourceNames: TArray<string>;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FFileName := FContext.ResolverFileName;
  FPairs := TDictionary<string, Boolean>.Create;
  FResolver := nil;
  FSources := nil;
  try
    mSourceNames := ReadPairs(TRuleOptions.Strings(FContext.Options, 'types', TNarrowingAssignmentRule.DefaultTypes),
      FPairs);
    if FPairs.Count = 0 then
    begin
      Exit;
    end;
    FSources := TTypedNames.Create(FContext, mSourceNames);
    Visit(FContext.Tree.Root);
  finally
    if FResolver <> nil then
    begin
      FResolver.UnpinTree;
    end;
    FSources.Free;
    FPairs.Free;
  end;
end;

procedure TNarrowingAssignmentRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TNarrowingAssignmentScan;
begin
  mScan := TNarrowingAssignmentScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
