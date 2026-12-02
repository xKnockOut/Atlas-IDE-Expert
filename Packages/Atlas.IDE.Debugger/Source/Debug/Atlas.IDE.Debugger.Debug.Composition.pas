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
  Atlas.IDE.Debugger.Debug.Composition.Evaluate,
  Atlas.IDE.Debugger.Debug.Composition.Variables,
  Atlas.IDE.Debugger.Debug.Composition.Dialogs,
  Atlas.IDE.Debugger.Debug.Composition.Visualizers,
  Atlas.IDE.Debugger.Debug.Composition.EditValue,
  Atlas.IDE.Debugger.Debug.Composition.InlineValues,
  Atlas.IDE.Debugger.Debug.Composition.Pins,
  Atlas.IDE.Debugger.Debug.Composition.ValueSeries,
  Atlas.IDE.Debugger.Debug.Composition.ObjectMarks,
  Atlas.IDE.Debugger.Debug.Composition.ObjectCount,
  Atlas.IDE.Debugger.Debug.Composition.DataSetTable,
  Atlas.IDE.Debugger.Debug.Composition.HoverTree,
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
  Atlas.IDE.Debugger.Debug.Composition.Leaks,
  Atlas.IDE.Debugger.Debug.Composition.ReturnValues;

procedure UseDebugLogic;
begin
  UseCallStackLogic;
  UseEvaluateLogic;
  UseVariablesLogic;
  UseDialogsLogic;
  UseVisualizersLogic;
  UseEditValueLogic;
  UseInlineValuesLogic;
  UsePinsLogic;
  UseValueSeriesLogic;
  UseObjectMarksLogic;
  UseObjectCountLogic;
  UseDataSetTableLogic;
  UseHoverTreeLogic;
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
  UseReturnValuesLogic;
end;

procedure ReleaseDebugLogic;
begin
  ReleaseReturnValuesLogic;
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
  ReleaseHoverTreeLogic;
  ReleaseDataSetTableLogic;
  ReleaseObjectCountLogic;
  ReleaseObjectMarksLogic;
  ReleaseValueSeriesLogic;
  ReleasePinsLogic;
  ReleaseInlineValuesLogic;
  ReleaseEditValueLogic;
  ReleaseVisualizersLogic;
  ReleaseDialogsLogic;
  ReleaseVariablesLogic;
  ReleaseEvaluateLogic;
  ReleaseCallStackLogic;
end;

end.
