/// <summary>Regel unresolved-attribute: Attribut nicht gefunden und still ignoriert.</summary>
/// <remarks>
/// Regel unresolved-attribute aus Rules.Internals.Builtin.Unresolved (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unresolved.UnresolvedAttribute;

interface

uses
  Atlas.Common.Index.Contract,
  Rules.Contract;

type
  TUnresolvedAttributeRule = class(TInterfacedObject, IRule, IRuleIndexDependency)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <inheritdoc/>
    function IndexDependency: TRuleIndexDependency;
    /// <summary>Units, die AName bzw. ANameAttribute als Typ deklarieren, ohne die, die eine andere Kandidaten-Unit
    /// im interface einbindet und weiterreicht; sortiert.</summary>
    class function DeclaringUnits(const AIndex: ISymbolIndex; const AName: string): TArray<string>; static;
  end;

implementation

uses
  Rules.Internals.IncludeConfidence,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Derived,
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DirectiveNames,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Attributes,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Unresolved.Shared,
  System.Generics.Collections;

const
  // Attribute, die der Compiler selbst kennt (System); sie fehlen in einem unvollständigen Index.
  cCompilerAttributes: array[0..8] of string = ('Weak', 'Unsafe', 'Ref', 'Volatile', 'Align', 'HPPGEN', 'HFA',
    'Stored', 'Result');
  // DUnitX-Attribute: ohne sie laufen die Tests nicht. Unit, falls DUnitX nicht im Index steht.
  cDUnitXAttributes: array[0..16] of string = ('TestFixture', 'Test', 'TestCase', 'Setup', 'TearDown',
    'SetupFixture', 'TearDownFixture', 'Ignore', 'Category', 'WillRaise', 'WillRaiseAny', 'RepeatTest', 'MaxTime',
    'TestCaseProvider', 'TestInOwnThread', 'IgnoreMemoryLeaks', 'AutoNameTestCase');
  cDUnitXUnit = 'DUnitX.TestFramework';

{ TUnresolvedAttributeRule }
function TUnresolvedAttributeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('unresolved-attribute', TRuleSeverity.Error,
    cTexts[TUnresolvedText.AttributeTitle].Text);
end;

/// <summary>Ist ALocation ein Typ auf oberster Ebene, der eine Attributklasse sein kann?</summary>
function IsAttributeType(const ALocation: TSymbolLocation): Boolean;
begin
  Result := (ALocation.Symbol.Container = '') and (ALocation.Symbol.Kind in [TIndexSymbolKind.ClassType,
    TIndexSymbolKind.TypeAlias]);
end;

class function TUnresolvedAttributeRule.DeclaringUnits(const AIndex: ISymbolIndex; const AName: string): TArray<string>;
var
  mCandidates: TList<string>;
  mLocation: TSymbolLocation;
  mName: string;
begin
  Result := nil;
  if AIndex = nil then
  begin
    Exit;
  end;
  mCandidates := TList<string>.Create;
  try
    for mName in TAttributes.ClassNames(AName) do
    begin
      for mLocation in AIndex.FindSymbols(mName) do
      begin
        if IsAttributeType(mLocation) and not mCandidates.Contains(mLocation.UnitName) then
        begin
          mCandidates.Add(mLocation.UnitName);
        end;
      end;
    end;
    Result := WithoutForwarders(AIndex, mCandidates);
  finally
    mCandidates.Free;
  end;
end;

/// <summary>Kennt der Compiler das Attribut ABare (oder ABareAttribute) selbst?</summary>
function CompilerAttribute(const ABare: string): Boolean;
begin
  Result := MatchText(ABare, cCompilerAttributes) or MatchText(ABare + 'Attribute', cCompilerAttributes);
end;

