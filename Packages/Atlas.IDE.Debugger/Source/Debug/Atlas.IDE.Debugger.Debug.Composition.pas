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
  Atlas.IDE.Debugger.Debug.Composition.Visualizers;

procedure UseDebugLogic;
begin
  UseCallStackLogic;
  UseEvaluateLogic;
  UseVariablesLogic;
  UseDialogsLogic;
  UseVisualizersLogic;
end;

procedure ReleaseDebugLogic;
begin
  ReleaseVisualizersLogic;
  ReleaseDialogsLogic;
  ReleaseVariablesLogic;
  ReleaseEvaluateLogic;
  ReleaseCallStackLogic;
end;

end.
