/// <summary>Regel inherited-constructor-after-try: geerbter Konstruktor erst im try-Block.</summary>
/// <remarks>
/// Regel inherited-constructor-after-try aus Rules.Internals.Builtin.Exceptions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Exceptions.InheritedConstructorAfterTry;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Concurrency.ThreadExecute;

type
  TInheritedConstructorAfterTryRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ConditionalBranches,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Exceptions.Shared,
  Atlas.Common.Severity.Contract;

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

type
  /// <summary>Ein Lauf von inherited-constructor-after-try über eine Unit.</summary>
  TInheritedConstructorScan = class
  private
    /// <summary>Datei, Baum und Optionen der geprüften Unit.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Befunde auf.</summary>
    FReport: IRuleReport;
    /// <summary>Token der Unit.</summary>
    FTokens: TTokens;
    /// <summary>Zweig der bedingten Übersetzung je Token.</summary>
    FPaths: TArray<string>;
    /// <summary>Zeilen der Unit für die Korrektur.</summary>
    FLines: TArray<string>;
    /// <summary>Zeilenumbruch der Unit.</summary>
    FLineBreak: string;
    /// <summary>Zweig der bedingten Übersetzung, in dem ANode beginnt.</summary>
    function PathOf(ANode: TSyntaxNode): string;
    /// <summary>Beginnt ARoutine mit constructor? class constructor zählt nicht.</summary>
    function IsConstructor(ARoutine: TSyntaxNode): Boolean;
    /// <summary>inherited ohne Namen, mit dem eigenen Namen oder Create…: der geerbte Konstruktor.</summary>
    function IsConstructorCall(ANode: TSyntaxNode; const AOwn: string): Boolean;
    /// <summary>Korrektur, wenn der Aufruf die erste Anweisung des try-Teils ist: vor try ziehen.</summary>
    function MoveBeforeTry(ATry, ACall: TSyntaxNode): TArray<TRuleFix>;
    /// <summary>Eigener Name des Konstruktors ohne Klasse.</summary>
    function OwnName(ARoutine: TSyntaxNode): string;
    /// <summary>Aufrufe des geerbten Konstruktors und try-Anweisungen im Rumpf ABody, ohne eingebettete
    /// Routinen.</summary>
    procedure CollectBody(ABody: TSyntaxNode; const AOwn: string; out ACalls, ATrys: TArray<TSyntaxNode>);
    /// <summary>Erster Aufruf des geerbten Konstruktors nach ATry; nil, wenn einer vor ATry steht oder keiner folgt.
    /// Zweige von {$IFDEF}, die sich ausschließen, zählen nicht gegeneinander.</summary>
    function CallAfter(ATry: TSyntaxNode; const ATryPath: string; const ACalls: TArray<TSyntaxNode>): TSyntaxNode;
    /// <summary>Steht schon ein gemeldetes try in einem Zweig, der sich mit ATryPath nicht ausschließt?</summary>
    function ReportedBefore(const ATryPath: string; const AReported: TArray<TSyntaxNode>): Boolean;
    /// <summary>Meldet im Konstruktor ARoutine das erste try je Zweig, nach dem erst der geerbte Konstruktor
    /// folgt.</summary>
    procedure CheckConstructor(ARoutine: TSyntaxNode);
  public
    /// <summary>Übernimmt, was die Prüfschritte gemeinsam brauchen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft die Unit und meldet die Befunde.</summary>
    procedure Run;
  end;

{ TInheritedConstructorScan }

constructor TInheritedConstructorScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FTokens := AContext.Tree.Tokens;
  FPaths := TConditionalBranches.Paths(FTokens);
  FLines := TTextLines.SplitLines(AContext.Text, FLineBreak);
end;

function TInheritedConstructorScan.PathOf(ANode: TSyntaxNode): string;
begin
  Result := TConditionalBranches.PathAt(FPaths, TokenFrom(FTokens, ANode.StartOffset));
end;

function TInheritedConstructorScan.IsConstructor(ARoutine: TSyntaxNode): Boolean;
var
  mHead: string;
