/// <summary>Regel case-selector-not-ordinal: case oder for über einen nicht ordinalen Typ.</summary>
/// <remarks>
/// Regel case-selector-not-ordinal aus Rules.Internals.Builtin.TypedExpressions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypedExpressions.CaseSelectorNotOrdinal;

interface

uses
  Rules.Contract;

const
  cCaseSelectorNotOrdinalRuleId = 'case-selector-not-ordinal';

type
  TCaseSelectorNotOrdinalRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Ist der eingebaute Typ ATypeName sicher nicht ordinal (Strings, Gleitkommazahlen)?</summary>
    class function NotOrdinal(const ATypeName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypedExpressions.Shared,
  Atlas.Common.Severity.Contract;

{ TCaseSelectorNotOrdinalRule }
function TCaseSelectorNotOrdinalRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCaseSelectorNotOrdinalRuleId, TRuleSeverity.Error,
    cTexts[TTypedExpressionsText.OrdinalTitle].Text);
end;

type
  /// <summary>Ein Lauf von TCaseSelectorNotOrdinalRule über eine Unit. Check legt ihn an und ruft Run.</summary>
  TCaseSelectorNotOrdinalScan = class(TTypedTreeScan)
  private
    function NonOrdinalName(const ATypeInfo: TResolvedSymbol): string;
    function IndexStrFix(ACase: TSyntaxNode; const ATypeName: string; out AFix: TRuleFix): Boolean;
    procedure CheckCase(ANode: TSyntaxNode);
    function ForVariable(ANode: TSyntaxNode; out AVariable: TPascalToken): Boolean;
    function InlineTypeName(ANode: TSyntaxNode; out AName: string): Boolean;
    function VariableTypeName(ANode: TSyntaxNode; const AVariable: TPascalToken; out AName: string): Boolean;
    procedure CheckFor(ANode: TSyntaxNode);
    function NotConstant(const ASymbol: TResolvedSymbol): string;
    procedure CheckConstant(AExpr: TSyntaxNode; const AWhat: string);
    procedure CheckLabels(ANode: TSyntaxNode);
    procedure CheckBounds(AArray: TSyntaxNode);
  protected
    /// <inheritdoc/>
    procedure Visit(ARoot: TSyntaxNode); override;
  end;

{ TCaseSelectorNotOrdinalScan }
/// <summary>Name des Typs, wenn ATypeInfo sicher nicht ordinal ist; '' sonst.</summary>
function TCaseSelectorNotOrdinalScan.NonOrdinalName(const ATypeInfo: TResolvedSymbol): string;
begin
  Result := '';
  if not ATypeInfo.Found then
  begin
    Exit;
  end;
  if (ATypeInfo.Builtin or SameText(ATypeInfo.UnitName, 'System')) and
    TCaseSelectorNotOrdinalRule.NotOrdinal(ATypeInfo.Name) then
  begin
    Result := ATypeInfo.Name;
  end
  else if not ATypeInfo.Builtin and (ATypeInfo.SymbolKind in [TIndexSymbolKind.ClassType,
    TIndexSymbolKind.InterfaceType]) then
  begin
    Result := ATypeInfo.Name;
  end;
end;

/// <summary>Korrektur case IndexStr(S, ['a', 'b']) of, wenn jede Marke ein String-Literal ist.</summary>
function TCaseSelectorNotOrdinalScan.IndexStrFix(ACase: TSyntaxNode; const ATypeName: string;
  out AFix: TRuleFix): Boolean;
var
  mItemIndex, mLabelIndex, mPosition: Integer;
  mItem, mLabeled, mSelector: TSyntaxNode;
  mLiterals: TArray<string>;
  mEdits: TArray<TTextEdit>;
  mUsesEdit: TTextEdit;
