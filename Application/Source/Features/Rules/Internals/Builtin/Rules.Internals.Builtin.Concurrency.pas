/// <summary>Nebenläufigkeitsregeln: VCL-Zugriffe aus Threads, Sperren, Hauptthread und Thread-Lebensdauer.</summary>
/// <remarks>
/// Nebenläufigkeitsregeln (#148, mit der VCL-Thread-Regel aus #56):
///   thread-vcl-access                   VCL-Zugriff (Application, Screen, ShowMessage …) in
///                                       TThread.Execute, CreateAnonymousThread oder TTask
///                                       außerhalb von Synchronize/Queue; Korrektur: in Queue einschließen
///   lock-without-finally                Sperre ohne direkt folgendes try/finally mit Freigabe;
///                                       Korrektur, wenn die Freigabe später im selben Block steht
///   thread-use-after-free-on-terminate  Variable nach FreeOnTerminate := True und Start weiter benutzt
///   thread-free-with-free-on-terminate  Free auf einem Thread mit FreeOnTerminate (Doppelfreigabe)
///   synchronize-in-destructor           Synchronize im Destruktor eines TThread-Nachfahren
///   thread-resume-suspend               veraltetes Resume/Suspend; Korrektur Resume → Start
///   pair-without-finally                beliebige Paare wie DisableControls/EnableControls, BeginUpdate/
///                                       EndUpdate, FindFirst/FindClose, Reset/CloseFile, GetMem/FreeMem und
///                                       Screen.Cursor := … ohne try/finally (#930); die Sperrpaare bleiben
///                                       bei lock-without-finally. Erweiterbar über die Option "pairs".
///   processmessages-in-loop             Application.ProcessMessages in einer Schleife oder direkt in einem
///                                       Ereignis-Handler (Methode mit Parameter Sender) öffnet die Tür für
///                                       Wiedereintritt (#931); Ausnahmen über die Option "allowIn".
///   queue-nil-in-package                TThread.Queue(nil, …) bzw. ForceQueue(nil, …) in einer Unit eines
///                                       Packages (#943): der Eintrag gehört keinem Thread und kann nach dem
///                                       Entladen laufen. Korrektur auf den Wrapper aus "wrapper" (Vorgabe
///                                       TAtlasMainThread.Queue, für ForceQueue …ForceQueue); eine Zeile mit
///                                       dem Kommentar aus "okMarker" (Vorgabe mainthread-ok) bleibt still.
///   blocking-call-in-main-thread        Sleep, WaitFor, WaitForSingleObject, WaitForMultipleObjects und Wait
///                                       in Methoden von Formularen und Frames sowie in Ereignis-Handlern
///                                       (#959); kurzes Sleep unter "maxSleepMs" nur in Warteschleifen.
///   thread-loop-without-terminated      while/repeat ohne Terminated in Execute eines Threads und in Methoden,
///                                       die nur von dort kommen (#960); nur Endlos- und Warteschleifen.
///   anonymous-thread-not-started        TThread.CreateAnonymousThread(…) ohne Start, als Anweisung oder in
///                                       einer lokalen Variablen, die weder gestartet noch weitergegeben wird (#961).
///   task-exception-unobserved           TTask.Run(…) bzw. TTask.Create(…).Start, das nie abgefragt wird und
///                                       dessen anonymer Rumpf kein try … except hat (#962).
///   queue-without-remove                Thread-Klasse reiht mit Queue am eigenen Thread ein, entfernt die
///                                       Einträge aber nie mit RemoveQueuedEvents (#2753; Unit QueueRemove).
///   field-lock-inconsistent             Feld an mindestens zwei Stellen unter derselben Sperre geschrieben, an
///                                       einer anderen ohne (#3920; Unit FieldLock).
///
/// Ein Thread mit Free ohne Terminate und WaitFor wird nicht gemeldet:
/// TThread.Destroy ruft beides selbst auf.
///
/// Typen kennt die Regel nicht. Thread-Klassen sind Klassen dieser Unit, die
/// (auch über Zwischenklassen der Unit) von TThread erben; Sperren erkennt sie
/// an den Methodenpaaren, erweiterbar über die Option
///   "rules": { "lock-without-finally": { "lockPairs": [["Lock", "Unlock"]] } }
/// </remarks>
unit Rules.Internals.Builtin.Concurrency;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract,
  Rules.Internals.Registry;

type
  TLockPair = record
    Lock: string;
    Release: string;
  end;

  TThreadVclAccessRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TLockWithoutFinallyRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Eingebaute Paare und die aus "lockPairs" in AOptions.</summary>
    class function LockPairs(const AOptions: string): TArray<TLockPair>; static;
  end;

  /// <summary>Paar für pair-without-finally (#930). Open und Close sind Methoden- bzw. Routinennamen oder eine
  /// Zuweisung "Screen.Cursor :="; OpenArg/CloseArg wählen das Argument, das beide verbindet (-1 = Empfänger,
  /// ohne Empfänger das erste Argument).</summary>
  TStatePair = record
    Open: string;
    Close: string;
    OpenArg: Integer;
    CloseArg: Integer;
    /// <summary>Was bei einer Ausnahme hängen bleibt, für die Meldung.</summary>
    Consequence: string;
  end;

  TPairWithoutFinallyRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Eingebaute Paare und die aus "pairs" in AOptions.</summary>
    class function Pairs(const AOptions: string): TArray<TStatePair>; static;
  end;

/// <summary>Klassen der Unit, die direkt oder über Klassen der Unit von TThread erben.</summary>
function ThreadClasses(ARoot: TSyntaxNode): TArray<string>;

/// <summary>Trägt die 17 Regeln dieses Bereichs in ARegistry ein.</summary>
procedure RegisterConcurrencyRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.JSON,
  System.StrUtils,
  Atlas.Text.Lines,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Rules.Internals.Builtin.Inheritance,
  Rules.Internals.Builtin.Migration.Shared,
  Rules.Internals.Builtin.RtlTypePatterns,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Rules.Internals.Builtin.Concurrency.Threads,
  Rules.Internals.Builtin.Concurrency.Threads.ThreadUseAfterFreeOnTerminate,
  Rules.Internals.Builtin.Concurrency.Threads.ThreadResumeSuspend,
  Rules.Internals.Builtin.Concurrency.Threads.ThreadLoopWithoutTerminated,
  Rules.Internals.Builtin.Concurrency.Threads.ThreadFreeWithFreeOnTerminate,
  Rules.Internals.Builtin.Concurrency.Threads.TaskExceptionUnobserved,
  Rules.Internals.Builtin.Concurrency.Threads.SynchronizeInDestructor,
  Rules.Internals.Builtin.Concurrency.Threads.AnonymousThreadNotStarted,
  Rules.Internals.Builtin.Concurrency.ThreadExecute,
  Rules.Internals.Builtin.Concurrency.Polling,
  Rules.Internals.Builtin.Concurrency.QueueRemove,
  Rules.Internals.Builtin.Concurrency.FieldLock,
  Rules.Internals.Builtin.Concurrency.MainThread,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.TypedScope,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TConcurrencyText = (VclTitle, VclAccess, WrapQueue, LockTitle, WrapTryFinally, LockNoFinally, PairTitle, StateStuck,
    NotInFinally, SameFor, GridFrozen, DisplayLocked, SearchHandleOpen, FileOpen, MemoryAllocated, CursorStuck);

