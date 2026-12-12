unit Rules.Builtin.Exceptions.InheritedConstructorAfterTry;

// Regel inherited-constructor-after-try aus Rules.Builtin.Exceptions (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract,
  Rules.Builtin.Concurrency.ThreadExecute;

type
  TInheritedConstructorAfterTryRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ConditionalBranches,
  Rules.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Exceptions.Shared;

{ TInheritedConstructorAfterTryRule }
function TInheritedConstructorAfterTryRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('inherited-constructor-after-try', TRuleSeverity.Hint,
    cTexts[TExceptionsText.TryTitle].Text);
end;

/// <summary>Knoten unter ARoot in Quelltextreihenfolge, ohne Rekursion (#1094). Mit ASkipRoutines ohne
/// eingebettete Routinen und anonyme Methoden.</summary>
function NodesBelow(ARoot: TSyntaxNode; ASkipRoutines: Boolean): TArray<TSyntaxNode>;
var
  mStack: TArray<TSyntaxNode>;
  mCount, mIndex, mFound: Integer;
  mNode: TSyntaxNode;
begin
  SetLength(Result, 64);
  mFound := 0;
  SetLength(mStack, 64);
  mStack[0] := ARoot;
  mCount := 1;
  while mCount > 0 do
  begin
    Dec(mCount);
    mNode := mStack[mCount];
    if mFound = Length(Result) then
    begin
      SetLength(Result, 2 * mFound);
    end;
    Result[mFound] := mNode;
    Inc(mFound);
    if mCount + mNode.ChildCount > Length(mStack) then
    begin
      SetLength(mStack, 2 * (mCount + mNode.ChildCount));
    end;
    for mIndex := mNode.ChildCount - 1 downto 0 do
    begin
      if not ASkipRoutines or not (mNode[mIndex].Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]) then
      begin
        mStack[mCount] := mNode[mIndex];
        Inc(mCount);
      end;
    end;
  end;
  SetLength(Result, mFound);
end;

procedure TInheritedConstructorAfterTryRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mPaths, mLines: TArray<string>;
  mLineBreak: string;

  function PathOf(ANode: TSyntaxNode): string;
  begin
    Result := TConditionalBranches.PathAt(mPaths, TokenFrom(mTokens, ANode.StartOffset));
  end;

  function IsConstructor(ARoutine: TSyntaxNode): Boolean;
  var
    mHead: string;
  begin
    // class constructor ruft kein inherited auf; dort gibt es kein Self.
    mHead := TrimLeft(Copy(AContext.Text, ARoutine.StartOffset + 1, Length('constructor') + 1));
    Result := StartsText('constructor', mHead) and (Length(mHead) > Length('constructor')) and
      CharInSet(mHead[Length('constructor') + 1], [' ', #9, #10, #13]);
  end;

  // inherited ohne Namen, mit dem eigenen Namen oder Create…: der geerbte Konstruktor.
  function IsConstructorCall(ANode: TSyntaxNode; const AOwn: string): Boolean;
  begin
    Result := (ANode.Kind = TSyntaxKind.InheritedExpr) and ((ANode.Name = '') or SameText(ANode.Name, AOwn) or
      StartsText('Create', ANode.Name));
  end;

  // Korrektur, wenn der Aufruf die erste Anweisung des try-Teils ist: vor try ziehen.
  function MoveBeforeTry(ATry, ACall: TSyntaxNode): TArray<TRuleFix>;
  var
    mStatement: TSyntaxNode;
    mTryToken, mLast, mSemicolon: Integer;
    mText, mBefore: string;
    mRemoval: TTextRange;
  begin
    Result := nil;
    mStatement := ACall;
    while (mStatement <> nil) and (mStatement.Parent <> ATry) do
    begin
      mStatement := mStatement.Parent;
    end;
    if (mStatement = nil) or (ATry.ChildCount = 0) or (ATry[0] <> mStatement) or
      (mStatement.Kind <> TSyntaxKind.CallStatement) then
    begin
      Exit;
    end;
    mTryToken := TokenFrom(mTokens, ATry.StartOffset);
    // Kommentare zwischen try und Aufruf gingen mit dem Verschieben verloren.
    if (mTryToken + 1 > High(mTokens)) or (mTokens[mTryToken + 1].Offset <> mStatement.StartOffset) then
    begin
      Exit;
    end;
    mLast := PreviousCode(mTokens, TokenFrom(mTokens, mStatement.EndOffset));
    mSemicolon := NextCode(mTokens, mLast + 1);
    mRemoval := TTextRange.Create(mTokens[mTryToken].EndPos, mTokens[mLast].EndPos);
    if (mSemicolon <= High(mTokens)) and mTokens[mSemicolon].IsSymbol(';') then
    begin
      mRemoval.EndPos := mTokens[mSemicolon].EndPos;
    end;
    mText := Copy(AContext.Text, mStatement.StartOffset + 1, mStatement.EndOffset - mStatement.StartOffset);
    mBefore := Trim(Copy(mLines[mTokens[mTryToken].StartPos.Line], 1, mTokens[mTryToken].StartPos.Character));
    if mBefore = '' then
    begin
      mText := mText + ';' + mLineBreak + TTextLines.IndentOf(mLines[mTokens[mTryToken].StartPos.Line]);
    end
    else
    begin
      mText := mText + '; ';
    end;
    Result := [TRuleFix.Create(cTexts[TExceptionsText.MoveBeforeTry].Fmt([Trim(Copy(AContext.Text, ACall.StartOffset +
      1,
      ACall.EndOffset - ACall.StartOffset))]), [TTextEdit.Create(TTextRange.Create(mTokens[mTryToken].StartPos,
      mTokens[mTryToken].StartPos), mText), TTextEdit.Create(mRemoval, '')], True)];
  end;

  // Eigener Name des Konstruktors ohne Klasse.
  function OwnName(ARoutine: TSyntaxNode): string;
  begin
    Result := ARoutine.Name;
    if LastDelimiter('.', Result) > 0 then
    begin
      Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
    end;
  end;

  // Aufrufe des geerbten Konstruktors und try-Anweisungen im Rumpf ABody, ohne eingebettete Routinen.
  procedure CollectBody(ABody: TSyntaxNode; const AOwn: string; out ACalls, ATrys: TArray<TSyntaxNode>);
  var
    mNode: TSyntaxNode;
  begin
    ACalls := nil;
    ATrys := nil;
    for mNode in NodesBelow(ABody, True) do
    begin
      if IsConstructorCall(mNode, AOwn) then
      begin
        ACalls := ACalls + [mNode];
      end
      else if mNode.Kind = TSyntaxKind.TryStatement then
      begin
        ATrys := ATrys + [mNode];
      end;
    end;
  end;

  // Erster Aufruf des geerbten Konstruktors nach ATry; nil, wenn einer vor ATry steht oder keiner folgt.
  // Zweige von {$IFDEF}, die sich ausschließen, zählen nicht gegeneinander.
  function CallAfter(ATry: TSyntaxNode; const ATryPath: string; const ACalls: TArray<TSyntaxNode>): TSyntaxNode;
  var
    mCall: TSyntaxNode;
  begin
    Result := nil;
    for mCall in ACalls do
    begin
      if TConditionalBranches.Exclusive(ATryPath, PathOf(mCall)) then
      begin
        Continue;
      end;
      if mCall.StartOffset < ATry.StartOffset then
      begin
        Exit(nil);
      end;
      if Result = nil then
      begin
        Result := mCall;
      end;
    end;
  end;

  // Steht schon ein gemeldetes try in einem Zweig, der sich mit ATryPath nicht ausschließt?
  function ReportedBefore(const ATryPath: string; const AReported: TArray<TSyntaxNode>): Boolean;
  var
    mNode: TSyntaxNode;
  begin
    Result := False;
    for mNode in AReported do
    begin
      Result := Result or not TConditionalBranches.Exclusive(ATryPath, PathOf(mNode));
    end;
  end;

  procedure CheckConstructor(ARoutine: TSyntaxNode);
  var
    mBody, mTry, mAfter: TSyntaxNode;
    mTryPath: string;
    mCalls, mTrys, mReported: TArray<TSyntaxNode>;
  begin
    mBody := ARoutine.FindChild(TSyntaxKind.Block);
    if mBody = nil then
    begin
      Exit;
    end;
    CollectBody(mBody, OwnName(ARoutine), mCalls, mTrys);
    mReported := nil;
    for mTry in mTrys do
    begin
      mTryPath := PathOf(mTry);
      mAfter := CallAfter(mTry, mTryPath, mCalls);
      // Gemeldet wird das erste try; ein späteres nur in einem anderen Zweig.
      if (mAfter = nil) or ReportedBefore(mTryPath, mReported) then
      begin
        Continue;
      end;
      mReported := mReported + [mTry];
      AReport.Add(TTextRange.Create(mTry.StartPos, TTextPosition.Create(mTry.StartPos.Line,
        mTry.StartPos.Character + Length('try'))), cTexts[TExceptionsText.TryBeforeInherited].Text,
          TRuleConfidence.High, MoveBeforeTry(mTry, mAfter));
    end;
  end;

var
  mNode: TSyntaxNode;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mPaths := TConditionalBranches.Paths(mTokens);
  mLines := TTextLines.SplitLines(AContext.Text, mLineBreak);
  for mNode in NodesBelow(AContext.Tree.Root, False) do
  begin
    if (mNode.Kind = TSyntaxKind.RoutineDecl) and IsConstructor(mNode) then
    begin
      CheckConstructor(mNode);
    end;
  end;
end;

end.
