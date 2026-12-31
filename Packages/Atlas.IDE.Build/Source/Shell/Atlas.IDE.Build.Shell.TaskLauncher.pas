/// <summary>IDE-Seite des Starters der Projektaufgaben: Variablen, Dateien und Suchpfad des Projekts und
/// Kommandozeilen-Compiler.</summary>
/// <remarks>
/// IDE-Seite des Starters der Projektaufgaben (#900): Variablen (Projekt- und Gruppenordner, Datei im Editor,
/// Konfiguration, Plattform, BDS), Dateien und Suchpfad des Projekts und ob die Edition einen
/// Kommandozeilen-Compiler hat; aus Atlas.IDE.Build.Shell.Tasks herausgelöst. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TaskLauncher;

interface

uses
  Atlas.IDE.Build.Tasks.Contract;

type
  TAtlasBuildShellTaskLauncher = class
  public
    /// <summary>Erzeuger der Starter für den Läufer; alle nutzen denselben Prozessanbieter.</summary>
    class function Factory: TAtlasTaskLauncherFactory; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Build.Tasks.Contract.Launcher,
  Atlas.IDE.Build.Tasks.Providers.Launcher,
  Atlas.IDE.Build.Tasks.Providers.Process,
  Atlas.Vcl.Diagnostics.Edition,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Projects.Context;

function ProjectFilesOf(const AProject: string; out ASearchPath: TArray<string>): TArray<string>;
var
  mProject: IOTAProject;
  mIndex: Integer;
begin
  Result := nil;
  ASearchPath := nil;
  mProject := TAtlasIdeStartOptions.FindProject(AProject);
  if mProject = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mProject.GetModuleCount - 1 do
  begin
    if mProject.GetModule(mIndex).FileName <> '' then
    begin
      Result := Result + [mProject.GetModule(mIndex).FileName];
    end;
  end;
  ASearchPath := TAtlasIdeProjectContext.Read(mProject).SearchPaths;
end;

function VariablesOf(const AProject: string): TAtlasTaskVariables;
var
  mServices: IOTAModuleServices;
  mEditors: IOTAEditorServices;
  mProject: IOTAProject;
begin
  Result := Default(TAtlasTaskVariables);
  Result.ProjectDir := ExtractFileDir(AProject);
  Result.GroupDir := Result.ProjectDir;
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) and (mServices.MainProjectGroup <> nil) and
    (mServices.MainProjectGroup.FileName <> '') then
  begin
    Result.GroupDir := ExtractFileDir(mServices.MainProjectGroup.FileName);
  end;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) and (mEditors.TopBuffer <> nil) then
  begin
    Result.FileName := mEditors.TopBuffer.FileName;
  end;
  mProject := TAtlasIdeStartOptions.FindProject(AProject);
  if mProject <> nil then
  begin
    Result.Config := mProject.CurrentConfiguration;
    Result.Platform := mProject.CurrentPlatform;
  end;
  Result.Bds := GetEnvironmentVariable('BDS');
end;

/// <summary>Was der Starter von der IDE braucht.</summary>
function LauncherHost: TAtlasTaskLauncherHost;
begin
  Result := Default(TAtlasTaskLauncherHost);
  Result.VariablesOf :=
    function(AProject: string): TAtlasTaskVariables
    begin
      Result := VariablesOf(AProject);
    end;
  Result.ProjectFilesOf := ProjectFilesOf;
  Result.CommandLineMissing :=
    function: Boolean
    begin
      Result := TAtlasIdeEdition.CommandLineMissing;
    end;
end;

class function TAtlasBuildShellTaskLauncher.Factory: TAtlasTaskLauncherFactory;
var
  mProcess: IAtlasTaskProcess;
  mHost: TAtlasTaskLauncherHost;
begin
  mProcess := TAtlasTaskProcess.Create;
  mHost := LauncherHost();
  Result :=
    function(const AOutput: IAtlasTaskOutput; const AOnEnded: TAtlasTaskRunEnded;
      const AAlive: TFunc<Boolean>): IAtlasTaskLauncher
    begin
      Result := TAtlasTaskThreadLauncher.Create(mProcess, mHost, AOutput, AOnEnded, AAlive);
    end;
end;

end.