const
  cTexts: array[TConcurrencyText] of TAtlasText = (
    (De: 'VCL-Zugriff aus einem Thread ohne Synchronize oder Queue';
     En: 'VCL access from a thread without Synchronize or Queue'),
    (De: '%s aus einem Thread: VCL-Zugriffe nur über Synchronize oder Queue';
     En: '%s from a thread: VCL access only via Synchronize or Queue'),
    (De: 'In TThread.Queue einschließen'; En: 'Wrap in TThread.Queue'),
    (De: 'Sperre ohne try/finally mit passender Freigabe'; En: 'Lock without try/finally with matching release'),
    (De: 'In try/finally einschließen'; En: 'Wrap in try/finally'),
    (De: '%s ohne try/finally mit %s: eine Ausnahme lässt die Sperre gesetzt';
     En: '%s without try/finally with %s: an exception leaves the lock set'),
    (De: 'Paarige Aufrufe ohne try/finally'; En: 'Paired calls without try/finally'),
    (De: 'bleibt der Zustand hängen'; En: 'the state stays stuck'),
    (De: '%s steht nicht im finally; bei einer Exception %s.'; En: '%s is not in finally; on an exception %s.'),
    (De: ' Gleiches gilt für %s.'; En: ' The same applies to %s.'),
    (De: 'bleibt das Grid eingefroren'; En: 'the grid stays frozen'),
    (De: 'bleibt die Anzeige gesperrt'; En: 'the display stays locked'),
    (De: 'bleibt das Suchhandle offen'; En: 'the search handle stays open'),
    (De: 'bleibt die Datei offen'; En: 'the file stays open'),
    (De: 'bleibt der Speicher belegt'; En: 'the memory stays allocated'),
    (De: 'bleibt der Mauszeiger stehen'; En: 'the mouse cursor stays as it is'));

{$SCOPEDENUMS OFF}

{ TThreadVclAccessRule }

function TThreadVclAccessRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('thread-vcl-access', TRuleSeverity.Warning,
    cTexts[TConcurrencyText.VclTitle].Text);
end;

/// <summary>Erster VCL-Zugriff in ANode außerhalb von Synchronize/Queue, sonst nil.</summary>
function FindVclAccess(ANode: TSyntaxNode): TSyntaxNode;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := ANode.Search(
    function(AVisited: TSyntaxNode): TSyntaxSearchStep
    var
      Call: TMethodCall;
    begin
      if TryMethodCall(AVisited, Call) and (SameText(Call.Method, 'Synchronize') or SameText(Call.Method, 'Queue')) then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      if (AVisited.Kind = TSyntaxKind.Call) and (AVisited.ChildCount > 0) and
        (SameText(AVisited.Name, 'Synchronize') or SameText(AVisited.Name, 'Queue')) then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      if (AVisited.Kind = TSyntaxKind.Identifier) and (MatchText(AVisited.Name, cVclGlobals) or
        MatchText(AVisited.Name, cVclDialogs)) then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      Result := TSyntaxSearchStep.Descend;
    end);
end;

/// <summary>Meldet VCL-Zugriffe in den Anweisungen von ABody; einfache Anweisungen mit Korrektur (in
/// TThread.Queue einschließen), verschachtelte (if, for, try …) ohne.</summary>
procedure CheckVclBody(const AContext: TRuleContext; ABody: TSyntaxNode; const AReport: IRuleReport);
var
  mIndex: Integer;
  mStatement, mAccess: TSyntaxNode;
  mMessage: string;
begin
  for mIndex := 0 to ABody.ChildCount - 1 do
  begin
    mStatement := ABody[mIndex];
    mAccess := FindVclAccess(mStatement);
    if mAccess = nil then
    begin
      Continue;
    end;
    mMessage := cTexts[TConcurrencyText.VclAccess].Fmt([mAccess.Name]);
    if mStatement.Kind in [TSyntaxKind.AssignStatement, TSyntaxKind.CallStatement] then
    begin
      AReport.Add(NodeRange(mAccess), mMessage, TRuleConfidence.High,
        [TRuleFix.Create(cTexts[TConcurrencyText.WrapQueue].Text, [TTextEdit.Create(NodeRange(mStatement),
        'TThread.Queue(nil, procedure begin ' + SourceText(AContext.Text, mStatement) + ' end)')])]);
    end
    else if IsStatementList(mStatement) or (mStatement.ChildCount > 0) then
    begin
      AReport.Add(NodeRange(mAccess), mMessage, TRuleConfidence.High);
    end;
  end;
end;

/// <summary>Rümpfe von Execute der Thread-Klassen AThreads in ARoot; eingebettete Routinen darin zählen nicht.
/// </summary>
procedure CollectExecuteBodies(ARoot: TSyntaxNode; const AThreads: TArray<string>; ABodies: TList<TSyntaxNode>);
var
  mThreads: TArray<string>;
begin
  // const-Parameter dürfen anonyme Methoden nicht erfassen (E2555): lokale Kopie.
  mThreads := AThreads;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  ARoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mFound: TSyntaxNode;
    begin
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      if not Result and SameText(MethodPart(ANode.Name), 'Execute') and MatchText(ClassPart(ANode.Name), mThreads) then
      begin
        mFound := ANode.FindChild(TSyntaxKind.Block);
        if mFound <> nil then
        begin
          ABodies.Add(mFound);
        end;
      end;
    end);
end;

/// <summary>Startet der Aufruf ACall (mit Argumenten) Code in einem anderen Thread: CreateAnonymousThread,
/// TTask.Run, TTask.Create, TTask.Future?</summary>
function StartsThreadCode(ACall: TSyntaxNode): Boolean;
var
  mTarget: TSyntaxNode;
begin
  Result := False;
  if (ACall.Kind <> TSyntaxKind.Call) or (ACall.ChildCount <= 1) then
  begin
    Exit;
  end;
  mTarget := ACall[0];
  if (mTarget.Kind = TSyntaxKind.MemberAccess) and (mTarget.ChildCount = 1) then
  begin
    Result := MatchText(VariableName(mTarget[0]) + '.' + mTarget.Name, ['TThread.CreateAnonymousThread',
      'TTask.Run', 'TTask.Create', 'TTask.Future']);
  end;
end;

