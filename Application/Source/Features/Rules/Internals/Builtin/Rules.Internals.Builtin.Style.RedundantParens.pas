/// <summary>Regel redundant-parens: überflüssige Klammern.</summary>
/// <remarks>
/// Klammern um die ganze Bedingung bzw. rechte Seite (Standard aus).
/// Gehört zu Rules.Internals.Builtin.Style; angemeldet wird sie dort in RegisterStyleRules.
/// </remarks>
unit Rules.Internals.Builtin.Style.RedundantParens;

interface

uses
  Rules.Contract;

type
  TRedundantParensRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Builtin.Style.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared,
  Atlas.Common.Severity.Contract;

{ TRedundantParensRule }
function TRedundantParensRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('redundant-parens', TRuleSeverity.Hint, cTexts[TStyleText.ParensTitle].Text);
end;

/// <summary>Token, hinter dem ein ganzer Ausdruck folgt: if, while, until, case, :=.</summary>
function IsParensLead(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsKeyword('if') or AToken.IsKeyword('while') or AToken.IsKeyword('until');
  Result := Result or AToken.IsKeyword('case') or AToken.IsSymbol(':=');
end;

/// <summary>Token, vor dem eine Anweisung endet: ;, end, else, until, except, finally.</summary>
function EndsStatement(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsSymbol(';') or AToken.IsKeyword('end') or AToken.IsKeyword('else');
  Result := Result or AToken.IsKeyword('until') or AToken.IsKeyword('except') or AToken.IsKeyword('finally');
end;

/// <summary>Umfasst die Klammer, auf die AAfter folgt, den ganzen Ausdruck hinter ALead?</summary>
function ParensFit(const ALead, AAfter: TPascalToken): Boolean;
begin
  if ALead.IsKeyword('if') then
  begin
    Result := AAfter.IsKeyword('then');
  end
  else if ALead.IsKeyword('while') then
  begin
    Result := AAfter.IsKeyword('do');
  end
  else if ALead.IsKeyword('case') then
  begin
    Result := AAfter.IsKeyword('of');
  end
  else
  begin
    Result := EndsStatement(AAfter);
  end;
end;

/// <summary>Runde Klammer direkt hinter ALead um den ganzen Ausdruck; AOpen, AClose: ihre Token.</summary>
function WholeParens(const ATokens: TTokens; ALead: Integer; out AOpen, AClose: Integer): Boolean;
var
  mAfter: Integer;
begin
  Result := False;
  AClose := -1;
  AOpen := NextCode(ATokens, ALead + 1);
  if (AOpen > High(ATokens)) or not ATokens[AOpen].IsSymbol('(') then
  begin
    Exit;
  end;
  AClose := MatchingParen(ATokens, AOpen);
  if (AClose < 0) or not ATokens[AClose].IsSymbol(')') then
  begin
    Exit;
  end;
  mAfter := NextCode(ATokens, AClose + 1);
  Result := (mAfter <= High(ATokens)) and ParensFit(ATokens[ALead], ATokens[mAfter]);
end;

/// <summary>Edit, der die Klammer AIndex entfernt; ein Leerzeichen bleibt, wo sonst zwei Wörter zusammenwüchsen
/// (if(A)then).</summary>
function RemoveParen(const ATokens: TTokens; AIndex: Integer): TTextEdit;
const
  cWords = [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword, TPascalTokenKind.Number];
var
  mText: string;
begin
  mText := '';
  if (ATokens[AIndex - 1].Kind in cWords) and (ATokens[AIndex + 1].Kind in cWords) and
    (ATokens[AIndex - 1].Offset + Length(ATokens[AIndex - 1].Text) = ATokens[AIndex].Offset) and
    (ATokens[AIndex + 1].Offset = ATokens[AIndex].Offset + 1) then
  begin
    mText := ' ';
  end;
  Result := TTextEdit.Create(RangeOf(ATokens, AIndex, AIndex), mText);
end;

procedure TRedundantParensRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mIndex, mOpen, mClose: Integer;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  for mIndex := 0 to High(mTokens) do
  begin
    if not IsParensLead(mTokens[mIndex]) or not WholeParens(mTokens, mIndex, mOpen, mClose) or
      not InStatements(AContext.Tree.Root, mTokens[mOpen].StartPos) then
    begin
      Continue;
    end;
    AReport.Add(RangeOf(mTokens, mOpen, mClose), cTexts[TStyleText.Parens].Text,
      TRuleConfidence.High, [TRuleFix.Create(cTexts[TStyleText.RemoveParens].Text,
      [RemoveParen(mTokens, mOpen), RemoveParen(mTokens, mClose)], True)]);
  end;
end;

end.
