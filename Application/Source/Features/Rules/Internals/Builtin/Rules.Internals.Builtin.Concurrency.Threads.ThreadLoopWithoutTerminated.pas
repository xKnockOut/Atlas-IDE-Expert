/// <summary>Regel thread-loop-without-terminated: Schleife in Execute, die Terminated nicht prüft.</summary>
/// <remarks>
/// Regel thread-loop-without-terminated aus Rules.Internals.Builtin.Concurrency (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.Threads.ThreadLoopWithoutTerminated;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TThreadLoopWithoutTerminatedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Derived,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.Threads.Shared,
  Atlas.Common.Severity.Contract;

const
  cThreadWaitCalls: array[0..6] of string = ('Sleep', 'WaitFor', 'WaitForSingleObject', 'WaitForMultipleObjects',
    'MsgWaitForMultipleObjects', 'Wait', 'Yield');

{ TThreadLoopWithoutTerminatedRule }
function TThreadLoopWithoutTerminatedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('thread-loop-without-terminated', TRuleSeverity.Warning,
    cTexts[TConcurrencyThreadsText.TerminatedTitle].Text);
end;

/// <summary>Kommt AIndex in AItems vor?</summary>
function ContainsIndex(const AItems: TArray<Integer>; AIndex: Integer): Boolean;
var
  mItem: Integer;
begin
  Result := False;
  for mItem in AItems do
  begin
    Result := Result or (mItem = AIndex);
  end;
end;

type
  /// <summary>Ein Lauf von TThreadLoopWithoutTerminatedRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TThreadLoopWithoutTerminatedScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FRoutines: TArray<TSyntaxNode>;
    FNames: TArray<TArray<string>>;
    function IsConstant(ANode: TSyntaxNode; const AValue: string): Boolean;
    procedure CollectNames(ANode: TSyntaxNode; var ANames: TArray<string>);
    function MentionsAny(ANode: TSyntaxNode; const ACandidates: array of string): Boolean;
    function CalledOnlyFrom(AIndex: Integer; const AReached: TArray<Integer>): Boolean;
    function ThreadRoutines(const AClass: string): TArray<TSyntaxNode>;
    function Fix(ALoop: TSyntaxNode): TArray<TRuleFix>;
    function HasMethod(const AName: string): Boolean;
    procedure CheckLoop(ANode: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode);
    /// <summary>Verlässt die Schleife ALoop sich selbst über Break oder Exit (while True do … if Quit then Break)?
    /// Dann hat der Thread ein eigenes Ende, das Terminated nicht braucht.</summary>
    class function HasOwnExit(ALoop: TSyntaxNode): Boolean; static;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TThreadLoopWithoutTerminatedScan }
constructor TThreadLoopWithoutTerminatedScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TThreadLoopWithoutTerminatedScan.IsConstant(ANode: TSyntaxNode; const AValue: string): Boolean;
begin
  Result := (ANode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.Literal]) and SameText(ANode.Name, AValue);
end;