/// <summary>Rümpfe der anonymen Methoden, die CreateAnonymousThread oder TTask.Run/Create/Future in ARoot
/// übergeben werden.</summary>
procedure CollectThreadArgumentBodies(ARoot: TSyntaxNode; ABodies: TList<TSyntaxNode>);
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  ARoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mArg: Integer;
      mFound: TSyntaxNode;
    begin
      Result := True;
      if not StartsThreadCode(ANode) then
      begin
        Exit;
      end;
      for mArg := 1 to ANode.ChildCount - 1 do
      begin
        mFound := nil;
        if ANode[mArg].Kind = TSyntaxKind.AnonymousMethod then
        begin
          mFound := ANode[mArg].FindChild(TSyntaxKind.Block);
        end;
        if mFound <> nil then
        begin
          ABodies.Add(mFound);
        end;
      end;
    end);
end;

procedure TThreadVclAccessRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mBodies: TList<TSyntaxNode>;
  mBody: TSyntaxNode;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): erst die Rümpfe sammeln, dann prüfen.
  mBodies := TList<TSyntaxNode>.Create;
  try
    CollectExecuteBodies(AContext.Tree.Root, SharedThreadClasses(AContext), mBodies);
    CollectThreadArgumentBodies(AContext.Tree.Root, mBodies);
    for mBody in mBodies do
    begin
      CheckVclBody(AContext, mBody, AReport);
    end;
  finally
    mBodies.Free;
  end;
end;

{ TLockWithoutFinallyRule }

function TLockWithoutFinallyRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('lock-without-finally', TRuleSeverity.Warning,
    cTexts[TConcurrencyText.LockTitle].Text);
end;

class function TLockWithoutFinallyRule.LockPairs(const AOptions: string): TArray<TLockPair>;
var
  mIndex: Integer;
  mPair: TLockPair;
  mConfigured: TArray<string>;
begin
  Result := nil;
  for mIndex := Low(cBuiltinLockPairs) to High(cBuiltinLockPairs) do
  begin
    mPair.Lock := cBuiltinLockPairs[mIndex, 0];
    mPair.Release := cBuiltinLockPairs[mIndex, 1];
    Result := Result + [mPair];
  end;
  for mConfigured in ConfiguredLockPairs(AOptions) do
  begin
    mPair.Lock := mConfigured[0];
    mPair.Release := mConfigured[1];
    Result := Result + [mPair];
  end;
end;

function ShortName(const AName: string): string;
begin
  Result := Copy(AName, LastDelimiter('.', AName) + 1, MaxInt);
end;

/// <summary>Schlüssel einer Sperre: Empfänger; bei TMonitor.Enter(X) und EnterCriticalSection(X) auch das
/// Argument.</summary>
function LockKey(const AText: string; const ACall: TMethodCall): string;
begin
  if ACall.Receiver <> nil then
  begin
    Result := NodeText(AText, ACall.Receiver);
  end
  else
  begin
    Result := '';
  end;
  // Nur bei TMonitor.Enter(X) und EnterCriticalSection(X) gehört das Argument zur Sperre; sonst ist es ein
  // Parameter der Freigabe (Guard.Leave(Clear, Keys), #1109).
  if (ACall.Call <> nil) and (ACall.Call.ChildCount > 1) and
    ((ACall.Receiver = nil) or SameText(ShortName(Result), 'TMonitor')) then
  begin
    Result := Result + '(' + NodeText(AText, ACall.Call[1]) + ')';
  end;
end;

/// <summary>Wie TryMethodCall für einen Aufruf in einem Ausdruck: if Guard.Leave(…) then (#1109).</summary>
function TryExpressionCall(ANode: TSyntaxNode; out ACall: TMethodCall): Boolean;
begin
  Result := False;
  ACall := Default(TMethodCall);
  if (ANode.Kind <> TSyntaxKind.Call) or (ANode.ChildCount = 0) or (ANode.Parent = nil) or
    (ANode.Parent.Kind = TSyntaxKind.CallStatement) then
  begin
    Exit;
  end;
  ACall.Call := ANode;
  ACall.Member := ANode[0];
  if (ACall.Member.Kind = TSyntaxKind.MemberAccess) and (ACall.Member.ChildCount > 0) then
  begin
    ACall.Receiver := ACall.Member[0];
  end
  else if ACall.Member.Kind <> TSyntaxKind.Identifier then
  begin
    Exit;
  end;
  ACall.Method := ACall.Member.Name;
  Result := True;
end;

function IsRelease(const AText: string; ANode: TSyntaxNode; const ARelease, AKey: string): Boolean;
var
  mCall: TMethodCall;
begin
  Result := (TryMethodCall(ANode, mCall) or TryExpressionCall(ANode, mCall)) and SameText(mCall.Method, ARelease) and
    (LockKey(AText, mCall) = AKey);
end;

/// <summary>True, wenn ein Finally-Block von ATry die Freigabe mit demselben Schlüssel enthält.</summary>
function ReleasesIn(const AText: string; ATry: TSyntaxNode; const ARelease, AKey: string): Boolean;
var
  mFinal: TSyntaxNode;
  mText, mRelease, mKey: string;
begin
  mFinal := ATry.FindChild(TSyntaxKind.FinallyBlock);
  if mFinal = nil then
  begin
    Exit(False);
  end;
  mText := AText;
  mRelease := ARelease;
  mKey := AKey;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := mFinal.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      if IsRelease(mText, ANode, mRelease, mKey) then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      Result := TSyntaxSearchStep.Descend;
    end) <> nil;
end;

/// <summary>Ist die Sperre an AIndex in AList sicher freigegeben: direkt folgendes try … finally mit der Freigabe
/// ARelease (Schlüssel AKey), Sperre als Anweisung im try selbst oder Freigabe direkt danach (dazwischen kann nichts
/// werfen)?</summary>
function ReleasedSafely(const AText: string; AList: TSyntaxNode; AIndex: Integer;
  const ARelease, AKey: string): Boolean;
var
  mNext: TSyntaxNode;
begin
  Result := (AList.Kind = TSyntaxKind.TryStatement) and ReleasesIn(AText, AList, ARelease, AKey);
  if not Result and (AIndex < AList.ChildCount - 1) then
  begin
    mNext := AList[AIndex + 1];
    Result := ((mNext.Kind = TSyntaxKind.TryStatement) and ReleasesIn(AText, mNext, ARelease, AKey)) or
      IsRelease(AText, mNext, ARelease, AKey);
  end;
end;

/// <summary>Index der ersten Freigabe ARelease (Schlüssel AKey) nach AIndex in AList; -1 ohne. Eine Freigabe hinter
/// until zählt nicht: Sie lässt sich nicht in ein finally ziehen.</summary>
function ReleaseIndexOf(const AText: string; AList: TSyntaxNode; AIndex: Integer;
  const ARelease, AKey: string): Integer;
var
  mLater: Integer;
