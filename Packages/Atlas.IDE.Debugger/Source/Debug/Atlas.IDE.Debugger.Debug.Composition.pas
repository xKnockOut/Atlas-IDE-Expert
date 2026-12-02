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
  Atlas.IDE.Debugger.Debug.Composition.AssistantControl,
  Atlas.IDE.Debugger.Debug.Composition.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Composition.CallStack,
  Atlas.IDE.Debugger.Debug.Composition.Elapsed,
  Atlas.IDE.Debugger.Debug.Composition.EventLog,
  Atlas.IDE.Debugger.Debug.Composition.ExceptionBar,
  Atlas.IDE.Debugger.Debug.Composition.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Composition.Exceptions,
  Atlas.IDE.Debugger.Debug.Composition.Modules,
  Atlas.IDE.Debugger.Debug.Composition.NoSource,
  Atlas.IDE.Debugger.Debug.Composition.Note,
  Atlas.IDE.Debugger.Debug.Composition.OpenedFiles,
  Atlas.IDE.Debugger.Debug.Composition.Session,
  Atlas.IDE.Debugger.Debug.Composition.StopProgress,
  Atlas.IDE.Debugger.Debug.Composition.Threads,
  Atlas.IDE.Debugger.Debug.Composition.WhyHere,
  Atlas.IDE.Debugger.Debug.Composition.Evaluate,
  Atlas.IDE.Debugger.Debug.Composition.Variables,
  Atlas.IDE.Debugger.Debug.Composition.Dialogs,
  Atlas.IDE.Debugger.Debug.Composition.Visualizers,
  Atlas.IDE.Debugger.Debug.Composition.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Composition.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Composition.BreakpointTags,
  Atlas.IDE.Debugger.Debug.Composition.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Composition.Logpoint,
  Atlas.IDE.Debugger.Debug.Composition.RunTo,
  Atlas.IDE.Debugger.Debug.Composition.NextStatement,
  Atlas.IDE.Debugger.Debug.Composition.DataBreak,
  Atlas.IDE.Debugger.Debug.Composition.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Composition.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Composition.EventBreak,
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
  UseSessionLogic;
  UseThreadsLogic;
  UseExceptionsLogic;
  UseExceptionRulesLogic;
  UseExceptionBarLogic;
  UseModulesLogic;
  UseAsyncOriginLogic;
  UseNoSourceLogic;
  UseStopProgressLogic;
  UseElapsedLogic;
  UseNoteLogic;
  UseWhyHereLogic;
  UseAssistantControlLogic;
  UseOpenedFilesLogic;
  UseEventLogLogic;
  UseEvaluateLogic;
  UseVariablesLogic;
  UseDialogsLogic;
  UseVisualizersLogic;
  UseBreakpointCheckLogic;
  UseBreakpointRulesLogic;
  UseBreakpointTagsLogic;
  UseMethodBreakpointsLogic;
  UseLogpointLogic;
  UseRunToLogic;
  UseNextStatementLogic;
  UseDataBreakLogic;
  UseDataBreakpointLogic;
  UseInstanceBreakpointLogic;
  UseEventBreakLogic;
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
  ReleaseEventBreakLogic;
  ReleaseInstanceBreakpointLogic;
  ReleaseDataBreakpointLogic;
  ReleaseDataBreakLogic;
  ReleaseNextStatementLogic;
  ReleaseRunToLogic;
  ReleaseLogpointLogic;
  ReleaseMethodBreakpointsLogic;
  ReleaseBreakpointTagsLogic;
  ReleaseBreakpointRulesLogic;
  ReleaseBreakpointCheckLogic;
  ReleaseVisualizersLogic;
  ReleaseDialogsLogic;
  ReleaseVariablesLogic;
  ReleaseEvaluateLogic;
  ReleaseEventLogLogic;
  ReleaseOpenedFilesLogic;
  ReleaseAssistantControlLogic;
  ReleaseWhyHereLogic;
  ReleaseNoteLogic;
  ReleaseElapsedLogic;
  ReleaseStopProgressLogic;
  ReleaseNoSourceLogic;
  ReleaseAsyncOriginLogic;
  ReleaseModulesLogic;
  ReleaseExceptionBarLogic;
  ReleaseExceptionRulesLogic;
  ReleaseExceptionsLogic;
  ReleaseThreadsLogic;
  ReleaseSessionLogic;
  ReleaseCallStackLogic;
end;

end.
