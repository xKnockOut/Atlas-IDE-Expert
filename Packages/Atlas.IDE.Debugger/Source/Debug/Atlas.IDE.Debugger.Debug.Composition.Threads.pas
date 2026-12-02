unit Atlas.IDE.Debugger.Debug.Composition.Threads;

// Logik des Bereichs Threads für das Hosting (#3093): füllt TAtlasDebugThreadsLogic aus Root und legt sie in
// TAtlasDebugThreadsSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).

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
  Atlas.IDE.Debugger.Debug.Deadlocks,
  Atlas.IDE.Debugger.Debug.ParallelStacks,
  Atlas.IDE.Debugger.Debug.ThreadMarks,
  Atlas.IDE.Debugger.Debug.Threads,
  Atlas.IDE.Debugger.Debug.ThreadsInSourceFlow;

function ThreadsLogic: TAtlasDebugThreadsLogic;
begin
  Result.JumpFrame :=
    function(const AStack: TAtlasDebugThreadStack): Integer
    begin
      Result := AStack.JumpFrame;
    end;
  Result.FindWait :=
    function(const AStack: TAtlasDebugThreadStack): TAtlasDebugWait
    begin
      Result := TAtlasDebugWaits.Find(AStack);
    end;
  Result.BuildMarks :=
    function(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
      const AFlagged: TAtlasDebugThreadSet): TAtlasDebugThreadMarks
    begin
      Result := TAtlasDebugThreadMarks.Build(AStacks, ACurrent, AFlagged);
    end;
  Result.OrderedThreads :=
    function(const AStacks: TAtlasDebugThreadStacks; const AThreads: TArray<Integer>;
      const AFlagged: TAtlasDebugThreadSet): TArray<Integer>
    begin
      Result := TAtlasDebugThreadMarks.Ordered(AStacks, AThreads, AFlagged);
    end;
  Result.MarkIndexAt :=
    function(const AMarks: TAtlasDebugThreadMarks; const AFileName: string; ALine: Integer): Integer
    begin
      Result := AMarks.IndexAt(AFileName, ALine);
    end;
  Result.MarksHaveFile :=
    function(const AMarks: TAtlasDebugThreadMarks; const AFileName: string): Boolean
    begin
      Result := AMarks.HasFile(AFileName);
    end;
  Result.AnalyzeWaits :=
    function(const AStacks: TAtlasDebugThreadStacks): TAtlasDebugWaitReport
    begin
      Result := TAtlasDebugWaitReport.Analyze(AStacks);
    end;
  Result.BuildStackTree :=
    function(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer; const ARoutines: TArray<string>;
      const AFilter: TAtlasDebugStackFilter): TAtlasDebugStackTree
    begin
      Result := TAtlasDebugStackTree.Build(AStacks, ACurrent, ARoutines, AFilter);
    end;
  Result.ParseWaitRoutines :=
    function(const AText: string): TArray<string>
    begin
      Result := TAtlasDebugStackTree.ParseRoutines(AText);
    end;
  Result.ReadDone :=
    function(APending: Boolean; ARetries, AMax: Integer): Boolean
    begin
      Result := TAtlasThreadsInSourceFlow.ReadDone(APending, ARetries, AMax);
    end;
  Result.ThreadsAt :=
    function(const AMarks: TAtlasDebugThreadMarks; const AFileName: string; ALine: Integer): TArray<Integer>
    begin
      Result := TAtlasThreadsInSourceFlow.ThreadsAt(AMarks, AFileName, ALine);
    end;
  Result.CurrentOnly :=
    function(ACurrent: Integer): TArray<Integer>
    begin
      Result := TAtlasThreadsInSourceFlow.CurrentOnly(ACurrent);
    end;
  Result.PickOf :=
    function(AHasStacks, AStopped: Boolean; ACount: Integer): TAtlasThreadPick
    begin
      Result := TAtlasThreadsInSourceFlow.PickOf(AHasStacks, AStopped, ACount);
    end;
  Result.OffersAll :=
    function(AAction: TAtlasThreadAction): Boolean
    begin
      Result := TAtlasThreadsInSourceFlow.OffersAll(AAction);
    end;
  Result.Targets :=
    function(ATag: Integer; const AThreads: TArray<Integer>): TArray<Integer>
    begin
      Result := TAtlasThreadsInSourceFlow.Targets(ATag, AThreads);
    end;
  Result.ValidThread :=
    function(AThread, ACount: Integer): Boolean
    begin
      Result := TAtlasThreadsInSourceFlow.ValidThread(AThread, ACount);
    end;
  Result.MainInThreadDestructor :=
    function(const AReport: TAtlasDebugWaitReport): Boolean
    begin
      Result := AReport.MainInThreadDestructor;
    end;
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
