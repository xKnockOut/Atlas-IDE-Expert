/// <summary>Logik der Threads für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Threads;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Threads;

type
  /// <summary>Setzt IAtlasDebugThreadsLogic um.</summary>
  TAtlasDebugThreadsLogic = class(TInterfacedObject, IAtlasDebugThreadsLogic)
  public
    /// <inheritdoc/>
    function JumpFrame(const AStack: TAtlasDebugThreadStack): Integer;
    /// <inheritdoc/>
    function FindWait(const AStack: TAtlasDebugThreadStack): TAtlasDebugWait;
    /// <inheritdoc/>
    function BuildMarks(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
      const AFlagged: TAtlasDebugThreadSet): TAtlasDebugThreadMarks;
    /// <inheritdoc/>
    function OrderedThreads(const AStacks: TAtlasDebugThreadStacks; const AThreads: TArray<Integer>;
      const AFlagged: TAtlasDebugThreadSet): TArray<Integer>;
    /// <inheritdoc/>
    function MarkIndexAt(const AMarks: TAtlasDebugThreadMarks; const AFileName: string; ALine: Integer): Integer;
    /// <inheritdoc/>
    function MarksHaveFile(const AMarks: TAtlasDebugThreadMarks; const AFileName: string): Boolean;
    /// <inheritdoc/>
    function AnalyzeWaits(const AStacks: TAtlasDebugThreadStacks): TAtlasDebugWaitReport;
    /// <inheritdoc/>
    function BuildStackTree(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer; const ARoutines: TArray<string>;
      const AFilter: TAtlasDebugStackFilter): TAtlasDebugStackTree;
    /// <inheritdoc/>
    function ParseWaitRoutines(const AText: string): TArray<string>;
    /// <inheritdoc/>
    function ReadDone(APending: Boolean; ARetries, AMax: Integer): Boolean;
    /// <inheritdoc/>
    function ThreadsAt(const AMarks: TAtlasDebugThreadMarks; const AFileName: string; ALine: Integer): TArray<Integer>;
    /// <inheritdoc/>
    function CurrentOnly(ACurrent: Integer): TArray<Integer>;
    /// <inheritdoc/>
    function PickOf(AHasStacks, AStopped: Boolean; ACount: Integer): TAtlasThreadPick;
    /// <inheritdoc/>
    function OffersAll(AAction: TAtlasThreadAction): Boolean;
    /// <inheritdoc/>
    function Targets(ATag: Integer; const AThreads: TArray<Integer>): TArray<Integer>;
    /// <inheritdoc/>
    function ValidThread(AThread, ACount: Integer): Boolean;
    /// <inheritdoc/>
    function MainInThreadDestructor(const AReport: TAtlasDebugWaitReport): Boolean;
    /// <inheritdoc/>
    function NewFreeze: IAtlasDebugThreadFreeze;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Atlas.IDE.Debugger.Debug.Internals.ThreadFreeze,
{$ENDIF}
  Atlas.IDE.Debugger.Debug.Internals.Deadlocks,
  Atlas.IDE.Debugger.Debug.Internals.ParallelStacks,
  Atlas.IDE.Debugger.Debug.Internals.ThreadMarks,
  Atlas.IDE.Debugger.Debug.Internals.Threads,
  Atlas.IDE.Debugger.Debug.Internals.ThreadsInSourceFlow;

{ TAtlasDebugThreadsLogic }

function TAtlasDebugThreadsLogic.JumpFrame(const AStack: TAtlasDebugThreadStack): Integer;
begin
  Result := AStack.JumpFrame;
end;

function TAtlasDebugThreadsLogic.FindWait(const AStack: TAtlasDebugThreadStack): TAtlasDebugWait;
begin
  Result := TAtlasDebugWaits.Find(AStack);
end;

function TAtlasDebugThreadsLogic.BuildMarks(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
  const AFlagged: TAtlasDebugThreadSet): TAtlasDebugThreadMarks;
