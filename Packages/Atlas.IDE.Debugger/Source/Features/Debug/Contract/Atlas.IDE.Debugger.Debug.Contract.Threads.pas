/// <summary>Threads eines Halts als Datentypen und Logik: Stapel, Wartepunkte, Marken, Verklemmungen und parallele
/// Stapel.</summary>
/// <remarks>
/// Threads eines Halts als Datentypen für Logik und Hosting (#3093): Stapel je Thread, Wartepunkte, markierte Threads,
/// Zeilenmarken, Muster von Verklemmungen und der Baum der parallelen Stapel. Was Atlas daraus ableitet, rechnen
/// Atlas.IDE.Debugger.Debug.Internals.Threads, .ThreadMarks, .Deadlocks, .ParallelStacks und .ThreadsInSourceFlow; das Hosting
/// erreicht diese Logik über TAtlasDebugThreadsLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Threads;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

{$SCOPEDENUMS ON}

const
  /// <summary>Tag des Eintrags „Alle Threads dieser Zeile“ in der Auswahlliste.</summary>
  cAtlasThreadsAllTag = -1;

type
  /// <summary>Woran ein Thread wartet.</summary>
  TAtlasDebugWaitKind = (None, Idle, ThreadWaitFor, Synchronize, MonitorEnter, MonitorWait, CriticalSection,
    EventWait, Sleep, Handle);

  TAtlasDebugThreadStack = record
    ThreadId: Cardinal;
    /// <summary>Name aus TThread.NameThreadForDebugging; '' ohne.</summary>
    Name: string;
    /// <summary>False, wenn die IDE den Stapel nicht liefern konnte.</summary>
    Readable: Boolean;
    Frames: TAtlasDebugFrames;
    /// <summary>Stapel des Threads AThreadId mit Namen AName und seinen Rahmen.</summary>
    class function Create(AThreadId: Cardinal; const AName: string;
      const AFrames: TAtlasDebugFrames): TAtlasDebugThreadStack; static;
  end;

  TAtlasDebugThreadStacks = TArray<TAtlasDebugThreadStack>;

  /// <summary>Wartepunkt eines Threads.</summary>
  TAtlasDebugWait = record
    Kind: TAtlasDebugWaitKind;
    /// <summary>Index des Rahmens der Warte-Routine; -1 ohne.</summary>
    Frame: Integer;
    /// <summary>Routine des Wartepunkts („System.Classes.TThread.WaitFor“).</summary>
    Routine: string;
    /// <summary>Wartet der Thread (nicht leer laufend in der Nachrichtenschleife)?</summary>
    function Blocked: Boolean;
  end;

  TAtlasDebugThreadSet = record
  private
    FIds: TArray<Cardinal>;
  public
    /// <summary>Ist der Thread AId in der Menge?</summary>
    function Contains(AId: Cardinal): Boolean;
    /// <summary>Nimmt AId auf; schon enthalten: nichts.</summary>
    procedure Add(AId: Cardinal);
    /// <summary>Entfernt AId; nicht enthalten: nichts.</summary>
    procedure Remove(AId: Cardinal);
    /// <summary>Hinzufügen oder entfernen; True, wenn AId danach enthalten ist.</summary>
    function Toggle(AId: Cardinal): Boolean;
    /// <summary>Leert die Menge.</summary>
    procedure Clear;
    /// <summary>Anzahl der Threads in der Menge.</summary>
    function Count: Integer;
    /// <summary>Kennungen der Threads in der Menge.</summary>
    function Ids: TArray<Cardinal>;
  end;

  TAtlasDebugThreadMark = record
    FileName: string;
    /// <summary>1-basiert.</summary>
    Line: Integer;
    /// <summary>Indizes in die Stapelliste, markierte zuerst.</summary>
    Threads: TArray<Integer>;
  end;

  TAtlasDebugThreadMarks = record
  public
    Marks: TArray<TAtlasDebugThreadMark>;
  end;

  TAtlasDebugDeadlockKind = (MainWaitsForSynchronize, SynchronizeBlocked, SameLock, AllBlocked);

  /// <summary>Gefundenes Muster: Art und die beteiligten Threads (Indizes in die Stapelliste).</summary>
  TAtlasDebugDeadlock = record
    Kind: TAtlasDebugDeadlockKind;
    Threads: TArray<Integer>;
    /// <summary>Routine des eigenen Rahmens, an dem die Threads warten (SameLock); sonst ''.</summary>
    Place: string;
  end;

  TAtlasDebugDeadlocks = TArray<TAtlasDebugDeadlock>;

  /// <summary>Wartepunkte und Muster eines Halts.</summary>
  TAtlasDebugWaitReport = record
    Stacks: TAtlasDebugThreadStacks;
    Waits: TArray<TAtlasDebugWait>;
    Main: Integer;
    Patterns: TAtlasDebugDeadlocks;
  end;

  TAtlasDebugStackFilter = record
    OwnCodeOnly: Boolean;
    WaitingOnly: Boolean;
  end;

  TAtlasDebugStackNode = record
    /// <summary>Rahmen des ersten Threads, der durch den Knoten läuft.</summary>
    Frame: TAtlasDebugFrame;
    /// <summary>Indizes in die Stapelliste.</summary>
    Threads: TArray<Integer>;
    /// <summary>Index des Elternknotens (näher am Thread-Start); -1 bei einer Wurzel.</summary>
    Parent: Integer;
    Children: TArray<Integer>;
    /// <summary>So viele der Threads warten.</summary>
    Waiting: Integer;
    /// <summary>Läuft der aktuelle Thread durch den Knoten?</summary>
    Current: Boolean;
    /// <summary>Alle Threads des Knotens warten.</summary>
    function AllWaiting: Boolean;
  end;

  TAtlasDebugStackTree = record
    Nodes: TArray<TAtlasDebugStackNode>;
    Roots: TArray<Integer>;
    /// <summary>Wartet der Thread AIndex der Stapelliste?</summary>
    Waiting: TArray<Boolean>;
  end;

  /// <summary>Was ein Eintrag der Auswahlliste mit dem gewählten Thread tut.</summary>
  TAtlasThreadAction = (Switch, Flag, Freeze, Thaw);

  /// <summary>Wie ein Befehl seine Threads bekommt: Programm steht nicht, kein Thread, genau einer, Auswahlliste.
  /// </summary>
  TAtlasThreadPick = (NotStopped, Nothing, Direct, Menu);

  /// <summary>Rahmen zum Springen: der oberste eigene, sonst der oberste mit Quelltext; -1 ohne.</summary>
  TAtlasDebugThreadStackJumpFrame = reference to function(const AStack: TAtlasDebugThreadStack): Integer;

  /// <summary>Wartepunkt von AStack (siehe Kopf).</summary>
  TAtlasDebugWaitsFind = reference to function(const AStack: TAtlasDebugThreadStack): TAtlasDebugWait;

  /// <summary>Zeilen der Threads aus AStacks; ACurrent: Index des aktuellen Threads (-1 ohne).</summary>
  TAtlasDebugThreadMarksBuild = reference to function(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
    const AFlagged: TAtlasDebugThreadSet): TAtlasDebugThreadMarks;

  /// <summary>Indizes AThreads, markierte zuerst, sonst in der gegebenen Reihenfolge.</summary>
  TAtlasDebugThreadMarksOrdered = reference to function(const AStacks: TAtlasDebugThreadStacks;
    const AThreads: TArray<Integer>; const AFlagged: TAtlasDebugThreadSet): TArray<Integer>;

  /// <summary>Index der Markierung an ALine (1-basiert) in AFileName; -1 ohne.</summary>
  TAtlasDebugThreadMarksIndexAt = reference to function(const AMarks: TAtlasDebugThreadMarks; const AFileName: string;
    ALine: Integer): Integer;

  TAtlasDebugThreadMarksHasFile = reference to function(const AMarks: TAtlasDebugThreadMarks;
    const AFileName: string): Boolean;

  TAtlasDebugWaitReportAnalyze = reference to function(const AStacks: TAtlasDebugThreadStacks): TAtlasDebugWaitReport;

  /// <summary>Baum aus AStacks; ACurrent: Index des aktuellen Threads (-1 ohne); ARoutines: Warte-Routinen.</summary>
  TAtlasDebugStackTreeBuild = reference to function(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
    const ARoutines: TArray<string>; const AFilter: TAtlasDebugStackFilter): TAtlasDebugStackTree;

  /// <summary>Routinen aus dem Text der Einstellung (durch ; getrennt, Leerraum egal); leer = Vorgabe.</summary>
  TAtlasDebugStackTreeParseRoutines = reference to function(const AText: string): TArray<string>;

  /// <summary>Stapel fertig gelesen: nichts steht aus (APending False) oder mehr als AMax Versuche (ARetries).
  /// </summary>
  TAtlasThreadsInSourceFlowReadDone = reference to function(APending: Boolean; ARetries, AMax: Integer): Boolean;

  /// <summary>Threads der Marke an Zeile ALine (1-basiert) von AFileName; nil ohne Marke oder ohne Editor
  /// (AFileName '').</summary>
  TAtlasThreadsInSourceFlowThreadsAt = reference to function(const AMarks: TAtlasDebugThreadMarks;
    const AFileName: string; ALine: Integer): TArray<Integer>;

  /// <summary>Kein anderer Thread an der Zeile: der aktuelle (ACurrent, -1 ohne).</summary>
  TAtlasThreadsInSourceFlowCurrentOnly = reference to function(ACurrent: Integer): TArray<Integer>;

  TAtlasThreadsInSourceFlowPickOf = reference to function(AHasStacks, AStopped: Boolean;
    ACount: Integer): TAtlasThreadPick;

  /// <summary>„Alle Threads dieser Zeile“ anbieten? Wechseln geht nur zu einem.</summary>
  TAtlasThreadsInSourceFlowOffersAll = reference to function(AAction: TAtlasThreadAction): Boolean;

  /// <summary>Threads, die der Eintrag mit ATag trifft: alle bei cAllTag, sonst der eine.</summary>
  TAtlasThreadsInSourceFlowTargets = reference to function(ATag: Integer;
    const AThreads: TArray<Integer>): TArray<Integer>;

  /// <summary>Gibt es den Thread AThread unter ACount Stapeln?</summary>
  TAtlasThreadsInSourceFlowValidThread = reference to function(AThread, ACount: Integer): Boolean;

  /// <summary>Steht der Hauptthread im Destruktor eines Threads (TThread.Destroy im Stapel)?</summary>
  TAtlasDebugWaitReportMainInThreadDestructor = reference to function(const AReport: TAtlasDebugWaitReport): Boolean;

  /// <summary>Logik der Threads eines Halts für das Hosting.</summary>

  TAtlasDebugThreadsLogic = record
    /// <summary>Rahmen zum Springen: der oberste eigene, sonst der oberste mit Quelltext; -1 ohne.</summary>
    JumpFrame: TAtlasDebugThreadStackJumpFrame;
    /// <summary>Wartepunkt von AStack (siehe Kopf).</summary>
    FindWait: TAtlasDebugWaitsFind;
    /// <summary>Zeilen der Threads aus AStacks; ACurrent: Index des aktuellen Threads (-1 ohne).</summary>
    BuildMarks: TAtlasDebugThreadMarksBuild;
    /// <summary>Indizes AThreads, markierte zuerst, sonst in der gegebenen Reihenfolge.</summary>
    OrderedThreads: TAtlasDebugThreadMarksOrdered;
    /// <summary>Index der Markierung an ALine (1-basiert) in AFileName; -1 ohne.</summary>
    MarkIndexAt: TAtlasDebugThreadMarksIndexAt;
    MarksHaveFile: TAtlasDebugThreadMarksHasFile;
    AnalyzeWaits: TAtlasDebugWaitReportAnalyze;
    /// <summary>Baum aus AStacks; ACurrent: Index des aktuellen Threads (-1 ohne); ARoutines: Warte-Routinen.</summary>
    BuildStackTree: TAtlasDebugStackTreeBuild;
    /// <summary>Routinen aus dem Text der Einstellung (durch ; getrennt, Leerraum egal); leer = Vorgabe.</summary>
    ParseWaitRoutines: TAtlasDebugStackTreeParseRoutines;
    /// <summary>Stapel fertig gelesen: nichts steht aus (APending False) oder mehr als AMax Versuche (ARetries).
    /// </summary>
    ReadDone: TAtlasThreadsInSourceFlowReadDone;
    /// <summary>Threads der Marke an Zeile ALine (1-basiert) von AFileName; nil ohne Marke oder ohne Editor
    /// (AFileName '').</summary>
    ThreadsAt: TAtlasThreadsInSourceFlowThreadsAt;
    /// <summary>Kein anderer Thread an der Zeile: der aktuelle (ACurrent, -1 ohne).</summary>
    CurrentOnly: TAtlasThreadsInSourceFlowCurrentOnly;
    PickOf: TAtlasThreadsInSourceFlowPickOf;
    /// <summary>„Alle Threads dieser Zeile“ anbieten? Wechseln geht nur zu einem.</summary>
    OffersAll: TAtlasThreadsInSourceFlowOffersAll;
    /// <summary>Threads, die der Eintrag mit ATag trifft: alle bei cAllTag, sonst der eine.</summary>
    Targets: TAtlasThreadsInSourceFlowTargets;
    /// <summary>Gibt es den Thread AThread unter ACount Stapeln?</summary>
    ValidThread: TAtlasThreadsInSourceFlowValidThread;
    /// <summary>Steht der Hauptthread im Destruktor eines Threads (TThread.Destroy im Stapel)?</summary>
    MainInThreadDestructor: TAtlasDebugWaitReportMainInThreadDestructor;
  end;

