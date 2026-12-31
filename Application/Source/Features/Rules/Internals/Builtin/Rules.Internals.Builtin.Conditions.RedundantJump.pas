/// <summary>Regel redundant-jump: überflüssiges Exit am Ende einer Routine oder Continue am Ende eines
/// Schleifenrumpfs.</summary>
/// <remarks>
/// Regel redundant-jump aus Rules.Internals.Builtin.Conditions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Conditions.RedundantJump;

interface

uses
  Rules.Contract;

const
  cRedundantJumpRuleId = 'redundant-jump';

type
  TRedundantJumpRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Conditions.Shared,
  Atlas.Common.Severity.Contract;

type
  TTokens = TArray<TPascalToken>;

{ TRedundantJumpRule }
function TRedundantJumpRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRedundantJumpRuleId, TRuleSeverity.Hint,
    cTexts[TConditionsText.RedundantTitle].Text);
end;

/// <summary>Ist AStatement ein bloßes AName; (ohne Argumente, ohne Qualifizierer)?</summary>
function IsBareJump(AStatement: TSyntaxNode; const AName: string): Boolean;
begin
  Result := (AStatement <> nil) and (AStatement.Kind = TSyntaxKind.CallStatement) and (AStatement.ChildCount = 1) and
    (AStatement[0].Kind = TSyntaxKind.Identifier) and SameText(AStatement[0].Name, AName);
end;

/// <summary>Steht zwischen AStart und AEnd eine bedingte Direktive oder eine andere Direktive?</summary>
function HasDirectiveBetween(const ATokens: TTokens; AStart, AEnd: Integer): Boolean;
var
  mToken: TPascalToken;
  mIndex: Integer;
begin
  for mIndex := TSyntaxTree.FirstTokenOf(ATokens, AStart) to High(ATokens) do
  begin
    mToken := ATokens[mIndex];
    if mToken.Offset < AStart then
    begin
      Continue;
    end;
    if mToken.Offset >= AEnd then
    begin
      Break;
    end;
    if mToken.Kind = TPascalTokenKind.Directive then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Letzte Anweisung, mit der AStatement endet: in begin … end die letzte, bei if die des letzten Zweigs
/// (else, ohne else then). Ein then-Zweig mit folgendem else ist ein Wächter der else-if-Kette und zählt nicht.
/// Andere Anweisungen (try, case, with, Schleifen) enden mit sich selbst.</summary>
function LastStatement(AStatement: TSyntaxNode): TSyntaxNode;
begin
  Result := AStatement;
  // Schleife statt Rekursion: lange else-if-Ketten wären sonst tiefe Rekursion.
  while (Result <> nil) and (Result.Kind in [TSyntaxKind.Block, TSyntaxKind.IfStatement]) do
  begin
    if (Result.Kind = TSyntaxKind.IfStatement) and (Result.ChildCount < 2) then
    begin
      Exit(nil);
    end
    else if Result.ChildCount = 0 then
    begin
      Exit(nil);
    end
    else
    begin
      Result := Result[Result.ChildCount - 1];
    end;
  end;
end;

/// <summary>Letzte Anweisung des Rumpfs einer Schleife in ALast: der Rumpf aus LoopBody, bei repeat die Anweisung
/// vor der Bedingung hinter until.</summary>
function LoopLastStatement(ALoop: TSyntaxNode; out ALast: TSyntaxNode): Boolean;
begin
  ALast := LoopBody(ALoop);
  if (ALast = nil) and (ALoop.Kind = TSyntaxKind.RepeatStatement) and (ALoop.ChildCount > 1) then
  begin
    ALast := ALoop[ALoop.ChildCount - 2];
  end;
  Result := ALast <> nil;
end;

procedure ReportRedundantJump(const AContext: TRuleContext; const AReport: IRuleReport; AStatement: TSyntaxNode;
  const AMessage: string);
var
  mFixes: TArray<TRuleFix>;
begin
  mFixes := nil;
  // In einer Anweisungsfolge (begin … end, repeat … until); als Zweig eines if bliebe ein leeres then.
  if (AStatement.Parent <> nil) and (AStatement.Parent.Kind in [TSyntaxKind.Block, TSyntaxKind.RepeatStatement]) then
  begin
    mFixes := [TRuleFix.Create(cTexts[TConditionsText.RemoveStatement].Text,
      [TTextEdit.Create(StatementRemoval(AContext.Text, AStatement),
      '')])];
  end;
  AReport.Add(TTextRange.Create(AStatement.StartPos, AStatement.EndPos), AMessage, TRuleConfidence.High, mFixes);
end;

/// <summary>Überflüssiger Sprung am Ende von ANode: Exit als letzte Anweisung eines Routinenrumpfs (Exit in
/// inneren Blöcken kann gewollt früh verlassen) bzw. Continue am Ende eines Schleifenrumpfs; nil ohne.</summary>
function RedundantJump(ANode: TSyntaxNode; const ATokens: TTokens; out AMessage: string): TSyntaxNode;
var
  mBlock, mLast: TSyntaxNode;
begin
  Result := nil;
  if ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod] then
  begin
    AMessage := cTexts[TConditionsText.RedundantExit].Text;
    mBlock := ANode.FindChild(TSyntaxKind.Block);
    if (mBlock <> nil) and (mBlock.ChildCount > 0) and IsBareJump(mBlock[mBlock.ChildCount - 1], 'Exit') and
      not HasDirectiveBetween(ATokens, mBlock.StartOffset, mBlock.EndOffset) then
    begin
      Result := mBlock[mBlock.ChildCount - 1];
    end;
  end
  else if LoopLastStatement(ANode, mLast) and not HasDirectiveBetween(ATokens, ANode.StartOffset, ANode.EndOffset) then
  begin
    AMessage := cTexts[TConditionsText.RedundantContinue].Text;
    Result := LastStatement(mLast);
    if (Result <> nil) and not IsBareJump(Result, 'Continue') then
    begin
      Result := nil;
    end;
  end;
end;

procedure TRedundantJumpRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mPending: TStack<TSyntaxNode>;
  mNode, mJump: TSyntaxNode;
  mIndex: Integer;
  mMessage: string;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or
    not (ContainsText(AContext.Text, 'Exit') or ContainsText(AContext.Text, 'Continue')) then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(AContext.Tree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
      mJump := RedundantJump(mNode, AContext.Tree.Tokens, mMessage);
      if mJump <> nil then
      begin
        ReportRedundantJump(AContext, AReport, mJump, mMessage);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

end.
