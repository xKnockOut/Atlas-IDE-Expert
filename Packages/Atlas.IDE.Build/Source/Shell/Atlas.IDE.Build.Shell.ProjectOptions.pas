/// <summary>Projektoptionen in der IDE: setzt die Dienste aus Serverbefehl, Projekten der Gruppe, Meldungen und
/// Schreibvertrag zusammen.</summary>
/// <remarks>
/// Projektoptionen (#525) in der IDE: setzt die Dienste des Fensters „Projektoptionen“
/// (Atlas.IDE.Build.ProjectOptions.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), die Projekte der Projektgruppe aus
/// der Open Tools API, die Meldungsansicht und den Schreibvertrag (#3875) über TAtlasIdeOptionLevels. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ProjectOptions;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellProjectOptions = class
  public
    /// <summary>Dienste an den Teil anmelden; AScope bindet die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Projektoptionen vergleichen …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.ProjectOptions,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Providers.Editing,
  Atlas.IDE.Build.ProjectOptions.Providers.View,
  Atlas.IDE.Build.ProjectOptions.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasDialogCommand;

/// <summary>Nebenläufig zum einen Hintergrundbefehl; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

function GroupProjects: TArray<string>;
begin
  Result := TAtlasIdeFiles.GroupProjectFiles;
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function StoreHasSite: TAtlasOptionHasSite;
begin
  Result :=
    function(const ASite: TAtlasProjectOptionSite): Boolean
    begin
      Result := TAtlasIdeOptionLevels.HasLevel(ASite.Project, ASite.IsBase, ASite.Config, ASite.Platform);
    end;
end;

/// <summary>Eigen gesetzt heißt PropertyExists auf der Ebene, auch bei leerem Wert (Vertrag OwnValue).</summary>
function StoreOwnValue: TAtlasOptionOwnValue;
begin
  Result :=
    function(const ASite: TAtlasProjectOptionSite; const AOption: string; out AValue: string): Boolean
    begin
      Result := TAtlasIdeOptionLevels.OwnValueSet(ASite.Project, ASite.IsBase, ASite.Config, ASite.Platform,
        AOption, AValue);
    end;
end;

function StoreEffective: TAtlasOptionEffective;
begin
  Result :=
    function(const ASite: TAtlasProjectOptionSite; const AOption: string; out AValue: string): Boolean
    begin
      Result := TAtlasIdeOptionLevels.EffectiveValue(ASite.Project, ASite.IsBase, ASite.Config, ASite.Platform,
        AOption, AValue);
    end;
end;

function StoreWrite: TAtlasOptionWrite;
begin
  Result :=
    function(const ASite: TAtlasProjectOptionSite; const AOption, AValue: string): Boolean
    begin
      Result := TAtlasIdeOptionLevels.SetOwnValue(ASite.Project, ASite.IsBase, ASite.Config, ASite.Platform,
        AOption, AValue);
    end;
end;

function StoreRemove: TAtlasOptionRemove;
begin
  Result :=
    function(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean
    begin
      Result := TAtlasIdeOptionLevels.RemoveOwnValue(ASite.Project, ASite.IsBase, ASite.Config, ASite.Platform,
        AOption);
    end;
end;

function StoreSave: TAtlasOptionSave;
begin
  Result :=
    function(const AProject: string): Boolean
    begin
      Result := TAtlasIdeOptionLevels.SaveProject(AProject);
    end;
end;

/// <summary>Schreibvertrag über die Open Tools API (#3875); jede Methodenreferenz in eigener Routine gebaut.
/// </summary>
function BuildStore: TAtlasProjectOptionsStore;
begin
  Result := Default(TAtlasProjectOptionsStore);
  Result.HasSite := StoreHasSite();
  Result.OwnValue := StoreOwnValue();
  Result.Effective := StoreEffective();
  Result.Write := StoreWrite();
  Result.Remove := StoreRemove();
  Result.Save := StoreSave();
end;

{ TAtlasBuildShellProjectOptions }

class procedure TAtlasBuildShellProjectOptions.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasProjectOptionsServices;
begin
  GScope := AScope;
  mServices := Default(TAtlasProjectOptionsServices);
  mServices.Logic := TAtlasProjectOptionsReader.Create;
  mServices.Run := RunCommand;
  mServices.Projects := GroupProjects;
  mServices.Message := HostMessage;
  mServices.Store := BuildStore;
  mServices.Editing := TAtlasProjectOptionsEditing.Create;
  GService := TAtlasProjectOptionsService.Create(mServices);
end;

class procedure TAtlasBuildShellProjectOptions.Stop;
begin
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
  GScope := nil;
end;

class function TAtlasBuildShellProjectOptions.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellProjectOptions.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

end.
