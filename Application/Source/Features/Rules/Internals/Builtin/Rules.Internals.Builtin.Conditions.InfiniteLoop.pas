/// <summary>Regel infinite-loop: Schleife, deren Bedingung sie nie beendet, ohne Ausgang im Rumpf.</summary>
/// <remarks>
/// Regel infinite-loop aus Rules.Internals.Builtin.Conditions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Conditions.InfiniteLoop;

interface

uses
  Rules.Contract;

const
  cInfiniteLoopRuleId = 'infinite-loop';

type
  TInfiniteLoopRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  Rules.Internals.Derived,
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Builtin.Conditions.Values,
  Rules.Internals.Builtin.Conditions.Jumps,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Conditions.Shared,
  Atlas.Common.Severity.Contract;

{ TInfiniteLoopRule }
function TInfiniteLoopRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cInfiniteLoopRuleId, TRuleSeverity.Error,
    cTexts[TConditionsText.InfiniteTitle].Text);
end;

procedure TInfiniteLoopRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mValues: TConditionValues;
  mResolver: TNameResolver;
  mCache: IRuleDerivedCache;
  mRaising: TDictionary<string, Boolean>;
  mFileName: string;

  function Endless(ALoop: TSyntaxNode): Boolean;
  var
    mIndex, mFirst, mLast: Integer;
    mValue: TConstantValue;
  begin
    Result := False;
    if ALoop.ChildCount = 0 then
    begin
      Exit;
    end;
    if ALoop.Kind = TSyntaxKind.WhileStatement then
    begin
      mValue := mValues.Evaluate(ALoop[0]);
      if (mValue.Kind <> TConstantKind.Bool) or not mValue.Bool or mValues.Conditional(ALoop[0]) then
      begin
        Exit;
      end;
      mFirst := 1;
      mLast := ALoop.ChildCount - 1;
    end
    else
    begin
      mValue := mValues.Evaluate(ALoop[ALoop.ChildCount - 1]);
      if (mValue.Kind <> TConstantKind.Bool) or mValue.Bool or mValues.Conditional(ALoop[ALoop.ChildCount - 1]) then
      begin
        Exit;
      end;
      mFirst := 0;
      mLast := ALoop.ChildCount - 2;
    end;
    for mIndex := mFirst to mLast do
    begin
      if HasExit(ALoop[mIndex], False, mRaising) then
      begin
        Exit;
      end;
    end;
    Result := not InTryExcept(ALoop);
  end;

  procedure Visit(ARoot: TSyntaxNode);
  var
    mIndex: Integer;
    mNode, mCondition: TSyntaxNode;
    mPending: TStack<TSyntaxNode>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ARoot);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if (mNode.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement]) and Endless(mNode) then
        begin
          if mNode.Kind = TSyntaxKind.WhileStatement then
          begin
            AReport.Add(TTextRange.Create(mNode.StartPos, mNode[0].EndPos),
              cTexts[TConditionsText.NoExit].Text, TRuleConfidence.High);
          end
          else
          begin
            mCondition := mNode[mNode.ChildCount - 1];
            AReport.Add(NodeRange(mCondition), cTexts[TConditionsText.NoExit].Text,
              TRuleConfidence.High, [TRuleFix.Jump(cTexts[TConditionsText.JumpToHead].Text, mNode.StartPos)]);
          end;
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
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mFileName := AContext.ResolverFileName;
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  mCache := TRuleDerived.Open(AContext);
  mResolver := TRuleDerived.Resolver(mCache, AContext);
  mResolver.PinTree(AContext.Tree, mFileName);
  mValues := TConditionValues.Create(AContext.Tree, AContext.Text, mFileName, mResolver, nil);
  mRaising := RaisingRoutines(AContext.Tree);
  try
    Visit(AContext.Tree.Root);
  finally
    mRaising.Free;
    mValues.Free;
    mResolver.UnpinTree;
  end;
end;

end.