begin
  Result := -1;
  for mLater := AIndex + 1 to AList.ChildCount - 1 do
  begin
    if (Result < 0) and (AList[mLater].Kind = TSyntaxKind.CallStatement) and
      IsRelease(AText, AList[mLater], ARelease, AKey) then
    begin
      Result := mLater;
    end;
  end;
end;

type
  /// <summary>Ein Lauf von lock-without-finally über eine Unit.</summary>
  TLockWithoutFinallyScan = class
  private
    /// <summary>Datei, Baum und Optionen der geprüften Unit.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Befunde auf.</summary>
    FReport: IRuleReport;
    /// <summary>Paare aus Sperre und Freigabe, eingebaut und aus den Optionen.</summary>
    FPairs: TArray<TLockPair>;
    /// <summary>Namen der Routinen dieser Unit ohne Klassenpräfix.</summary>
    FRoutines: TArray<string>;
    /// <summary>Typbereich der Unit; erst bei Bedarf angelegt.</summary>
    FScope: TTypedScope;
    /// <summary>Betritt Enter(…) mit Argument etwas anderes als eine Sperre (P.Enter('Name') auf einem Pfad)? Das
    /// entscheidet der deklarierte Typ des Empfängers; ohne bekannten Typ gilt der Aufruf als Sperre.</summary>
    function EntersNoLock(const ACall: TMethodCall): Boolean;
    /// <summary>Korrektur: Anweisungen zwischen Sperre und Freigabe in try/finally einschließen.</summary>
    function WrapFix(AList: TSyntaxNode; ALockIndex, AReleaseIndex: Integer): TArray<TRuleFix>;
    /// <summary>Namen der Routinen dieser Unit (Methoden, lokale Routinen) ohne Klassenpräfix.</summary>
    function UnitRoutines: TArray<string>;
    /// <summary>Name der Routine, in der ANode steht; '' außerhalb (initialization).</summary>
    function EnclosingRoutine(ANode: TSyntaxNode): string;
    /// <summary>Enter(…) ohne Empfänger ruft eine Routine dieser Unit (lokale Routine, eigene Methode), keine Sperre;
    /// eine gleichnamige Hülle (procedure TX.Enter; begin TMonitor.Enter(FLock); end) gibt die Sperre an den Aufrufer
    /// weiter, der dort geprüft wird (#1109).</summary>
    function IsOwnRoutine(AList: TSyntaxNode; const ACall: TMethodCall): Boolean;
    /// <summary>Paare zur Sperre ACall an AIndex: True, wenn sicher freigegeben; ARelease die Freigabe ('' ohne
    /// Paar), AReleaseIndex die erste spätere Freigabe (-1 ohne).</summary>
    function PairOf(AList: TSyntaxNode; AIndex: Integer; const ACall: TMethodCall; out ARelease: string;
      out AReleaseIndex: Integer): Boolean;
    /// <summary>Eine Routine, die nur sperrt (procedure TX.LockCatalog; begin FLock.Acquire; end), gibt die Sperre an
    /// den Aufrufer weiter; das Gegenstück (UnlockCatalog) gibt frei.</summary>
    function OnlyLocks(AList: TSyntaxNode): Boolean;
    /// <summary>Wieder sperren im finally nach freigegebenem Abschnitt: Lock.Leave; try … finally Lock.Enter; end. Die
    /// Sperre gehört dem Abschnitt um das try und wird dort geprüft.</summary>
    function ReacquiresAfterRelease(AList: TSyntaxNode; const ACall: TMethodCall; const ARelease: string): Boolean;
    /// <summary>Meldet in der Anweisungsliste AList jede Sperre ohne sichere Freigabe.</summary>
    procedure CheckList(AList: TSyntaxNode);
  public
    /// <summary>Übernimmt, was die Prüfschritte gemeinsam brauchen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Gibt den Typbereich frei.</summary>
    destructor Destroy; override;
    /// <summary>Prüft die Unit und meldet die Befunde.</summary>
    procedure Run;
  end;

const
  /// <summary>Namensteile von Klassen, deren Enter eine Sperre setzt.</summary>
  cLockTypeWords: array[0..7] of string = ('Lock', 'Guard', 'Section', 'Monitor', 'Mutex', 'Sync', 'Semaphore',
    'Gate');

{ TLockWithoutFinallyScan }

constructor TLockWithoutFinallyScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FPairs := TLockWithoutFinallyRule.LockPairs(AContext.Options);
  FRoutines := UnitRoutines;
end;

destructor TLockWithoutFinallyScan.Destroy;
begin
  FScope.Free;
  inherited Destroy;
end;

function TLockWithoutFinallyScan.EntersNoLock(const ACall: TMethodCall): Boolean;
var
  mTypeName, mWord: string;
begin
  Result := False;
  if not SameText(ACall.Method, 'Enter') or (ACall.Receiver = nil) or (ACall.Call = nil) or
    (ACall.Call.ChildCount < 2) then
  begin
    Exit;
  end;
  if FScope = nil then
  begin
    FScope := TTypedScope.Create(FContext);
  end;
  Result := TMigrationTypes.DeclaredTypeName(FScope, FContext, ACall.Receiver, mTypeName) and (mTypeName <> '');
  for mWord in cLockTypeWords do
  begin
    Result := Result and not ContainsText(mTypeName, mWord);
  end;
end;

function TLockWithoutFinallyScan.WrapFix(AList: TSyntaxNode; ALockIndex, AReleaseIndex: Integer): TArray<TRuleFix>;
var
  mIndent, mMiddle, mNewText: string;
  mFirst, mRelease: TSyntaxNode;
begin
  Result := nil;
  if AReleaseIndex <= ALockIndex + 1 then
  begin
    Exit;
  end;
  mFirst := AList[ALockIndex + 1];
  mRelease := AList[AReleaseIndex];
  mIndent := StringOfChar(' ', AList[ALockIndex].StartPos.Character);
  mMiddle := TrimRight(Copy(FContext.Text, mFirst.StartOffset + 1, mRelease.StartOffset - mFirst.StartOffset));
  mMiddle := StringReplace(mMiddle, #10, #10'  ', [rfReplaceAll]);
  mNewText := 'try' + sLineBreak + mIndent + '  ' + mMiddle + sLineBreak + mIndent + 'finally' + sLineBreak +
    mIndent + '  ' + SourceText(FContext.Text, mRelease) + ';' + sLineBreak + mIndent + 'end';
  Result := [TRuleFix.Create(cTexts[TConcurrencyText.WrapTryFinally].Text, [TTextEdit.Create(
    TTextRange.Create(mFirst.StartPos, mRelease.EndPos), mNewText)])];
end;

function TLockWithoutFinallyScan.UnitRoutines: TArray<string>;
var
  mNames: TArray<string>;
begin
  mNames := nil;
  FContext.Tree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      if (ANode.Kind = TSyntaxKind.RoutineDecl) and (ANode.Name <> '') then
      begin
        mNames := mNames + [ShortName(ANode.Name)];
      end;
      Result := TSyntaxSearchStep.Descend;
    end);
  Result := mNames;
