/// <summary>Regel task-exception-unobserved: Ausnahme einer Task, deren Ergebnis niemand abfragt.</summary>
/// <remarks>
/// Regel task-exception-unobserved aus Rules.Internals.Builtin.Concurrency.Threads (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.Threads.TaskExceptionUnobserved;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.RtlTypePatterns;

type
  TTaskExceptionUnobservedRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.Threads.Shared,
  Atlas.Common.Severity.Contract;

{ TTaskExceptionUnobservedRule }
function TTaskExceptionUnobservedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('task-exception-unobserved', TRuleSeverity.Hint,
    cTexts[TConcurrencyThreadsText.TaskTitle].Text);
end;

type
  /// <summary>Ein Lauf von TTaskExceptionUnobservedRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TTaskExceptionUnobservedScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FLines: TArray<string>;
    FLineBreak: string;
    function IsTaskCall(ANode: TSyntaxNode; const AMethod: string): Boolean;
    function StartedCreate(ANode: TSyntaxNode): TSyntaxNode;
    function Catches(ANode: TSyntaxNode): Boolean;
    function FirstCall(ANode: TSyntaxNode): string;
    function OnOwnLine(const APosition: TTextPosition; ALength: Integer): Boolean;
    function ExceptPart(const AIndent, AStep: string): string;
    function WrapFix(ABody: TSyntaxNode): TArray<TRuleFix>;
    procedure Report(ACall: TSyntaxNode);
    procedure CountUses(ANode, AParent, ATarget: TSyntaxNode; const AName: string; var AStarts, AOthers: Integer);
    procedure CheckVariable(ARoutine, ATarget, AValue: TSyntaxNode; const AName: string);
    procedure CheckTaskStatement(ANode: TSyntaxNode);
    function IsLocalAssign(ANode, ARoutine: TSyntaxNode): Boolean;
    procedure Visit(ANode, ARoutine: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TTaskExceptionUnobservedScan }
constructor TTaskExceptionUnobservedScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TTaskExceptionUnobservedScan.IsTaskCall(ANode: TSyntaxNode; const AMethod: string): Boolean;
begin
  Result := (ANode <> nil) and (ANode.ChildCount > 1) and IsMemberCall(ANode, AMethod) and
    SameText(MethodPart(SourceText(FContext.Text, ANode[0][0])), 'TTask');
end;

// TTask.Create(…).Start bzw. .Start(): der Create-Aufruf, sonst nil.
function TTaskExceptionUnobservedScan.StartedCreate(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 1) then
  begin
    ANode := ANode[0];
  end;
  if (ANode.Kind = TSyntaxKind.MemberAccess) and SameText(ANode.Name, 'Start') and (ANode.ChildCount > 0) and
    IsTaskCall(ANode[0], 'Create') then
  begin
    Result := ANode[0];
  end;
end;

function TTaskExceptionUnobservedScan.Catches(ANode: TSyntaxNode): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.TryStatement) and (mNode.FindChild(TSyntaxKind.ExceptBlock) <> nil) then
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

// Erster Aufruf im Rumpf für die Meldung.
function TTaskExceptionUnobservedScan.FirstCall(ANode: TSyntaxNode): string;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
  mCall: TMethodCall;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht), Vorordnung wie die frühere Rekursion; ein Aufruf ohne Namen
  // lässt seine Kinder aus.
  Result := '';
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if TryMethodCall(mNode, mCall) then
      begin
        if mCall.Method <> '' then
        begin
          Exit(mCall.Method);
        end;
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

// Steht das Wort an APosition am Zeilenanfang und folgen höchstens Klammern, Komma und Semikolon?
function TTaskExceptionUnobservedScan.OnOwnLine(const APosition: TTextPosition; ALength: Integer): Boolean;
var
  mRest: string;
  mCharacter: Char;
