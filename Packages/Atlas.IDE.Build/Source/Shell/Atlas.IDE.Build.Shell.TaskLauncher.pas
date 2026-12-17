/// <summary>IDE-Seite des Starters der Projektaufgaben: Variablen, Dateien und Suchpfad des Projekts und
/// Kommandozeilen-Compiler.</summary>
/// <remarks>
/// IDE-Seite des Starters der Projektaufgaben (#900): Variablen (Projekt- und Gruppenordner, Datei im Editor,
/// Konfiguration, Plattform, BDS), Dateien und Suchpfad des Projekts und ob die Edition einen
/// Kommandozeilen-Compiler hat; aus Atlas.IDE.Build.Shell.Tasks herausgelöst. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TaskLauncher;

interface

uses
  Atlas.IDE.Build.Tasks.Launcher;

type
  TAtlasBuildShellTaskLauncher = class
  public
    /// <summary>Was der Starter von der IDE braucht.</summary>
    class function Host: TAtlasTaskLauncherHost; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Build.Tasks.Definitions,
  Atlas.IDE.Build.Tasks.Projects,
  Atlas.IDE.Base.Platform.Diagnostics.Edition,
  Atlas.IDE.Base.Platform.StartOptions,
  Atlas.IDE.Base.Platform.Projects.Context;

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
  ASearchPath := TAtlasTaskProjects.SearchPathOf(TAtlasIdeProjectContext.Read(mProject).SearchPaths,
    ExtractFileDir(AProject));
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

class function TAtlasBuildShellTaskLauncher.Host: TAtlasTaskLauncherHost;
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

end.
