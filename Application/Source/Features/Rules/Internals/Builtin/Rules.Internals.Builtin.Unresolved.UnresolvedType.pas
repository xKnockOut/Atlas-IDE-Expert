/// <summary>Regel unresolved-type: Typ in einer Deklaration nicht gefunden.</summary>
/// <remarks>
/// Regel unresolved-type aus Rules.Internals.Builtin.Unresolved (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unresolved.UnresolvedType;

interface

uses
  Atlas.Common.Index.Contract,
  Rules.Contract;

type
  TUnresolvedTypeRule = class(TInterfacedObject, IRule, IRuleIndexDependency)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <inheritdoc/>
    function IndexDependency: TRuleIndexDependency;
    /// <summary>Units, die den Typ AName auf oberster Ebene deklarieren (bei AArity &gt; 0 mit so vielen
    /// Typparametern), ohne AOwnUnit und ohne Units, die eine andere Kandidatin im interface weiterreichen;
    /// sortiert.</summary>
    class function DeclaringUnits(const AIndex: ISymbolIndex; const AName, AOwnUnit: string;
      AArity: Integer): TArray<string>; static;
  end;

implementation

uses
  Rules.Internals.IncludeConfidence,
  Atlas.Common.Documents.Contract,
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.SystemIntrinsics,
  Atlas.Common.Checks.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Unresolved.Shared,
  System.Generics.Collections;

/// <summary>AUnits und dahinter die Units, in denen die IDE den Typ ABare kennt, ohne Doppelte und ohne AOwnUnit.
/// </summary>
function WithIdeUnits(const AIdeTypes: ICheckIdeTypes; const ABare, AOwnUnit: string;
  const AUnits: TArray<string>): TArray<string>;
var
  mUnit: string;
begin
  Result := AUnits;
  if AIdeTypes = nil then
  begin
    Exit;
  end;
  for mUnit in AIdeTypes.UnitsOf(ABare) do
  begin
    if not SameText(mUnit, AOwnUnit) and (IndexText(mUnit, Result) < 0) then
    begin
      Result := Result + [mUnit];
    end;
  end;
end;

const
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];

/// <summary>Meldung für einen Namen, der keinen Typ bezeichnet, mit dem Code von Delphi 13 (#1382).</summary>
function NotATypeMessage(const AName: string; AQualified: Boolean; AKind: TIndexSymbolKind): string;
begin
  if AQualified then
  begin
    Result := cTexts[TUnresolvedText.NotType].Fmt([AName]);
  end
  else if AKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine] then
  begin
    Result := cTexts[TUnresolvedText.RoutineNotType].Fmt([AName]);
  end
  else if AKind in [TIndexSymbolKind.EnumMember, TIndexSymbolKind.Constant] then
  begin
    Result := cTexts[TUnresolvedText.ConstantNotType].Fmt([AName, AName]);
  end
  else
  begin
    Result := cTexts[TUnresolvedText.NotType].Fmt([AName]);
  end;
end;

{ TUnresolvedTypeRule }
function TUnresolvedTypeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('unresolved-type', TRuleSeverity.Error, cTexts[TUnresolvedText.TypeTitle].Text);
end;

/// <summary>Zahl der Typparameter von ASymbol.</summary>
function TypeArity(const ASymbol: TIndexSymbol): Integer;
begin
  Result := 0;
  if ASymbol.TypeParams <> '' then
  begin
    Result := Length(ASymbol.TypeParams.Split([',']));
  end;
end;

/// <summary>Ist ALocation ein Typ im interface einer anderen Unit als AOwnUnit mit AArity Typparametern?</summary>
function IsForeignType(const ALocation: TSymbolLocation; const AOwnUnit: string; AArity: Integer): Boolean;
begin
  Result := (ALocation.Symbol.Container = '') and (ALocation.Symbol.Kind in cTypeKinds) and
    ALocation.Symbol.InInterface;
  Result := Result and not SameText(ALocation.UnitName, AOwnUnit) and (TypeArity(ALocation.Symbol) = AArity);
end;

class function TUnresolvedTypeRule.DeclaringUnits(const AIndex: ISymbolIndex; const AName, AOwnUnit: string;
  AArity: Integer): TArray<string>;
var
  mCandidates: TList<string>;
  mLocation: TSymbolLocation;
begin
  Result := nil;
  if AIndex = nil then
  begin
    Exit;
  end;
  mCandidates := TList<string>.Create;
  try
    for mLocation in AIndex.FindSymbols(AName) do
    begin
      if IsForeignType(mLocation, AOwnUnit, AArity) and not mCandidates.Contains(mLocation.UnitName) then
      begin
        mCandidates.Add(mLocation.UnitName);
      end;
    end;
    // Fassade vor Quelle wie bei unresolved-attribute.
    Result := WithoutForwarders(AIndex, mCandidates);
  finally
    mCandidates.Free;
  end;