end;

function TLockWithoutFinallyScan.EnclosingRoutine(ANode: TSyntaxNode): string;
begin
  Result := '';
  while ANode <> nil do
  begin
    if ANode.Kind = TSyntaxKind.RoutineDecl then
    begin
      Exit(ShortName(ANode.Name));
    end;
    ANode := ANode.Parent;
  end;
end;

function TLockWithoutFinallyScan.IsOwnRoutine(AList: TSyntaxNode; const ACall: TMethodCall): Boolean;
begin
  Result := ((ACall.Receiver = nil) and MatchText(ACall.Method, FRoutines)) or
    SameText(EnclosingRoutine(AList), ACall.Method);
end;

function TLockWithoutFinallyScan.PairOf(AList: TSyntaxNode; AIndex: Integer; const ACall: TMethodCall;
  out ARelease: string; out AReleaseIndex: Integer): Boolean;
var
  mPair: TLockPair;
  mKey: string;
  mLater: Integer;
begin
  Result := False;
  ARelease := '';
  AReleaseIndex := -1;
  mKey := LockKey(FContext.Text, ACall);
  for mPair in FPairs do
  begin
    if not SameText(mPair.Lock, ACall.Method) then
    begin
      Continue;
    end;
    if ARelease = '' then
    begin
      ARelease := mPair.Release;
    end;
    Result := Result or ReleasedSafely(FContext.Text, AList, AIndex, mPair.Release, mKey);
    mLater := ReleaseIndexOf(FContext.Text, AList, AIndex, mPair.Release, mKey);
    if (AReleaseIndex < 0) and (mLater >= 0) then
    begin
      AReleaseIndex := mLater;
      ARelease := mPair.Release;
    end;
  end;
end;

function TLockWithoutFinallyScan.OnlyLocks(AList: TSyntaxNode): Boolean;
begin
  Result := (AList.Kind = TSyntaxKind.Block) and (AList.ChildCount = 1) and (AList.Parent <> nil) and
    (AList.Parent.Kind = TSyntaxKind.RoutineDecl);
end;

function TLockWithoutFinallyScan.ReacquiresAfterRelease(AList: TSyntaxNode; const ACall: TMethodCall;
  const ARelease: string): Boolean;
var
  mTry, mOuter: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mTry := AList;
  if (mTry.Kind = TSyntaxKind.Block) and (mTry.Parent <> nil) then
  begin
    mTry := mTry.Parent;
  end;
  if (ARelease = '') or (mTry.Kind <> TSyntaxKind.FinallyBlock) or (mTry.Parent = nil) then
  begin
    Exit;
  end;
  mTry := mTry.Parent;
  mOuter := mTry.Parent;
  if (mTry.Kind <> TSyntaxKind.TryStatement) or (mOuter = nil) then
  begin
    Exit;
  end;
  for mIndex := 1 to mOuter.ChildCount - 1 do
  begin
    if mOuter[mIndex] = mTry then
    begin
      Exit(IsRelease(FContext.Text, mOuter[mIndex - 1], ARelease, LockKey(FContext.Text, ACall)));
    end;
  end;
end;

procedure TLockWithoutFinallyScan.CheckList(AList: TSyntaxNode);
var
  mIndex, mReleaseIndex: Integer;
  mCall: TMethodCall;
  mRelease: string;
begin
  for mIndex := 0 to AList.ChildCount - 1 do
  begin
    if not TryMethodCall(AList[mIndex], mCall) then
    begin
      Continue;
    end;
    if IsOwnRoutine(AList, mCall) or PairOf(AList, mIndex, mCall, mRelease, mReleaseIndex) or (mRelease = '') or
      OnlyLocks(AList) or ReacquiresAfterRelease(AList, mCall, mRelease) or EntersNoLock(mCall) then
    begin
      Continue;
    end;
    FReport.Add(NameRange(mCall.Member),
      cTexts[TConcurrencyText.LockNoFinally].Fmt([mCall.Method, mRelease]),
      TRuleConfidence.High, WrapFix(AList, mIndex, mReleaseIndex));
  end;
end;

procedure TLockWithoutFinallyScan.Run;
var
  mList: TSyntaxNode;
begin
  for mList in StatementLists(FContext.Tree.Root) do
  begin
    CheckList(mList);
  end;
end;

{ TLockWithoutFinallyRule }

procedure TLockWithoutFinallyRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TLockWithoutFinallyScan;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mScan := TLockWithoutFinallyScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

{ TPairWithoutFinallyRule }

const
  // Open, Close, OpenArg, CloseArg; die Folge steht in BuiltinStateConsequences.
  cBuiltinStatePairs: array[0..8, 0..3] of string = (
    ('DisableControls', 'EnableControls', '-1', '-1'),
    ('BeginUpdate', 'EndUpdate', '-1', '-1'),
    ('FindFirst', 'FindClose', '2', '0'),
    ('Reset', 'CloseFile', '0', '0'),
    ('Rewrite', 'CloseFile', '0', '0'),
    ('Append', 'CloseFile', '0', '0'),
    ('GetMem', 'FreeMem', '0', '0'),
    ('AllocMem', 'FreeMem', '-2', '0'),
    ('Screen.Cursor :=', 'Screen.Cursor :=', '-1', '-1'));
  cBuiltinStateConsequences: array[0..8] of TConcurrencyText = (TConcurrencyText.GridFrozen,
    TConcurrencyText.DisplayLocked, TConcurrencyText.SearchHandleOpen, TConcurrencyText.FileOpen,
    TConcurrencyText.FileOpen, TConcurrencyText.FileOpen, TConcurrencyText.MemoryAllocated,
    TConcurrencyText.MemoryAllocated, TConcurrencyText.CursorStuck);
  cAssignSuffix = ':=';

{ TPairWithoutFinallyRule }

function TPairWithoutFinallyRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('pair-without-finally', TRuleSeverity.Warning,
    cTexts[TConcurrencyText.PairTitle].Text);
end;

class function TPairWithoutFinallyRule.Pairs(const AOptions: string): TArray<TStatePair>;
var
  mIndex: Integer;
  mPair: TStatePair;
  mValue, mList, mItem: TJSONValue;
  mNumber: Integer;
