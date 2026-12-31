/// <summary>Regel bool-compare: Boolean mit True oder False verglichen.</summary>
/// <remarks>
/// Regel bool-compare aus Rules.Internals.Builtin.Style (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Style.BoolCompare;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Style.LineLength,
  Rules.Internals.Builtin.Style.Declarations,
  Rules.Internals.Builtin.Style.BeginEnd,
  Rules.Internals.Builtin.Style.MethodOrder;

type
  TBoolCompareRule = class(TInterfacedObject, IRule)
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
  System.Math,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Builtin.Style.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared,
  Atlas.Common.Severity.Contract;

{ TBoolCompareRule }
function TBoolCompareRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('bool-compare', TRuleSeverity.Hint, cTexts[TStyleText.BoolCompareTitle].Text);
end;

type
  /// <summary>Vergleich mit True oder False: Token links und rechts des Operators, der Bezeichner und das Literal.
  /// </summary>
  TBoolCompare = record
    Left: Integer;
    Right: Integer;
    Name: Integer;
    Literal: Integer;
  end;

function IsBoolLiteral(const AToken: TPascalToken): Boolean;
begin
  Result := MatchText(AToken.Text, ['True', 'False']);
end;

/// <summary>Steht am Operator AIndex ein Bezeichner im Vergleich mit True oder False?</summary>
function BoolCompareAt(const ATokens: TTokens; AIndex: Integer; out ACompare: TBoolCompare): Boolean;
begin
  Result := False;
  ACompare := Default(TBoolCompare);
  ACompare.Left := PreviousCode(ATokens, AIndex);
  ACompare.Right := NextCode(ATokens, AIndex + 1);
  if (ACompare.Left < 0) or (ACompare.Right > High(ATokens)) then
  begin
    Exit;
  end;
  if IsBoolLiteral(ATokens[ACompare.Right]) then
  begin
    ACompare.Name := ACompare.Left;
    ACompare.Literal := ACompare.Right;
  end
  else if IsBoolLiteral(ATokens[ACompare.Left]) then
  begin
    ACompare.Name := ACompare.Right;
    ACompare.Literal := ACompare.Left;
  end
  else
  begin
    Exit;
  end;
  Result := (ATokens[ACompare.Name].Kind = TPascalTokenKind.Identifier) and not IsBoolLiteral(ATokens[ACompare.Name]);
end;

/// <summary>Token, hinter dem eine ganze Bedingung beginnt: if, while, until, (, :=, Komma.</summary>
function OpensCondition(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsKeyword('if') or AToken.IsKeyword('while') or AToken.IsKeyword('until');
  Result := Result or AToken.IsSymbol('(') or AToken.IsSymbol(':=') or AToken.IsSymbol(',');
end;

/// <summary>Token, vor dem eine ganze Bedingung endet: then, do, end, ), ;, Komma.</summary>
function ClosesCondition(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsKeyword('then') or AToken.IsKeyword('do') or AToken.IsKeyword('end');
  Result := Result or AToken.IsSymbol(')') or AToken.IsSymbol(';') or AToken.IsSymbol(',');
end;

/// <summary>Ist der Vergleich eine ganze Bedingung? Sonst bindet z. B. "A and X = True" anders, als es aussieht.
/// </summary>
function WholeCondition(const ATokens: TTokens; const ACompare: TBoolCompare): Boolean;
var
  mPrev, mNext: Integer;
begin
  mPrev := PreviousCode(ATokens, ACompare.Left);
  mNext := NextCode(ATokens, ACompare.Right + 1);
  Result := (mPrev >= 0) and (mNext <= High(ATokens));
  Result := Result and OpensCondition(ATokens[mPrev]) and ClosesCondition(ATokens[mNext]);
end;

procedure ReportBoolCompare(const ATokens: TTokens; AIndex: Integer; const ACompare: TBoolCompare;
  const AReport: IRuleReport);
var
  mNegate: Boolean;
  mText: string;
begin
  mNegate := SameText(ATokens[ACompare.Literal].Text, 'False') <> ATokens[AIndex].IsSymbol('<>');
  mText := IfThen(mNegate, 'not ', '') + ATokens[ACompare.Name].Text;
  AReport.Add(RangeOf(ATokens, ACompare.Left, ACompare.Right),
    cTexts[TStyleText.BoolCompare].Fmt([ATokens[ACompare.Literal].Text]),
    TRuleConfidence.High, [TRuleFix.Create(cTexts[TStyleText.ReplaceWith].Fmt([mText]),
    [TTextEdit.Create(RangeOf(ATokens, ACompare.Left, ACompare.Right), mText)], True)]);
end;

procedure TBoolCompareRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mTypes: TDeclaredTypes;
  mIndex: Integer;
  mCompare: TBoolCompare;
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
      if not (mTokens[mIndex].IsSymbol('=') or mTokens[mIndex].IsSymbol('<>')) then
      begin
        Continue;
      end;
      if not BoolCompareAt(mTokens, mIndex, mCompare) or not WholeCondition(mTokens, mCompare) then
      begin
        Continue;
      end;
      if InStatements(AContext.Tree.Root, mTokens[mIndex].StartPos) and
        SameText(mTypes.DeclaredType(mTokens[mCompare.Name].Text, mTokens[mCompare.Name].StartPos), 'Boolean') then
      begin
        ReportBoolCompare(mTokens, mIndex, mCompare, AReport);
      end;
    end;
  finally
    mTypes.Free;
  end;
end;

end.
