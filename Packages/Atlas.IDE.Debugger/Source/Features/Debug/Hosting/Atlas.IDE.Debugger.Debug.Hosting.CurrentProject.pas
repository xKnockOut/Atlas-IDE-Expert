/// <summary>Projekt, für das sich der Debugger etwas merkt.</summary>
/// <remarks>Beim Debuggen das gestartete Projekt, sonst das aktive der IDE. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.CurrentProject;

interface

type
  /// <summary>Aktuelles Projekt aus Sicht des Debuggers.</summary>
  TAtlasIdeDebugCurrentProject = class
  public
    /// <summary>Projektdatei: beim Debuggen das gestartete Projekt, sonst das aktive; '' ohne.</summary>
    class function FileName: string; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Session;

{ TAtlasIdeDebugCurrentProject }

class function TAtlasIdeDebugCurrentProject.FileName: string;
var
  mProject: IOTAProject;
begin
  Result := TAtlasIdeDebugSession.LaunchProject;
  if Result <> '' then
  begin
    Exit;
  end;
  mProject := GetActiveProject;
  if mProject <> nil then
  begin
    Result := mProject.FileName;
  end;
end;

end.