/// <summary>Units, die das Attribut ABare deklarieren; für DUnitX-Attribute ohne Index DUnitX.TestFramework.
/// </summary>
function AttributeUnits(const AIndex: ISymbolIndex; const ABare: string): TArray<string>;
begin
  Result := TUnresolvedAttributeRule.DeclaringUnits(AIndex, ABare);
  if (Length(Result) = 0) and MatchText(ABare, cDUnitXAttributes) then
  begin
    Result := [cDUnitXUnit];
  end;
end;

/// <summary>Meldung für das fehlende Attribut AName mit dem Code ACode und den Kandidaten AUnits.</summary>
function AttributeMessage(const AName, ABare, ACode: string; const AUnits: TArray<string>): string;
begin
  Result := cTexts[TUnresolvedText.AttributeIgnored].Fmt([AName]);
  if MatchText(ABare, cDUnitXAttributes) or ((Length(AUnits) > 0) and StartsText('DUnitX', AUnits[0])) then
  begin
    Result := Result + cTexts[TUnresolvedText.TestsDontRun].Text;
  end;
  Result := Result + cTexts[TUnresolvedText.LikeCode].Fmt([ACode]);
  if Length(AUnits) = 1 then
  begin
    Result := Result + cTexts[TUnresolvedText.UnitMissing].Fmt([AUnits[0]]);
  end
  else if Length(AUnits) > 1 then
  begin
    Result := Result + cTexts[TUnresolvedText.Candidates].Fmt([Alternatives(AUnits)]);
  end;
end;

type
  /// <summary>Ein Lauf von unresolved-attribute über eine Datei.</summary>
  TUnresolvedAttributeCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FCache: IRuleDerivedCache;
    FResolver: TNameResolver;
    FLines: TArray<Boolean>;
    FLineBreak: string;
    FLevel: TRuleConfidence;
    // {$WARN UNKNOWN_CUSTOM_ATTRIBUTE …} außerhalb bedingter Blöcke: Offset und ob ERROR (#1379).
    FSwitchOffsets: TArray<Integer>;
    FSwitchErrors: TArray<Boolean>;
    procedure ReadSwitches;
    function CodeAt(AOffset: Integer): string;
    function Resolves(ANameNode: TSyntaxNode; const AUse: TAttributeUse): Boolean;
    procedure CheckItem(AItem: TSyntaxNode);
    procedure CheckAttribute(ANode: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TUnresolvedAttributeCheck }
constructor TUnresolvedAttributeCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

procedure TUnresolvedAttributeCheck.ReadSwitches;
var
  mToken: TPascalToken;
  mWords: TArray<string>;
begin
  FSwitchOffsets := nil;
  FSwitchErrors := nil;
  for mToken in FContext.Tree.Tokens do
  begin
    if (mToken.Kind <> TPascalTokenKind.Directive) or InCondition(FLines, mToken.StartPos.Line) then
    begin
      Continue;
    end;
    mWords := TDirectiveNames.Body(mToken.Text).Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty);
    if (Length(mWords) >= 3) and SameText(mWords[0], 'WARN') and
      SameText(mWords[1], 'UNKNOWN_CUSTOM_ATTRIBUTE') then
    begin
      FSwitchOffsets := FSwitchOffsets + [mToken.Offset];
      FSwitchErrors := FSwitchErrors + [SameText(mWords[2], 'ERROR')];
    end;
  end;
end;

/// <summary>Mit {$WARN UNKNOWN_CUSTOM_ATTRIBUTE ERROR} davor meldet dcc E1074 statt W1074 (#1379).</summary>
function TUnresolvedAttributeCheck.CodeAt(AOffset: Integer): string;
var
  mIndex: Integer;
begin
  Result := 'W1074';
  for mIndex := 0 to High(FSwitchOffsets) do
  begin
    if (FSwitchOffsets[mIndex] < AOffset) and FSwitchErrors[mIndex] then
    begin
      Result := 'E1074';
    end
    else if FSwitchOffsets[mIndex] < AOffset then
    begin
      Result := 'W1074';
    end;
  end;
end;