begin
  Result := nil;
  for mIndex := Low(cBuiltinStatePairs) to High(cBuiltinStatePairs) do
  begin
    mPair.Open := cBuiltinStatePairs[mIndex, 0];
    mPair.Close := cBuiltinStatePairs[mIndex, 1];
    mPair.OpenArg := StrToInt(cBuiltinStatePairs[mIndex, 2]);
    mPair.CloseArg := StrToInt(cBuiltinStatePairs[mIndex, 3]);
    mPair.Consequence := cTexts[cBuiltinStateConsequences[mIndex]].Text;
    Result := Result + [mPair];
  end;
  if Trim(AOptions) = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AOptions);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mList := TJSONObject(mValue).GetValue('pairs');
    if not (mList is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mList) do
    begin
      if (mItem is TJSONObject) and TJSONObject(mItem).TryGetValue<string>('open', mPair.Open) and
        TJSONObject(mItem).TryGetValue<string>('close', mPair.Close) and (Trim(mPair.Open) <> '') and
        (Trim(mPair.Close) <> '') then
      begin
        mPair.Open := Trim(mPair.Open);
        mPair.Close := Trim(mPair.Close);
        mPair.OpenArg := -1;
        mPair.CloseArg := -1;
        if TJSONObject(mItem).TryGetValue<Integer>('openArg', mNumber) then
        begin
          mPair.OpenArg := mNumber;
        end;
        if TJSONObject(mItem).TryGetValue<Integer>('closeArg', mNumber) then
        begin
          mPair.CloseArg := mNumber;
        end;
        mPair.Consequence := cTexts[TConcurrencyText.StateStuck].Text;
        Result := Result + [mPair];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

type
  /// <summary>Öffnen eines Paars: Index des Paars, der Anweisung in der Liste (-1 außerhalb) und Schlüssel.
  /// </summary>
  TOpening = record
    Pair: Integer;
    Index: Integer;
    Key: string;
  end;

/// <summary>Ist ANode ein Aufruf von AName (AReceiver: Empfänger bei X.AName, sonst nil)?</summary>
function IsCallOf(ANode: TSyntaxNode; const AName: string; out AReceiver: TSyntaxNode): Boolean;
var
  mCallee: TSyntaxNode;
begin
  AReceiver := nil;
  Result := False;
  if ANode.Kind <> TSyntaxKind.Call then
  begin
    Exit;
  end;
  mCallee := ANode[0];
  Result := (mCallee.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and SameText(mCallee.Name, AName);
  if Result and (mCallee.Kind = TSyntaxKind.MemberAccess) and (mCallee.ChildCount > 0) then
  begin
    AReceiver := mCallee[0];
  end;
end;

/// <summary>Aufruf von AName in ANode (Anweisung, rechte Seite einer Zuweisung); nil sonst.</summary>
function FindCall(ANode: TSyntaxNode; const AName: string; out AReceiver: TSyntaxNode): TSyntaxNode;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht), Vorordnung wie die frühere Rekursion.
  AReceiver := nil;
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while (Result = nil) and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      if IsCallOf(mNode, AName, AReceiver) then
      begin
        Result := mNode;
      end
      else if not (mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.TryStatement, TSyntaxKind.AnonymousMethod,
        TSyntaxKind.RoutineDecl]) then
      begin
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Grenzen einer Gruppe überlappender Paare: erstes und letztes Schließen, letztes Öffnen und der Index
/// des Paars mit dem ersten Schließen (AInner).</summary>
procedure GroupBounds(const AGroup: TArray<TOpening>; const ACloses: TArray<Integer>; out AFirstClose, ALastClose,
  ALastOpen, AInner: Integer);
var
  mIndex: Integer;
begin
  AFirstClose := ACloses[0];
  ALastClose := ACloses[0];
  ALastOpen := AGroup[0].Index;
  AInner := 0;
  for mIndex := 0 to High(AGroup) do
  begin
    if ACloses[mIndex] < AFirstClose then
    begin
      AFirstClose := ACloses[mIndex];
      AInner := mIndex;
    end;
    if ACloses[mIndex] > ALastClose then
    begin
      ALastClose := ACloses[mIndex];
    end;
    if AGroup[mIndex].Index > ALastOpen then
    begin
      ALastOpen := AGroup[mIndex].Index;
    end;
  end;
end;

/// <summary>Sind alle Schließen-Indizes in ACloses verschieden?</summary>
function DistinctCloses(const ACloses: TArray<Integer>): Boolean;
var
  mIndex, mOther: Integer;
begin
  Result := True;
  for mIndex := 0 to High(ACloses) do
  begin
    for mOther := mIndex + 1 to High(ACloses) do
    begin
      Result := Result and (ACloses[mIndex] <> ACloses[mOther]);
    end;
  end;
end;

type
  /// <summary>Ein Lauf von TPairWithoutFinallyRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TPairWithoutFinallyScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FStatePairs: TArray<TStatePair>;
    function IsAssignPair(const AName: string): Boolean;
    function AssignTarget(const AName: string): string;
    function CallKey(ACall: TSyntaxNode; AReceiver: TSyntaxNode; AArg: Integer): string;
    function Matches(AStatement: TSyntaxNode; const APair: TStatePair; AOpen: Boolean; out AKey: string): Boolean;
    function ClosedInFinally(AList: TSyntaxNode; AFrom, APair: Integer; const AKey: string): Boolean;
    function CloseIndex(AList: TSyntaxNode; AFrom, APair: Integer; const AKey: string): Integer;
    function CloseName(APair: Integer): string;
    function WrapFix(AList: TSyntaxNode; AFirst, AFirstClose, ALastClose: Integer): TArray<TRuleFix>;
    function OtherCloses(const AGroup: TArray<TOpening>; AInner: Integer): string;
    procedure ReportGroup(AList: TSyntaxNode; const AGroup: TArray<TOpening>; const ACloses: TArray<Integer>);
    function OpeningsOf(AList: TSyntaxNode; const AOutside: TArray<TOpening>): TArray<TOpening>;
    procedure CheckList(AList: TSyntaxNode; const AOutside: TArray<TOpening>);
    function ConditionOpening(AIf: TSyntaxNode; out AOpening: TOpening): Boolean;
    function IsConditionBlock(ANode: TSyntaxNode): Boolean;
    procedure Visit(ANode: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TPairWithoutFinallyScan }

constructor TPairWithoutFinallyScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TPairWithoutFinallyScan.IsAssignPair(const AName: string): Boolean;
begin
  Result := EndsStr(cAssignSuffix, AName);
end;

function TPairWithoutFinallyScan.AssignTarget(const AName: string): string;
begin
  Result := LowerCase(Trim(Copy(AName, 1, Length(AName) - Length(cAssignSuffix))));
end;

// Schlüssel eines Aufrufs: Empfänger bzw. das gewählte Argument (Call[1] ist das erste Argument).
function TPairWithoutFinallyScan.CallKey(ACall: TSyntaxNode; AReceiver: TSyntaxNode; AArg: Integer): string;
begin
  Result := '';
  if AArg = -2 then
  begin
    Exit('*');
  end;
  if (AArg < 0) and (AReceiver <> nil) then
  begin
    Exit(NodeText(FContext.Text, AReceiver));
  end;
  if AArg < 0 then
  begin
    AArg := 0;
  end;
  if (ACall <> nil) and (ACall.ChildCount > AArg + 1) then
  begin
    Result := NodeText(FContext.Text, ACall[AArg + 1]);
  end;
