/// <summary>Regel with-statement: Anweisung with.</summary>
/// <remarks>
/// Regel with-statement aus Rules.Internals.Builtin.Style (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Style.WithStatement;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Style.LineLength,
  Rules.Internals.Builtin.Style.Declarations,
  Rules.Internals.Builtin.Style.BeginEnd,
  Rules.Internals.Builtin.Style.MethodOrder;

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
  Rules.Internals.Registry,
  System.SysUtils,
  System.Math,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Style.Tokens,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared;

{ TWithStatementRule }
function TWithStatementRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('with-statement', TRuleSeverity.Hint, 'with-Anweisung');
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
