/// <summary>Fenster „Atlas Components“ in der IDE: setzt seine Dienste aus Serverbefehl, Projekt, Einstellungsdateien,
/// Explorer und Meldungen zusammen.</summary>
/// <remarks>
/// Fenster „Atlas Components“ (#3618) in der IDE: setzt die Dienste des Fensters
/// (Atlas.IDE.Build.Components.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), das aktive Projekt mit
/// Konfiguration und Plattform, das Format der Stückliste (build.sbomFormat), die Einstellungsdateien (atlas.json des
/// Projekts, globale Datei) und die CSV-Datei (Atlas.IDE.Build.Components.Providers.Files), ihr Trennzeichen
/// (build.componentsCsvSeparator, #3886), den Explorer und die Meldungsansicht.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Components;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellComponents = class
  public
    /// <summary>Dienste an den Teil anmelden; AScope bindet die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen und das Fenster freigeben; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Atlas: Komponenten (Stückliste) …“.</summary>
    class procedure Show; static;
    /// <summary>Farben nach einem Themenwechsel neu setzen.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Winapi.ShellAPI,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Target,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Build.Target,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Hosting.Service,
  Atlas.IDE.Build.Components.Providers.Files,
  Atlas.IDE.Build.Components.Providers.View,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.Text.AppData;

var
  GScope: IAtlasModuleScope;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasComponentsService;
  /// <summary>Hat das Fenster in dieser Sitzung schon einmal neben der Projektverwaltung angedockt?</summary>
  GPlaced: Boolean;

/// <summary>Nebenläufig zu einem Hintergrundbefehl; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Konfiguration oder Plattform des aktiven Projekts; '' = Vorgabe des Servers.</summary>
function TargetPart(APlatform: Boolean): string;
var
  mTarget: TAtlasBuildTarget;
begin
  Result := '';
  if TAtlasIdeBuildTarget.Read(mTarget) then
  begin
    Result := mTarget.Config;
    if APlatform then
    begin
      Result := mTarget.Platform;
    end;
  end;
end;

procedure OpenFolder(AFolder: string);
begin
  ShellExecute(0, 'open', PChar(AFolder), nil, nil, SW_SHOWNORMAL);
end;

{ TAtlasBuildShellComponents }

class procedure TAtlasBuildShellComponents.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasComponentsServices;
begin
  GScope := AScope;
  mServices := Default(TAtlasComponentsServices);
  mServices.Logic := TAtlasComponentsReader.Create;
  mServices.Run := RunCommand;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.Configuration :=
    function: string
    begin
      Result := TargetPart(False);
    end;
  mServices.Platform :=
    function: string
    begin
      Result := TargetPart(True);
    end;
  mServices.Format :=
    function: string
    begin
      Result := TAtlasBuildPipelineSettings.NormalizedSbomFormat(TAtlasIdeSettings.Current.ReleaseSbomFormat);
    end;
  mServices.Files := TAtlasComponentsFiles.Create(TAppData.Roaming);
  mServices.CsvSeparator :=
    function: string
    begin
      Result := TAtlasBuildShellSettings.Current.BuildComponentsCsvSeparator;
    end;
  mServices.OpenFolder := OpenFolder;
  mServices.Message := HostMessage;
  GService := TAtlasComponentsService.Create(mServices, GPlaced);
end;

class procedure TAtlasBuildShellComponents.Stop;
begin
  if GService <> nil then
  begin
    GPlaced := GService.Placed;
    GService.Close;
    GService := nil;
  end;
  GScope := nil;
end;

class function TAtlasBuildShellComponents.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellComponents.Show;
begin
  TAtlasDialogs.Execute(GService);
end;

class procedure TAtlasBuildShellComponents.ThemeChanged;
begin
  if GService <> nil then
  begin
    GService.ThemeChanged;
  end;
end;

end.
