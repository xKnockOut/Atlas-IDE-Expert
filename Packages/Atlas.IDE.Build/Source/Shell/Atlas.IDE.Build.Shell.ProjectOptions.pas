unit Atlas.IDE.Build.Shell.ProjectOptions;

// Projektoptionen (#525) in der IDE: setzt die Dienste des Fensters „Projektoptionen“
// (Atlas.IDE.Build.ProjectOptions.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), die Projekte der Projektgruppe aus
// der Open Tools API und die Meldungsansicht. Nur im Hauptthread.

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
    class function Started: Boolean; static;
    /// <summary>Befehl „Projektoptionen vergleichen …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.View,
  Atlas.IDE.Build.ProjectOptions.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;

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

{ TAtlasBuildShellProjectOptions }

class procedure TAtlasBuildShellProjectOptions.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasProjectOptionsServices;
begin
  GScope := AScope;
  mServices := Default(TAtlasProjectOptionsServices);
  mServices.Logic := TAtlasProjectOptionsReader.Logic;
  mServices.Run := RunCommand;
  mServices.Projects := GroupProjects;
  mServices.Message := HostMessage;
  TAtlasIdeProjectOptions.Install(mServices);
  GStarted := True;
end;

class procedure TAtlasBuildShellProjectOptions.Stop;
begin
  TAtlasIdeProjectOptions.Uninstall;
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellProjectOptions.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellProjectOptions.Show;
begin
  TAtlasIdeProjectOptions.Execute;
end;

end.
