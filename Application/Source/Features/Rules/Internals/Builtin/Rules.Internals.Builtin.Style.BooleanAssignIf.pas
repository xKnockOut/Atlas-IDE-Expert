/// <summary>Regel boolean-assign-if: if, das nur True oder False zuweist.</summary>
/// <remarks>
/// Regel boolean-assign-if aus Rules.Internals.Builtin.Style (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Style.BooleanAssignIf;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Style.LineLength,
  Rules.Internals.Builtin.Style.Declarations,
  Rules.Internals.Builtin.Style.BeginEnd,
  Rules.Internals.Builtin.Style.MethodOrder;

type
  TBooleanAssignIfRule = class(TInterfacedObject, IRule)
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
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Style.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared,
  Atlas.Common.Severity.Contract;

{ TBooleanAssignIfRule }
function TBooleanAssignIfRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('boolean-assign-if', TRuleSeverity.Hint, cTexts[TStyleText.IfBoolTitle].Text);
end;

type
  /// <summary>Ein Lauf von TBooleanAssignIfRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TBooleanAssignIfScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTokens: TTokens;
    function Text(ANode: TSyntaxNode): string;
    function Key(ANode: TSyntaxNode): string;
    function Single(ANode: TSyntaxNode): TSyntaxNode;
    function BoolValue(ANode: TSyntaxNode): Integer;
    function AssignedValue(ANode: TSyntaxNode; out ATarget: TSyntaxNode): Integer;
    function ExitValue(ANode: TSyntaxNode): Integer;
    function Negated(ACondition: TSyntaxNode): string;
    function HasComment(AStart, AEnd: Integer): Boolean;
    procedure Report(AIf, ALast: TSyntaxNode; const ANewText: string);
    function Expression(ACondition: TSyntaxNode; AValue: Integer): string;
    procedure CheckIf(AIf: TSyntaxNode; ANext: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TBooleanAssignIfScan }
