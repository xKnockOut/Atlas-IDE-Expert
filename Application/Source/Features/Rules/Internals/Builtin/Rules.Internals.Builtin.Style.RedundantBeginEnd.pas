/// <summary>Regel redundant-begin-end: begin und end um eine einzelne Anweisung.</summary>
/// <remarks>
/// begin/end um eine einzelne Anweisung (Standard aus).
/// Gehört zu Rules.Internals.Builtin.Style; angemeldet wird sie dort in RegisterStyleRules.
/// </remarks>
unit Rules.Internals.Builtin.Style.RedundantBeginEnd;

interface

uses
  Rules.Contract;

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
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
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

/// <summary>Offset hinter dem letzten Zeichen von AToken.</summary>
function EndOffset(const AToken: TPascalToken): Integer;
begin
  Result := AToken.Offset + Length(AToken.Text);
end;

/// <summary>Verschluckt der Zeilenkommentar AComment, was in derselben Zeile hinter dem Token ALast steht?</summary>
function SwallowsRest(const ATokens: TTokens; AComment, ALast: Integer): Boolean;
begin
  Result := ATokens[AComment].Text.StartsWith('//') and (ALast < High(ATokens)) and
    (ATokens[ALast + 1].StartPos.Line = ATokens[ALast].EndPos.Line);
end;

/// <summary>Inhalt zwischen begin (AFirst) und end (ALast) im Wortlaut samt Kommentaren, ohne das Semikolon der
/// Anweisung. Steht dahinter noch ein Kommentar, bleibt es stehen; dafür rückt ALast auf das Semikolon hinter end.
/// </summary>
function CommentedBody(const AText: string; const ATokens: TTokens; AFirst: Integer; var ALast: Integer): string;
var
  mStart, mStop, mBodyLast, mSemicolon: Integer;
begin
  mBodyLast := ALast - 1;
  mStart := ATokens[AFirst + 1].Offset;
  mStop := EndOffset(ATokens[mBodyLast]);
  mSemicolon := PreviousCode(ATokens, ALast);
  if (mSemicolon < mBodyLast) and ATokens[mSemicolon].IsSymbol(';') and (ALast < High(ATokens)) and
    ATokens[ALast + 1].IsSymbol(';') then
  begin
    Inc(ALast);
    Result := Copy(AText, mStart + 1, mStop - mStart);
  end
  else if ATokens[mSemicolon].IsSymbol(';') then
  begin
    Result := Copy(AText, mStart + 1, ATokens[mSemicolon].Offset - mStart) +
      Copy(AText, EndOffset(ATokens[mSemicolon]) + 1, mStop - EndOffset(ATokens[mSemicolon]));
  end
  else
  begin
    Result := Copy(AText, mStart + 1, mStop - mStart);
  end;
  if SwallowsRest(ATokens, mBodyLast, ALast) then
  begin
    Result := Result + TTextLines.LineBreakOf(AText);
  end;
end;

/// <summary>Korrektur, die begin (AFirst) und end (ALast) entfernt; nil mit Direktiven dazwischen, weil die
/// Bedingung sonst verloren ginge.</summary>
function RemoveFix(const AText: string; const ATokens: TTokens; AFirst, ALast, ABodyFirst: Integer): TArray<TRuleFix>;
var
  mLast: Integer;
  mBody: string;
begin
  if HasTokenOf(ATokens, AFirst, ALast, [TPascalTokenKind.Directive]) then
  begin
    Exit(nil);
  end;
  mLast := ALast;
  if HasTokenOf(ATokens, AFirst, ALast, [TPascalTokenKind.Comment]) then
  begin
    mBody := CommentedBody(AText, ATokens, AFirst, mLast);
  end
  else
  begin
    mBody := TokenText(ATokens, ABodyFirst, BodyEnd(ATokens, ALast));
  end;
  Result := [TRuleFix.Create(cTexts[TStyleText.RemoveBeginEnd].Text, [TTextEdit.Create(RangeOf(ATokens, AFirst,
    mLast), mBody)])];
end;

/// <summary>Meldet das Kind AIndex von ANode, wenn es begin/end um eine einzelne Anweisung ist.</summary>
procedure CheckBlock(ANode: TSyntaxNode; AIndex: Integer; const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mChild: TSyntaxNode;
  mFirst, mLast, mBodyFirst: Integer;
begin
  mTokens := AContext.Tree.Tokens;
  mChild := ANode[AIndex];
  mFirst := TokenIndexAt(mTokens, mChild.StartPos);
  if (mFirst < 0) or not mTokens[mFirst].IsKeyword('begin') then
  begin
    Exit;
  end;
  mLast := BlockEnd(mTokens, mFirst, mChild);
  if (mLast > High(mTokens)) or not mTokens[mLast].IsKeyword('end') then
  begin
    Exit;
  end;
  mBodyFirst := TokenIndexAt(mTokens, mChild[0].StartPos);
  if (mBodyFirst < 0) or (BodyEnd(mTokens, mLast) < mBodyFirst) then
  begin
    Exit;
  end;
  AReport.Add(RangeOf(mTokens, mFirst, mFirst), cTexts[TStyleText.BeginEnd].Text, TRuleConfidence.High,
    RemoveFix(AContext.Text, mTokens, mFirst, mLast, mBodyFirst));
end;

/// <summary>Meldet begin/end um eine einzelne Anweisung unter den Kindern von ANode (nicht tiefer).</summary>
procedure CheckBlocks(ANode: TSyntaxNode; const AContext: TRuleContext; const AReport: IRuleReport);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if SingleStatementBlock(ANode, mIndex) then
    begin
      CheckBlock(ANode, mIndex, AContext, AReport);
    end;
  end;
end;

procedure TRedundantBeginEndRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mContext: TRuleContext;
  mReport: IRuleReport;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mContext := AContext;
  mReport := AReport;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Jeder Knoten prüft seine Kinder; die Treffer sortiert die Engine
  // nach Position.
  AContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      CheckBlocks(ANode, mContext, mReport);
      Result := True;
    end);
end;

end.
