/// <summary>Dienste von Base für die Optionsseiten und Einstellungsbefehle (#3093).</summary>
/// <remarks>
/// Registry der Module, Schnellschalter, globale Einstellungsdatei, Projektdatei .atlas und Anker für Popups setzt
/// diese Unit in TAtlasSettingsHost (Atlas.IDE.Base.Settings.Hosting.Services) ein.
/// Atlas.IDE.Base.Shell.Composition.IdeAdapters ruft ProvideSettingsServices ab der Unit-Initialisierung und
/// RevokeSettingsServices beim Abbau.</remarks>
unit Atlas.IDE.Base.Shell.Composition.SettingsServices;

interface

/// <summary>Die Dienste für das Feature Settings einsetzen; mehrfacher Aufruf schadet nicht.</summary>
procedure ProvideSettingsServices;
/// <summary>Die Dienste zurücknehmen: Danach liefern die Abfragen leere Werte.</summary>
procedure RevokeSettingsServices;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.Plugin.Files.GlobalSettings,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Base.Settings.Contract.SectionPage,
  Atlas.IDE.Base.Settings.Adapters.SectionHost,
  Atlas.IDE.Base.Settings.Hosting.Services;

/// <summary>Registry, Beiträge und Schnellschalter.</summary>
procedure AddModuleServices(var AServices: TAtlasSettingsServices);
begin
  AServices.Registry := AtlasModuleRegistry;
  AServices.Subscribe := TAtlasRegistryWatch.Subscribe;
  AServices.Active :=
    function(const AIID: TGUID): TArray<IInterface>
    begin
      Result := TAtlasModuleContributions.Active(AtlasModuleRegistry, AIID);
    end;
  AServices.NewSectionHost :=
    function(const APage: IAtlasSettingsSectionPage): IAtlasSettingsSectionHost
    begin
      Result := TAtlasSettingsSectionHost.Create(APage);
    end;
  AServices.QuickToggles :=
    function: TArray<TAtlasQuickToggle>
    begin
      Result := PluginSettings.QuickToggles;
    end;
  AServices.Session :=
    function: TAtlasToggleSession
    begin
      Result := PluginSettings.Session;
    end;
  AServices.SetSession :=
    procedure(ASession: TAtlasToggleSession)
    begin
      PluginSettings.SetSession(ASession);
    end;
  AServices.ModuleOn :=
    function(const AModule: string): Boolean
    begin
      Result := PluginSettings.ModuleOn(AModule);
    end;
  AServices.ActiveExperimental :=
    function: TArray<string>
    begin
      Result := PluginSettings.ActiveExperimental;
    end;
end;

/// <summary>Globale Einstellungsdatei, Projektdatei .atlas und Anker für Popups.</summary>
procedure AddFileServices(var AServices: TAtlasSettingsServices);
begin
  AServices.GlobalText :=
    function: string
    begin
      Result := TAtlasGlobalSettingsFile.Text;
    end;
  AServices.SaveGlobalText :=
    function(const AText: string): Boolean
    begin
      Result := TAtlasGlobalSettingsFile.SaveText(AText);
    end;
  AServices.ReadTeamFile :=
    function(const AProject: string): TAtlasTeamSettings
    begin
      Result := TAtlasIdeTeamFile.Read(AProject);
    end;
  AServices.LocateTeamFile :=
    function(const AProject: string): string
    begin
      Result := TAtlasIdeTeamFile.LocateFor(AProject);
    end;
  AServices.OpenTeamFile :=
    procedure
    begin
      TAtlasIdeTeamFile.OpenInEditor;
    end;
  AServices.PopupAnchor :=
    function(const AOnAnchor: TFunc<TPoint>): TPoint
    begin
      Result := TAtlasIdeHost.PopupAnchor(AOnAnchor);
    end;
end;

procedure ProvideSettingsServices;
var
  mServices: TAtlasSettingsServices;
begin
  mServices := Default(TAtlasSettingsServices);
  AddModuleServices(mServices);
  AddFileServices(mServices);
  TAtlasSettingsHost.Use(mServices);
end;

procedure RevokeSettingsServices;
begin
  TAtlasSettingsHost.Use(Default(TAtlasSettingsServices));
end;

end.
