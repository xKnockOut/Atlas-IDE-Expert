/// <summary>Regel conditional-expression-version: Bedingungsausdruck vor Delphi 13.</summary>
/// <remarks>
/// Regel conditional-expression-version aus Rules.Internals.Builtin.Expressions (#3096); angemeldet wird sie dort. Für
/// Sammelkorrekturen sicher ist die Korrektur, wenn der Ausdruck der ganze Wert ist (Zuweisung, Exit, Inline-Variable);
/// als Argument oder Teil eines größeren Ausdrucks könnte jeder Zweig eine andere Überladung wählen.
/// </remarks>
unit Rules.Internals.Builtin.Expressions.ConditionalExpressionVersion;

interface

uses
  Rules.Contract,
  Atlas.Common.Semantics.ConditionalExpression;

const
  cConditionalExpressionVersionRuleId = 'conditional-expression-version';

type
  TConditionalExpressionVersionRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Fragt die Direktive ADirective (Text samt Klammern) nach der Compilerversion?</summary>
    class function IsVersionDirective(const ADirective: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.LanguageFeatures,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Text.Lines,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Expressions.Shared,
  Atlas.Common.Pascal.StatementText,
  Atlas.Common.Severity.Contract;

type
  TOffsetRange = record
    Start: Integer;
    Stop: Integer;
  end;
  TVersionBlock = record
    Start: Integer;
    Version: Boolean;
  end;

{ TConditionalExpressionVersionRule }
function TConditionalExpressionVersionRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cConditionalExpressionVersionRuleId, TRuleSeverity.Error,
    cTexts[TExpressionsText.ConditionalTitle].Text);
end;

class function TConditionalExpressionVersionRule.IsVersionDirective(const ADirective: string): Boolean;
var
  mText: string;
  mIndex: Integer;
begin
  mText := UpperCase(ADirective);
  Result := ContainsStr(mText, 'COMPILERVERSION') or ContainsStr(mText, 'RTLVERSION') or
    ContainsStr(mText, 'DECLARED');
  // VER370, VER360 …
  mIndex := Pos('VER', mText);
  while not Result and (mIndex > 0) do
  begin
    Result := (mIndex + 3 <= Length(mText)) and CharInSet(mText[mIndex + 3], ['0'..'9']) and
      ((mIndex = 1) or not CharInSet(mText[mIndex - 1], ['A'..'Z', '0'..'9', '_']));
    mIndex := PosEx('VER', mText, mIndex + 3);
  end;
end;

/// <summary>Offsetbereiche der {$IF…}-Blöcke (alle Zweige), die nach der Compilerversion fragen.</summary>
function VersionBlocks(const ATokens: TArray<TPascalToken>): TArray<TOffsetRange>;
var
  mStack: TArray<TVersionBlock>;
  mBlock: TVersionBlock;
  mRange: TOffsetRange;
  mToken: TPascalToken;
  mName: string;
begin
  Result := nil;
  mStack := nil;
  for mToken in ATokens do
  begin
    if mToken.Kind <> TPascalTokenKind.Directive then
    begin
      Continue;
    end;
    mName := TPascalLexer.DirectiveName(mToken.Text);
    if (mName = 'IF') or (mName = 'IFDEF') or (mName = 'IFNDEF') or (mName = 'IFOPT') then
    begin
      mBlock.Start := mToken.Offset;
      mBlock.Version := TConditionalExpressionVersionRule.IsVersionDirective(mToken.Text);
      mStack := mStack + [mBlock];
    end
    else if (mName = 'ELSEIF') and (mStack <> nil) and not mStack[High(mStack)].Version and
      TConditionalExpressionVersionRule.IsVersionDirective(mToken.Text) then
    begin
      mStack[High(mStack)].Version := True;
      mStack[High(mStack)].Start := mToken.Offset;
    end
    else if ((mName = 'ENDIF') or (mName = 'IFEND')) and (mStack <> nil) then
    begin
      if mStack[High(mStack)].Version then
      begin
        mRange.Start := mStack[High(mStack)].Start;
        mRange.Stop := mToken.Offset + Length(mToken.Text);
        Result := Result + [mRange];
      end;
      SetLength(mStack, Length(mStack) - 1);
    end;
  end;
end;

/// <summary>Ist der Bedingungsausdruck ANode der ganze Wert einer Zuweisung, eines Exit oder einer Inline-Variablen?
/// </summary>
function IsWholeValue(ANode: TSyntaxNode): Boolean;
var
  mValue, mParent: TSyntaxNode;
begin
  mValue := ANode;
  while (mValue.Parent <> nil) and (mValue.Parent.Kind = TSyntaxKind.ParenExpr) do
  begin
    mValue := mValue.Parent;
  end;
  mParent := mValue.Parent;
  Result := False;
  if mParent = nil then
  begin
    Exit;
  end;
  case mParent.Kind of
    TSyntaxKind.AssignStatement:
      Result := mParent[mParent.ChildCount - 1] = mValue;
    TSyntaxKind.InlineVar:
      Result := (mParent.Parent <> nil) and (mParent.Parent.Kind = TSyntaxKind.Block);
    TSyntaxKind.Call:
      Result := (mParent[0].Kind = TSyntaxKind.Identifier) and SameText(mParent[0].Name, 'Exit');
  end;
end;

procedure TConditionalExpressionVersionRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mBlocks: TArray<TOffsetRange>;
  mFound: TArray<TSyntaxNode>;
  mNode: TSyntaxNode;
  mLayout: TStatementLayout;
  mRewrite: TStatementRewrite;
  mFixes: TArray<TRuleFix>;
  mMessage: string;

  function Guarded(AOffset: Integer): Boolean;
  var
    mRange: TOffsetRange;
  begin
    Result := False;
    for mRange in mBlocks do
    begin
      if (AOffset >= mRange.Start) and (AOffset < mRange.Stop) then
      begin
        Exit(True);
      end;
    end;
  end;

begin
  // Ohne bekannte Version (IsAvailable liefert dann True) oder ab Delphi 13 still.
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or
    TLanguageFeatures.IsAvailable(TLanguageFeature.IfExpression, AContext.DelphiVersion) then
  begin
    Exit;
  end;
  mFound := nil;
  AContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := True;
      if (ANode.Kind = TSyntaxKind.IfExpr) and (TConditionalExpression.Outermost(ANode) = ANode) then
      begin
        mFound := mFound + [ANode];
      end;
    end);
  if mFound = nil then
  begin
    Exit;
  end;
  mBlocks := VersionBlocks(AContext.Tree.Tokens);
  mLayout := TStatementLayout.Create('', TRoutineBody.IndentUnit(AContext.Formatting),
    TTextLines.LineBreakOf(AContext.Text));
  mMessage := cTexts[TExpressionsText.ConditionalVersion].Fmt(
    [TLanguageFeatures.ProductName(TLanguageFeatures.MinimumVersion(TLanguageFeature.IfExpression)),
    TLanguageFeatures.ProductName(AContext.DelphiVersion)]);
  for mNode in mFound do
  begin
    if Guarded(mNode.StartOffset) then
    begin
      Continue;
    end;
    mFixes := nil;
    if TConditionalExpression.ToStatement(AContext.Text, AContext.Tree, mNode, mLayout, mRewrite) then
    begin
      mFixes := [TRuleFix.Create(mRewrite.Title, [TTextEdit.Create(mRewrite.Edit.Range, mRewrite.Edit.NewText)],
        IsWholeValue(mNode))];
    end;
    AReport.Add(TTextRange.Create(mNode.StartPos, mNode.EndPos), mMessage, TRuleConfidence.High, mFixes);
  end;
end;

end.
