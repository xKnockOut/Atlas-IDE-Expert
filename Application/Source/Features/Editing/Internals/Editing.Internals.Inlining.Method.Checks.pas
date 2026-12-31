/// <summary>„Methode einbetten“: Prüfungen, ob sich der Aufruf einbetten lässt; jede liefert einen Grund oder
/// ''.</summary>
/// <remarks>
/// „Methode einbetten“ (#103, Teil A): Prüfungen, ob sich der Aufruf einbetten lässt; jede Prüfung liefert
/// einen Grund oder '' (#3096: aus Editing.Internals.Inlining.Method gelöst).</remarks>
unit Editing.Internals.Inlining.Method.Checks;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.Inlining.Method.State;

type
  /// <summary>Prüfungen von „Methode einbetten“.</summary>
  TMethodInlinerChecks = class(TMethodInlinerState)
  public
    /// <summary>Prüft Syntaxbäume und den Aufruf an APosition; Grund oder ''.</summary>
    function StartIssue(const APosition: TTextPosition): string;
    /// <summary>Prüft Art, Namen und Kopf der aufgerufenen Methode; Grund oder ''.</summary>
    function CalleeIssue: string;
    /// <summary>Grund, wenn die Methode Konstruktor, Destruktor oder sonst nicht einbettbar ist; '' sonst.</summary>
    function KindIssue: string;
    /// <summary>Liest kurzen Namen und Klasse der aufgerufenen Methode.</summary>
    procedure ReadNames;
    /// <summary>Grund, wenn der Rumpf zu einer anderen Methode gehört oder fehlt; '' sonst.</summary>
    function NameIssue: string;
    /// <summary>Liest Kopf und Rückgabetyp der aufgerufenen Methode.</summary>
    procedure ReadHeader;
    /// <summary>Prüft den Rumpf: verschachtelte Routinen, Verbotenes (asm, Sprünge), Rekursion; Grund oder
    /// ''.</summary>
    function BodyIssue: string;
    /// <summary>Grund, wenn die Methode verschachtelte Routinen oder Abschnitte hat, die nicht mitwandern können; ''
    /// sonst.</summary>
    function NestedIssue: string;
    /// <summary>Schlüsselwort, das das Einbetten verhindert ('asm', 'inherited' oder 'goto'), wenn der Rumpf es
    /// enthält; '' sonst.</summary>
    function ForbiddenIssue: string;
    function CallsItself: Boolean;
    /// <summary>Prüft die aufrufende Routine (nicht die Methode selbst); Grund oder ''.</summary>
    function CallerIssue: string;
    /// <summary>Prüft den Empfänger des Aufrufs (nur einfache Ketten); Grund oder ''.</summary>
    function ReceiverIssue: string;
    /// <summary>Grund, wenn der Aufruf an einer Stelle steht, an der kein Rumpf stehen kann (z. B. in with); ''
    /// sonst.</summary>
    function PlaceIssue: string;
    /// <summary>Bestimmt die Anweisung um den Aufruf; Grund, wenn eine Prozedur in einem Ausdruck steht; ''
    /// sonst.</summary>
    function HostIssue: string;
    function CallsBefore: Boolean;
    /// <summary>Prüft Zahl und Art der Argumente gegen die Parameter; Grund oder ''.</summary>
    function ParametersIssue: string;
    /// <summary>Parameter der aufgerufenen Methode aus ihrem Kopf in Reihenfolge.</summary>
    function ParametersOf: TArray<TParameterInfo>;
    /// <summary>Parameter AName aus der Deklaration ADecl mit Modifizierer und Typ.</summary>
    function ParameterOf(ADecl: TSyntaxNode; const AName: string): TParameterInfo;
    /// <summary>Prüft den Datenfluss von Methode und Aufrufer; Grund oder ''.</summary>
    function FlowIssue: string;
    /// <summary>Grund, wenn der Ablaufgraph der Methode unvollständig ist (Syntaxfehler) oder Result vor dem Setzen
    /// gelesen werden kann; '' sonst.</summary>
    function GraphIssue: string;
    /// <summary>True, wenn Result in einer Schleife gesetzt wird.</summary>
    function ResultSetInLoop: Boolean;
    function ExitIssue: string;
    /// <summary>Sammelt die obersten Anweisungen des Rumpfs ohne leere.</summary>
    procedure CollectStatements;
    /// <summary>Sucht Exit im Rumpf und bestimmt die Art des Ausstiegs; Grund, wenn er sich nicht umformen lässt; ''
    /// sonst.</summary>
    function FindExit: string;
    /// <summary>Grund, wenn Exit an einer Stelle steht, die sich nicht in ein if umformen lässt; '' sonst.</summary>
    function ExitPlaceIssue: string;
    function IsGuard(ANode: TSyntaxNode): Boolean;
    /// <summary>Index von ANode unter den obersten Anweisungen; -1 ohne.</summary>
    function StatementIndex(ANode: TSyntaxNode): Integer;
    procedure FindSimpleExpression;
    function HasOwnLocals: Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.ControlFlow,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.RoutineLocals,
  Atlas.Common.Pascal.SyntaxNodes,
  Editing.Internals.Inlining.Syntax;