end;

/// <summary>Zahl der Typargumente der Typreferenz ANode.</summary>
function GenericArity(ANode: TSyntaxNode): Integer;
var
  mArgs: TSyntaxNode;
begin
  Result := 0;
  mArgs := ANode.FindChild(TSyntaxKind.GenericArgs);
  if mArgs <> nil then
  begin
    Result := mArgs.ChildCount;
  end;
end;

/// <summary>Ist ANode keine Typreferenz im Sinn der Regel? Der Anfang eines Teilbereichs (MinWert..MaxWert) ist
/// ein Ausdruck, kein Typ.</summary>
function IgnoredReference(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Name = '') or MatchText(ANode.Name, ['string', 'file', 'const']) or
    ((ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.SubrangeType));
end;

/// <summary>Bereich des Namens selbst, ohne Typargumente.</summary>
function ReferenceNameRange(ANode: TSyntaxNode): TTextRange;
begin
  Result := TTextRange.Create(ANode.StartPos, TTextPosition.Create(ANode.StartPos.Line,
    ANode.StartPos.Character + Length(ANode.Name)));
end;

/// <summary>Meldung für den nicht deklarierten Typ ANode mit den Kandidaten AUnits.</summary>
function MissingTypeMessage(ANode: TSyntaxNode; const AUnits: TArray<string>): string;
begin
  Result := cTexts[TUnresolvedText.TypeUndeclared].Fmt([ANode.Name]);
  if Length(AUnits) = 1 then
  begin
    Result := Result + cTexts[TUnresolvedText.MissingInUses].Fmt([AUnits[0]]);
  end
  else if Length(AUnits) > 1 then
  begin
    Result := Result + cTexts[TUnresolvedText.TypeCandidates].Fmt([Alternatives(AUnits)]);
  end;
  // Ziel eines Zeigertyps (PFoo = ^TFoo) meldet der Compiler als undefinierten Typ.
  if (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.PointerType) then
  begin
    Result := Result + cTexts[TUnresolvedText.LikeE2564].Text;
  end
  else
  begin
    Result := Result + cTexts[TUnresolvedText.LikeE2003].Text;
  end;
end;

/// <summary>Ist der gefundene Name AResolved ein Wert statt eines Typs (Variable, Konstante, Routine)? Lokale
/// Namen zählen nicht: In hWnd: HWND meint HWND den Typ, der Parametername gilt dort noch nicht (Watchdog,
/// KeyHook).</summary>
function IsValueSymbol(const AResolved: TResolvedSymbol): Boolean;
begin
  Result := (AResolved.Kind = TResolvedKind.Symbol) and not AResolved.IsType;
  Result := Result and (AResolved.SymbolKind in [TIndexSymbolKind.EnumMember, TIndexSymbolKind.Constant,
    TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_, TIndexSymbolKind.Method,
    TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine]);
end;

type
  /// <summary>Ein Lauf von unresolved-type über eine Datei.</summary>
  TUnresolvedTypeCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FResolver: TNameResolver;
    FLines: TArray<Boolean>;
    FLineBreak: string;
    FOwnUnit: string;
    // Units aus den uses-Listen der Datei, für die Typen der IDE.
    FUsed: TArray<string>;
    FLevel: TRuleConfidence;
    // Typnamen und Typparameter der Datei: gelten als bekannt.
    FDeclared: TDictionary<string, Boolean>;
    procedure CollectNode(ANode: TSyntaxNode);
    procedure Collect(ARoot: TSyntaxNode);
    function NestedSomewhere(const AName: string): Boolean;
    function KnownName(const ABare: string): Boolean;
    function Unclear(ANode: TSyntaxNode; const ABare: string): Boolean;
    procedure CheckReference(ANode: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TUnresolvedTypeCheck }
constructor TUnresolvedTypeCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FDeclared := TDictionary<string, Boolean>.Create;
  FResolver := TNameResolver.Create(AContext.Index, AContext.EnsureUnit, AContext.TreeUnits);
end;

destructor TUnresolvedTypeCheck.Destroy;
begin
  FResolver.Free;
  FDeclared.Free;
  inherited Destroy;
end;

procedure TUnresolvedTypeCheck.CollectNode(ANode: TSyntaxNode);
var
  mIndex: Integer;
