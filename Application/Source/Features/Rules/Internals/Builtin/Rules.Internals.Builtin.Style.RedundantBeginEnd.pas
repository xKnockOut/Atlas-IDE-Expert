/// <summary>Regel redundant-begin-end: begin und end um eine einzelne Anweisung.</summary>
/// <remarks>
/// Regel redundant-begin-end aus Rules.Internals.Builtin.Style (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Style.RedundantBeginEnd;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Style.LineLength,
  Rules.Internals.Builtin.Style.Declarations,
  Rules.Internals.Builtin.Style.BeginEnd,
  Rules.Internals.Builtin.Style.MethodOrder;

type
  TRedundantBeginEndRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Builtin.Style.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared,
  Atlas.Common.Severity.Contract;

/// <summary>Text der Tokens AFirst..ALast ohne Kommentare, mit einem Leerzeichen wo im Quelltext Abstand war.</summary>
function TokenText(const ATokens: TTokens; AFirst, ALast: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := AFirst to ALast do
  begin
    if IsTrivia(ATokens[mIndex]) then
    begin
      Continue;
    end;
    if (Result <> '') and (mIndex > AFirst) and ((ATokens[mIndex].StartPos.Line <> ATokens[mIndex - 1].EndPos.Line) or
      (ATokens[mIndex].StartPos.Character > ATokens[mIndex - 1].EndPos.Character)) then
    begin
      Result := Result + ' ';
    end;
    Result := Result + ATokens[mIndex].Text;
  end;
end;

{ TRedundantBeginEndRule }
function TRedundantBeginEndRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('redundant-begin-end', TRuleSeverity.Hint,
    cTexts[TStyleText.BeginEndTitle].Text);
end;

/// <summary>Endet die Anweisung mit einem if ohne else (auch verschachtelt in for/while/with)?</summary>
function EndsWithOpenIf(ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): am letzten Kind entlang, z. B. durch lange else-if-Ketten.
  Result := False;
  mNode := ANode;
  while mNode <> nil do
    case mNode.Kind of
      TSyntaxKind.IfStatement:
        if mNode.ChildCount < 3 then
        begin
          Result := True;
          mNode := nil;
        end
        else
        begin
          mNode := mNode[mNode.ChildCount - 1];
        end;
      TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement, TSyntaxKind.WithStatement:
        if mNode.ChildCount = 0 then
        begin
          mNode := nil;
        end
        else
        begin
          mNode := mNode[mNode.ChildCount - 1];
        end;
    else
      mNode := nil;
    end;
end;

/// <summary>Knoten, deren Kinder Rümpfe sind (if, Schleifen, with, case-Zweige, except-Handler).</summary>
function HasBodies(ANode: TSyntaxNode): Boolean;
begin
  Result := ANode.Kind in [TSyntaxKind.IfStatement, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement,
    TSyntaxKind.WhileStatement, TSyntaxKind.WithStatement, TSyntaxKind.CaseItem, TSyntaxKind.CaseElse,
    TSyntaxKind.ExceptionHandler];
end;

/// <summary>Ist das Kind AIndex von ANode ein Rumpf aus begin/end mit genau einer Anweisung, deren begin/end
/// wegfallen kann?</summary>
function SingleStatementBlock(ANode: TSyntaxNode; AIndex: Integer): Boolean;
var
  mChild: TSyntaxNode;
  mIsThenOfElse: Boolean;
begin
  mChild := ANode[AIndex];
  Result := (mChild.Kind = TSyntaxKind.Block) and (mChild.ChildCount = 1) and HasBodies(ANode);
  // Die Bedingung des if ist kein Rumpf.
  Result := Result and not ((ANode.Kind = TSyntaxKind.IfStatement) and (AIndex = 0));
  if not Result then
  begin
    Exit;
  end;
  // Dangling else: if A then begin if B then X; end else Y;
  mIsThenOfElse := (ANode.Kind = TSyntaxKind.IfStatement) and (AIndex = 1) and (ANode.ChildCount > 2);
  Result := not (mIsThenOfElse and EndsWithOpenIf(mChild[0]));
end;

/// <summary>Token, an dem ABlock endet (ab AFirst gesucht); High + 1 ohne.</summary>
function BlockEnd(const ATokens: TTokens; AFirst: Integer; ABlock: TSyntaxNode): Integer;
begin
  Result := AFirst;
  while (Result <= High(ATokens)) and ((ATokens[Result].EndPos.Line < ABlock.EndPos.Line) or
    ((ATokens[Result].EndPos.Line = ABlock.EndPos.Line) and (ATokens[Result].EndPos.Character <
    ABlock.EndPos.Character))) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Letztes Token der Anweisung vor "end" (ALast), ohne ihr abschließendes Semikolon.</summary>
function BodyEnd(const ATokens: TTokens; ALast: Integer): Integer;
begin
  Result := PreviousCode(ATokens, ALast);
  if ATokens[Result].IsSymbol(';') then
  begin
    Result := PreviousCode(ATokens, Result);
  end;
end;

/// <summary>Meldet das Kind AIndex von ANode, wenn es begin/end um eine einzelne Anweisung ist.</summary>
procedure CheckBlock(ANode: TSyntaxNode; AIndex: Integer; const ATokens: TTokens; const AReport: IRuleReport);
var
  mChild: TSyntaxNode;
  mFirst, mLast, mBodyFirst, mBodyLast: Integer;
begin
  mChild := ANode[AIndex];
  mFirst := TokenIndexAt(ATokens, mChild.StartPos);
  if (mFirst < 0) or not ATokens[mFirst].IsKeyword('begin') then
  begin
    Exit;
  end;
  mLast := BlockEnd(ATokens, mFirst, mChild);
  if (mLast > High(ATokens)) or not ATokens[mLast].IsKeyword('end') then
  begin
    Exit;
  end;
  mBodyFirst := TokenIndexAt(ATokens, mChild[0].StartPos);
  if mBodyFirst < 0 then
  begin
    Exit;
  end;
  mBodyLast := BodyEnd(ATokens, mLast);
  if mBodyLast < mBodyFirst then
  begin
    Exit;
  end;
  AReport.Add(RangeOf(ATokens, mFirst, mFirst), cTexts[TStyleText.BeginEnd].Text,
    TRuleConfidence.High, [TRuleFix.Create(cTexts[TStyleText.RemoveBeginEnd].Text, [TTextEdit.Create(RangeOf(ATokens,
      mFirst, mLast),
    TokenText(ATokens, mBodyFirst, mBodyLast))])]);
end;

/// <summary>Meldet begin/end um eine einzelne Anweisung unter den Kindern von ANode (nicht tiefer).</summary>
procedure CheckBlocks(ANode: TSyntaxNode; const ATokens: TTokens; const AReport: IRuleReport);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if SingleStatementBlock(ANode, mIndex) then
    begin
      CheckBlock(ANode, mIndex, ATokens, AReport);
    end;
  end;
end;

procedure TRedundantBeginEndRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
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
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Jeder Knoten prüft seine Kinder; die Treffer sortiert die Engine
  // nach Position.
  AContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      CheckBlocks(ANode, mTokens, mReport);
      Result := True;
    end);
end;

end.