end;

// Ist AStatement das Öffnen bzw. Schließen von APair (AOpen) mit Schlüssel AKey?
function TPairWithoutFinallyScan.Matches(AStatement: TSyntaxNode; const APair: TStatePair; AOpen: Boolean;
  out AKey: string): Boolean;
var
  mName: string;
  mArg: Integer;
  mCall: TMethodCall;
  mFound, mReceiver: TSyntaxNode;
begin
  AKey := '';
  if AOpen then
  begin
    mName := APair.Open;
    mArg := APair.OpenArg;
  end
  else
  begin
    mName := APair.Close;
    mArg := APair.CloseArg;
  end;
  if IsAssignPair(mName) then
  begin
    Result := (AStatement.Kind = TSyntaxKind.AssignStatement) and (AStatement.ChildCount = 2) and
      (NodeText(FContext.Text, AStatement[0]) = AssignTarget(mName));
    if Result then
    begin
      AKey := AssignTarget(mName);
    end;
    Exit;
  end;
  if (mArg <> -2) and TryMethodCall(AStatement, mCall) and SameText(mCall.Method, mName) then
  begin
    AKey := CallKey(mCall.Call, mCall.Receiver, mArg);
    Exit(True);
  end;
  // P := AllocMem(N) bzw. R := FindFirst(...): Aufruf auf der rechten Seite.
  Result := False;
  if AOpen and (AStatement.Kind = TSyntaxKind.AssignStatement) and (AStatement.ChildCount = 2) then
  begin
    mFound := FindCall(AStatement[1], mName, mReceiver);
    if mFound <> nil then
    begin
      AKey := CallKey(mFound, mReceiver, mArg);
      if AKey = '*' then
      begin
        AKey := NodeText(FContext.Text, AStatement[0]);
      end;
      Result := True;
    end;
  end;
end;

// Schließt ein finally eines try in AList ab AFrom das Paar mit AKey?
function TPairWithoutFinallyScan.ClosedInFinally(AList: TSyntaxNode; AFrom, APair: Integer;
  const AKey: string): Boolean;

  function Search(ANode: TSyntaxNode): Boolean;
  var
    mPending: TStack<TSyntaxNode>;
    mNode: TSyntaxNode;
    mIndex: Integer;
    mKey: string;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    Result := False;
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ANode);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if Matches(mNode, FStatePairs[APair], False, mKey) and (mKey = AKey) then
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

var
  mIndex: Integer;
  mFinal: TSyntaxNode;
begin
  for mIndex := AFrom to AList.ChildCount - 1 do
  begin
    if AList[mIndex].Kind = TSyntaxKind.TryStatement then
    begin
      mFinal := AList[mIndex].FindChild(TSyntaxKind.FinallyBlock);
      if (mFinal <> nil) and Search(mFinal) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function TPairWithoutFinallyScan.CloseIndex(AList: TSyntaxNode; AFrom, APair: Integer; const AKey: string): Integer;
var
  mIndex: Integer;
  mKey: string;
begin
  for mIndex := AFrom to AList.ChildCount - 1 do
  begin
    if Matches(AList[mIndex], FStatePairs[APair], False, mKey) and (mKey = AKey) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TPairWithoutFinallyScan.CloseName(APair: Integer): string;
begin
  Result := FStatePairs[APair].Close;
  if IsAssignPair(Result) then
  begin
    Result := Trim(Copy(Result, 1, Length(Result) - Length(cAssignSuffix)));
  end;
end;

// try/finally um die Anweisungen ab AFirst bis vor die Schließen-Anweisungen AFirstClose..ALastClose.
function TPairWithoutFinallyScan.WrapFix(AList: TSyntaxNode; AFirst, AFirstClose,
  ALastClose: Integer): TArray<TRuleFix>;
var
  mIndent, mMiddle, mCloses, mLineBreak: string;
  mIndex: Integer;
  mFirst: TSyntaxNode;