constructor TBooleanAssignIfScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TBooleanAssignIfScan.Text(ANode: TSyntaxNode): string;
begin
  Result := Trim(Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

// Vergleichsschlüssel ohne Leerraum.
function TBooleanAssignIfScan.Key(ANode: TSyntaxNode): string;
begin
  Result := LowerCase(StringReplace(StringReplace(Text(ANode), ' ', '', [rfReplaceAll]), #9, '', [rfReplaceAll]));
end;

// begin X end mit genau einer Anweisung: die Anweisung.
function TBooleanAssignIfScan.Single(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode;
  while (Result <> nil) and (Result.Kind = TSyntaxKind.Block) do
  begin
    if Result.ChildCount = 1 then
    begin
      Result := Result[0];
    end
    else
    begin
      Result := nil;
    end;
  end;
end;

// 1 für True, 0 für False, -1 sonst.
function TBooleanAssignIfScan.BoolValue(ANode: TSyntaxNode): Integer;
begin
  Result := -1;
  if (ANode <> nil) and (ANode.Kind = TSyntaxKind.Identifier) then
  begin
    if SameText(ANode.Name, 'True') then
    begin
      Result := 1;
    end
    else if SameText(ANode.Name, 'False') then
    begin
      Result := 0;
    end;
  end;
end;

// X := True/False: Wert, Ziel in ATarget.
function TBooleanAssignIfScan.AssignedValue(ANode: TSyntaxNode; out ATarget: TSyntaxNode): Integer;
begin
  Result := -1;
  ATarget := nil;
  if (ANode <> nil) and (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) then
  begin
    ATarget := ANode[0];
    Result := BoolValue(ANode[1]);
  end;
end;

// Exit(True/False) als Anweisung.
function TBooleanAssignIfScan.ExitValue(ANode: TSyntaxNode): Integer;
begin
  Result := -1;
  if (ANode = nil) or (ANode.Kind <> TSyntaxKind.CallStatement) or (ANode.ChildCount <> 1) then
  begin
    Exit;
  end;
  if (ANode[0].Kind = TSyntaxKind.Call) and SameText(ANode[0].Name, 'Exit') and (ANode[0].ChildCount = 2) then
  begin
    Result := BoolValue(ANode[0][1]);
  end;
end;

function TBooleanAssignIfScan.Negated(ACondition: TSyntaxNode): string;
begin
  if (ACondition.Kind = TSyntaxKind.UnaryExpr) and SameText(ACondition.Name, 'not') and
    (ACondition.ChildCount = 1) then
  begin
    Result := Text(ACondition[0]);
  end
  else if ACondition.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.Call,
    TSyntaxKind.IndexAccess, TSyntaxKind.ParenExpr] then
  begin
    Result := 'not ' + Text(ACondition);
  end
  else
  begin
    Result := 'not (' + Text(ACondition) + ')';
  end;
end;

function TBooleanAssignIfScan.HasComment(AStart, AEnd: Integer): Boolean;
var
  mIndex: Integer;
begin
  // Binär zum ersten Token des Bereichs statt ab Dateianfang (#1323).
  mIndex := FContext.Tree.FirstTokenFrom(AStart);
  while (mIndex <= High(FTokens)) and (FTokens[mIndex].Offset < AEnd) do
  begin
    if FTokens[mIndex].Kind = TPascalTokenKind.Comment then
    begin
      Exit(True);
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

procedure TBooleanAssignIfScan.Report(AIf, ALast: TSyntaxNode; const ANewText: string);
var
  mFixes: TArray<TRuleFix>;
begin
  mFixes := nil;
  if not HasComment(AIf.StartOffset, ALast.EndOffset) then
  begin
    mFixes := [TRuleFix.Create(cTexts[TStyleText.ReplaceWith].Fmt([ANewText]),
      [TTextEdit.Create(TTextRange.Create(AIf.StartPos,
      ALast.EndPos), ANewText)])];
  end;
  FReport.Add(TTextRange.Create(AIf.StartPos, AIf[0].EndPos), cTexts[TStyleText.IfBool].Text, TRuleConfidence.High,
    mFixes);
end;

function TBooleanAssignIfScan.Expression(ACondition: TSyntaxNode; AValue: Integer): string;
begin
  if AValue = 1 then
  begin
    Result := Text(ACondition);
  end
  else
  begin
    Result := Negated(ACondition);
  end;
end;

procedure TBooleanAssignIfScan.CheckIf(AIf: TSyntaxNode; ANext: TSyntaxNode);
var
  mThenTarget, mElseTarget: TSyntaxNode;
  mThenValue, mElseValue: Integer;
begin
  if AIf.ChildCount < 2 then
  begin
    Exit;
  end;
  if AIf.ChildCount = 3 then
  begin
    // if B then X := True else X := False
    mThenValue := AssignedValue(Single(AIf[1]), mThenTarget);
    mElseValue := AssignedValue(Single(AIf[2]), mElseTarget);
    if (mThenValue >= 0) and (mElseValue >= 0) and (mThenValue <> mElseValue) and
      (Key(mThenTarget) = Key(mElseTarget)) then
    begin
      Report(AIf, AIf, Text(mThenTarget) + ' := ' + Expression(AIf[0], mThenValue));
      Exit;
    end;
    // if B then Exit(True) else Exit(False)
    mThenValue := ExitValue(Single(AIf[1]));
    mElseValue := ExitValue(Single(AIf[2]));
    if (mThenValue >= 0) and (mElseValue >= 0) and (mThenValue <> mElseValue) then
    begin
      Report(AIf, AIf, 'Exit(' + Expression(AIf[0], mThenValue) + ')');
    end;
    Exit;
  end;
  // if B then Exit(True); Exit(False);
  mThenValue := ExitValue(Single(AIf[1]));
  mElseValue := ExitValue(ANext);
  if (mThenValue >= 0) and (mElseValue >= 0) and (mThenValue <> mElseValue) then
  begin
    Report(AIf, ANext, 'Exit(' + Expression(AIf[0], mThenValue) + ')');
  end;
end;

procedure TBooleanAssignIfScan.Visit(ANode: TSyntaxNode);
var
  mParents: TStack<TSyntaxNode>;
  mIndexes: TStack<Integer>;
  mParent, mChild, mNext: TSyntaxNode;
  mIndex, mItem: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Paare (Elternknoten, Kindindex), Reihenfolge wie die frühere
  // Rekursion.
  mParents := TStack<TSyntaxNode>.Create;
  mIndexes := TStack<Integer>.Create;
  try
    for mItem := ANode.ChildCount - 1 downto 0 do
    begin
      mParents.Push(ANode);
      mIndexes.Push(mItem);
    end;
    while mParents.Count > 0 do
    begin
      mParent := mParents.Pop;
      mIndex := mIndexes.Pop;
      mChild := mParent[mIndex];
      if mChild.Kind = TSyntaxKind.IfStatement then
      begin
        mNext := nil;
        // Folgeanweisung nur in Anweisungslisten, nicht im else-Zweig eines äußeren if.
        if (mIndex < mParent.ChildCount - 1) and (mParent.Kind in [TSyntaxKind.Block, TSyntaxKind.TryStatement,
          TSyntaxKind.FinallyBlock, TSyntaxKind.ExceptBlock, TSyntaxKind.RepeatStatement]) then
        begin
          mNext := mParent[mIndex + 1];
        end;
        CheckIf(mChild, mNext);
      end;
      for mItem := mChild.ChildCount - 1 downto 0 do
      begin
        mParents.Push(mChild);
        mIndexes.Push(mItem);
      end;
    end;
  finally
    mIndexes.Free;
    mParents.Free;
  end;
end;

procedure TBooleanAssignIfScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  Visit(FContext.Tree.Root);
end;

procedure TBooleanAssignIfRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TBooleanAssignIfScan;
begin
  mScan := TBooleanAssignIfScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
