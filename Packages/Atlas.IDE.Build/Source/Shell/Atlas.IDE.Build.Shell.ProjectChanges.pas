/// <summary>Projektänderungen in der IDE: setzt die Dienste aus Serverbefehl, Versionsverwaltung, Stand beim Öffnen und
/// Projektoptionen zusammen.</summary>
/// <remarks>
/// Projektänderungen (#561) in der IDE: setzt die Dienste des Fensters „Projektänderungen“
/// (Atlas.IDE.Build.ProjectChanges.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), die aktive Projektdatei, den
/// Zugriff auf Versionsverwaltung (Git oder SVN), offene Projekte und Projektoptionen (für
/// Atlas.IDE.Build.ProjectChanges.Providers.Baseline und .Undo), den Zustand „ungespeichert“ und die Meldungsansicht.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ProjectChanges;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellProjectChanges = class
  public
    /// <summary>Dienste an den Teil anmelden und den Stand der offenen Projekte festhalten; AScope bindet die
    /// Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Projektänderungen anzeigen …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.ToolsApi.Files.ProjectOptions,
  Atlas.IDE.Build.ProjectChanges.Contract,
  Atlas.IDE.Build.ProjectChanges.Providers.Baseline,
  Atlas.IDE.Build.ProjectChanges.Providers.Undo,
  Atlas.IDE.Build.ProjectChanges.Providers.View,
  Atlas.IDE.Build.ProjectChanges.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasDialogCommand;
  /// <summary>Stand der Projektdateien beim Öffnen und im letzten Commit; nil, solange der Teil steht.</summary>
  GBaselines: IAtlasProjectBaselines;
  GWatch: Integer;
  GWatching: Boolean;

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

/// <summary>Hält den Text neuer offener Projekte fest.</summary>
procedure RememberOpened;
begin
  if GBaselines <> nil then
  begin
    GBaselines.RememberOpened;
  end;
end;

/// <summary>Bytes im Repository (Git HEAD, SVN BASE); im Hintergrund.</summary>
function CommittedBytes(const AProject: string; out ABytes: TBytes): Boolean;
begin
  Result := TAtlasIdeVcs.ForFolder(ExtractFilePath(AProject)).FileAt(AProject, '', ABytes) = TAtlasVcsOutcome.Ok;
end;

/// <summary>Läuft im Arbeiter der Versionsverwaltung; False ohne sie.</summary>
function RunInBackground(const AWork, ADone: TProc): Boolean;
begin
  Result := TAtlasIdeVcs.Available and TAtlasIdeVcs.Run(AWork, ADone);
end;

function OpenProjects: TArray<string>;
begin
  Result := TAtlasIdeFiles.GroupProjectFiles;
end;

function ProjectText(const AProject: string; out AText: string): Boolean;
begin
  Result := TAtlasIdeFiles.SourceText(AProject, AText);
end;

function OwnValue(const AProject: string; const ASite: TAtlasProjectChangeSite; const AOption: string;
  out AValue: string): Boolean;
begin
  Result := TAtlasIdeOptionLevels.OwnValue(AProject, ASite.IsBase, ASite.Config, ASite.Platform, AOption, AValue);
end;

function SetOwnValue(const AProject: string; const ASite: TAtlasProjectChangeSite;
  const AOption, AValue: string): Boolean;
begin
  Result := TAtlasIdeOptionLevels.SetOwnValue(AProject, ASite.IsBase, ASite.Config, ASite.Platform, AOption, AValue);
end;

function ProjectModified(const AProject: string): Boolean;
var
  mModule: IOTAModule;
begin
  mModule := TAtlasIdeFiles.ProjectModule(AProject);
  Result := (mModule <> nil) and TAtlasIdeFiles.ProjectModified(mModule);
end;

/// <summary>Der Stand davor mit dem Zugriff auf IDE und Versionsverwaltung.</summary>
function NewBaselines(const ALogic: IAtlasProjectChangesLogic): IAtlasProjectBaselines;
var
  mAccess: TAtlasProjectBaselineAccess;
begin
  mAccess := Default(TAtlasProjectBaselineAccess);
  mAccess.Projects := OpenProjects;
  mAccess.Text := ProjectText;
  mAccess.Committed := CommittedBytes;
  mAccess.Background := RunInBackground;
  Result := TAtlasProjectBaselines.Create(ALogic, mAccess);
end;

{ TAtlasBuildShellProjectChanges }

class procedure TAtlasBuildShellProjectChanges.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasProjectChangesServices;
  mLogic: IAtlasProjectChangesLogic;
begin
  GScope := AScope;
  mLogic := TAtlasProjectChangesReader.Create;
  GBaselines := NewBaselines(mLogic);
  RememberOpened;
  GWatch := TAtlasIdeOpenWatch.RegisterProjects(RememberOpened);
  GWatching := True;
  mServices := Default(TAtlasProjectChangesServices);
  mServices.Logic := mLogic;
  mServices.Run := RunCommand;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.Baselines := GBaselines;
  mServices.Modified := ProjectModified;
  mServices.Undo := TAtlasProjectUndo.Create(mLogic, OwnValue, SetOwnValue);
  mServices.Message := HostMessage;
  GService := TAtlasProjectChangesService.Create(mServices);
end;

class procedure TAtlasBuildShellProjectChanges.Stop;
begin
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
  if GWatching then
  begin
    TAtlasIdeOpenWatch.Unregister(GWatch);
    GWatching := False;
  end;
  GBaselines := nil;
  GScope := nil;
end;

class function TAtlasBuildShellProjectChanges.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellProjectChanges.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

end.