begin
  // class constructor ruft kein inherited auf; dort gibt es kein Self.
  mHead := TrimLeft(Copy(FContext.Text, ARoutine.StartOffset + 1, Length('constructor') + 1));
  Result := StartsText('constructor', mHead) and (Length(mHead) > Length('constructor')) and
    CharInSet(mHead[Length('constructor') + 1], [' ', #9, #10, #13]);
end;

function TInheritedConstructorScan.IsConstructorCall(ANode: TSyntaxNode; const AOwn: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.InheritedExpr) and ((ANode.Name = '') or SameText(ANode.Name, AOwn) or
    StartsText('Create', ANode.Name));
end;

function TInheritedConstructorScan.MoveBeforeTry(ATry, ACall: TSyntaxNode): TArray<TRuleFix>;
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
  mTryToken := TokenFrom(FTokens, ATry.StartOffset);
  // Kommentare zwischen try und Aufruf gingen mit dem Verschieben verloren.
  if (mTryToken + 1 > High(FTokens)) or (FTokens[mTryToken + 1].Offset <> mStatement.StartOffset) then
  begin
    Exit;
  end;
  mLast := PreviousCode(FTokens, TokenFrom(FTokens, mStatement.EndOffset));
  mSemicolon := NextCode(FTokens, mLast + 1);
  mRemoval := TTextRange.Create(FTokens[mTryToken].EndPos, FTokens[mLast].EndPos);
  if (mSemicolon <= High(FTokens)) and FTokens[mSemicolon].IsSymbol(';') then
  begin
    mRemoval.EndPos := FTokens[mSemicolon].EndPos;
  end;
  mText := Copy(FContext.Text, mStatement.StartOffset + 1, mStatement.EndOffset - mStatement.StartOffset);
  mBefore := Trim(Copy(FLines[FTokens[mTryToken].StartPos.Line], 1, FTokens[mTryToken].StartPos.Character));
  if mBefore = '' then
  begin
    mText := mText + ';' + FLineBreak + TTextLines.IndentOf(FLines[FTokens[mTryToken].StartPos.Line]);
  end
  else
  begin
    mText := mText + '; ';
  end;
  Result := [TRuleFix.Create(cTexts[TExceptionsText.MoveBeforeTry].Fmt([Trim(Copy(FContext.Text, ACall.StartOffset +
    1,
    ACall.EndOffset - ACall.StartOffset))]), [TTextEdit.Create(TTextRange.Create(FTokens[mTryToken].StartPos,
    FTokens[mTryToken].StartPos), mText), TTextEdit.Create(mRemoval, '')], True)];
end;

function TInheritedConstructorScan.OwnName(ARoutine: TSyntaxNode): string;
begin
  Result := ARoutine.Name;
  if LastDelimiter('.', Result) > 0 then
  begin
    Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
  end;
end;

procedure TInheritedConstructorScan.CollectBody(ABody: TSyntaxNode; const AOwn: string;
  out ACalls, ATrys: TArray<TSyntaxNode>);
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

function TInheritedConstructorScan.CallAfter(ATry: TSyntaxNode; const ATryPath: string;
  const ACalls: TArray<TSyntaxNode>): TSyntaxNode;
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

function TInheritedConstructorScan.ReportedBefore(const ATryPath: string;
  const AReported: TArray<TSyntaxNode>): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := False;
  for mNode in AReported do
  begin
    Result := Result or not TConditionalBranches.Exclusive(ATryPath, PathOf(mNode));
  end;
end;

procedure TInheritedConstructorScan.CheckConstructor(ARoutine: TSyntaxNode);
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
    FReport.Add(TTextRange.Create(mTry.StartPos, TTextPosition.Create(mTry.StartPos.Line,
      mTry.StartPos.Character + Length('try'))), cTexts[TExceptionsText.TryBeforeInherited].Text,
        TRuleConfidence.High, MoveBeforeTry(mTry, mAfter));
  end;
end;

procedure TInheritedConstructorScan.Run;
var
  mNode: TSyntaxNode;
begin
  for mNode in NodesBelow(FContext.Tree.Root, False) do
  begin
    if (mNode.Kind = TSyntaxKind.RoutineDecl) and IsConstructor(mNode) then
    begin
      CheckConstructor(mNode);
    end;
  end;
end;

{ TInheritedConstructorAfterTryRule }

procedure TInheritedConstructorAfterTryRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TInheritedConstructorScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TInheritedConstructorScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
