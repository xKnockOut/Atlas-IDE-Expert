/// <summary>Gemeinsame Teile der Regeln zur Lebensdauer von Threads und Tasks.</summary>
/// <remarks>
/// Texte und Bausteine der Regeln in den Units Rules.Internals.Builtin.Concurrency.Threads.* (#3096), angemeldet in
/// Rules.Internals.Builtin.Concurrency; DeclaresLocalVariable und DeclaresParameter nutzt auch
/// field-lock-inconsistent.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.Threads.Shared;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TConcurrencyThreadsText = (UsedAfterStartTitle, UsedAfterStart, FreeTitle, DoubleFree, RemoveFree,
    SyncDestructorTitle, SyncDestructor, ResumeTitle, ResumeDeprecated, ReplaceWithStart, SuspendDeprecated,
    TerminatedTitle, AddTerminated, NoTerminated, AnonymousTitle, AddStart, AppendStart, TaskTitle, WrapTry, InTask,
    TaskLost, NeverStarted);

const
  cTexts: array[TConcurrencyThreadsText] of TAtlasText = (
    (De: 'Thread mit FreeOnTerminate wird nach dem Start weiter benutzt';
     En: 'Thread with FreeOnTerminate is used after the start'),
    (De: '"%s" gibt sich nach dem Start selbst frei (FreeOnTerminate); der Zugriff kann ein freigegebenes Objekt ' +
      'treffen';
     En: '"%s" frees itself after the start (FreeOnTerminate); the access can hit a freed object'),
    (De: 'Free auf einem Thread mit FreeOnTerminate'; En: 'Free on a thread with FreeOnTerminate'),
    (De: '"%s" gibt sich mit FreeOnTerminate selbst frei; Free führt zur Doppelfreigabe';
     En: '"%s" frees itself with FreeOnTerminate; Free leads to a double free'),
    (De: 'Free entfernen'; En: 'Remove Free'),
    (De: 'Synchronize im Destruktor eines Threads'; En: 'Synchronize in the destructor of a thread'),
    (De: 'Synchronize im Destruktor eines Threads: der Hauptthread wartet in WaitFor, der Thread auf Synchronize; ' +
      'beide verklemmen sich';
     En: 'Synchronize in the destructor of a thread: the main thread waits in WaitFor, the thread waits for ' +
      'Synchronize; both deadlock'),
    (De: 'Veraltetes TThread.Resume oder Suspend'; En: 'Deprecated TThread.Resume or Suspend'),
    (De: 'TThread.Resume ist veraltet; einen erzeugten Thread mit Start starten';
     En: 'TThread.Resume is deprecated; start a created thread with Start'),
    (De: 'Durch Start ersetzen'; En: 'Replace with Start'),
    (De: 'TThread.Suspend ist veraltet und kann den Thread mitten in einer Sperre anhalten; stattdessen mit einem ' +
      'Ereignis (TEvent) warten';
     En: 'TThread.Suspend is deprecated and can stop the thread in the middle of a lock; wait with an event (TEvent) ' +
      'instead'),
    (De: 'Thread-Schleife ohne Terminated'; En: 'Thread loop without Terminated'),
    (De: 'Terminated in die Schleifenbedingung aufnehmen'; En: 'Add Terminated to the loop condition'),
    (De: 'Die Schleife prüft Terminated nicht; der Thread lässt sich nicht beenden.';
     En: 'The loop does not check Terminated; the thread cannot be stopped.'),
    (De: 'Anonymer Thread nie gestartet'; En: 'Anonymous thread never started'),
    (De: '%s.Start ergänzen'; En: 'Add %s.Start'),
    (De: '.Start anhängen'; En: 'Append .Start'),
    (De: 'Exception in TTask geht verloren'; En: 'Exception in TTask is lost'),
    (De: 'Rumpf in try … except mit Meldung über TThread.Queue einschließen';
     En: 'Wrap the body in try … except with a message via TThread.Queue'),
    (De: 'im Task'; En: 'in the task'),
    (De: 'Der Task wird nie abgefragt und fängt keine Exceptions; Fehler %s gehen verloren.';
     En: 'The task is never queried and catches no exceptions; errors %s are lost.'),
    (De: 'Der anonyme Thread wird nie gestartet und nie freigegeben.';
     En: 'The anonymous thread is never started and never freed.'));

{$SCOPEDENUMS OFF}

/// <summary>Variable X bei X.FreeOnTerminate := True, sonst ''.</summary>
function FreeOnTerminateTarget(AStatement: TSyntaxNode): string;

/// <summary>Variable bei X.Free oder FreeAndNil(X), sonst ''.</summary>
function FreedVariable(AStatement: TSyntaxNode): string;

