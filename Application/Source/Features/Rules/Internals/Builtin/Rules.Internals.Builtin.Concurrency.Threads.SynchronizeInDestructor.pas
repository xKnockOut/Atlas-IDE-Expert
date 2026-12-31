/// <summary>Regel synchronize-in-destructor: Synchronize im Destruktor eines Threads.</summary>
/// <remarks>
/// Regel synchronize-in-destructor aus Rules.Internals.Builtin.Concurrency.Threads (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.Threads.SynchronizeInDestructor;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.RtlTypePatterns;

type
  TSynchronizeInDestructorRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.JSON,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.Threads.Shared;

{ TSynchronizeInDestructorRule }
function TSynchronizeInDestructorRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('synchronize-in-destructor', TRuleSeverity.Warning,
    cTexts[TConcurrencyThreadsText.SyncDestructorTitle].Text);
end;

type
  /// <summary>Eintrag der Suche in TSynchronizeInDestructorRule: Knoten und Tiefe der Aufrufe.</summary>
  TCallDepthEntry = record
    Node: TSyntaxNode;
    Depth: Integer;
  end;

function CallDepthEntry(ANode: TSyntaxNode; ADepth: Integer): TCallDepthEntry;
begin
  Result.Node := ANode;
  Result.Depth := ADepth;
end;

/// <summary>Ist ANode der Name Synchronize (Aufruf oder X.Synchronize)?</summary>
function IsSynchronizeName(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.Identifier]) and
    SameText(ANode.Name, 'Synchronize');
end;

procedure TSynchronizeInDestructorRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mThreads: TArray<string>;
  mRoutines: TArray<TSyntaxNode>;

  function FindMethod(const AClass, AMethod: string): TSyntaxNode;
  var
    mRoutine: TSyntaxNode;
  begin
    for mRoutine in mRoutines do
    begin
      if SameText(mRoutine.Name, AClass + '.' + AMethod) then
      begin
        Exit(mRoutine);
      end;
    end;
    Result := nil;
  end;

  // Rumpf der Methode von AClass, die die Anweisung ANode ohne Empfänger oder über Self aufruft; nil sonst.
  function CalleeBody(ANode: TSyntaxNode; const AClass: string): TSyntaxNode;
  var
    mCall: TMethodCall;
    mCallee: TSyntaxNode;
  begin
    mCallee := nil;
    if TryMethodCall(ANode, mCall) and ((mCall.Receiver = nil) or SameText(VariableName(mCall.Receiver), 'Self')) then
    begin
      mCallee := FindMethod(AClass, mCall.Method);
    end
    else if (ANode.Kind = TSyntaxKind.CallStatement) and (ANode.ChildCount = 1) and
      (ANode[0].Kind = TSyntaxKind.Identifier) then
    begin
      mCallee := FindMethod(AClass, ANode[0].Name);
    end;
    Result := nil;
    if mCallee <> nil then
    begin
      Result := mCallee.FindChild(TSyntaxKind.Block);
    end;
  end;

  procedure Search(ABody: TSyntaxNode; const AClass: string);
  var
    mPending: TStack<TCallDepthEntry>;
    mEntry: TCallDepthEntry;
    mIndex: Integer;
    mNode, mBody: TSyntaxNode;
  begin
    // Iterativ mit eigenem Stapel; die Kinder rückwärts darauf, damit die Reihenfolge der Treffer die
    // der früheren Rekursion bleibt.
    mPending := TStack<TCallDepthEntry>.Create;
    try
      mPending.Push(CallDepthEntry(ABody, 0));
      while mPending.Count > 0 do
      begin
        mEntry := mPending.Pop;
        mNode := mEntry.Node;
        if mNode.Kind = TSyntaxKind.AnonymousMethod then
        begin
          Continue;
        end;
        if IsSynchronizeName(mNode) then
        begin
          AReport.Add(NameRange(mNode), cTexts[TConcurrencyThreadsText.SyncDestructor].Text, TRuleConfidence.Medium);
          Continue;
        end;
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(CallDepthEntry(mNode[mIndex], mEntry.Depth));
        end;
        // Eine Ebene tief in Methoden derselben Klasse, die der Destruktor aufruft; zuletzt auf den Stapel, damit
        // sie wie früher vor den Kindern des Aufrufs drankommen.
        mBody := nil;
        if mEntry.Depth = 0 then
        begin
          mBody := CalleeBody(mNode, AClass);
        end;
        if mBody <> nil then
        begin
          mPending.Push(CallDepthEntry(mBody, 1));
        end;
      end;
    finally
      mPending.Free;
    end;
  end;

var
  mRoutine, mBody: TSyntaxNode;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mThreads := SharedThreadClasses(AContext);
  if mThreads = nil then
  begin
    Exit;
  end;
  mRoutines := nil;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); eingebettete Routinen zählen nicht als Methoden.
  AContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      if not Result then
      begin
        mRoutines := mRoutines + [ANode];
      end;
    end);
  for mRoutine in mRoutines do
  begin
    if (Pos('destructor', NodeText(AContext.Text, mRoutine)) = 1) and MatchText(ClassPart(mRoutine.Name), mThreads) then
    begin
      mBody := mRoutine.FindChild(TSyntaxKind.Block);
      if mBody <> nil then
      begin
        Search(mBody, ClassPart(mRoutine.Name));
      end;
    end;
  end;
end;

end.