begin
  if (ANode.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.ForwardType]) and (ANode.Name <> '') then
  begin
    FDeclared.AddOrSetValue(LowerCase(ANode.Name), True);
  end
  else if ANode.Kind = TSyntaxKind.GenericParams then
  begin
    for mIndex := 0 to ANode.ChildCount - 1 do
    begin
      FDeclared.AddOrSetValue(LowerCase(ANode[mIndex].Name), True);
    end;
  end;
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TUnresolvedTypeCheck.Collect(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      CollectNode(mNode);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Kennt der Index AName als verschachtelten Typ (geerbte innere Typen sind ohne Präfix sichtbar)?
/// </summary>
function TUnresolvedTypeCheck.NestedSomewhere(const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
begin
  for mLocation in FContext.Index.FindSymbols(AName) do
  begin
    if (mLocation.Symbol.Container <> '') and (mLocation.Symbol.Kind in cTypeKinds) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Typen, die der Compiler kennt, ohne dass System.pas sie deklariert (TextFile, Real48 …, #1382), und
/// Typen der Datei.</summary>
function TUnresolvedTypeCheck.KnownName(const ABare: string): Boolean;
begin
  Result := TResolverText.IsBuiltinTypeName(ABare) or TSystemIntrinsics.IsType(ABare) or
    FDeclared.ContainsKey(LowerCase(ABare));
end;

/// <summary>Kann die Regel nicht sicher sagen, dass der Typ fehlt?</summary>
function TUnresolvedTypeCheck.Unclear(ANode: TSyntaxNode; const ABare: string): Boolean;
begin
  Result := FResolver.HasUnknownAncestor or FResolver.IsUnitPrefix(ANode.Name) or NestedSomewhere(ABare);
end;

procedure TUnresolvedTypeCheck.CheckReference(ANode: TSyntaxNode);
var
  mNames, mUnits: TArray<string>;
  mBare: string;
  mResolved: TResolvedSymbol;
  mRange: TTextRange;
begin
  if IgnoredReference(ANode) then
  begin
    Exit;
  end;
  mNames := ANode.Name.Split(['.']);
  mBare := mNames[High(mNames)];
  if KnownName(mBare) then
  begin
    Exit;
  end;
  mResolved := FResolver.ResolveChain(FContext.Tree, FContext.RelativePath, mNames, ANode.StartOffset);
  mRange := ReferenceNameRange(ANode);
  // Gefunden, aber kein Typ: Variable, Konstante, Routine.
  if mResolved.Found and IsValueSymbol(mResolved) then
  begin
    FReport.Add(mRange, NotATypeMessage(ANode.Name, Length(mNames) > 1, mResolved.SymbolKind), FLevel);
  end;
  if mResolved.Found or Unclear(ANode, mBare) or
    IdeDeclares(FContext.IdeTypes, mNames, FUsed, FContext.Namespaces) then
  begin
    Exit;
  end;
  mUnits := nil;
  if Length(mNames) = 1 then
  begin
    mUnits := WithIdeUnits(FContext.IdeTypes, mBare, FOwnUnit,
      TUnresolvedTypeRule.DeclaringUnits(FContext.Index, mBare, FOwnUnit, GenericArity(ANode)));
  end;
  FReport.Add(mRange, MissingTypeMessage(ANode, mUnits), FLevel, UsesFixes(FContext.Tree.Tokens, ANode.StartOffset,
    mUnits, FLineBreak));
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TUnresolvedTypeCheck.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind in [TSyntaxKind.AsmBlock, TSyntaxKind.WithStatement, TSyntaxKind.Error] then
      begin
        Continue;
      end;
      if (mNode.Kind = TSyntaxKind.TypeReference) and not InCondition(FLines, mNode.StartPos.Line) then
      begin
        CheckReference(mNode);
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

procedure TUnresolvedTypeCheck.Run;
begin
  FLines := ConditionalLines(FContext.Tree.Tokens);
  FLineBreak := TTextLines.LineBreakOf(FContext.Text);
  FOwnUnit := TPascalUses.OwnName(FContext.Tree.Tokens);
  FUsed := TPascalUses.UsedUnits(FContext.Tree.Tokens);
  // Mit Include-Dateien kann der Typ dort deklariert sein.
  FLevel := IncludeConfidence(FContext.Tree.Tokens);
  Collect(FContext.Tree.Root);
  FResolver.Namespaces := FContext.Namespaces;
  FResolver.PinTree(FContext.Tree, FContext.RelativePath);
  try
    Visit(FContext.Tree.Root);
  finally
    FResolver.UnpinTree;
  end;
end;

function TUnresolvedTypeRule.IndexDependency: TRuleIndexDependency;
begin
  Result := TRuleIndexDependency.Silent;
end;

procedure TUnresolvedTypeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TUnresolvedTypeCheck;
begin
  if not NamesCheckable(AContext) then
  begin
    Exit;
  end;
  mCheck := TUnresolvedTypeCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

end.
