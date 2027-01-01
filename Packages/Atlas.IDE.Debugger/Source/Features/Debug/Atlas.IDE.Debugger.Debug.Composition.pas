/// <summary>Erzeugt die Logik aller Bereiche, die das Hosting des Debuggers braucht.</summary>
/// <remarks>
/// Logik des Debuggers (#3093): Die Providers der Bereiche erzeugen die Units
/// Atlas.IDE.Debugger.Debug.Composition.&lt;Gruppe&gt;; diese fasst sie zusammen und ergänzt den Aufrufstapel. Die
/// Shell
/// gibt das Ergebnis an TAtlasDebugObjects (Atlas.IDE.Debugger.Debug.Composition.Objects) weiter.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

/// <summary>Neue Logik aller Bereiche; jedes Feld ist besetzt.</summary>
function NewDebugLogic: TAtlasDebugLogicSet;

implementation

uses
  Atlas.IDE.Debugger.Debug.Composition.Values,
  Atlas.IDE.Debugger.Debug.Providers.CallStack,
  Atlas.IDE.Debugger.Debug.Composition.Stops,
  Atlas.IDE.Debugger.Debug.Composition.Breakpoints,
  Atlas.IDE.Debugger.Debug.Composition.Run;

function NewDebugLogic: TAtlasDebugLogicSet;
begin
  Result.CallStack := TAtlasDebugCallStackLogic.Create;
  Result.Values := NewValueLogic;
  Result.Stops := NewStopLogic;
  Result.Breakpoints := NewBreakpointLogic;
  Result.Run := NewRunLogic;
end;

end.
