/// <summary>Regel with-statement: Anweisung with.</summary>
/// <remarks>
/// with verdeckt, zu welchem Objekt ein Bezeichner gehört (#94).
/// Gehört zu Rules.Internals.Builtin.Style; angemeldet wird sie dort in RegisterStyleRules.
/// </remarks>
unit Rules.Internals.Builtin.Style.WithStatement;

interface

uses
  Rules.Contract;

type
  TWithStatementRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Style.Tokens,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared;

{ TWithStatementRule }
function TWithStatementRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('with-statement', TRuleSeverity.Hint,
    cTexts[TStyleText.WithTitle].Text);
end;

procedure TWithStatementRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mReport: IRuleReport;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mReport := AReport;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  AContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      Keyword: Integer;
    begin
      Result := True;
      if ANode.Kind <> TSyntaxKind.WithStatement then
      begin
        Exit;
      end;
      // Gemeldet wird das Schlüsselwort; die Aktion "with auflösen" liefert #50.
      Keyword := TokenIndexAt(mTokens, ANode.StartPos);
      if (Keyword >= 0) and mTokens[Keyword].IsKeyword('with') then
      begin
        mReport.Add(RangeOf(mTokens, Keyword, Keyword),
          cTexts[TStyleText.WithHides].Text,
          TRuleConfidence.High);
      end;
    end);
end;

end.
