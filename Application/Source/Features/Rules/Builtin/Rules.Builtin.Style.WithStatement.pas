/// <summary>Regel with-statement: Anweisung with.</summary>
/// <remarks>
/// Regel with-statement aus Rules.Builtin.Style (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Builtin.Style.WithStatement;

interface

uses
  Rules.Contract,
  Rules.Builtin.Style.LineLength,
  Rules.Builtin.Style.Declarations,
  Rules.Builtin.Style.BeginEnd,
  Rules.Builtin.Style.MethodOrder;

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
  Rules.Registry,
  System.SysUtils,
  System.Math,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Builtin.Style.Tokens,
  Rules.Trees,
  Rules.Builtin.Style.Shared;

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