begin
  Result := False;
  if not MatchText(ATypeName, ['string', 'UnicodeString']) then
  begin
    Exit;
  end;
  mSelector := ACase[0];
  mLiterals := nil;
  mEdits := nil;
  mPosition := 0;
  for mItemIndex := 1 to ACase.ChildCount - 1 do
  begin
    mItem := ACase[mItemIndex];
    if mItem.Kind <> TSyntaxKind.CaseItem then
    begin
      Continue;
    end;
    for mLabelIndex := 0 to mItem.ChildCount - 2 do
    begin
      mLabeled := mItem[mLabelIndex];
      if (mLabeled.Kind <> TSyntaxKind.Literal) or not StartsStr('''', mLabeled.Name) then
      begin
        Exit;
      end;
      mLiterals := mLiterals + [FScope.Text(mLabeled)];
      mEdits := mEdits + [TTextEdit.Create(TTextRange.Create(mLabeled.StartPos, mLabeled.EndPos),
        IntToStr(mPosition))];
      Inc(mPosition);
    end;
  end;
  if mLiterals = nil then
  begin
    Exit;
  end;
  mEdits := [TTextEdit.Create(TTextRange.Create(mSelector.StartPos, mSelector.EndPos), Format('IndexStr(%s, [%s])',
    [FScope.Text(mSelector), string.Join(', ', mLiterals)]))] + mEdits;
  if not TPascalUses.IsUsed(TPascalUses.UsedUnits(FTokens), 'System.StrUtils', FContext.Namespaces) then
  begin
    if not TPascalUsesEdits.AddUnit(FTokens, ACase.StartOffset, 'System.StrUtils', TTextLines.LineBreakOf(FContext.Text),
      mUsesEdit) then
    begin
      Exit;
    end;
    mEdits := mEdits + [mUsesEdit];
  end;
  AFix := TRuleFix.Create(cTexts[TTypedExpressionsText.ToCaseIndexStr].Text, mEdits);
  Result := True;
end;

procedure TCaseSelectorNotOrdinalScan.CheckCase(ANode: TSyntaxNode);
var
  mSelector: TSyntaxNode;
  mSymbol, mTypeInfo: TResolvedSymbol;
  mName: string;
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  mSelector := TSyntaxNodes.Unparen(ANode[0]);
  if not FScope.SureType(mSelector, mSymbol, mTypeInfo) then
  begin
    Exit;
  end;
  mName := NonOrdinalName(mTypeInfo);
  if mName = '' then
  begin
    Exit;
  end;
  mFixes := nil;
  if IndexStrFix(ANode, mName, mFix) then
  begin
    mFixes := [mFix];
  end;
  FReport.Add(TTextRange.Create(ANode[0].StartPos, ANode[0].EndPos),
    cTexts[TTypedExpressionsText.CaseOrdinal].Fmt([FScope.Text(ANode[0]), mName]),
    TRuleConfidence.High, mFixes);
end;

/// <summary>Token der Zählvariablen: for [var] I [: Typ] := …, das erste Bezeichner-Token nach for bzw. var.
/// </summary>
function TCaseSelectorNotOrdinalScan.ForVariable(ANode: TSyntaxNode; out AVariable: TPascalToken): Boolean;
var
  mIndex: Integer;
begin
  mIndex := TokenFrom(FTokens, ANode.StartOffset);
  while (mIndex <= High(FTokens)) and (FTokens[mIndex].Kind <> TPascalTokenKind.Identifier) do
  begin
    Inc(mIndex);
  end;
  Result := (mIndex <= High(FTokens)) and SameText(FTokens[mIndex].Text, ANode.Name);
  if Result then
  begin
    AVariable := FTokens[mIndex];
  end;
end;

/// <summary>for var X: Double := …: nicht ordinaler Name des angegebenen Typs ('' bei ordinalem).</summary>
function TCaseSelectorNotOrdinalScan.InlineTypeName(ANode: TSyntaxNode; out AName: string): Boolean;
var
  mType: TSyntaxNode;
  mChain: TResolvedChainType;
begin
  AName := '';
  mType := ANode[0];
  Result := (mType.ChildCount = 0) and (Pos('.', mType.Name) = 0);
  if Result and TCaseSelectorNotOrdinalRule.NotOrdinal(mType.Name) then
  begin
    AName := mType.Name;
  end
  else if Result then
  begin
    Result := FScope.Resolver.ChainType(FContext.Tree, FScope.FileName, [mType.Name], mType.StartOffset, mChain) and
      mChain.TypeFound and FScope.DeclarationSure(mChain.Owner, ANode);
    if Result then
    begin
      AName := NonOrdinalName(mChain.TypeInfo);
    end;
  end;
end;

/// <summary>Nicht ordinaler Name des Typs der Zählvariablen AVariable ('' bei ordinalem).</summary>
function TCaseSelectorNotOrdinalScan.VariableTypeName(ANode: TSyntaxNode; const AVariable: TPascalToken;
  out AName: string): Boolean;
var
  mChain: TResolvedChainType;
begin
  AName := '';
  Result := FScope.Resolver.ChainType(FContext.Tree, FScope.FileName, [ANode.Name], AVariable.Offset, mChain) and
    mChain.TypeFound and not mChain.Owner.IsType;
  Result := Result and FScope.DeclarationSure(mChain.Owner, ANode);
  if Result then
  begin
    AName := NonOrdinalName(mChain.TypeInfo);
  end;
end;

procedure TCaseSelectorNotOrdinalScan.CheckFor(ANode: TSyntaxNode);
var
  mVariable: TPascalToken;
  mName: string;
  mKnown: Boolean;
begin
  if not ForVariable(ANode, mVariable) then
  begin
    Exit;
  end;
  if (ANode.ChildCount > 0) and (ANode[0].Kind = TSyntaxKind.TypeReference) then
  begin
    mKnown := InlineTypeName(ANode, mName);
  end
  else
  begin
    mKnown := VariableTypeName(ANode, mVariable, mName);
  end;
  if mKnown and (mName <> '') then
  begin
    FReport.Add(TTextRange.Create(mVariable.StartPos, mVariable.EndPos),
      cTexts[TTypedExpressionsText.ForOrdinal].Fmt([ANode.Name, mName]), TRuleConfidence.High);
  end;
end;

/// <summary>"eine Variable", "ein Feld" … wenn ASymbol sicher keine echte Konstante ist; '' sonst.</summary>
function TCaseSelectorNotOrdinalScan.NotConstant(const ASymbol: TResolvedSymbol): string;
begin
  Result := '';
  if ASymbol.IsParameter then
  begin
    Result := cTexts[TTypedExpressionsText.AParameter].Text;
  end
  else
    case ASymbol.SymbolKind of
      TIndexSymbolKind.Variable:
        Result := cTexts[TTypedExpressionsText.AVariable].Text;
      TIndexSymbolKind.Field:
        Result := cTexts[TTypedExpressionsText.AField].Text;
      TIndexSymbolKind.Property_:
        Result := cTexts[TTypedExpressionsText.AProperty].Text;
      TIndexSymbolKind.Constant:
        if ASymbol.TypeName <> '' then
        begin
          Result := cTexts[TTypedExpressionsText.ATypedConstant].Text;
        end;
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
end;

/// <summary>Meldet AExpr (case-Marke bzw. Arraygrenze), wenn es ein Name für etwas Veränderliches ist.</summary>
procedure TCaseSelectorNotOrdinalScan.CheckConstant(AExpr: TSyntaxNode; const AWhat: string);
var
  mSymbol, mTypeInfo: TResolvedSymbol;
  mTypeFound: Boolean;
  mKind: string;
begin
  if AExpr.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess] then
  begin
    if not FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, AExpr, mSymbol, mTypeInfo, mTypeFound) then
    begin
      Exit;
    end;
  end
  else if (AExpr.Kind = TSyntaxKind.TypeReference) and (AExpr.ChildCount = 0) and (Pos('.', AExpr.Name) = 0) then
  begin
    mSymbol := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, AExpr.StartPos);
  end
  else
  begin
    Exit;
  end;
  if not mSymbol.Found or (mSymbol.Kind = TResolvedKind.UnitName) or not FScope.DeclarationSure(mSymbol, AExpr) then
  begin
    Exit;
  end;
  mKind := NotConstant(mSymbol);
  if mKind <> '' then
  begin
    FReport.Add(TTextRange.Create(AExpr.StartPos, AExpr.EndPos), cTexts[TTypedExpressionsText.NotConstant].Fmt(
      [AWhat, FScope.Text(AExpr), mKind]), TRuleConfidence.High);
  end;
end;

procedure TCaseSelectorNotOrdinalScan.CheckLabels(ANode: TSyntaxNode);
var
  mItemIndex, mLabelIndex: Integer;
  mItem, mLabeled: TSyntaxNode;
begin
  for mItemIndex := 1 to ANode.ChildCount - 1 do
  begin
    mItem := ANode[mItemIndex];
    if mItem.Kind <> TSyntaxKind.CaseItem then
    begin
      Continue;
    end;
    for mLabelIndex := 0 to mItem.ChildCount - 2 do
    begin
      mLabeled := mItem[mLabelIndex];
      if (mLabeled.Kind = TSyntaxKind.RangeExpr) and (mLabeled.ChildCount = 2) then
      begin
        CheckConstant(TSyntaxNodes.Unparen(mLabeled[0]), cTexts[TTypedExpressionsText.CaseLabel].Text);
        CheckConstant(TSyntaxNodes.Unparen(mLabeled[1]), cTexts[TTypedExpressionsText.CaseLabel].Text);
      end
      else
      begin
        CheckConstant(TSyntaxNodes.Unparen(mLabeled), cTexts[TTypedExpressionsText.CaseLabel].Text);
      end;
    end;
  end;
end;

procedure TCaseSelectorNotOrdinalScan.CheckBounds(AArray: TSyntaxNode);
var
  mIndex: Integer;
  mBound: TSyntaxNode;
begin
  for mIndex := 0 to AArray.ChildCount - 2 do
  begin
    mBound := AArray[mIndex];
    if (mBound.Kind = TSyntaxKind.SubrangeType) and (mBound.ChildCount = 2) then
    begin
      CheckConstant(TSyntaxNodes.Unparen(mBound[0]), cTexts[TTypedExpressionsText.ArrayBound].Text);
      CheckConstant(TSyntaxNodes.Unparen(mBound[1]), cTexts[TTypedExpressionsText.ArrayBound].Text);
    end;
  end;
end;

procedure TCaseSelectorNotOrdinalScan.Visit(ARoot: TSyntaxNode);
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
      case mNode.Kind of
        TSyntaxKind.CaseStatement:
          begin
            CheckCase(mNode);
            CheckLabels(mNode);
          end;
        TSyntaxKind.ForStatement:
          CheckFor(mNode);
        TSyntaxKind.ArrayType:
          CheckBounds(mNode);
      else
        // Übrige Werte bewusst ohne Wirkung.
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

procedure TCaseSelectorNotOrdinalRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCaseSelectorNotOrdinalScan;
begin
  mScan := TCaseSelectorNotOrdinalScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TCaseSelectorNotOrdinalRule.NotOrdinal(const ATypeName: string): Boolean;
begin
  Result := MatchText(ATypeName, ['string', 'UnicodeString', 'AnsiString', 'WideString', 'ShortString',
    'RawByteString', 'UTF8String', 'Double', 'Single', 'Extended', 'Real', 'Currency', 'Comp', 'Real48']);
end;

end.
