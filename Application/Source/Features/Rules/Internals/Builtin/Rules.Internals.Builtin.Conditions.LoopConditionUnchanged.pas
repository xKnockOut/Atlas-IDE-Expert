/// <summary>Regel loop-condition-unchanged: Schleifenbedingung, die der Rumpf nie ändert.</summary>
/// <remarks>
/// Regel loop-condition-unchanged aus Rules.Internals.Builtin.Conditions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Conditions.LoopConditionUnchanged;

interface

uses
  Rules.Contract;

const
  cLoopConditionUnchangedRuleId = 'loop-condition-unchanged';

type
  TLoopConditionUnchangedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  Rules.Internals.Derived,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Builtin.Conditions.Jumps,
  Atlas.Common.Pascal.SyntaxNodes,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Conditions.Shared;

const
  // Warteschleifen: Ein anderer Thread oder eine Nachricht ändert den Zustand.
  cWaitingCalls: array[0..8] of string = ('Sleep', 'ProcessMessages', 'WaitFor', 'Yield', 'SpinWait',
    'WaitForSingleObject', 'WaitForMultipleObjects', 'CheckSynchronize', 'HandleMessage');

type
  /// <summary>Variable der Bedingung: Plain = kommt direkt vor (nicht nur X.Name), Indexed = X[…] in der
  /// Bedingung.</summary>
  TLoopVariable = record
    Name: string;
    Plain: Boolean;
    Indexed: Boolean;
  end;

{ TLoopConditionUnchangedRule }
function TLoopConditionUnchangedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cLoopConditionUnchangedRuleId, TRuleSeverity.Warning,
    cTexts[TConditionsText.UnchangedTitle].Text);
end;

function Before(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line < B.Line) or ((A.Line = B.Line) and (A.Character <= B.Character));
end;

/// <summary>Erster Bezeichner einer Kette X.A[…].B^ bzw. (X); nil, wenn die Kette nicht mit einem Bezeichner
/// beginnt. AViaIndex: direkt auf den Bezeichner folgt [ ].</summary>
function ChainRoot(ANode: TSyntaxNode; out AViaIndex: Boolean): TSyntaxNode;
var
  mPrevious: TSyntaxNode;
begin
  AViaIndex := False;
  mPrevious := nil;
  Result := ANode;
  while (Result <> nil) and (Result.ChildCount > 0) and ((Result.Kind in [TSyntaxKind.MemberAccess,
    TSyntaxKind.IndexAccess, TSyntaxKind.Call, TSyntaxKind.Dereference]) or
    ((Result.Kind = TSyntaxKind.ParenExpr) and (Result.ChildCount = 1))) do
  begin
    mPrevious := Result;
    Result := Result[0];
  end;
  if (Result = nil) or (Result.Kind <> TSyntaxKind.Identifier) then
  begin
    Exit(nil);
  end;
  AViaIndex := (mPrevious <> nil) and (mPrevious.Kind = TSyntaxKind.IndexAccess);
end;

/// <summary>Kommt im Teilbaum ein Bezeichner aus ANames vor (auch als Aufruf)?</summary>
function Mentions(ANode: TSyntaxNode; const ANames: array of string): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and MatchText(mNode.Name, ANames) then
      begin
        Exit(True);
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

/// <summary>Namen der lokalen Routinen innerhalb von ARoutine.</summary>
function NestedRoutines(ARoutine: TSyntaxNode): TArray<string>;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    for mIndex := ARoutine.ChildCount - 1 downto 0 do
    begin
      mPending.Push(ARoutine[mIndex]);
    end;
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.RoutineDecl then
      begin
        Result := Result + [ShortName(mNode.Name)];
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

/// <summary>Werden Namen aus ANames in einer anonymen Methode in ARoot erfasst?</summary>
function Captured(ARoot: TSyntaxNode; const ANames: TArray<string>): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while (mPending.Count > 0) and not Result do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.AnonymousMethod then
      begin
        Result := Mentions(mNode, ANames);
        Continue;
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

/// <summary>Parameter-Knoten, dessen Bereich APosition enthält; nil sonst.</summary>
function ParameterAt(ARoot: TSyntaxNode; const APosition: TTextPosition): TSyntaxNode;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while (mPending.Count > 0) and (Result = nil) do
    begin
      mNode := mPending.Pop;
      if not Before(mNode.StartPos, APosition) or not Before(APosition, mNode.EndPos) then
      begin
        Continue;
      end;
      if mNode.Kind = TSyntaxKind.Parameter then
      begin
        Result := mNode;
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

/// <summary>Variable oder Wertparameter, in ARoutine deklariert (var-, out- und const [ref]-Parameter zählen
/// nicht: Sie kann ein anderer ändern).</summary>
function IsRoutineVariable(const AResolved: TResolvedSymbol; ARoutine: TSyntaxNode): Boolean;
var
  mParameter: TSyntaxNode;
