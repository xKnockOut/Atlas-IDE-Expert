/// <summary>Registrierungsschlüssel der laufenden IDE (IOTAServices.GetBaseRegistryKey), etwa
/// Software\Embarcadero\BDS\37.0: Projektkontext, Umgebungsvariablen und Einstellungen der IDE lesen
/// darunter.</summary>
unit Atlas.ToolsApi.Environment.Registry;

interface

type
  TAtlasIdeRegistry = class
  public
    /// <summary>Registrierungsschlüssel der IDE; '' ohne IDE.</summary>
    class function BaseKey: string; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI;

{ TAtlasIdeRegistry }

class function TAtlasIdeRegistry.BaseKey: string;
var
  mServices: IOTAServices;
begin
  Result := '';
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Result := mServices.GetBaseRegistryKey;
  end;
end;

end.
