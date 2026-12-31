/// <summary>Füllt die Plätze der Logik aller Haltepunkt-Bereiche für das Hosting und nimmt sie in umgekehrter
/// Reihenfolge zurück.</summary>
/// <remarks>
/// Füllt die Plätze für Haltepunkte (Prüfung, Regeln, Etiketten, Methoden, Logpunkte, „Ausführen bis“, nächste
/// Anweisung, Daten-, Objekt- und Ereignishaltepunkte, Anker, Sätze) (#3093,
/// Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic): ruft
/// die Composition jedes Bereichs auf, beim Zurücknehmen in umgekehrter Reihenfolge.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Breakpoints;

interface

/// <summary>Logik setzen.</summary>
procedure UseBreakpointsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseBreakpointsLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Providers.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Providers.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Providers.BreakpointTags,
  Atlas.IDE.Debugger.Debug.Providers.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Providers.Logpoint,
  Atlas.IDE.Debugger.Debug.Providers.RunTo,
  Atlas.IDE.Debugger.Debug.Providers.NextStatement,
  Atlas.IDE.Debugger.Debug.Providers.DataBreak,
  Atlas.IDE.Debugger.Debug.Providers.DataBreakpoint,
  Atlas.IDE.Debugger.Debug.Providers.InstanceBreakpoint,
  Atlas.IDE.Debugger.Debug.Providers.EventBreak,
  Atlas.IDE.Debugger.Debug.Providers.BreakpointAnchors,
  Atlas.IDE.Debugger.Debug.Providers.BreakpointSets;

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
  UseBreakpointAnchorsLogic;
  UseBreakpointSetsLogic;
end;

procedure ReleaseBreakpointsLogic;
begin
  ReleaseBreakpointSetsLogic;
  ReleaseBreakpointAnchorsLogic;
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