implementation

class function TAtlasDebugThreadStack.Create(AThreadId: Cardinal; const AName: string;
  const AFrames: TAtlasDebugFrames): TAtlasDebugThreadStack;
begin
  Result.ThreadId := AThreadId;
  Result.Name := AName;
  Result.Readable := True;
  Result.Frames := AFrames;
end;

function TAtlasDebugWait.Blocked: Boolean;
begin
  Result := (Kind <> TAtlasDebugWaitKind.None) and (Kind <> TAtlasDebugWaitKind.Idle);
end;

function TAtlasDebugThreadSet.Contains(AId: Cardinal): Boolean;
var
  mId: Cardinal;
begin
  for mId in FIds do
  begin
    if mId = AId then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasDebugThreadSet.Add(AId: Cardinal);
begin
  if not Contains(AId) then
  begin
    FIds := FIds + [AId];
  end;
end;

procedure TAtlasDebugThreadSet.Remove(AId: Cardinal);
var
  mIndex: Integer;
begin
  for mIndex := High(FIds) downto 0 do
  begin
    if FIds[mIndex] = AId then
    begin
      Delete(FIds, mIndex, 1);
    end;
  end;
end;

function TAtlasDebugThreadSet.Toggle(AId: Cardinal): Boolean;
begin
  Result := not Contains(AId);
  if Result then
  begin
    Add(AId);
  end
  else
  begin
    Remove(AId);
  end;
end;

procedure TAtlasDebugThreadSet.Clear;
begin
  FIds := nil;
end;

function TAtlasDebugThreadSet.Count: Integer;
begin
  Result := Length(FIds);
end;

function TAtlasDebugThreadSet.Ids: TArray<Cardinal>;
begin
  Result := Copy(FIds);
end;

function TAtlasDebugStackNode.AllWaiting: Boolean;
begin
  Result := (Threads <> nil) and (Waiting = Length(Threads));
end;

end.
