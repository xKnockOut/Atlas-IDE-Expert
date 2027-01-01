/// <summary>Projekt, für das sich der Debugger etwas merkt.</summary>
/// <remarks>Beim Debuggen das gestartete Projekt, sonst das aktive der IDE. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.CurrentProject;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session;

type
  /// <summary>Aktuelles Projekt aus Sicht des Debuggers.</summary>
  TAtlasIdeDebugCurrentProject = class
  private
    FSession: TAtlasIdeDebugSession;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ASession: TAtlasIdeDebugSession);
    /// <summary>Projektdatei: beim Debuggen das gestartete Projekt, sonst das aktive; '' ohne.</summary>
    function FileName: string;
  end;

implementation

uses
  ToolsAPI;

{ TAtlasIdeDebugCurrentProject }

constructor TAtlasIdeDebugCurrentProject.Create(ASession: TAtlasIdeDebugSession);
begin
  inherited Create;
  FSession := ASession;
end;

function TAtlasIdeDebugCurrentProject.FileName: string;
var
  mProject: IOTAProject;
begin
  Result := FSession.Launch.Project;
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