function ExitValueOf(AExit: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if (AExit.ChildCount > 0) and (AExit[0].Kind = TSyntaxKind.Call) and (AExit[0].ChildCount > 1) then
  begin
    Result := AExit[0][1];
  end;
end;

{ TMethodInlinerChecks: Prüfungen }

function TMethodInlinerChecks.StartIssue(const APosition: TTextPosition): string;
begin
  Result := '';
  if (Caller.Tree = nil) or (Callee.Tree = nil) or (Routine = nil) then
  begin
    Result := cTexts[TInliningMethodText.NoSyntaxTree].Text;
  end
  else if not TInlineSyntax.CallAt(Caller.Tree, Caller.Text, APosition, Call) then
  begin
    Result := cTexts[TInliningMethodText.NoCall].Text;
  end
  else
  begin
    CalleeTokens := Callee.Tree.Tokens;
    CallerTokens := Caller.Tree.Tokens;
  end;
end;

function TMethodInlinerChecks.CalleeIssue: string;
begin
  Result := KindIssue;
  if Result = '' then
  begin
    ReadNames;
    Result := NameIssue;
  end;
  if Result = '' then
  begin
    ReadHeader;
    Result := BodyIssue;
  end;
end;

function TMethodInlinerChecks.KindIssue: string;
var
  mKeyword: string;
begin
  Result := '';
  mKeyword := TInlineSyntax.RoutineKeyword(CalleeTokens, Routine);
  if (mKeyword = 'constructor') or (mKeyword = 'destructor') then
  begin
    Result := cTexts[TInliningMethodText.ConstructorsAndDestructors].Text;
  end
  else if Pos('<', Routine.Name) > 0 then
  begin
    Result := cTexts[TInliningMethodText.GenericMethod].Text;
  end;
end;

procedure TMethodInlinerChecks.ReadNames;
begin
  ShortName := Routine.Name;
  CalleeClass := '';
  if ShortName.LastIndexOf('.') > 0 then
  begin
    CalleeClass := ShortName.Substring(0, ShortName.LastIndexOf('.'));
    ShortName := ShortName.Substring(ShortName.LastIndexOf('.') + 1);
  end;
  IsMethod := (CalleeClass <> '') and (Routine.Parent <> nil) and (Routine.Parent.Kind <> TSyntaxKind.RoutineDecl);
end;

function TMethodInlinerChecks.NameIssue: string;
begin
  Result := '';
  if not SameText(ShortName, Call.Name) then
  begin
    Result := cTexts[TInliningMethodText.TheBodyBelongsToAnother].Text;
  end
  else
  begin
    CalleeBody := TRoutineBody.BodyOf(Routine);
    if CalleeBody = nil then
    begin
      Result := cTexts[TInliningMethodText.NoBody].Text;
    end;
  end;
end;

procedure TMethodInlinerChecks.ReadHeader;
begin
  Header := Routine.FindChild(TSyntaxKind.RoutineHeader);
  ReturnType := nil;
  if Header <> nil then
  begin
    ReturnType := Header.FindChild(TSyntaxKind.TypeReference);
  end;
  IsFunction := ReturnType <> nil;
  ResultType := '';
  if IsFunction then
  begin
    ResultType := TRoutineBody.TextOf(Callee.Text, ReturnType);
  end;
end;

function TMethodInlinerChecks.BodyIssue: string;
begin
  Result := NestedIssue;
  if Result = '' then
  begin
    Result := ForbiddenIssue;
  end;
  if (Result = '') and CallsItself then
  begin
    Result := cTexts[TInliningMethodText.Recursive].Text;
  end;
end;

function TMethodInlinerChecks.NestedIssue: string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := 0;
  while (Result = '') and (mIndex < Routine.ChildCount) do
  begin
    case Routine[mIndex].Kind of
      TSyntaxKind.RoutineDecl, TSyntaxKind.TypeSection:
        Result := cTexts[TInliningMethodText.NestedRoutinesOrLocalTypes].Text;
      TSyntaxKind.LabelSection:
        Result := cTexts[TInliningMethodText.Labels].Text;
    end;
    Inc(mIndex);
  end;
end;

function TMethodInlinerChecks.ForbiddenIssue: string;
begin
  Result := '';
  if TRoutineLocals.HasKind(CalleeBody, TSyntaxKind.AsmBlock) then
  begin
    Result := 'asm';
  end
  else if TRoutineLocals.HasKind(CalleeBody, TSyntaxKind.InheritedExpr) then
  begin
    Result := 'inherited';
  end
  else if TRoutineLocals.HasKind(CalleeBody, TSyntaxKind.GotoStatement) or
    TRoutineLocals.HasKind(CalleeBody, TSyntaxKind.LabeledStatement) then
  begin
    Result := 'goto';
  end
  else if TRoutineLocals.HasKind(CalleeBody, TSyntaxKind.WithStatement) then
  begin
    Result := 'with';
  end
  else if TRoutineLocals.HasKind(CalleeBody, TSyntaxKind.AnonymousMethod) then
  begin
    Result := cTexts[TInliningMethodText.AnonymousMethodInTheBody].Text;
  end;
end;

/// <summary>Ruft der Rumpf die Methode selbst auf, als Name oder als Mitglied?</summary>
function TMethodInlinerChecks.CallsItself: Boolean;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := TSyntaxNodes.Mentions(CalleeBody, ShortName);
  mNodes := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(CalleeBody, TSyntaxKind.MemberAccess, mNodes);
    for mNode in mNodes do
    begin
      if SameText(mNode.Name, ShortName) then
      begin
        Result := True;
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

function TMethodInlinerChecks.CallerIssue: string;
begin
  Result := '';
  CallerRoutine := TRoutineBody.RoutineAt(Caller.Tree, Call.NameOffset);
  if (Caller.Tree = Callee.Tree) and (CallerRoutine = Routine) then
  begin
    Exit(cTexts[TInliningMethodText.Recursive].Text);
  end;
  CallerBody := TRoutineBody.BodyOf(CallerRoutine);
  CallerClass := '';
  if CallerRoutine.Name.LastIndexOf('.') > 0 then
  begin
    CallerClass := CallerRoutine.Name.Substring(0, CallerRoutine.Name.LastIndexOf('.'));
  end;
  Result := ReceiverIssue;
  if Result = '' then
  begin
    Result := PlaceIssue;
  end;
  if Result = '' then
  begin
    Result := HostIssue;
  end;
end;

function TMethodInlinerChecks.ReceiverIssue: string;
begin
  Result := '';
  ReceiverText := '';
  if IsMethod and (Call.Receiver <> nil) then
  begin
    if not TInlineSyntax.IsSimpleChain(Call.Receiver) then
    begin
      Result := cTexts[TInliningMethodText.TheReceiverIsNotA].Text;
    end
    else if not SameText(TRoutineBody.TextOf(Caller.Text, Call.Receiver), 'Self') then
    begin
      ReceiverText := TRoutineBody.TextOf(Caller.Text, Call.Receiver);
    end;
  end
  else if IsMethod and (CallerClass = '') then
  begin
    Result := cTexts[TInliningMethodText.MethodWithoutReceiver].Text;
  end;
end;

function TMethodInlinerChecks.PlaceIssue: string;
begin
  Result := '';
  if TInlineSyntax.Inside(Call.Node, TSyntaxKind.WithStatement, CallerBody) then
  begin
    Result := cTexts[TInliningMethodText.TheCallIsInA].Text;
  end
  else if not Options.InlineVar and TInlineSyntax.Inside(Call.Node, TSyntaxKind.AnonymousMethod, CallerBody) then
  begin
    Result := cTexts[TInliningMethodText.TheCallIsInAn].Text;
  end;
end;

function TMethodInlinerChecks.HostIssue: string;
begin
  Result := '';
  Host := Call.Statement;
  if Host <> nil then
  begin
    Exit;
  end;
  if not IsFunction then
  begin
    Exit(cTexts[TInliningMethodText.ProcedureInTheExpression].Text);
  end;
  Host := TRoutineBody.HostStatement(Call.Node, CallerBody);
  if Host = nil then
  begin
    Result := cTexts[TInliningMethodText.CannotBeInlinedAtThis].Text;
  end
  else if CallsBefore then
  begin
    // Der Rumpf liefe vor allem, was in der Anweisung davor steht.
    Result := cTexts[TInliningMethodText.TheOrderOfTheCalls].Text;
  end;
end;

/// <summary>Steht in der Anweisung vor dem Aufruf ein Aufruf mit Seiteneffekten oder inherited?</summary>
function TMethodInlinerChecks.CallsBefore: Boolean;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := False;
  mNodes := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(Host, TSyntaxKind.Call, mNodes);
    TRoutineLocals.CollectKind(Host, TSyntaxKind.InheritedExpr, mNodes);
    for mNode in mNodes do
    begin
      if (mNode.EndOffset <= Call.Node.StartOffset) and ((mNode.Kind = TSyntaxKind.InheritedExpr) or
        not TInlineSyntax.CallIsPure(mNode, Caller, Options.Lookup)) then
      begin
        Result := True;
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

function TMethodInlinerChecks.ParametersIssue: string;
var
  mIndex: Integer;
begin
  Result := '';
  Parameters := ParametersOf;
  if Length(Call.Arguments) > Length(Parameters) then
  begin
    Result := cTexts[TInliningMethodText.TooManyArguments].Text;
  end;
  for mIndex := Length(Call.Arguments) to High(Parameters) do
  begin
    if (Result = '') and (Parameters[mIndex].DefaultValue = nil) then
    begin
      Result := cTexts[TInliningMethodText.TooFewArguments].Text;
    end;
  end;
end;

function TMethodInlinerChecks.ParametersOf: TArray<TParameterInfo>;
var
  mList: TSyntaxNode;
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  mList := nil;
  if Header <> nil then
  begin
    mList := Header.FindChild(TSyntaxKind.Parameters);
  end;
  if mList = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mList.ChildCount - 1 do
  begin
    for mName in mList[mIndex].Name.Split([',']) do
    begin
      Result := Result + [ParameterOf(mList[mIndex], Trim(mName))];
    end;
  end;
end;

function TMethodInlinerChecks.ParameterOf(ADecl: TSyntaxNode; const AName: string): TParameterInfo;
begin
  Result := Default(TParameterInfo);
  Result.Name := AName;
  Result.Modifier := ADecl.Modifier;
  if (ADecl.ChildCount > 0) and (ADecl[0].Kind in TRoutineLocals.cTypeKinds) then
  begin
    Result.TypeNode := ADecl[0];
    Result.TypeText := TRoutineBody.TextOf(Callee.Text, Result.TypeNode);
    if ADecl.ChildCount > 1 then
    begin
      Result.DefaultValue := ADecl[ADecl.ChildCount - 1];
    end;
  end;
end;

function TMethodInlinerChecks.FlowIssue: string;
begin
  Locals := TRoutineLocals.Collect(Callee.Text, Callee.Tree, Routine);
  CallerLocals := TRoutineLocals.Collect(Caller.Text, Caller.Tree, CallerRoutine);
  CalleeFlow := TFlowSignatures.FromTree(Callee.Tree.Root);
  Result := GraphIssue;
  // Result-Zuweisungen in Schleifen lassen sich nicht in eine einzelne Ersetzung übersetzen.
  if (Result = '') and IsFunction and ResultSetInLoop then
  begin
    Result := cTexts[TInliningMethodText.ResultIsSetInA].Text;
  end;
end;

function TMethodInlinerChecks.GraphIssue: string;
var
  mGraph: TControlFlowGraph;
begin
  Result := '';
  mGraph := TControlFlowGraph.Build(Routine, CalleeFlow);
  try
    if not mGraph.Complete then
    begin
      Result := cTexts[TInliningMethodText.SyntaxErrorInTheMethod].Text;
    end
    else if IsFunction and (mGraph.MayReadBeforeWrite('Result') <> TFlowAnswer.No) then
    begin
      Result := cTexts[TInliningMethodText.ResultIsReadBeforeIt].Text;
    end;
  finally
    mGraph.Free;
  end;
end;

function TMethodInlinerChecks.ResultSetInLoop: Boolean;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := False;
  mNodes := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(CalleeBody, TSyntaxKind.Identifier, mNodes);
    for mNode in mNodes do
    begin
      if SameText(mNode.Name, 'Result') and (TRoutineLocals.AccessOf(mNode, CalleeFlow) <> TLocalAccess.Read) and
        TInlineSyntax.InLoopWithout(mNode, CalleeBody, CalleeBody) then
      begin
        Result := True;
      end;
    end;
  finally
    mNodes.Free;
  end;
end;

/// <summary>Exit: höchstens eins, als letzte Anweisung oder als "if … then Exit" auf oberster Ebene.</summary>
function TMethodInlinerChecks.ExitIssue: string;
begin
  CollectStatements;
  Result := FindExit;
  if (Result = '') and (ExitStatement <> nil) then
  begin
    Result := ExitPlaceIssue;
  end;
  if Result = '' then
  begin
    FindSimpleExpression;
  end;
end;

procedure TMethodInlinerChecks.CollectStatements;
var
  mIndex: Integer;
begin
  Statements := nil;
  for mIndex := 0 to CalleeBody.ChildCount - 1 do
  begin
    if CalleeBody[mIndex].Kind <> TSyntaxKind.EmptyStatement then
    begin
      Statements := Statements + [CalleeBody[mIndex]];
    end;
  end;
end;

function TMethodInlinerChecks.FindExit: string;
var
  mExits: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := '';
  ExitMode := TExitMode.NoExit;
  ExitStatement := nil;
  mExits := TList<TSyntaxNode>.Create;
  try
    TRoutineLocals.CollectKind(CalleeBody, TSyntaxKind.CallStatement, mExits);
    for mNode in mExits do
    begin
      if SameText(mNode.Name, 'Exit') then
      begin
        if ExitStatement <> nil then
        begin
          Result := cTexts[TInliningMethodText.SeveralExit].Text;
        end;
        ExitStatement := mNode;
      end;
    end;
  finally
    mExits.Free;
  end;
end;

function TMethodInlinerChecks.ExitPlaceIssue: string;
begin
  Result := '';
  ExitValue := ExitValueOf(ExitStatement);
  if (ExitStatement.Parent = CalleeBody) and (Statements <> nil) and
    (Statements[High(Statements)] = ExitStatement) then
  begin
    ExitMode := TExitMode.LastExit;
  end
  else if IsGuard(ExitStatement.Parent) then
  begin
    ExitMode := TExitMode.GuardExit;
    Guard := ExitStatement.Parent;
    GuardIndex := StatementIndex(Guard);
  end
  else
  begin
    Result := cTexts[TInliningMethodText.ExitInTheMiddleOf].Text;
  end;
end;

/// <summary>Ist ANode ein "if … then Exit" ohne else auf oberster Ebene?</summary>
function TMethodInlinerChecks.IsGuard(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.IfStatement) and (ANode.Parent = CalleeBody) and (ANode.ChildCount = 2) and
    (ANode[1] = ExitStatement);
end;

function TMethodInlinerChecks.StatementIndex(ANode: TSyntaxNode): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Statements) do
  begin
    if Statements[mIndex] = ANode then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Einfache Form: nur "Result := E" bzw. "Exit(E)" ersetzt den Aufruf direkt.</summary>
procedure TMethodInlinerChecks.FindSimpleExpression;
var
  mNode: TSyntaxNode;
begin
  SimpleExpression := nil;
  if not IsFunction or (Call.Statement <> nil) or (Length(Statements) <> 1) or
    (ExitMode = TExitMode.GuardExit) then
  begin
    Exit;
  end;
  mNode := Statements[0];
  if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode[0].Kind = TSyntaxKind.Identifier) and
    SameText(mNode[0].Name, 'Result') then
  begin
    SimpleExpression := mNode[1];
  end
  else if (ExitMode = TExitMode.LastExit) and (ExitValue <> nil) then
  begin
    SimpleExpression := ExitValue;
  end;
  if HasOwnLocals or ((SimpleExpression <> nil) and TSyntaxNodes.Mentions(SimpleExpression, 'Result')) then
  begin
    SimpleExpression := nil;
  end;
end;

/// <summary>Hat die Methode lokale Namen außer Parametern?</summary>
function TMethodInlinerChecks.HasOwnLocals: Boolean;
var
  mLocal: TLocal;
begin
  Result := False;
  for mLocal in Locals do
  begin
    if mLocal.Kind <> TLocalKind.Parameter then
    begin
      Result := True;
    end;
  end;
end;

end.
