/// <summary>Logik der Threads für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs Threads für das Hosting (#3093): füllt TAtlasDebugThreadsLogic aus Root und legt sie in
/// TAtlasDebugThreadsSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Threads;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Threads;

/// <summary>Logik aus Root.</summary>
function ThreadsLogic: TAtlasDebugThreadsLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseThreadsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseThreadsLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.Deadlocks,
  Atlas.IDE.Debugger.Debug.Internals.ParallelStacks,
  Atlas.IDE.Debugger.Debug.Internals.ThreadMarks,
  Atlas.IDE.Debugger.Debug.Internals.Threads,
  Atlas.IDE.Debugger.Debug.Internals.ThreadsInSourceFlow;

procedure FillThreadsLogicPart1(var ALogic: TAtlasDebugThreadsLogic);
begin
  ALogic.JumpFrame :=
    function(const AStack: TAtlasDebugThreadStack): Integer
    begin
      Result := AStack.JumpFrame;
    end;
  ALogic.FindWait :=
    function(const AStack: TAtlasDebugThreadStack): TAtlasDebugWait
    begin
      Result := TAtlasDebugWaits.Find(AStack);
    end;
  ALogic.BuildMarks :=
    function(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
      const AFlagged: TAtlasDebugThreadSet): TAtlasDebugThreadMarks
    begin
      Result := TAtlasDebugThreadMarks.Build(AStacks, ACurrent, AFlagged);
    end;
  ALogic.OrderedThreads :=
    function(const AStacks: TAtlasDebugThreadStacks; const AThreads: TArray<Integer>;
      const AFlagged: TAtlasDebugThreadSet): TArray<Integer>
    begin
      Result := TAtlasDebugThreadMarks.Ordered(AStacks, AThreads, AFlagged);
    end;
  ALogic.MarkIndexAt :=
    function(const AMarks: TAtlasDebugThreadMarks; const AFileName: string; ALine: Integer): Integer
    begin
      Result := AMarks.IndexAt(AFileName, ALine);
    end;
  ALogic.MarksHaveFile :=
    function(const AMarks: TAtlasDebugThreadMarks; const AFileName: string): Boolean
    begin
      Result := AMarks.HasFile(AFileName);
    end;
  ALogic.AnalyzeWaits :=
    function(const AStacks: TAtlasDebugThreadStacks): TAtlasDebugWaitReport
    begin
      Result := TAtlasDebugWaitReport.Analyze(AStacks);
    end;
  ALogic.BuildStackTree :=
    function(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer; const ARoutines: TArray<string>;
      const AFilter: TAtlasDebugStackFilter): TAtlasDebugStackTree
    begin
      Result := TAtlasDebugStackTree.Build(AStacks, ACurrent, ARoutines, AFilter);
    end;
end;

procedure FillThreadsLogicPart2(var ALogic: TAtlasDebugThreadsLogic);
begin
  ALogic.ParseWaitRoutines :=
    function(const AText: string): TArray<string>
    begin
      Result := TAtlasDebugStackTree.ParseRoutines(AText);
    end;
  ALogic.ReadDone :=
    function(APending: Boolean; ARetries, AMax: Integer): Boolean
    begin
      Result := TAtlasThreadsInSourceFlow.ReadDone(APending, ARetries, AMax);
    end;
  ALogic.ThreadsAt :=
    function(const AMarks: TAtlasDebugThreadMarks; const AFileName: string; ALine: Integer): TArray<Integer>
    begin
      Result := TAtlasThreadsInSourceFlow.ThreadsAt(AMarks, AFileName, ALine);
    end;
  ALogic.CurrentOnly :=
    function(ACurrent: Integer): TArray<Integer>
    begin
      Result := TAtlasThreadsInSourceFlow.CurrentOnly(ACurrent);
    end;
  ALogic.PickOf :=
    function(AHasStacks, AStopped: Boolean; ACount: Integer): TAtlasThreadPick
    begin
      Result := TAtlasThreadsInSourceFlow.PickOf(AHasStacks, AStopped, ACount);
    end;
  ALogic.OffersAll :=
    function(AAction: TAtlasThreadAction): Boolean
    begin
      Result := TAtlasThreadsInSourceFlow.OffersAll(AAction);
    end;
  ALogic.Targets :=
    function(ATag: Integer; const AThreads: TArray<Integer>): TArray<Integer>
    begin
      Result := TAtlasThreadsInSourceFlow.Targets(ATag, AThreads);
    end;
  ALogic.ValidThread :=
    function(AThread, ACount: Integer): Boolean
    begin
      Result := TAtlasThreadsInSourceFlow.ValidThread(AThread, ACount);
    end;
  ALogic.MainInThreadDestructor :=
    function(const AReport: TAtlasDebugWaitReport): Boolean
    begin
      Result := AReport.MainInThreadDestructor;
    end;
end;

function ThreadsLogic: TAtlasDebugThreadsLogic;
begin
  Result := Default(TAtlasDebugThreadsLogic);
  FillThreadsLogicPart1(Result);
  FillThreadsLogicPart2(Result);
end;

procedure UseThreadsLogic;
begin
  TAtlasDebugThreadsSlot.Use(ThreadsLogic);
end;

procedure ReleaseThreadsLogic;
begin
  TAtlasDebugThreadsSlot.Release;
end;

end.
