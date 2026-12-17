/// <summary>Stellt den Code-Insight-Manager der IDE für Pascal in der Registry um und merkt sich das.</summary>
/// <remarks>
/// Code-Insight-Manager der IDE für Pascal in der Registry: Wert Insight Manager unter
/// &lt;Basisschlüssel&gt;\Editor\Source Options\Borland.EditOptions.Pascal. Der Merker IdeInsightManagerSwitched
/// &lt;Version&gt; unter HKCU\Software\Atlas\IdePlugin hält fest, dass Atlas umgestellt hat. Was umgestellt wird,
/// entscheidet TAtlasInsightManagerChoice. Die IDE liest den Wert beim Start, eine Änderung wirkt ab dem nächsten
/// Start. Gelesen und geschrieben wird über TAtlasInsightManagerStore; hier stehen nur die Schlüssel der laufenden IDE.
/// </remarks>
unit Atlas.IDE.Base.Platform.InsightManagerSwitch;

interface

type
  TAtlasIdeInsightManagerSwitch = class
  public
    /// <summary>Gewählten Manager und Merker lesen; False ohne IDE, ohne Wert oder ohne Zugriff.</summary>
    class function Read(out AManager: string; out ASwitchedByAtlas: Boolean): Boolean; static;
    /// <summary>Manager (nur bei Änderung) und Merker schreiben; True, wenn der Manager geschrieben wurde. Ohne
    /// Optionsschlüssel der IDE oder ohne Schreibrecht bleibt auch der Merker unverändert.</summary>
    class function Write(const AManager: string; ASwitchedByAtlas: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.ToolsApi.Environment.Registry,
  Atlas.IDE.Base.Platform.InsightManagerStore;

const
  cOptionsKey = '\Editor\Source Options\Borland.EditOptions.Pascal';
  cMarker = 'IdeInsightManagerSwitched ';

/// <summary>Merker je Version: Eine zweite installierte IDE soll nicht zurückstellen, was Atlas in dieser
/// umgestellt hat.</summary>
function MarkerName(const ABaseKey: string): string;
begin
  Result := cMarker + ExtractFileName(ExcludeTrailingPathDelimiter(ABaseKey));
end;

{ TAtlasIdeInsightManagerSwitch }

class function TAtlasIdeInsightManagerSwitch.Read(out AManager: string; out ASwitchedByAtlas: Boolean): Boolean;
var
  mBaseKey: string;
begin
  AManager := '';
  ASwitchedByAtlas := False;
  mBaseKey := TAtlasIdeRegistry.BaseKey;
  Result := (mBaseKey <> '') and TAtlasInsightManagerStore.Read(mBaseKey + cOptionsKey, cAtlasRegistryKey,
    MarkerName(mBaseKey), AManager, ASwitchedByAtlas);
end;

class function TAtlasIdeInsightManagerSwitch.Write(const AManager: string; ASwitchedByAtlas: Boolean): Boolean;
var
  mBaseKey: string;
begin
  mBaseKey := TAtlasIdeRegistry.BaseKey;
  Result := (mBaseKey <> '') and TAtlasInsightManagerStore.Write(mBaseKey + cOptionsKey, cAtlasRegistryKey,
    MarkerName(mBaseKey), AManager, ASwitchedByAtlas);
end;

end.
