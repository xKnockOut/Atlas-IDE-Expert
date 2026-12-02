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
  Atlas.IDE.Debugger.Debug.Composition.CallStack,
  Atlas.IDE.Debugger.Debug.Composition.Console,
  Atlas.IDE.Debugger.Debug.Composition.Launch,
  Atlas.IDE.Debugger.Debug.Composition.Reattach,
  Atlas.IDE.Debugger.Debug.Composition.Memory,
  Atlas.IDE.Debugger.Debug.Composition.Restart,
  Atlas.IDE.Debugger.Debug.Composition.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Composition.StepInto,
  Atlas.IDE.Debugger.Debug.Composition.Profiler,
  Atlas.IDE.Debugger.Debug.Composition.StepFilter,
  Atlas.IDE.Debugger.Debug.Composition.Leaks;

procedure UseDebugLogic;
begin
  UseCallStackLogic;
  UseConsoleLogic;
  UseLaunchLogic;
  UseReattachLogic;
  UseMemoryLogic;
  UseRestartLogic;
  UseRuntimeReportLogic;
  UseStepIntoLogic;
  UseProfilerLogic;
  UseStepFilterLogic;
  UseLeaksLogic;
end;

procedure ReleaseDebugLogic;
begin
  ReleaseLeaksLogic;
  ReleaseStepFilterLogic;
  ReleaseProfilerLogic;
  ReleaseStepIntoLogic;
  ReleaseRuntimeReportLogic;
  ReleaseRestartLogic;
  ReleaseMemoryLogic;
  ReleaseReattachLogic;
  ReleaseLaunchLogic;
  ReleaseConsoleLogic;
  ReleaseCallStackLogic;
end;

end.