/// <summary>Weist AStatement direkt dem Bezeichner AName zu?</summary>
function IsAssignmentTo(AStatement: TSyntaxNode; const AName: string): Boolean;

/// <summary>Deklariert die Routine AName als lokale Variable (var-Abschnitt oder Inline-Variable)?</summary>
function DeclaresLocalVariable(ARoutine: TSyntaxNode; const AName: string): Boolean;

/// <summary>Hat die Routine ARoutine selbst einen Parameter AName? Parameter anonymer Methoden darin zählen nicht.
/// </summary>
function DeclaresParameter(ARoutine: TSyntaxNode; const AName: string): Boolean;

/// <summary>Ist ANode ein Aufruf X.AMethod(…)?</summary>
function IsMemberCall(ANode: TSyntaxNode; const AMethod: string): Boolean;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Rules.Internals.Builtin.Concurrency.Syntax;

{ Gemeinsam für FreeOnTerminate }
/// <summary>Ist ANode der Bezeichner True?</summary>
function IsTrueLiteral(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, 'True');
end;

/// <summary>Variable X bei X.FreeOnTerminate := True, sonst ''.</summary>
function FreeOnTerminateTarget(AStatement: TSyntaxNode): string;
var
  mTarget: TSyntaxNode;
begin
  Result := '';
  if (AStatement.Kind <> TSyntaxKind.AssignStatement) or (AStatement.ChildCount <> 2) then
  begin
    Exit;
  end;
  mTarget := AStatement[0];
  if (mTarget.Kind = TSyntaxKind.MemberAccess) and SameText(mTarget.Name, 'FreeOnTerminate') and
    (mTarget.ChildCount = 1) and (mTarget[0].Kind = TSyntaxKind.Identifier) and IsTrueLiteral(AStatement[1]) then
  begin
    Result := mTarget[0].Name;
  end;
end;

/// <summary>Variable bei X.Free oder FreeAndNil(X), sonst ''.</summary>
function FreedVariable(AStatement: TSyntaxNode): string;
var
  mCall: TMethodCall;
begin
  Result := '';
  if not TryMethodCall(AStatement, mCall) then
  begin
    Exit;
  end;
  if SameText(mCall.Method, 'Free') and (mCall.Call = nil) then
  begin
    Result := VariableName(mCall.Receiver);
  end
  else if SameText(mCall.Method, 'FreeAndNil') and (mCall.Receiver = nil) and (mCall.Call.ChildCount = 2) then
  begin
    Result := VariableName(mCall.Call[1]);
  end;
end;

function IsAssignmentTo(AStatement: TSyntaxNode; const AName: string): Boolean;
begin
  Result := (AStatement.Kind = TSyntaxKind.AssignStatement) and (AStatement.ChildCount > 0) and
    (AStatement[0].Kind = TSyntaxKind.Identifier) and SameText(AStatement[0].Name, AName);
end;

/// <summary>Nennt die Deklaration ANode ("A, B: T") den Namen AName?</summary>
function DeclaresName(ANode: TSyntaxNode; const AName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in SplitString(ANode.Name, ',') do
  begin
    Result := Result or SameText(Trim(mName), AName);
  end;
end;

/// <summary>Deklariert die Routine AName als lokale Variable (var-Abschnitt oder Inline-Variable)?</summary>
function DeclaresLocalVariable(ARoutine: TSyntaxNode; const AName: string): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode, mChild: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); mPending hält die Knoten, deren Kinder noch zu prüfen sind.
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoutine);
    while not Result and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mChild := mNode[mIndex];
        Result := Result or ((mChild.Kind in [TSyntaxKind.VarDecl, TSyntaxKind.InlineVar]) and
          DeclaresName(mChild, AName));
        if mChild.Kind <> TSyntaxKind.RoutineDecl then
        begin
          mPending.Push(mChild);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function DeclaresParameter(ARoutine: TSyntaxNode; const AName: string): Boolean;
var
  mHeader, mParameters: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mParameters := nil;
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader <> nil then
  begin
    mParameters := mHeader.FindChild(TSyntaxKind.Parameters);
  end;
  if mParameters = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mParameters.ChildCount - 1 do
  begin
    Result := Result or ((mParameters[mIndex].Kind = TSyntaxKind.Parameter) and
      DeclaresName(mParameters[mIndex], AName));
  end;
end;

/// <summary>Ist ANode ein Aufruf X.AMethod(…)?</summary>
function IsMemberCall(ANode: TSyntaxNode; const AMethod: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 0) and
    (ANode[0].Kind = TSyntaxKind.MemberAccess) and SameText(ANode[0].Name, AMethod) and (ANode[0].ChildCount > 0);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Concurrency.Threads.Shared', cTexts);

end.
