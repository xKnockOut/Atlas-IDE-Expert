/// <summary>Regel anonymous-thread-not-started: anonymer Thread, der nie gestartet wird.</summary>
/// <remarks>
/// Regel anonymous-thread-not-started aus Rules.Builtin.Concurrency.Threads (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Builtin.Concurrency.Threads.AnonymousThreadNotStarted;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Builtin.RtlTypePatterns;

type
  TAnonymousThreadNotStartedRule = class(TInterfacedObject, IRule)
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
  Atlas.Text.Lines,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Builtin.Concurrency.Syntax,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Concurrency.Threads.Shared;

/// <summary>Ist AParent.Ziel einer Zuweisung (AGrand: AParent := …)?</summary>
function IsAssignTarget(AGrand, AParent: TSyntaxNode): Boolean;
begin
  Result := (AGrand <> nil) and (AGrand.Kind = TSyntaxKind.AssignStatement) and (AGrand[0] = AParent);
end;

/// <summary>Ordnet eine Erwähnung ANode der Thread-Variablen ein (AParent, AGrand: Eltern- und Großelternknoten):
/// .Start/.Resume startet, Zuweisen einer Eigenschaft ist harmlos, alles andere gibt die Variable weiter.</summary>
procedure ClassifyUse(ANode, AParent, AGrand: TSyntaxNode; var AStarted, AEscapes: Boolean);
begin
  if (AParent = nil) or (AParent.Kind <> TSyntaxKind.MemberAccess) or (AParent[0] <> ANode) then
  begin
    AEscapes := True;
  end
  else if MatchText(AParent.Name, ['Start', 'Resume']) then
  begin
    AStarted := True;
  end
  else if not IsAssignTarget(AGrand, AParent) then
  begin
    AEscapes := True;
  end;
end;

{ TAnonymousThreadNotStartedRule }
function TAnonymousThreadNotStartedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('anonymous-thread-not-started', TRuleSeverity.Warning,
    cTexts[TConcurrencyThreadsText.AnonymousTitle].Text);
end;

procedure TAnonymousThreadNotStartedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mLines: TArray<string>;
  mLineBreak: string;

  // TThread.CreateAnonymousThread(…) bzw. System.Classes.TThread.CreateAnonymousThread(…)?
  function IsCreation(ANode: TSyntaxNode): Boolean;
  begin
    Result := IsMemberCall(ANode, 'CreateAnonymousThread') and
      SameText(MethodPart(SourceText(AContext.Text, ANode[0][0])), 'TThread');
  end;

  // Wie benutzt die Routine die Variable sonst? Gestartet, nur Eigenschaften gesetzt oder weitergegeben.
  procedure Usage(ARoutine, ATarget: TSyntaxNode; const AName: string; out AStarted, AEscapes: Boolean);
  var
    mPending, mParents, mGrands: TStack<TSyntaxNode>;
    mNode, mParent, mGrand: TSyntaxNode;
    mIndex: Integer;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht); parallele Stapel führen Eltern- und Großelternknoten mit.
    AStarted := False;
    AEscapes := False;
    mPending := TStack<TSyntaxNode>.Create;
    mParents := TStack<TSyntaxNode>.Create;
    mGrands := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ARoutine);
      mParents.Push(nil);
      mGrands.Push(nil);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        mParent := mParents.Pop;
        mGrand := mGrands.Pop;
        if (mNode <> ATarget) and (mNode.Kind = TSyntaxKind.Identifier) and SameText(mNode.Name, AName) then
        begin
          ClassifyUse(mNode, mParent, mGrand, AStarted, AEscapes);
          Continue;
        end;
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
          mParents.Push(mNode);
          mGrands.Push(mParent);
        end;
      end;
    finally
      mGrands.Free;
      mParents.Free;
      mPending.Free;
    end;
  end;

  // T.Start; nach der letzten Anweisung derselben Liste, die T erwähnt.
  function StartFix(AAssign: TSyntaxNode; const AName: string): TArray<TRuleFix>;
  var
    mList, mLast: TSyntaxNode;
    mIndex, mPosition: Integer;
    mRest: string;
  begin
    Result := nil;
    mList := AAssign.Parent;
    if (mList = nil) or not IsStatementList(mList) then
    begin
      Exit;
    end;
    mLast := AAssign;
    mPosition := -1;
    for mIndex := 0 to mList.ChildCount - 1 do
    begin
      if mList[mIndex] = AAssign then
      begin
        mPosition := mIndex;
      end
      else if (mPosition >= 0) and TSyntaxNodes.Mentions(mList[mIndex], AName) then
      begin
        mLast := mList[mIndex];
      end;
    end;
    mRest := Trim(Copy(mLines[mLast.EndPos.Line], mLast.EndPos.Character + 1, MaxInt));
    if ((mRest <> '') and (mRest <> ';')) or (mLast.EndPos.Line >= High(mLines)) then
    begin
      Exit;
    end;
    Result := [TRuleFix.Create(cTexts[TConcurrencyThreadsText.AddStart].Fmt([AName]), [TTextEdit.Create(
      TTextRange.Create(mLast.EndPos.Line + 1, 0, mLast.EndPos.Line + 1, 0),
      TTextLines.IndentOf(mLines[AAssign.StartPos.Line]) + AName + '.Start;' + mLineBreak)])];
  end;

  // T := TThread.CreateAnonymousThread(…); bzw. var T := …; mit lokaler Variable: der Aufruf (ATarget: T bei der
  // Zuweisung, AName: der Name); nil sonst.
  function LocalCreation(ANode, ARoutine: TSyntaxNode; out ATarget: TSyntaxNode; out AName: string): TSyntaxNode;
  begin
    Result := nil;
    ATarget := nil;
    AName := '';
    if ARoutine = nil then
    begin
      Exit;
    end;
    if (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and
      (ANode[0].Kind = TSyntaxKind.Identifier) and IsCreation(ANode[1]) and
      DeclaresLocalVariable(ARoutine, ANode[0].Name) then
    begin
      Result := ANode[1];
      ATarget := ANode[0];
      AName := ATarget.Name;
    end
    else if (ANode.Kind = TSyntaxKind.InlineVar) and (ANode.ChildCount > 0) and (Pos(',', ANode.Name) = 0) and
      IsCreation(ANode[ANode.ChildCount - 1]) then
    begin
      Result := ANode[ANode.ChildCount - 1];
      AName := ANode.Name;
    end;
  end;

  // Meldet ANode, wenn es einen anonymen Thread anlegt, der nie gestartet wird.
  procedure CheckNode(ANode, ARoutine: TSyntaxNode);
  var
    mStarted, mEscapes: Boolean;
    mCreation, mTarget: TSyntaxNode;
    mName: string;
  begin
    // TThread.CreateAnonymousThread(…); als eigene Anweisung.
    if (ANode.Kind = TSyntaxKind.CallStatement) and (ANode.ChildCount > 0) and IsCreation(ANode[0]) then
    begin
      AReport.Add(NameRange(ANode[0][0]), cTexts[TConcurrencyThreadsText.NeverStarted].Text, TRuleConfidence.High,
        [TRuleFix.Create(cTexts[TConcurrencyThreadsText.AppendStart].Text,
          [TTextEdit.Create(TTextRange.Create(ANode[0].EndPos, ANode[0].EndPos),
        '.Start')])]);
    end;
    // Lokale Variable, die nie gestartet und nicht weitergegeben wird.
    mCreation := LocalCreation(ANode, ARoutine, mTarget, mName);
    if mCreation = nil then
    begin
      Exit;
    end;
    Usage(ARoutine, mTarget, mName, mStarted, mEscapes);
    if not mStarted and not mEscapes then
    begin
      AReport.Add(NameRange(mCreation[0]), cTexts[TConcurrencyThreadsText.NeverStarted].Text, TRuleConfidence.High,
        StartFix(ANode, mName));
    end;
  end;

  procedure Visit(ANode, ARoutine: TSyntaxNode);
  var
    mPending, mRoutineStack: TStack<TSyntaxNode>;
    mNode, mRoutine: TSyntaxNode;
    mIndex: Integer;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht); RoutineStack führt ARoutine je Knoten mit.
    mPending := TStack<TSyntaxNode>.Create;
    mRoutineStack := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ANode);
      mRoutineStack.Push(ARoutine);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        mRoutine := mRoutineStack.Pop;
        if mNode.Kind = TSyntaxKind.RoutineDecl then
        begin
          mRoutine := mNode;
        end;
        CheckNode(mNode, mRoutine);
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
          mRoutineStack.Push(mRoutine);
        end;
      end;
    finally
      mRoutineStack.Free;
      mPending.Free;
    end;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text,
    'CreateAnonymousThread') then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(AContext.Text, mLineBreak);
  Visit(AContext.Tree.Root, nil);
end;

end.
