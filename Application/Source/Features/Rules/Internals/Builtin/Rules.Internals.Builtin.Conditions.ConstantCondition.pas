/// <summary>Regel constant-condition: Bedingung, deren Wert feststeht.</summary>
/// <remarks>
/// Regel constant-condition aus Rules.Internals.Builtin.Conditions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Conditions.ConstantCondition;

interface

uses
  Rules.Contract;

const
  cConstantConditionRuleId = 'constant-condition';

type
  TConstantConditionRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Builtin.Conditions.Values,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Conditions.Shared,
  Atlas.Common.Severity.Contract;

function IsBoolLiteral(ANode: TSyntaxNode; AValue: Boolean): Boolean;
begin
  ANode := TSyntaxNodes.Unparen(ANode);
  Result := (ANode <> nil) and (ANode.Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, BoolText(AValue));
end;

{ TConstantConditionRule }
function TConstantConditionRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cConstantConditionRuleId, TRuleSeverity.Warning,
    cTexts[TConditionsText.ConstantTitle].Text);
end;

/// <summary>Text des Knotens; Folgezeilen um die Spalte des Knotens gegenüber AColumn ausgerückt.</summary>
function Outdented(const AText: string; ANode: TSyntaxNode; AColumn: Integer): string;
var
  mLines: TArray<string>;
  mLineBreak: string;
  mIndex, mShift, mRemove: Integer;
begin
  mLines := TTextLines.SplitLines(NodeText(AText, ANode), mLineBreak);
  mShift := ANode.StartPos.Character - AColumn;
  if mShift > 0 then
  begin
    for mIndex := 1 to High(mLines) do
    begin
      mRemove := TTextLines.IndentLength(mLines[mIndex]);
      if mRemove > mShift then
      begin
        mRemove := mShift;
      end;
      mLines[mIndex] := Copy(mLines[mIndex], mRemove + 1, MaxInt);
    end;
  end;
  Result := TTextLines.JoinLines(mLines, mLineBreak);
end;

/// <summary>Bedingung einer if-, while- oder repeat-Anweisung; nil bei anderen Knoten.</summary>
function ConditionOf(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  case ANode.Kind of
    TSyntaxKind.IfStatement, TSyntaxKind.WhileStatement:
      Result := ANode[0];
    TSyntaxKind.RepeatStatement:
      Result := ANode[ANode.ChildCount - 1];
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

/// <summary>while True do und repeat … until False: gewollte Endlosschleife (infinite-loop prüft den
/// Ausgang).</summary>
function WantedEndless(ANode, ACondition: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.WhileStatement) and IsBoolLiteral(ACondition, True) or
    (ANode.Kind = TSyntaxKind.RepeatStatement) and IsBoolLiteral(ACondition, False);
end;

function ConstantMessage(const AValue: TConstantValue): string;
begin
  if AValue.Bool then
  begin
    Result := cTexts[TConditionsText.AlwaysTrue].Fmt([AValue.Shown]);
  end
  else
  begin
    Result := cTexts[TConditionsText.AlwaysFalse].Fmt([AValue.Shown]);
  end;
end;

procedure TConstantConditionRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mValues: TConditionValues;
  mResolver: TNameResolver;
  mCache: IRuleDerivedCache;
  mFileName: string;

  procedure ReportIf(ANode: TSyntaxNode; const AValue: TConstantValue);
  var
    mMessage: string;
    mFixes: TArray<TRuleFix>;
    mBranch: TSyntaxNode;
  begin
    mMessage := ConstantMessage(AValue);
    mFixes := nil;
    mBranch := nil;
    if AValue.Bool and (ANode.ChildCount >= 2) then
    begin
      mBranch := ANode[1];
    end
    else if not AValue.Bool and (ANode.ChildCount >= 3) then
    begin
      mBranch := ANode[2];
    end;
    if (mBranch <> nil) and (mBranch.Kind <> TSyntaxKind.EmptyStatement) then
    begin
      if AValue.Bool then
      begin
        mFixes := [TRuleFix.Create(cTexts[TConditionsText.RemoveCondition].Text, [TTextEdit.Create(NodeRange(ANode),
          Outdented(AContext.Text, mBranch, ANode.StartPos.Character))])];
      end
      else
      begin
        mFixes := [TRuleFix.Create(cTexts[TConditionsText.RemoveDeadBranch].Text, [TTextEdit.Create(NodeRange(ANode),
          Outdented(AContext.Text, mBranch, ANode.StartPos.Character))])];
      end;
    end
    else if not AValue.Bool then
    begin
      mFixes := [TRuleFix.Create(cTexts[TConditionsText.RemoveDeadBranch].Text,
        [TTextEdit.Create(StatementRemoval(AContext.Text, ANode),
        '')])];
    end;
    AReport.Add(NodeRange(ANode[0]), mMessage, TRuleConfidence.High, mFixes);
  end;

  procedure CheckCondition(ANode, ACondition: TSyntaxNode);
  var
    mValue: TConstantValue;
  begin
    mValue := mValues.Evaluate(ACondition);
    if (mValue.Kind <> TConstantKind.Bool) or WantedEndless(ANode, ACondition) then
    begin
      Exit;
    end;
    if ANode.Kind = TSyntaxKind.IfStatement then
    begin
      ReportIf(ANode, mValue);
    end
    else
    begin
      AReport.Add(NodeRange(ACondition), ConstantMessage(mValue), TRuleConfidence.High);
    end;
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
        mCondition := ConditionOf(mNode);
        if (mCondition <> nil) and not mValues.Conditional(mCondition) then
        begin
          CheckCondition(mNode, mCondition);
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
  mValues := TConditionValues.Create(AContext.Tree, AContext.Text, mFileName, mResolver,
    TRuleOptions.Strings(AContext.Options, 'switchConstants', []));
  try
    Visit(AContext.Tree.Root);
  finally
    mValues.Free;
    mResolver.UnpinTree;
  end;
end;

end.