begin
  Result := nil;
  if AFirst >= AFirstClose then
  begin
    Exit;
  end;
  mLineBreak := TTextLines.LineBreakOf(FContext.Text);
  mFirst := AList[AFirst];
  mIndent := StringOfChar(' ', mFirst.StartPos.Character);
  mMiddle := TrimRight(Copy(FContext.Text, mFirst.StartOffset + 1, AList[AFirstClose].StartOffset -
    mFirst.StartOffset));
  mMiddle := StringReplace(mMiddle, #10, #10'  ', [rfReplaceAll]);
  mCloses := '';
  for mIndex := AFirstClose to ALastClose do
  begin
    mCloses := mCloses + mLineBreak + mIndent + '  ' + Trim(SourceText(FContext.Text, AList[mIndex])) + ';';
  end;
  Result := [TRuleFix.Create(cTexts[TConcurrencyText.WrapTryFinally].Text, [TTextEdit.Create(
    TTextRange.Create(mFirst.StartPos, AList[ALastClose].EndPos), 'try' + mLineBreak + mIndent + '  ' + mMiddle +
    mLineBreak + mIndent + 'finally' + mCloses + mLineBreak + mIndent + 'end')])];
end;

// Meldung für Paare, deren Bereiche sich überlappen; am ersten Schließen, die übrigen Paare nennt sie mit.
// Schließen-Namen der Paare in AGroup außer dem an AInner, mit Komma getrennt.
function TPairWithoutFinallyScan.OtherCloses(const AGroup: TArray<TOpening>; AInner: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(AGroup) do
  begin
    if (mIndex <> AInner) and (Result <> '') then
    begin
      Result := Result + ', ';
    end;
    if mIndex <> AInner then
    begin
      Result := Result + CloseName(AGroup[mIndex].Pair);
    end;
  end;
end;

procedure TPairWithoutFinallyScan.ReportGroup(AList: TSyntaxNode; const AGroup: TArray<TOpening>;
  const ACloses: TArray<Integer>);
var
  mFirstClose, mLastClose, mLastOpen, mInner: Integer;
  mMessage, mOthers: string;
begin
  GroupBounds(AGroup, ACloses, mFirstClose, mLastClose, mLastOpen, mInner);
  mOthers := OtherCloses(AGroup, mInner);
  mMessage := cTexts[TConcurrencyText.NotInFinally].Fmt(
    [CloseName(AGroup[mInner].Pair), FStatePairs[AGroup[mInner].Pair].Consequence]);
  if mOthers <> '' then
  begin
    mMessage := mMessage + cTexts[TConcurrencyText.SameFor].Fmt([mOthers]);
  end;
  // Korrektur nur, wenn alle Öffnungen vor dem ersten Schließen stehen und die Schließen-Anweisungen
  // verschieden sind und direkt aufeinander folgen.
  if (mLastOpen < mFirstClose) and (mLastClose - mFirstClose + 1 = Length(AGroup)) and DistinctCloses(ACloses) then
  begin
    FReport.Add(TTextRange.Create(AList[mFirstClose].StartPos, AList[mFirstClose].EndPos), mMessage,
      TRuleConfidence.High, WrapFix(AList, mLastOpen + 1, mFirstClose, mLastClose));
  end
  else
  begin
    FReport.Add(TTextRange.Create(AList[mFirstClose].StartPos, AList[mFirstClose].EndPos), mMessage,
      TRuleConfidence.High);
  end;
end;

// AOutside: Öffnen außerhalb der Liste (if FindFirst(...) = 0 then), Index -1.
// AOutside und die Öffnungen in AList, je Anweisung das erste passende Paar.
function TPairWithoutFinallyScan.OpeningsOf(AList: TSyntaxNode; const AOutside: TArray<TOpening>): TArray<TOpening>;
var
  mOpening: TOpening;
  mIndex, mPair: Integer;
  mKey: string;
begin
  Result := AOutside;
  for mIndex := 0 to AList.ChildCount - 1 do
  begin
    mPair := 0;
    while mPair <= High(FStatePairs) do
    begin
      if Matches(AList[mIndex], FStatePairs[mPair], True, mKey) and (mKey <> '') then
      begin
        mOpening.Pair := mPair;
        mOpening.Index := mIndex;
        mOpening.Key := mKey;
        Result := Result + [mOpening];
        mPair := High(FStatePairs);
      end;
      Inc(mPair);
    end;
  end;
end;

procedure TPairWithoutFinallyScan.CheckList(AList: TSyntaxNode; const AOutside: TArray<TOpening>);
var
  mOpenings, mGroup: TArray<TOpening>;
  mOpening: TOpening;
  mClose, mReach: Integer;
  mCloses: TArray<Integer>;
begin
  mOpenings := OpeningsOf(AList, AOutside);
  // Offene Paare mit ungeschütztem Schließen in derselben Liste; überlappende Paare zusammen.
  mGroup := nil;
  mCloses := nil;
  mReach := -1;
  for mOpening in mOpenings do
  begin
    mClose := CloseIndex(AList, mOpening.Index + 1, mOpening.Pair, mOpening.Key);
    if (mClose < 0) or (mClose <= mOpening.Index + 1) or
      ClosedInFinally(AList, mOpening.Index + 1, mOpening.Pair, mOpening.Key) then
    begin
      Continue;
    end;
    if (mGroup <> nil) and (mOpening.Index > mReach) then
    begin
      ReportGroup(AList, mGroup, mCloses);
      mGroup := nil;
      mCloses := nil;
    end;
    mGroup := mGroup + [mOpening];
    mCloses := mCloses + [mClose];
    if mClose > mReach then
    begin
      mReach := mClose;
    end;
  end;
  if mGroup <> nil then
  begin
    ReportGroup(AList, mGroup, mCloses);
  end;
end;

// if FindFirst(...) = 0 then begin … FindClose(SR) end: das Öffnen steht in der Bedingung.
function TPairWithoutFinallyScan.ConditionOpening(AIf: TSyntaxNode; out AOpening: TOpening): Boolean;
var
  mPairIndex: Integer;
  mFound, mReceiver: TSyntaxNode;
begin
  Result := False;
  if (AIf.ChildCount < 2) or (AIf[1].Kind <> TSyntaxKind.Block) then
  begin
    Exit;
  end;
  for mPairIndex := 0 to High(FStatePairs) do
  begin
    if not IsAssignPair(FStatePairs[mPairIndex].Open) then
    begin
      mFound := FindCall(AIf[0], FStatePairs[mPairIndex].Open, mReceiver);
      if mFound <> nil then
      begin
        AOpening.Pair := mPairIndex;
        AOpening.Index := -1;
        AOpening.Key := CallKey(mFound, mReceiver, FStatePairs[mPairIndex].OpenArg);
        Exit(AOpening.Key <> '');
      end;
    end;
  end;
end;

// Then-Block eines if, in dessen Bedingung ein Paar öffnet (CheckList prüft ihn mit dieser Öffnung)?
function TPairWithoutFinallyScan.IsConditionBlock(ANode: TSyntaxNode): Boolean;
var
  mOpening: TOpening;
begin
  Result := (ANode.Kind = TSyntaxKind.Block) and (ANode.Parent <> nil) and
    (ANode.Parent.Kind = TSyntaxKind.IfStatement) and (ANode.Parent[1] = ANode) and
    ConditionOpening(ANode.Parent, mOpening);
end;

procedure TPairWithoutFinallyScan.Visit(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
  mOpening: TOpening;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.IfStatement) and ConditionOpening(mNode, mOpening) then
      begin
        CheckList(mNode[1], [mOpening]);
      end
      else if IsStatementList(mNode) and not IsConditionBlock(mNode) then
      begin
        CheckList(mNode, nil);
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

procedure TPairWithoutFinallyScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FStatePairs := TPairWithoutFinallyRule.Pairs(FContext.Options);
  Visit(FContext.Tree.Root);
end;

procedure TPairWithoutFinallyRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TPairWithoutFinallyScan;
begin
  mScan := TPairWithoutFinallyScan.Create(AContext, AReport);
  mScan.Run;
end;

function ThreadClasses(ARoot: TSyntaxNode): TArray<string>;
begin
  Result := Rules.Internals.Builtin.Concurrency.Syntax.ThreadClasses(ARoot);
end;

procedure RegisterConcurrencyRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TThreadVclAccessRule.Create);
  ARegistry.Register(TLockWithoutFinallyRule.Create);
  ARegistry.Register(TThreadUseAfterFreeOnTerminateRule.Create);
  ARegistry.Register(TThreadFreeWithFreeOnTerminateRule.Create);
  ARegistry.Register(TSynchronizeInDestructorRule.Create);
  ARegistry.Register(TThreadResumeSuspendRule.Create);
  ARegistry.Register(TPairWithoutFinallyRule.Create);
  ARegistry.Register(TProcessMessagesInLoopRule.Create);
  ARegistry.Register(TQueueNilInPackageRule.Create);
  ARegistry.Register(TBlockingCallInMainThreadRule.Create);
  ARegistry.Register(TThreadLoopWithoutTerminatedRule.Create);
  ARegistry.Register(TAnonymousThreadNotStartedRule.Create);
  ARegistry.Register(TTaskExceptionUnobservedRule.Create);
  ARegistry.Register(TThreadExecuteWithoutExceptRule.Create);
  ARegistry.Register(TSleepPollingLoopRule.Create);
  ARegistry.Register(TQueueWithoutRemoveRule.Create);
  ARegistry.Register(TFieldLockInconsistentRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Concurrency', cTexts);

end.
