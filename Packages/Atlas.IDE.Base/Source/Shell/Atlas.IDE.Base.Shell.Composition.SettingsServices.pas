unit Atlas.IDE.Base.Shell.Composition.SettingsServices;

// Dienste von Base für die Optionsseiten und Einstellungsbefehle (#3093): Registry der Module, Schnellschalter,
// globale Einstellungsdatei, Projektdatei .atlas und Anker für Popups setzt diese Unit in TAtlasSettingsHost
// (Atlas.IDE.Base.Settings.Hosting.Services) ein, dazu die Meldungsansicht für Projektdatei und Startoptionen
// (Host-Rolle Platform). Atlas.IDE.Base.Shell.Composition.IdeAdapters ruft
// ProvideSettingsServices ab der Unit-Initialisierung und RevokeSettingsServices beim Abbau.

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
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.TeamFile,
  Atlas.IDE.Base.Platform.StartOptions,
  Atlas.IDE.Foundation.Host,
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
  AServices.QuickToggles :=
    function: TArray<TAtlasQuickToggle>
    begin
      Result := TAtlasIdeSettings.QuickToggles;
    end;
  AServices.Session :=
    function: TAtlasToggleSession
    begin
      Result := TAtlasIdeSettings.Session;
    end;
  AServices.SetSession :=
    procedure(ASession: TAtlasToggleSession)
    begin
      TAtlasIdeSettings.SetSession(ASession);
    end;
  AServices.ModuleOn :=
    function(const AModule: string): Boolean
    begin
      Result := TAtlasIdeSettings.ModuleOn(AModule);
    end;
  AServices.ActiveExperimental :=
    function: TArray<string>
    begin
      Result := TAtlasIdeSettings.ActiveExperimental;
    end;
end;

/// <summary>Globale Einstellungsdatei, Projektdatei .atlas und Anker für Popups.</summary>
procedure AddFileServices(var AServices: TAtlasSettingsServices);
begin
  AServices.GlobalText :=
    function: string
    begin
      Result := TAtlasIdeSettings.GlobalText;
    end;
  AServices.SaveGlobalText :=
    function(const AText: string): Boolean
    begin
      Result := TAtlasIdeSettings.SaveGlobalText(AText);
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
  TAtlasIdeTeamFile.OnMessage := TAtlasIdeHost.Messages();
  TAtlasIdeStartOptions.OnMessage := TAtlasIdeHost.Messages();
end;

procedure RevokeSettingsServices;
begin
  TAtlasIdeStartOptions.OnMessage := nil;
  TAtlasIdeTeamFile.OnMessage := nil;
  TAtlasSettingsHost.Use(Default(TAtlasSettingsServices));
end;

end.
