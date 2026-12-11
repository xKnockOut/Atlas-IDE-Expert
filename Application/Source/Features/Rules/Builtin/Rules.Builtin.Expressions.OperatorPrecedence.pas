unit Rules.Builtin.Expressions.OperatorPrecedence;

// Regel operator-precedence aus Rules.Builtin.Expressions (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Builtin.Expressions.DuplicateConditions;

const
  cOperatorPrecedenceRuleId = 'operator-precedence';

type
  TOperatorPrecedenceRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Pascal.StatementText,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Semantics.ConditionalExpression,
  Rules.Builtin.Expressions.Tokens,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Expressions.Shared;

{ TOperatorPrecedenceRule }
function TOperatorPrecedenceRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cOperatorPrecedenceRuleId, TRuleSeverity.Warning,
    cTexts[TExpressionsText.NotTitle].Text);
end;

/// <summary>Meldung für "not X op Y" (AShown) mit dem Operator AOp und dem Typ ATypeName von X.</summary>
function PrecedenceMessage(const AOp: TPascalToken; const ATypeName, AName, AShown: string): string;
begin
  if AOp.IsKeyword('is') then
  begin
    Result := cTexts[TExpressionsText.NotIs].Fmt([AName, AShown]);
  end
  else if AOp.IsKeyword('in') then
  begin
    Result := cTexts[TExpressionsText.NotIn].Fmt([AName, AShown]);
  end
  else if TDeclaredTypes.IsInt32(ATypeName) or TDeclaredTypes.IsInt64(ATypeName) then
  begin
    Result := cTexts[TExpressionsText.NotBitwise].Fmt([AName, AShown]);
  end
  else
  begin
    Result := cTexts[TExpressionsText.NotCompare].Fmt([AName, AShown]);
  end;
end;

/// <summary>Meldet "not X op Y" (AParts) mit dem Typ ATypeName von X samt Korrektur not (X op Y).</summary>
procedure ReportPrecedence(const AContext: TRuleContext; const AReport: IRuleReport; const ATokens: TTokens;
  const AParts: TNotComparison; const ATypeName: string);
var
  mName, mShown: string;
begin
  mName := ATokens[AParts.Operand].Text;
  mShown := Trim(SourceText(AContext.Text, ATokens, AParts.Right, AParts.Last));
  if ATokens[AParts.Right].IsSymbol('[') then
  begin
    mShown := '[…]';
  end;
  mShown := mName + ' ' + ATokens[AParts.Op].Text + ' ' + mShown;
  AReport.Add(RangeOf(ATokens, AParts.NotToken, AParts.Last), PrecedenceMessage(ATokens[AParts.Op], ATypeName,
    mName, mShown), TRuleConfidence.High, [TRuleFix.Create(cTexts[TExpressionsText.AddParens].Fmt([mShown]),
    [TTextEdit.Create(RangeOf(ATokens, AParts.Operand, AParts.Last),
    '(' + SourceText(AContext.Text, ATokens, AParts.Operand, AParts.Last) + ')')])]);
end;

procedure TOperatorPrecedenceRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mTypes: TDeclaredTypes;
  mIndex: Integer;
  mParts: TNotComparison;
  mTypeName: string;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mTypes := TDeclaredTypes.Create(AContext.Tree, AContext.Text);
  try
    for mIndex := 0 to High(mTokens) do
    begin
      if not NotComparisonAt(mTokens, mIndex, mParts) or not InStatements(AContext.Tree, mTokens[mIndex].StartPos) then
      begin
        Continue;
      end;
      mTypeName := mTypes.DeclaredType(mTokens[mParts.Operand].Text, mTokens[mParts.Operand].StartPos);
      // not X is T übersetzt bei keinem Typ von X.
      if mTokens[mParts.Op].IsKeyword('is') or ((mTypeName <> '') and not IsLogical(mTypeName)) then
      begin
        ReportPrecedence(AContext, AReport, mTokens, mParts, mTypeName);
      end;
    end;
  finally
    mTypes.Free;
  end;
end;

end.
