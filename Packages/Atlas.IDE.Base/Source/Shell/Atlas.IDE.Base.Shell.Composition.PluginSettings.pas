/// <summary>Die Einstellungen des Plugins für die Kompositionswurzel von Base: das eine Objekt dieser IDE mit der
/// Ablage in der Registry.</summary>
/// <remarks>
/// Atlas.IDE.Base.Shell.Composition.IdeAdapters legt das Objekt ab der Unit-Initialisierung an. Freigegeben wird es
/// ganz am Ende der Finalisierung: Der Abbau der Teile und die Hintergrund-Threads lesen bis zuletzt Werte. Außerhalb
/// der Shell von Base gilt TAtlasSettings (Atlas.Plugin.Settings.Access).</remarks>
unit Atlas.IDE.Base.Shell.Composition.PluginSettings;

interface

uses
  Atlas.IDE.Base.Core.Settings;

/// <summary>Die Einstellungen dieser IDE; gültig zwischen CreatePluginSettings und FreePluginSettings.</summary>
function PluginSettings: TAtlasIdeSettings;
/// <summary>Legt die Einstellungen über der Registry an, bevor jemand sie liest; mehrfacher Aufruf schadet
/// nicht.</summary>
procedure CreatePluginSettings;
/// <summary>Gibt die Einstellungen samt den gemerkten Ständen frei, als letzter Schritt der Finalisierung.</summary>
procedure FreePluginSettings;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Adapters.RegistryStore,
  Atlas.IDE.Base.Adapters.SettingsLock;

var
  SettingsInstance: TAtlasIdeSettings;

function PluginSettings: TAtlasIdeSettings;
begin
  Result := SettingsInstance;
end;

procedure CreatePluginSettings;
begin
  if SettingsInstance = nil then
  begin
    SettingsInstance := TAtlasIdeSettings.Create(
      function(AWrite: Boolean): IAtlasSettingsStore
      begin
        Result := TAtlasRegistrySettingsStore.Create(AWrite);
      end,
      procedure(const AWork: TProc)
      begin
        TAtlasSettingsMutex.Run(TAtlasSettingsMutex.cName, TAtlasSettingsMutex.cPatienceMs, AWork);
      end);
  end;
end;

procedure FreePluginSettings;
begin
  // Wer danach noch über TAtlasSettings liest, bekommt die Vorgaben; auch wenn ein Abbauschritt vorher ausfiel.
  TAtlasSettings.Use(Default(TAtlasSettingsSource));
  FreeAndNil(SettingsInstance);
end;

end.
