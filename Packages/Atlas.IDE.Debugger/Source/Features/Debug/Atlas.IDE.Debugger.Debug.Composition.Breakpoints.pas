/// <summary>Erzeugt die Logik für alle Haltepunkt-Bereiche.</summary>
/// <remarks>
/// Logik für Haltepunkte (Prüfung, Regeln, Etiketten, Methoden, Logpunkte, „Ausführen bis“, nächste
/// Anweisung, Daten-, Objekt- und Ereignishaltepunkte, Anker, Sätze) (#3093): erzeugt die Providers
/// jedes Bereichs und gibt sie als TAtlasDebugBreakpointLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic)
/// heraus.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Breakpoints;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic;

/// <summary>Neue Logik; jedes Feld ist besetzt.</summary>
function NewBreakpointLogic: TAtlasDebugBreakpointLogic;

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

function NewBreakpointLogic: TAtlasDebugBreakpointLogic;
begin
  Result.BreakpointCheck := TAtlasBreakpointCheckLogic.Create;
  Result.BreakpointRules := TAtlasBreakpointRulesLogic.Create;
  Result.BreakpointTags := TAtlasBreakpointTagsLogic.Create;
  Result.MethodBreakpoints := TAtlasMethodBreakpointsLogic.Create;
  Result.Logpoint := TAtlasLogpointLogic.Create;
  Result.RunTo := TAtlasRunToLogic.Create;
  Result.NextStatement := TAtlasNextStatementLogic.Create;
  Result.DataBreak := TAtlasDataBreakLogic.Create;
  Result.DataBreakpoint := TAtlasDataBreakpointLogic.Create;
  Result.InstanceBreakpoint := TAtlasInstanceBreakpointLogic.Create;
  Result.EventBreak := TAtlasEventBreakLogic.Create;
  Result.BreakpointAnchors := TAtlasBreakpointAnchorsLogic.Create;
  Result.BreakpointSets := TAtlasBreakpointSetsLogic.Create;
end;

end.
