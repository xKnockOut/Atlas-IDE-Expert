/// <summary>Füllt alle Plätze der Logik, über die das Hosting des Debuggers die Providers erreicht.</summary>
/// <remarks>
/// Füllt alle Plätze der Logik (#3093, Atlas.IDE.Debugger.Debug.Hosting.Logic). Die Providers der Bereiche erzeugen die
/// Units Atlas.IDE.Debugger.Debug.Composition.&lt;Gruppe&gt;; diese ruft sie auf und setzt selbst nur den Aufrufstapel.
/// Die Shell ruft UseDebugLogic beim Anmelden und ReleaseDebugLogic beim Abmelden.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition;

interface

/// <summary>Logik aller Bereiche setzen.</summary>
procedure UseDebugLogic;
/// <summary>Logik aller Bereiche zurücknehmen (rückwärts).</summary>
procedure ReleaseDebugLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Composition.Values,
  Atlas.IDE.Debugger.Debug.Providers.CallStack,
  Atlas.IDE.Debugger.Debug.Composition.Stops,
  Atlas.IDE.Debugger.Debug.Composition.Breakpoints,
  Atlas.IDE.Debugger.Debug.Composition.Run;

procedure UseDebugLogic;
begin
  TAtlasDebugCallStackSlot.Use(TAtlasDebugCallStackLogic.Create);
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
  TAtlasDebugCallStackSlot.Release;
end;

end.
