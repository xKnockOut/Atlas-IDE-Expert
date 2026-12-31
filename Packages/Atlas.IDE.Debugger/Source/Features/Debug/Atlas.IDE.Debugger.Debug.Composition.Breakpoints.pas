/// <summary>Füllt die Plätze der Logik aller Haltepunkt-Bereiche für das Hosting und nimmt sie in umgekehrter
/// Reihenfolge zurück.</summary>
/// <remarks>
/// Füllt die Plätze für Haltepunkte (Prüfung, Regeln, Etiketten, Methoden, Logpunkte, „Ausführen bis“, nächste
/// Anweisung, Daten-, Objekt- und Ereignishaltepunkte, Anker, Sätze) (#3093,
/// Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic): erzeugt
/// die Providers jedes Bereichs, beim Zurücknehmen in umgekehrter Reihenfolge.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Breakpoints;

interface

/// <summary>Logik setzen.</summary>
procedure UseBreakpointsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseBreakpointsLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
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
  TAtlasDebugBreakpointCheckSlot.Use(TAtlasBreakpointCheckLogic.Create);
  TAtlasDebugBreakpointRulesSlot.Use(TAtlasBreakpointRulesLogic.Create);
  TAtlasDebugBreakpointTagsSlot.Use(TAtlasBreakpointTagsLogic.Create);
  TAtlasDebugMethodBreakpointsSlot.Use(TAtlasMethodBreakpointsLogic.Create);
  TAtlasDebugLogpointSlot.Use(TAtlasLogpointLogic.Create);
  TAtlasDebugRunToSlot.Use(TAtlasRunToLogic.Create);
  TAtlasDebugNextStatementSlot.Use(TAtlasNextStatementLogic.Create);
  TAtlasDebugDataBreakSlot.Use(TAtlasDataBreakLogic.Create);
  TAtlasDebugDataBreakpointSlot.Use(TAtlasDataBreakpointLogic.Create);
  TAtlasDebugInstanceBreakpointSlot.Use(TAtlasInstanceBreakpointLogic.Create);
  TAtlasDebugEventBreakSlot.Use(TAtlasEventBreakLogic.Create);
  TAtlasDebugBreakpointAnchorsSlot.Use(TAtlasBreakpointAnchorsLogic.Create);
  TAtlasDebugBreakpointSetsSlot.Use(TAtlasBreakpointSetsLogic.Create);
end;

procedure ReleaseBreakpointsLogic;
begin
  TAtlasDebugBreakpointSetsSlot.Release;
  TAtlasDebugBreakpointAnchorsSlot.Release;
  TAtlasDebugEventBreakSlot.Release;
  TAtlasDebugInstanceBreakpointSlot.Release;
  TAtlasDebugDataBreakpointSlot.Release;
  TAtlasDebugDataBreakSlot.Release;
  TAtlasDebugNextStatementSlot.Release;
  TAtlasDebugRunToSlot.Release;
  TAtlasDebugLogpointSlot.Release;
  TAtlasDebugMethodBreakpointsSlot.Release;
  TAtlasDebugBreakpointTagsSlot.Release;
  TAtlasDebugBreakpointRulesSlot.Release;
  TAtlasDebugBreakpointCheckSlot.Release;
end;

end.
