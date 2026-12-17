/// <summary>Debugger der IDE (IOTADebuggerServices) für Base und Module: eine Stelle, die den Dienst holt, statt einer
/// eigenen Abfrage in jeder Unit. Nur im Hauptthread.</summary>
unit Atlas.ToolsApi.Debugger.Services;

interface

uses
  ToolsAPI;

type
  TAtlasIdeDebugger = class
  public
    /// <summary>Debugger-Dienst der IDE; nil, wenn die IDE keinen anbietet (Start, Beenden).</summary>
    class function Services: IOTADebuggerServices; static;
    /// <summary>Läuft gerade mindestens ein Prozess im Debugger? False ohne Dienst (#3536: Hosting-Klassen
    /// bekommen diese Abfrage von der Shell, statt selbst ToolsAPI einzubinden).</summary>
    class function Running: Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasIdeDebugger }

class function TAtlasIdeDebugger.Services: IOTADebuggerServices;
begin
  if not Supports(BorlandIDEServices, IOTADebuggerServices, Result) then
  begin
    Result := nil;
  end;
end;

class function TAtlasIdeDebugger.Running: Boolean;
var
  mServices: IOTADebuggerServices;
begin
  mServices := Services;
  Result := (mServices <> nil) and (mServices.ProcessCount > 0);
end;

end.
