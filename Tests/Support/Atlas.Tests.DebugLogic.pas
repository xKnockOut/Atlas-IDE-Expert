unit Atlas.Tests.DebugLogic;

// Logik, mit der die Tests die Ansichten des Debuggers anlegen; im Plugin gibt die Shell sie beim Anmelden des Moduls
// an das Hosting.

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

/// <summary>Echte Logik aller Bereiche; gemeinsam für alle Tests, weil sie unveränderlich ist.</summary>
function TestDebugLogic: TAtlasDebugLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Composition;

var
  GLogic: TAtlasDebugLogic;

function TestDebugLogic: TAtlasDebugLogic;
begin
  Result := GLogic;
end;

initialization
  GLogic := TAtlasDebugLogic.Create(NewDebugLogic);

finalization
  FreeAndNil(GLogic);

end.
