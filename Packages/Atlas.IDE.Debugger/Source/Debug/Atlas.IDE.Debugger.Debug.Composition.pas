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
  Atlas.IDE.Debugger.Debug.Composition.CallStack;

procedure UseDebugLogic;
begin
  UseCallStackLogic;
end;

procedure ReleaseDebugLogic;
begin
  ReleaseCallStackLogic;
end;

end.
