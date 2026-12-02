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
  Atlas.IDE.Debugger.Debug.Composition.HoverTree;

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
end;

procedure ReleaseDebugLogic;
begin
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
