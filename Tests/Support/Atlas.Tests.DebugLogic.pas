unit Atlas.Tests.DebugLogic;

// Setzt im Testprojekt die Logik, über die das Hosting des Debuggers Root erreicht (#3093); im Plugin tut das die
// Shell beim Anmelden des Moduls.

interface

implementation

uses
  Atlas.IDE.Debugger.Debug.Composition;

initialization
  UseDebugLogic;

finalization
  ReleaseDebugLogic;

end.