begin
  Result := (AResolved.Kind = TResolvedKind.Local) and (AResolved.SymbolKind = TIndexSymbolKind.Variable) and
    Before(ARoutine.StartPos, AResolved.Range.StartPos) and Before(AResolved.Range.EndPos, ARoutine.EndPos);
  if Result and AResolved.IsParameter then
  begin
    mParameter := ParameterAt(ARoutine, AResolved.SelectionRange.StartPos);
    Result := (mParameter <> nil) and not (mParameter.Modifier in [TParameterModifier.VarParam,
      TParameterModifier.OutParam, TParameterModifier.ConstRefParam]);
  end;
end;

/// <summary>Bezeichner ANode der Bedingung in AVariables aufnehmen bzw. dort ergänzen.</summary>
procedure AddLoopVariable(var AVariables: TArray<TLoopVariable>; ANode: TSyntaxNode);
var
  mIndex: Integer;
  mPlain, mIndexed: Boolean;
begin
  mPlain := (ANode.Parent = nil) or not ((ANode.Parent.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess,
    TSyntaxKind.Dereference]) and (ANode.Parent.ChildCount > 0) and (ANode.Parent[0] = ANode));
  mIndexed := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.IndexAccess) and (ANode.Parent[0] = ANode);
  for mIndex := 0 to High(AVariables) do
  begin
    if SameText(AVariables[mIndex].Name, ANode.Name) then
    begin
      AVariables[mIndex].Plain := AVariables[mIndex].Plain or mPlain;
      AVariables[mIndex].Indexed := AVariables[mIndex].Indexed or mIndexed;
      Exit;
    end;
  end;
  SetLength(AVariables, Length(AVariables) + 1);
  AVariables[High(AVariables)].Name := ANode.Name;
  AVariables[High(AVariables)].Plain := mPlain;
  AVariables[High(AVariables)].Indexed := mIndexed;
end;

/// <summary>Ändert die Kette AExpression die Variable AVariable? AViaIndex: über X[…].</summary>
function ChangesChain(AExpression: TSyntaxNode; const AVariable: TLoopVariable; out AViaIndex: Boolean): Boolean;
var
  mRoot: TSyntaxNode;
begin
  mRoot := ChainRoot(AExpression, AViaIndex);
  Result := (mRoot <> nil) and SameText(mRoot.Name, AVariable.Name) and (not AViaIndex or AVariable.Indexed);
end;

/// <summary>Ändert der Knoten ANode selbst (ohne Kinder) die Variable AVariable?</summary>
function ChangesAt(ANode: TSyntaxNode; const AVariable: TLoopVariable): Boolean;
var
  mIndex: Integer;
  mViaIndex: Boolean;
begin
  Result := False;
  case ANode.Kind of
    TSyntaxKind.AssignStatement:
      Result := (ANode.ChildCount > 0) and ChangesChain(ANode[0], AVariable, mViaIndex);
    TSyntaxKind.Call:
      for mIndex := 1 to ANode.ChildCount - 1 do
      begin
        Result := Result or ChangesChain(ANode[mIndex], AVariable, mViaIndex);
      end;
    TSyntaxKind.MemberAccess, TSyntaxKind.AddressOf:
      // X.Methode, X.Eigenschaft (Getter können ändern), @X.
      Result := (ANode.ChildCount > 0) and ChangesChain(ANode[0], AVariable, mViaIndex) and not mViaIndex;
    TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement:
      Result := SameText(ANode.Name, AVariable.Name);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

/// <summary>Ändert der Teilbaum ARoot die Variable AVariable?</summary>
function Changes(ARoot: TSyntaxNode; const AVariable: TLoopVariable): Boolean;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while (mPending.Count > 0) and not Result do
    begin
      mNode := mPending.Pop;
      Result := ChangesAt(mNode, AVariable);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function LoopMessage(const AVariables: TArray<TLoopVariable>): string;
var
  mIndex: Integer;
begin
  Result := AVariables[0].Name;
  for mIndex := 1 to High(AVariables) do
  begin
    if mIndex = High(AVariables) then
    begin
      Result := Result + cTexts[TConditionsText.AndWord].Text + AVariables[mIndex].Name;
    end
    else
    begin
      Result := Result + ', ' + AVariables[mIndex].Name;
    end;
  end;
  if Length(AVariables) = 1 then
  begin
    Result := Result + cTexts[TConditionsText.NeverChangedOne].Text;
  end
  else
  begin
    Result := Result + cTexts[TConditionsText.NeverChangedMany].Text;
  end;
end;

/// <summary>Bedingung und Rumpf einer while- oder repeat-Schleife.</summary>
procedure LoopParts(ALoop: TSyntaxNode; out ACondition: TSyntaxNode; out ABody: TArray<TSyntaxNode>);
var
  mIndex: Integer;
begin
  if ALoop.Kind = TSyntaxKind.WhileStatement then
  begin
    ACondition := ALoop[0];
    ABody := [ALoop[1]];
  end
  else
  begin
    ACondition := ALoop[ALoop.ChildCount - 1];
    ABody := nil;
    for mIndex := 0 to ALoop.ChildCount - 2 do
    begin
      ABody := ABody + [ALoop[mIndex]];
    end;
  end;
end;

/// <summary>Namen der Variablen; False, wenn keine direkt (nicht nur als X.Name) vorkommt.</summary>
function PlainNames(const AVariables: TArray<TLoopVariable>; out ANames: TArray<string>): Boolean;
var
  mVariable: TLoopVariable;
