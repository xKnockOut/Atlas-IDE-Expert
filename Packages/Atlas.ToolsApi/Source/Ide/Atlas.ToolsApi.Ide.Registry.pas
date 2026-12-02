unit Atlas.ToolsApi.Ide.Registry;

// Registrierung der IDE: Basisschlüssel der laufenden IDE (IOTAServices.GetBaseRegistryKey), unter dem sie ihre
// Einstellungen ablegt (Editor, Code Insight, Known Packages). Ohne IDE ''.

interface

type
  TAtlasIdeRegistry = class
  public
    /// <summary>Basisschlüssel der IDE unter HKCU, etwa Software\Embarcadero\BDS\37.0; '' ohne IDE.</summary>
    class function BaseKey: string; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI;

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