begin
  Result := Trim(Copy(FLines[APosition.Line], 1, APosition.Character)) = '';
  mRest := Copy(FLines[APosition.Line], APosition.Character + ALength + 1, MaxInt);
  for mCharacter in mRest do
  begin
    if not CharInSet(mCharacter, [' ', #9, ')', ',', ';']) then
    begin
      Result := False;
    end;
  end;
end;

// except-Teil der Korrektur: Meldung über TThread.Queue im Hauptthread (AIndent: Einrückung von begin, AStep:
// eine Stufe).
function TTaskExceptionUnobservedScan.ExceptPart(const AIndent, AStep: string): string;
begin
  Result := AIndent + AStep + 'except' + FLineBreak +
    AIndent + AStep + AStep + 'on E: Exception do' + FLineBreak +
    AIndent + AStep + AStep + 'begin' + FLineBreak +
    AIndent + AStep + AStep + AStep + 'var Fehler := E.Message;' + FLineBreak +
    AIndent + AStep + AStep + AStep + 'TThread.Queue(nil,' + FLineBreak + // mainthread-ok
    AIndent + AStep + AStep + AStep + AStep + 'procedure' + FLineBreak +
    AIndent + AStep + AStep + AStep + AStep + 'begin' + FLineBreak +
    AIndent + AStep + AStep + AStep + AStep + AStep + 'ShowMessage(Fehler);' + FLineBreak +
    AIndent + AStep + AStep + AStep + AStep + 'end);' + FLineBreak +
    AIndent + AStep + AStep + 'end;' + FLineBreak +
    AIndent + AStep + 'end;' + FLineBreak;
end;

// Korrektur: Rumpf in try … except, Meldung über TThread.Queue im Hauptthread.
function TTaskExceptionUnobservedScan.WrapFix(ABody: TSyntaxNode): TArray<TRuleFix>;
var
  mEdits: TArray<TTextEdit>;
  mIndent, mStep, mDialogs, mText: string;
  mLine: Integer;
  mUsed: TArray<string>;
  mUsesEdit: TTextEdit;
  mUsedUnit: string;
begin
  Result := nil;
  if (ABody.EndPos.Line - ABody.StartPos.Line < 2) or not OnOwnLine(ABody.StartPos, Length('begin')) or
    not OnOwnLine(TTextPosition.Create(ABody.EndPos.Line, ABody.EndPos.Character - Length('end')),
    Length('end')) then
  begin
    Exit;
  end;
  mIndent := TTextLines.IndentOf(FLines[ABody.StartPos.Line]);
  mStep := TRoutineBody.IndentUnit(FContext.Formatting);
  // Ein Edit für alle Zeilen zwischen begin und end: try, eingerückter Rumpf, except-Teil.
  mText := mIndent + mStep + 'try' + FLineBreak;
  for mLine := ABody.StartPos.Line + 1 to ABody.EndPos.Line - 1 do
  begin
    if Trim(FLines[mLine]) = '' then
    begin
      mText := mText + FLines[mLine] + FLineBreak;
    end
    else
    begin
      mText := mText + mStep + FLines[mLine] + FLineBreak;
    end;
  end;
  mEdits := [TTextEdit.Create(TTextRange.Create(ABody.StartPos.Line + 1, 0, ABody.EndPos.Line, 0), mText +
    ExceptPart(mIndent, mStep))];
  // ShowMessage aus Vcl.Dialogs bzw. FMX.Dialogs, Exception aus System.SysUtils.
  mUsed := TPascalUses.UsedUnits(FContext.Tree.Tokens);
  mDialogs := 'Vcl.Dialogs';
  for mUsedUnit in mUsed do
  begin
    if StartsText('FMX.', mUsedUnit) then
    begin
      mDialogs := 'FMX.Dialogs';
    end;
  end;
  if not TPascalUses.IsUsed(mUsed, mDialogs, FContext.Namespaces) and
    TPascalUsesEdits.AddUnit(FContext.Tree.Tokens, ABody.StartOffset, mDialogs, FLineBreak, mUsesEdit) then
  begin
    mEdits := [mUsesEdit] + mEdits;
  end;
  if not TPascalUses.IsUsed(mUsed, 'System.SysUtils', FContext.Namespaces) and
    TPascalUsesEdits.AddUnit(FContext.Tree.Tokens, ABody.StartOffset, 'System.SysUtils', FLineBreak, mUsesEdit) then
  begin
    mEdits := [mUsesEdit] + mEdits;
  end;
  Result := [TRuleFix.Create(cTexts[TConcurrencyThreadsText.WrapTry].Text, mEdits)];
end;

procedure TTaskExceptionUnobservedScan.Report(ACall: TSyntaxNode);
var
  mMethod, mBody: TSyntaxNode;
  mName: string;
begin
  mMethod := ACall[1];
  if mMethod.Kind <> TSyntaxKind.AnonymousMethod then
  begin
    Exit;
  end;
  mBody := mMethod.FindChild(TSyntaxKind.Block);
  if (mBody = nil) or Catches(mBody) then
  begin
    Exit;
  end;
  mName := FirstCall(mBody);
  if mName = '' then
  begin
    mName := cTexts[TConcurrencyThreadsText.InTask].Text;
  end
  else
  begin
    mName := 'in ' + mName;
  end;
  FReport.Add(NameRange(ACall[0]), cTexts[TConcurrencyThreadsText.TaskLost].Fmt([mName]), TRuleConfidence.Medium,
    WrapFix(mBody));
end;

// Wie oft erwähnt die Routine die Variable außer an ATarget: als V.Start und sonst?
procedure TTaskExceptionUnobservedScan.CountUses(ANode, AParent, ATarget: TSyntaxNode; const AName: string; var AStarts,
  AOthers: Integer);
var
  mPending, mParents: TStack<TSyntaxNode>;
  mNode, mParent: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); Parents führt den Elternknoten mit.
  mPending := TStack<TSyntaxNode>.Create;
  mParents := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    mParents.Push(AParent);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mParent := mParents.Pop;
      if (mNode <> ATarget) and (mNode.Kind = TSyntaxKind.Identifier) and SameText(mNode.Name, AName) then
      begin
        if (mParent <> nil) and (mParent.Kind = TSyntaxKind.MemberAccess) and SameText(mParent.Name, 'Start') then
        begin
          Inc(AStarts);
        end
        else
        begin
          Inc(AOthers);
        end;
        Continue;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
        mParents.Push(mNode);
      end;
    end;
  finally
    mParents.Free;
    mPending.Free;
  end;
end;

// Run ohne jede weitere Erwähnung; Create nur mit V.Start.
procedure TTaskExceptionUnobservedScan.CheckVariable(ARoutine, ATarget, AValue: TSyntaxNode; const AName: string);
var
  mStarts, mOthers: Integer;
begin
  mStarts := 0;
  mOthers := 0;
  CountUses(ARoutine, nil, ATarget, AName, mStarts, mOthers);
  if mOthers > 0 then
  begin
    Exit;
  end;
  if (IsTaskCall(AValue, 'Run') and (mStarts = 0)) or (IsTaskCall(AValue, 'Create') and (mStarts > 0)) then
  begin
    Report(AValue);
  end;
end;

// TTask.Run(…); bzw. TTask.Create(…).Start; als Anweisung ANode.
procedure TTaskExceptionUnobservedScan.CheckTaskStatement(ANode: TSyntaxNode);
var
  mCreated: TSyntaxNode;
begin
  mCreated := StartedCreate(ANode[0]);
  if IsTaskCall(ANode[0], 'Run') then
  begin
    Report(ANode[0]);
  end
  else if mCreated <> nil then
  begin
    Report(mCreated);
  end;
end;

// Zuweisung an eine lokale Variable der Routine ARoutine (nicht Result, kein Feld)?
function TTaskExceptionUnobservedScan.IsLocalAssign(ANode, ARoutine: TSyntaxNode): Boolean;
begin
  Result := (ARoutine <> nil) and (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and
    (ANode[0].Kind = TSyntaxKind.Identifier);
  Result := Result and not SameText(ANode[0].Name, 'Result') and (Pos('.', ANode[0].Name) = 0) and
    DeclaresLocalVariable(ARoutine, ANode[0].Name);
end;

procedure TTaskExceptionUnobservedScan.Visit(ANode, ARoutine: TSyntaxNode);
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
      if (mNode.Kind = TSyntaxKind.CallStatement) and (mNode.ChildCount > 0) then
      begin
        CheckTaskStatement(mNode);
      end
      // Lokale Variable, die nie wieder vorkommt (bei Create nur in V.Start).
      else if IsLocalAssign(mNode, mRoutine) then
      begin
        CheckVariable(mRoutine, mNode[0], mNode[1], mNode[0].Name);
      end
      else if (mRoutine <> nil) and (mNode.Kind = TSyntaxKind.InlineVar) and (mNode.ChildCount > 0) and
        (Pos(',', mNode.Name) = 0) then
      begin
        CheckVariable(mRoutine, nil, mNode[mNode.ChildCount - 1], mNode.Name);
      end;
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

procedure TTaskExceptionUnobservedScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) or not ContainsText(FContext.Text, 'TTask') then
  begin
    Exit;
  end;
  FLines := TTextLines.SplitLines(FContext.Text, FLineBreak);
  Visit(FContext.Tree.Root, nil);
end;

procedure TTaskExceptionUnobservedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TTaskExceptionUnobservedScan;
begin
  mScan := TTaskExceptionUnobservedScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
