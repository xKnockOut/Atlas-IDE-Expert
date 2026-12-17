/// <summary>Dienste von Base und der IDE für die Steuerung des Trackers (TAtlasTrackerServices).</summary>
/// <remarks>
/// Dienste von Base und der IDE für die Steuerung des Trackers (TAtlasTrackerServices), Rolle Shell: bereiter
/// KI-Anbieter (#2462), Registry, Teamdatei, Projekt-Zusammenfassungen, Dateien und Projekte der Projektgruppe,
/// Versionsverwaltung (#1891; ohne Modul das Null-Objekt von Base) und Projektversion. Dazu kommen die Dienste
/// für „Prüfen“ und „Issue anlegen“ aus Atlas.IDE.Tracker.Shell.IssueServices.</remarks>
unit Atlas.IDE.Tracker.Shell.Services;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Services;

type
  TAtlasTrackerShellServices = class
  public
    /// <summary>Alle Dienste für TAtlasTrackerViews.</summary>
    class function Services: TAtlasTrackerServices; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Platform.TeamFile,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Base.Platform.Projects.Context,
  Atlas.IDE.Base.Platform.Problems.Files,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Shell.IssueServices;

/// <summary>Projekte der Projektgruppe mit ihren Dateien (Hauptthread).</summary>
function GroupProjects: TArray<TAtlasIssueProject>;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
  mIndex, mModule: Integer;
  mFiles: TArray<string>;
  mName: string;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    mProject := mGroup.Projects[mIndex];
    if mProject = nil then
    begin
      Continue;
    end;
    // Module samt Projektquelltext (.dpr bzw. .dpk); Formulare kommen über die .pas dazu.
    mFiles := nil;
    for mModule := 0 to mProject.GetModuleCount - 1 do
    begin
      mName := mProject.GetModule(mModule).FileName;
      if mName <> '' then
      begin
        mFiles := mFiles + [mName];
      end;
    end;
    Result := Result + [TAtlasIssueProject.Create(mProject.FileName, mFiles)];
  end;
end;

/// <summary>Version des aktiven Projekts in der aktiven Konfiguration und Plattform; '' ohne.</summary>
function ProjectVersion: string;
var
  mModules: IOTAModuleServices;
  mProject: IOTAProject;
begin
  Result := '';
  mProject := nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mProject := mModules.GetActiveProject;
  end;
  if mProject <> nil then
  begin
    Result := TAtlasIdeProjectContext.Version(mProject, mProject.CurrentConfiguration, mProject.CurrentPlatform);
  end;
end;

/// <summary>KI-Anbieter, Registry und Versionsverwaltung von Base.</summary>
procedure AddBase(var AServices: TAtlasTrackerServices);
begin
  AServices.AiText :=
    function: IAtlasAiText
    var
      mItem: IInterface;
    begin
      Result := nil;
      for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasAiText) do
      begin
        if Supports(mItem, IAtlasAiText, Result) and Result.Ready then
        begin
          Exit;
        end;
      end;
      Result := nil;
    end;
  AServices.Registry :=
    function: IAtlasModuleRegistry
    begin
      Result := AtlasModuleRegistry;
    end;
  AServices.Vcs :=
    function: IAtlasVcsService
    begin
      Result := TAtlasIdeVcs.Service;
    end;
  AServices.VcsDialogs :=
    function: IAtlasVcsDialogs
    begin
      Result := TAtlasIdeVcs.Dialogs;
    end;
end;

/// <summary>Teamdatei, Projekt-Zusammenfassungen, Projektgruppe und Projektversion.</summary>
procedure AddProjects(var AServices: TAtlasTrackerServices);
begin
  AServices.TeamTracker :=
    function(AProject: string): TAtlasTrackerTarget
    var
      mTeam: TAtlasTeamSettings;
    begin
      mTeam := TAtlasIdeTeamFile.ForProject(AProject);
      Result := TAtlasTrackerTarget.Create(mTeam.Tracker.Provider, mTeam.Tracker.Url, mTeam.Tracker.Project, '');
    end;
  AServices.ProjectFileOf :=
    function(AFileName: string): string
    begin
      Result := TAtlasIdeProjectSummaries.ProjectFileOf(AFileName);
    end;
  AServices.GroupFiles :=
    function: TArray<string>
    var
      mKey: string;
    begin
      Result := TAtlasIdeProblemFiles.GroupFiles(mKey);
    end;
  AServices.GroupProjects :=
    function: TArray<TAtlasIssueProject>
    begin
      Result := GroupProjects;
    end;
  AServices.ProjectVersion :=
    function: string
    begin
      Result := ProjectVersion;
    end;
end;

{ TAtlasTrackerShellServices }

class function TAtlasTrackerShellServices.Services: TAtlasTrackerServices;
begin
  Result := Default(TAtlasTrackerServices);
  AddBase(Result);
  AddProjects(Result);
  TAtlasTrackerIssueServices.AddTo(Result);
end;

end.
