unit Atlas.IDE.Debugger.Debug.Composition.CallStack;

// Logik des Aufrufstapels für das Hosting (#3093): füllt TAtlasDebugCallStackLogic mit
// TAtlasDebugCallStack (Root) und legt sie in TAtlasDebugLogic ab.

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

/// <summary>Logik des Aufrufstapels aus Root.</summary>
function CallStackLogic: TAtlasDebugCallStackLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseCallStackLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseCallStackLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.CallStack;

function CallStackLogic: TAtlasDebugCallStackLogic;
begin
  Result.RoutineOf :=
    function(const AHeader: string): string
    begin
      Result := TAtlasDebugCallStack.RoutineOf(AHeader);
    end;
  Result.FirstWithSource :=
    function(const AFrames: TAtlasDebugFrames): Integer
    begin
      Result := TAtlasDebugCallStack.FirstWithSource(AFrames);
    end;
end;

procedure UseCallStackLogic;
begin
  TAtlasDebugCallStackSlot.Use(CallStackLogic);
end;

procedure ReleaseCallStackLogic;
begin
  TAtlasDebugCallStackSlot.Release;
end;

end.