// Alle Bezeichner (auch hinter einem Punkt), ohne anonyme Methoden.
procedure TThreadLoopWithoutTerminatedScan.CollectNames(ANode: TSyntaxNode; var ANames: TArray<string>);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht), Reihenfolge wie die frühere Rekursion.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Continue;
      end;
      if (mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and not MatchText(mNode.Name, ANames) then
      begin
        ANames := ANames + [mNode.Name];
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TThreadLoopWithoutTerminatedScan.MentionsAny(ANode: TSyntaxNode; const ACandidates: array of string): Boolean;
var
  mFound: TArray<string>;
  mName: string;
begin
  mFound := nil;
  CollectNames(ANode, mFound);
  for mName in ACandidates do
  begin
    if MatchText(mName, mFound) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Ruft eine andere Routine die Methode der Routine AIndex auf, und kommen alle diese Aufrufer in AReached vor?
function TThreadLoopWithoutTerminatedScan.CalledOnlyFrom(AIndex: Integer; const AReached: TArray<Integer>): Boolean;
var
  mOther: Integer;
  mMethod: string;
  mAny: Boolean;
begin
  mMethod := MethodPart(FRoutines[AIndex].Name);
  mAny := False;
  Result := True;
  for mOther := 0 to High(FRoutines) do
  begin
    if (mOther <> AIndex) and MatchText(mMethod, FNames[mOther]) then
    begin
      mAny := True;
      Result := Result and ContainsIndex(AReached, mOther);
    end;
  end;
  Result := Result and mAny;
end;

// Execute und die Methoden der Klasse, die nur aus Execute heraus (auch über andere solche Methoden) kommen.
function TThreadLoopWithoutTerminatedScan.ThreadRoutines(const AClass: string): TArray<TSyntaxNode>;
var
  mReached: TArray<Integer>;
  mIndex, mCount: Integer;
begin
  Result := nil;
  mReached := nil;
  for mIndex := 0 to High(FRoutines) do
  begin
    if SameText(FRoutines[mIndex].Name, AClass + '.Execute') then
    begin
      mReached := mReached + [mIndex];
    end;
  end;
  repeat
    mCount := Length(mReached);
    for mIndex := 0 to High(FRoutines) do
    begin
      if (mReached <> nil) and not ContainsIndex(mReached, mIndex) and
        SameText(ClassPart(FRoutines[mIndex].Name), AClass) and CalledOnlyFrom(mIndex, mReached) then
      begin
        mReached := mReached + [mIndex];
      end;
    end;
  until mCount = Length(mReached);
  for mIndex in mReached do
  begin
    Result := Result + [FRoutines[mIndex]];
  end;
end;

function TThreadLoopWithoutTerminatedScan.Fix(ALoop: TSyntaxNode): TArray<TRuleFix>;
var
  mCondition: TSyntaxNode;
  mText, mReplacement: string;
begin
  if ALoop.Kind = TSyntaxKind.WhileStatement then
  begin
    mCondition := ALoop[0];
  end
  else
  begin
    mCondition := ALoop[ALoop.ChildCount - 1];
  end;
  mText := SourceText(FContext.Text, mCondition);
  if mCondition.Kind = TSyntaxKind.BinaryExpr then
  begin
    mText := '(' + mText + ')';
  end;
  if ALoop.Kind = TSyntaxKind.WhileStatement then
  begin
    if IsConstant(mCondition, 'True') then
    begin
      mReplacement := 'not Terminated';
    end
    else
    begin
      mReplacement := mText + ' and not Terminated';
    end;
  end
  else if IsConstant(mCondition, 'False') then
  begin
    mReplacement := 'Terminated';
  end
  else
  begin
    mReplacement := mText + ' or Terminated';
  end;
  Result := [TRuleFix.Create(cTexts[TConcurrencyThreadsText.AddTerminated].Text,
    [TTextEdit.Create(NodeRange(mCondition), mReplacement)])];
end;

function TThreadLoopWithoutTerminatedScan.HasMethod(const AName: string): Boolean;
var
  mRoutine: TSyntaxNode;
begin
  for mRoutine in FRoutines do
  begin
    if SameText(mRoutine.Name, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Verlässt ein Break oder Exit die Schleife ALoop selbst (nicht nur eine innere oder eine anonyme Methode)?
class function TThreadLoopWithoutTerminatedScan.HasOwnExit(ALoop: TSyntaxNode): Boolean;
var
  mNode, mParent: TSyntaxNode;
  mBreak: Boolean;
begin
  for mNode in TSyntaxNode.PreOrder(ALoop) do
  begin
    if (mNode.Kind <> TSyntaxKind.Identifier) or not MatchText(mNode.Name, ['Break', 'Exit']) then
    begin
      Continue;
    end;
    // Break gilt nur für die innerste Schleife; anonyme Methoden laufen anderswo.
    mBreak := SameText(mNode.Name, 'Break');
    mParent := mNode.Parent;
    while (mParent <> ALoop) and (mParent.Kind <> TSyntaxKind.AnonymousMethod) and not (mBreak and
      (mParent.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement, TSyntaxKind.ForStatement,
      TSyntaxKind.ForInStatement])) do
    begin
      mParent := mParent.Parent;
    end;
    if mParent = ALoop then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Meldet die Schleife ANode, wenn sie Terminated nicht prüft und endlos oder eine Warteschleife ist.
procedure TThreadLoopWithoutTerminatedScan.CheckLoop(ANode: TSyntaxNode);
var
  mInfinite: Boolean;
  mKeyword: string;
begin
  if HasOwnExit(ANode) then
  begin
    Exit;
  end;
  if ANode.Kind = TSyntaxKind.WhileStatement then
  begin
    mInfinite := IsConstant(ANode[0], 'True');
    mKeyword := 'while';
  end
  else
  begin
    mInfinite := IsConstant(ANode[ANode.ChildCount - 1], 'False');
    mKeyword := 'repeat';
  end;
  // Endlosschleife oder Warteschleife: beide laufen weiter, bis jemand Terminated prüft.
  if mInfinite or MentionsAny(ANode, cThreadWaitCalls) then
  begin
    FReport.Add(TTextRange.Create(ANode.StartPos, TTextPosition.Create(ANode.StartPos.Line,
      ANode.StartPos.Character + Length(mKeyword))), cTexts[TConcurrencyThreadsText.NoTerminated].Text,
        TRuleConfidence.High, Fix(ANode));
  end;
end;

procedure TThreadLoopWithoutTerminatedScan.Visit(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Continue;
      end;
      if (mNode.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement]) and (mNode.ChildCount >= 2) and
        not MentionsAny(mNode, ['Terminated', 'CheckTerminated']) then
      begin
        CheckLoop(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TThreadLoopWithoutTerminatedScan.Run;
var
  mAncestry: TAncestry;
  mClasses: TArray<string>;
  mIndex: Integer;
  mOwner: string;
  mRoutine: TSyntaxNode;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) or not ContainsText(FContext.Text, 'Execute') then
  begin
    Exit;
  end;
  FRoutines := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind = TSyntaxKind.RoutineDecl then
      begin
        FRoutines := FRoutines + [ANode];
      end;
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
    end);
  SetLength(FNames, Length(FRoutines));
  for mIndex := 0 to High(FRoutines) do
  begin
    FNames[mIndex] := nil;
    CollectNames(FRoutines[mIndex], FNames[mIndex]);
  end;
  mClasses := SharedThreadClasses(FContext);
  mAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
  try
    for mRoutine in FRoutines do
    begin
      mOwner := ClassPart(mRoutine.Name);
      if (mOwner <> '') and not MatchText(mOwner, mClasses) and mAncestry.DescendsFrom(mOwner, 'TThread') then
      begin
        mClasses := mClasses + [mOwner];
      end;
    end;
  finally
    mAncestry.Free;
  end;
  for mOwner in mClasses do
  begin
    // Mit TerminatedSet beendet die Klasse ihre Schleifen auf eigenem Weg (Ereignis, Flag).
    if not HasMethod(mOwner + '.TerminatedSet') then
    begin
      for mRoutine in ThreadRoutines(mOwner) do
      begin
        Visit(mRoutine);
      end;
    end;
  end;
end;

procedure TThreadLoopWithoutTerminatedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TThreadLoopWithoutTerminatedScan;
begin
  mScan := TThreadLoopWithoutTerminatedScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
