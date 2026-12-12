unit Rules.Builtin.Exceptions.ExceptionInDestructor;

// Regel exception-in-destructor aus Rules.Builtin.Exceptions (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract,
  Rules.Builtin.Concurrency.ThreadExecute;

type
  TExceptionInDestructorRule = class(TInterfacedObject, IRule)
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
  Rules.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Exceptions.Shared;

{ TExceptionInDestructorRule }
function TExceptionInDestructorRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('exception-in-destructor', TRuleSeverity.Warning,
    cTexts[TExceptionsText.DestructorTitle].Text);
end;

procedure TExceptionInDestructorRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mRoutineName: string;
  // Offset des ersten inherited im Destruktor; MaxInt ohne.
  mInheritedOffset: Integer;

  function RoutineText(ANode: TSyntaxNode): string;
  begin
    Result := Trim(Copy(AContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
  end;

  function IsDestructor(ARoutine: TSyntaxNode): Boolean;
  var
    mHead: string;
  begin
    mHead := RoutineText(ARoutine);
    if StartsText('class', mHead) then
    begin
      mHead := TrimLeft(Copy(mHead, Length('class') + 1, MaxInt));
    end;
    Result := StartsText('destructor', mHead) and ((Length(mHead) = Length('destructor')) or
      CharInSet(mHead[Length('destructor') + 1], [' ', #9, #10, #13]));
  end;

  // Erstes inherited im Destruktor, ohne eingebettete Routinen und anonyme Methoden.
  procedure FindInherited(ARoot: TSyntaxNode);
  var
    mIndex: Integer;
    mNode: TSyntaxNode;
    mPending: TStack<TSyntaxNode>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ARoot);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if mNode.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl] then
        begin
          Continue;
        end;
        if (mNode.Kind = TSyntaxKind.InheritedExpr) and (mNode.StartOffset < mInheritedOffset) then
        begin
          mInheritedOffset := mNode.StartOffset;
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

  procedure ReportRaise(ANode: TSyntaxNode);
  var
    mMessage: string;
  begin
    if ANode.StartOffset < mInheritedOffset then
    begin
      mMessage := cTexts[TExceptionsText.InheritedSkipped].Fmt([mRoutineName]);
    end
    else
    begin
      mMessage := cTexts[TExceptionsText.LeavesDestructor].Fmt([mRoutineName]);
    end;
    AReport.Add(TTextRange.Create(ANode.StartPos, TTextPosition.Create(ANode.StartPos.Line,
      ANode.StartPos.Character + Length('raise'))), mMessage, TRuleConfidence.High);
  end;

  // Active: eine Ausnahme an dieser Stelle verlässt den Destruktor.
  procedure Visit(ARoot: TSyntaxNode);
  var
    mIndex: Integer;
    mNode, mChild: TSyntaxNode;
    mActive, mCaught: Boolean;
    mPending: TStack<TSyntaxNode>;
    mPendingActive: TStack<Boolean>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    mPendingActive := TStack<Boolean>.Create;
    try
      mPending.Push(ARoot);
      mPendingActive.Push(True);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        mActive := mPendingActive.Pop;
        if (mNode.Kind = TSyntaxKind.RaiseStatement) and mActive then
        begin
          ReportRaise(mNode);
        end;
        if mNode.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl, TSyntaxKind.RaiseStatement] then
        begin
          Continue;
        end;
        // Im try-Teil fängt ein eigenes except die Ausnahme ab; except- und finally-Teil nicht.
        mCaught := (mNode.Kind = TSyntaxKind.TryStatement) and (mNode.FindChild(TSyntaxKind.ExceptBlock) <> nil);
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mChild := mNode[mIndex];
          mPending.Push(mChild);
          mPendingActive.Push(mActive and (not mCaught or
            (mChild.Kind in [TSyntaxKind.ExceptBlock, TSyntaxKind.FinallyBlock])));
        end;
      end;
    finally
      mPendingActive.Free;
      mPending.Free;
    end;
  end;

  procedure Search(ARoot: TSyntaxNode);
  var
    mIndex: Integer;
    mNode, mBody: TSyntaxNode;
    mPending: TStack<TSyntaxNode>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ARoot);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if (mNode.Kind = TSyntaxKind.RoutineDecl) and IsDestructor(mNode) then
        begin
          mRoutineName := mNode.Name;
          if LastDelimiter('.', mRoutineName) > 0 then
          begin
            mRoutineName := Copy(mRoutineName, LastDelimiter('.', mRoutineName) + 1, MaxInt);
          end;
          mBody := mNode.FindChild(TSyntaxKind.Block);
          if mBody <> nil then
          begin
            mInheritedOffset := MaxInt;
            FindInherited(mBody);
            Visit(mBody);
          end;
        end;
        // Auch eingebettete Routinen und Klassen in Routinen.
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    finally
      mPending.Free;
    end;
  end;

begin
  if (AContext.Tree <> nil) and (AContext.Tree.Root <> nil) then
  begin
    Search(AContext.Tree.Root);
  end;
end;

end.
