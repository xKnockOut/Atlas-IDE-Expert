unit Atlas.IDE.Debugger.Debug.Composition;

// Füllt alle Plätze der Logik, über die das Hosting des Debuggers Root erreicht (#3093,
// Atlas.IDE.Debugger.Debug.Hosting.Logic). Jeder Bereich hat seine Unit Atlas.IDE.Debugger.Debug.Composition.<Bereich>;
// diese ruft sie nur auf. Die Shell ruft UseDebugLogic beim Anmelden und ReleaseDebugLogic beim Abmelden.

interface

/// <summary>Logik aller Bereiche setzen.</summary>
procedure UseDebugLogic;
/// <summary>Logik aller Bereiche zurücknehmen (rückwärts).</summary>
procedure ReleaseDebugLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Composition.Values,
  Atlas.IDE.Debugger.Debug.Composition.CallStack,
  Atlas.IDE.Debugger.Debug.Composition.Stops,
  Atlas.IDE.Debugger.Debug.Composition.Breakpoints,
  Atlas.IDE.Debugger.Debug.Composition.Run;

procedure UseDebugLogic;
begin
  UseCallStackLogic;
  UseValuesLogic;
  UseStopsLogic;
  UseBreakpointsLogic;
  UseRunLogic;
end;

procedure ReleaseDebugLogic;
begin
  ReleaseRunLogic;
  ReleaseBreakpointsLogic;
  ReleaseStopsLogic;
  ReleaseValuesLogic;
  ReleaseCallStackLogic;
end;

end.