/// <summary>Findet die Auflösung das Attribut (zuerst NameAttribute, dann Name, wie der Compiler) oder kann es
/// nicht sicher beurteilen?</summary>
function TUnresolvedAttributeCheck.Resolves(ANameNode: TSyntaxNode; const AUse: TAttributeUse): Boolean;
var
  mNames: TArray<string>;
  mResolved: TResolvedSymbol;
begin
  mNames := AUse.Name.Split(['.']);
  mNames[High(mNames)] := mNames[High(mNames)] + 'Attribute';
  mResolved := FResolver.ResolveChain(FContext.Tree, FContext.RelativePath, mNames, ANameNode.StartOffset);
  Result := mResolved.Found or FResolver.HasUnknownAncestor;
  if Result then
  begin
    Exit;
  end;
  mResolved := FResolver.ResolveChain(FContext.Tree, FContext.RelativePath, AUse.Name.Split(['.']),
    ANameNode.StartOffset);
  Result := mResolved.Found or FResolver.HasUnknownAncestor or FResolver.IsUnitPrefix(AUse.Name);
end;

procedure TUnresolvedAttributeCheck.CheckItem(AItem: TSyntaxNode);
var
  mNameNode: TSyntaxNode;
  mUse: TAttributeUse;
  mUnits: TArray<string>;
  mBare: string;
begin
  mNameNode := TAttributes.NameNode(AItem);
  if not (mNameNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
    not TAttributes.At(FContext.Tree, mNameNode.StartPos, mUse) then
  begin
    Exit;
  end;
  mBare := Copy(mUse.Name, LastDelimiter('.', mUse.Name) + 1, MaxInt);
  if CompilerAttribute(mBare) or Resolves(mNameNode, mUse) then
  begin
    Exit;
  end;
  mUnits := AttributeUnits(FContext.Index, mBare);
  FReport.Add(mUse.NameRange, AttributeMessage(mUse.Name, mBare, CodeAt(mNameNode.StartOffset), mUnits), FLevel,
    UsesFixes(FContext.Tree.Tokens, TokenOffsetAt(FContext.Tree.Tokens, mNameNode.StartPos), mUnits, FLineBreak));
end;

procedure TUnresolvedAttributeCheck.CheckAttribute(ANode: TSyntaxNode);
var
  mIndex: Integer;
begin
  if not InCondition(FLines, ANode.StartPos.Line) then
  begin
    for mIndex := 0 to ANode.ChildCount - 1 do
    begin
      CheckItem(ANode[mIndex]);
    end;
  end;
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TUnresolvedAttributeCheck.Visit(ARoot: TSyntaxNode);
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
      if mNode.Kind = TSyntaxKind.Attribute then
      begin
        CheckAttribute(mNode);
      end
      // In Anweisungen gibt es keine Attribute.
      else if not (mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.AsmBlock]) then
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

procedure TUnresolvedAttributeCheck.Run;
begin
  FLines := ConditionalLines(FContext.Tree.Tokens);
  ReadSwitches;
  FLineBreak := TTextLines.LineBreakOf(FContext.Text);
  // Mit Include-Dateien kann das Attribut dort deklariert sein.
  FLevel := IncludeConfidence(FContext.Tree.Tokens);
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  FCache := TRuleDerived.Open(FContext);
  FResolver := TRuleDerived.Resolver(FCache, FContext);
  FResolver.PinTree(FContext.Tree, FContext.RelativePath);
  try
    Visit(FContext.Tree.Root);
  finally
    FResolver.UnpinTree;
  end;
end;

function TUnresolvedAttributeRule.IndexDependency: TRuleIndexDependency;
begin
  Result := TRuleIndexDependency.Silent;
end;

procedure TUnresolvedAttributeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TUnresolvedAttributeCheck;
begin
  if not NamesCheckable(AContext) then
  begin
    Exit;
  end;
  mCheck := TUnresolvedAttributeCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

end.
