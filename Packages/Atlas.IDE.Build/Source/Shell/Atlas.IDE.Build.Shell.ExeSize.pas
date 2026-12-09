unit Atlas.IDE.Build.Shell.ExeSize;

// Größe der exe nach Units (#559) in der IDE: setzt die Dienste des Fensters „Größe der exe“
// (Atlas.IDE.Build.ExeSize.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
// Hintergrund (gebunden an den Scope des Moduls), das aktive Projekt mit Konfiguration und Plattform und die
// Meldungsansicht. Dazu ein Teilnehmer an den Compile-Ereignissen: Nach einem erfolgreichen Build des Benutzers
// (build.analyzeExeSize) meldet er in einer Zeile die Größe und die größte Zunahme. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellExeSize = class
  public
    /// <summary>Dienste an den Teil anmelden und den Teilnehmer an den Compile-Ereignissen eintragen; AScope bindet
    /// die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Teilnehmer und Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    class function Started: Boolean; static;
    /// <summary>Befehl „Größe der exe …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Build.Target,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.ExeSize.Contract,
  Atlas.IDE.Build.ExeSize.View,
  Atlas.IDE.Build.ExeSize.Hosting.Service;

type
  /// <summary>Nach einem erfolgreichen Build des Benutzers die Größe der exe melden.</summary>
  TBuildParticipant = class(TAtlasCompileParticipant)
  public
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
  end;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;
  GParticipant: TBuildParticipant;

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

procedure ActiveTarget(out AProject, AConfig, APlatform: string);
var
  mTarget: TAtlasBuildTarget;
begin
  AProject := TAtlasIdeFiles.ActiveProjectFile;
  AConfig := '';
  APlatform := '';
  if (AProject <> '') and TAtlasIdeBuildTarget.Read(mTarget) and SameText(mTarget.Project, AProject) then
  begin
    AConfig := mTarget.Config;
    APlatform := mTarget.Platform;
  end;
end;

/// <summary>Ein Build des Benutzers (kein Hintergrundlauf, kein Auftrag), der das Programm neu erzeugt?</summary>
function IsUserBuild(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.RequestedBy = '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]);
end;

{ TBuildParticipant }

procedure TBuildParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if ASucceeded and TAtlasSettings.Current.BuildAnalyzeExeSize and IsUserBuild(AProject) then
  begin
    TAtlasIdeExeSize.AfterBuild(AProject.FileName, AProject.Configuration, AProject.Platform);
  end;
end;

{ TAtlasBuildShellExeSize }

class procedure TAtlasBuildShellExeSize.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasExeSizeServices;
  mEvents: TAtlasCompileEvents;
begin
  GScope := AScope;
  mServices := Default(TAtlasExeSizeServices);
  mServices.Logic := TAtlasExeSizeReader.Logic;
  mServices.Run := RunCommand;
  mServices.Target := ActiveTarget;
  mServices.Message := HostMessage;
  TAtlasIdeExeSize.Install(mServices);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TBuildParticipant.Create;
    mEvents.Add(GParticipant);
  end;
  GStarted := True;
end;

class procedure TAtlasBuildShellExeSize.Stop;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GParticipant <> nil) then
  begin
    mEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
  TAtlasIdeExeSize.Uninstall;
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellExeSize.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellExeSize.Show;
begin
  TAtlasIdeExeSize.Execute;
end;

end.