begin
  Result := False;
  ANames := nil;
  for mVariable in AVariables do
  begin
    Result := Result or mVariable.Plain;
    ANames := ANames + [mVariable.Name];
  end;
end;

/// <summary>Kann der Rumpf die Schleife beenden: Ausgang, Warteaufruf, lokale Routine, with oder Änderung
/// einer Variablen der Bedingung?</summary>
function BodyMayEnd(const ABody: TArray<TSyntaxNode>; AOwner: TSyntaxNode; const AVariables: TArray<TLoopVariable>;
  ARaising: TDictionary<string, Boolean>): Boolean;
var
  mStatement: TSyntaxNode;
  mVariable: TLoopVariable;
begin
  Result := False;
  for mStatement in ABody do
  begin
    Result := Result or HasExit(mStatement, False, ARaising) or Mentions(mStatement, cWaitingCalls) or
      Mentions(mStatement, NestedRoutines(AOwner)) or Contains(mStatement, TSyntaxKind.WithStatement);
    for mVariable in AVariables do
    begin
      Result := Result or Changes(mStatement, mVariable);
    end;
  end;
end;

procedure TLoopConditionUnchangedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mResolver: TNameResolver;
  mCache: IRuleDerivedCache;
  mRaising: TDictionary<string, Boolean>;
  mFileName: string;

  /// <summary>Beurteilbarer Bezeichner der Bedingung: AIgnore bei True, False, nil, Konstanten und
  /// Aufzählungswerten; sonst eine Variable der Routine. False, wenn die Regel ihn nicht beurteilt.</summary>
  function Assessable(ANode, ARoutine: TSyntaxNode; out AIgnore: Boolean): Boolean;
  var
    mResolved: TResolvedSymbol;
  begin
    AIgnore := MatchText(ANode.Name, ['True', 'False', 'nil']);
    if AIgnore then
    begin
      Exit(True);
    end;
    if MatchText(ANode.Name, ['Self', 'Terminated']) then
    begin
      Exit(False);
    end;
    mResolved := mResolver.ResolveChain(AContext.Tree, mFileName, [ANode.Name], ANode.StartOffset);
    AIgnore := mResolved.Found and (mResolved.SymbolKind in [TIndexSymbolKind.Constant,
      TIndexSymbolKind.EnumMember]);
    Result := mResolved.Found and (AIgnore or IsRoutineVariable(mResolved, ARoutine));
  end;

  // Variablen der Bedingung; False, wenn die Bedingung etwas enthält, das die Regel nicht beurteilt.
  function ConditionVariables(ACondition, ARoutine: TSyntaxNode; out AVariables: TArray<TLoopVariable>): Boolean;
  var
    mIndex: Integer;
    mNode: TSyntaxNode;
    mPending: TStack<TSyntaxNode>;
    mIgnore: Boolean;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    AVariables := nil;
    Result := True;
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ACondition);
      while (mPending.Count > 0) and Result do
      begin
        mNode := mPending.Pop;
        Result := not (mNode.Kind in [TSyntaxKind.Call, TSyntaxKind.AnonymousMethod, TSyntaxKind.InheritedExpr,
          TSyntaxKind.Error]) and ((mNode.Kind <> TSyntaxKind.Identifier) or Assessable(mNode, ARoutine, mIgnore));
        if Result and (mNode.Kind = TSyntaxKind.Identifier) and not mIgnore then
        begin
          AddLoopVariable(AVariables, mNode);
        end;
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    finally
      mPending.Free;
    end;
    Result := Result and (AVariables <> nil);
  end;

  procedure CheckLoop(ALoop: TSyntaxNode);
  var
    mCondition, mOwner: TSyntaxNode;
    mVariables: TArray<TLoopVariable>;
    mBody: TArray<TSyntaxNode>;
    mNames: TArray<string>;
  begin
    mOwner := TSyntaxNodes.Enclosing(ALoop, [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
    if (mOwner = nil) or (mOwner.Kind <> TSyntaxKind.RoutineDecl) or (ALoop.ChildCount < 2) then
    begin
      Exit;
    end;
    LoopParts(ALoop, mCondition, mBody);
    if ConditionVariables(mCondition, mOwner, mVariables) and PlainNames(mVariables, mNames) and
      not Captured(mOwner, mNames) and not BodyMayEnd(mBody, mOwner, mVariables, mRaising) then
    begin
      AReport.Add(NodeRange(mCondition), LoopMessage(mVariables), TRuleConfidence.Medium);
    end;
  end;

  procedure Visit(ARoot: TSyntaxNode);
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
        if mNode.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement] then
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

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mFileName := AContext.ResolverFileName;
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  mCache := TRuleDerived.Open(AContext);
  mResolver := TRuleDerived.Resolver(mCache, AContext);
  mResolver.PinTree(AContext.Tree, mFileName);
  mRaising := RaisingRoutines(AContext.Tree);
  try
    Visit(AContext.Tree.Root);
  finally
    mRaising.Free;
    mResolver.UnpinTree;
  end;
end;

end.