begin
  Result := TAtlasDebugThreadMarks.Build(AStacks, ACurrent, AFlagged);
end;

function TAtlasDebugThreadsLogic.OrderedThreads(const AStacks: TAtlasDebugThreadStacks;
  const AThreads: TArray<Integer>; const AFlagged: TAtlasDebugThreadSet): TArray<Integer>;
begin
  Result := TAtlasDebugThreadMarks.Ordered(AStacks, AThreads, AFlagged);
end;

function TAtlasDebugThreadsLogic.MarkIndexAt(const AMarks: TAtlasDebugThreadMarks; const AFileName: string;
  ALine: Integer): Integer;
begin
  Result := AMarks.IndexAt(AFileName, ALine);
end;

function TAtlasDebugThreadsLogic.MarksHaveFile(const AMarks: TAtlasDebugThreadMarks; const AFileName: string): Boolean;
begin
  Result := AMarks.HasFile(AFileName);
end;

function TAtlasDebugThreadsLogic.AnalyzeWaits(const AStacks: TAtlasDebugThreadStacks): TAtlasDebugWaitReport;
begin
  Result := TAtlasDebugWaitReport.Analyze(AStacks);
end;

function TAtlasDebugThreadsLogic.BuildStackTree(const AStacks: TAtlasDebugThreadStacks; ACurrent: Integer;
  const ARoutines: TArray<string>; const AFilter: TAtlasDebugStackFilter): TAtlasDebugStackTree;
begin
  Result := TAtlasDebugStackTree.Build(AStacks, ACurrent, ARoutines, AFilter);
end;

function TAtlasDebugThreadsLogic.ParseWaitRoutines(const AText: string): TArray<string>;
begin
  Result := TAtlasDebugStackTree.ParseRoutines(AText);
end;

function TAtlasDebugThreadsLogic.ReadDone(APending: Boolean; ARetries, AMax: Integer): Boolean;
begin
  Result := TAtlasThreadsInSourceFlow.ReadDone(APending, ARetries, AMax);
end;

function TAtlasDebugThreadsLogic.ThreadsAt(const AMarks: TAtlasDebugThreadMarks; const AFileName: string;
  ALine: Integer): TArray<Integer>;
begin
  Result := TAtlasThreadsInSourceFlow.ThreadsAt(AMarks, AFileName, ALine);
end;

function TAtlasDebugThreadsLogic.CurrentOnly(ACurrent: Integer): TArray<Integer>;
begin
  Result := TAtlasThreadsInSourceFlow.CurrentOnly(ACurrent);
end;

function TAtlasDebugThreadsLogic.PickOf(AHasStacks, AStopped: Boolean; ACount: Integer): TAtlasThreadPick;
begin
  Result := TAtlasThreadsInSourceFlow.PickOf(AHasStacks, AStopped, ACount);
end;

function TAtlasDebugThreadsLogic.OffersAll(AAction: TAtlasThreadAction): Boolean;
begin
  Result := TAtlasThreadsInSourceFlow.OffersAll(AAction);
end;

function TAtlasDebugThreadsLogic.Targets(ATag: Integer; const AThreads: TArray<Integer>): TArray<Integer>;
begin
  Result := TAtlasThreadsInSourceFlow.Targets(ATag, AThreads);
end;

function TAtlasDebugThreadsLogic.ValidThread(AThread, ACount: Integer): Boolean;
begin
  Result := TAtlasThreadsInSourceFlow.ValidThread(AThread, ACount);
end;

function TAtlasDebugThreadsLogic.MainInThreadDestructor(const AReport: TAtlasDebugWaitReport): Boolean;
begin
  Result := AReport.MainInThreadDestructor;
end;

function TAtlasDebugThreadsLogic.NewFreeze: IAtlasDebugThreadFreeze;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasDebugThreadFreeze.Create;
{$ELSE}
  Result := nil;
{$ENDIF}
end;

end.
