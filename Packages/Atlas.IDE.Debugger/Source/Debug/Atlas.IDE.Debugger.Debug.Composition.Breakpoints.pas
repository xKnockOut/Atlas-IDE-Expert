unit Atlas.IDE.Debugger.Debug.Composition.Breakpoints;

// Füllt die Plätze für Haltepunkte (Prüfung, Regeln, Etiketten, Methoden, Logpunkte, „Ausführen bis“, nächste
// Anweisung, Daten-, Objekt- und Ereignishaltepunkte) (#3093, Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic): ruft
// die Composition jedes Bereichs auf, beim Zurücknehmen in umgekehrter Reihenfolge.

interface

/// <summary>Logik setzen.</summary>
procedure UseBreakpointsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseBreakpointsLogic;

implementation

uses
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
  Atlas.IDE.Debugger.Debug.Composition.EventBreak;

procedure UseBreakpointsLogic;
begin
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
end;

procedure ReleaseBreakpointsLogic;
begin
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
end;

end.
