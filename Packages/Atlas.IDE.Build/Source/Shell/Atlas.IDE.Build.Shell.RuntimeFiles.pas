unit Atlas.IDE.Build.Shell.RuntimeFiles;

// Laufzeitdateien ermitteln (#573) in der IDE: setzt die Dienste des Fensters „Laufzeitdateien“
// (Atlas.IDE.Build.RuntimeFiles.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
// Hintergrund (gebunden an den Scope des Moduls), das aktive Projekt mit Konfiguration und Plattform, das Kopieren
// einer Datei und die Meldungsansicht. Dazu ein Teilnehmer an den Compile-Ereignissen: Nach einem erfolgreichen
// Release-Build des Benutzers (build.runtimeFilesAfterRelease) meldet er in einer Zeile, was fehlt. Nur im
// Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellRuntimeFiles = class
  public
    /// <summary>Dienste an den Teil anmelden und den Teilnehmer an den Compile-Ereignissen eintragen; AScope bindet
    /// die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Teilnehmer und Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    class function Started: Boolean; static;
    /// <summary>Befehl „Laufzeitdateien ermitteln …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Build.Target,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.RuntimeFiles.Contract,
  Atlas.IDE.Build.RuntimeFiles.View,
  Atlas.IDE.Build.RuntimeFiles.Hosting.Service;

const
  cReleaseConfig = 'Release';

type
  /// <summary>Nach einem erfolgreichen Release-Build des Benutzers die Laufzeitdateien melden.</summary>
  TReleaseParticipant = class(TAtlasCompileParticipant)
  public
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
  end;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;
  GParticipant: TReleaseParticipant;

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

/// <summary>Kopiert ohne zu überschreiben; False bei Fehler oder wenn das Ziel schon da ist.</summary>
function CopyWithoutOverwrite(ASource, ADestination: string): Boolean;
begin
  Result := Winapi.Windows.CopyFile(PChar(ASource), PChar(ADestination), True);
end;

/// <summary>Ein Release-Build des Benutzers (kein Hintergrundlauf, kein Auftrag)?</summary>
function IsUserRelease(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.RequestedBy = '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) and
    SameText(AProject.Configuration, cReleaseConfig);
end;

{ TReleaseParticipant }

procedure TReleaseParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if ASucceeded and TAtlasSettings.Current.BuildRuntimeFilesAfterRelease and IsUserRelease(AProject) then
  begin
    TAtlasIdeRuntimeFiles.AfterRelease(AProject.FileName, AProject.Configuration, AProject.Platform);
  end;
end;

{ TAtlasBuildShellRuntimeFiles }

class procedure TAtlasBuildShellRuntimeFiles.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasRuntimeFilesServices;
  mEvents: TAtlasCompileEvents;
begin
  GScope := AScope;
  mServices := Default(TAtlasRuntimeFilesServices);
  mServices.Logic := TAtlasRuntimeFilesReader.Logic;
  mServices.Run := RunCommand;
  mServices.Target := ActiveTarget;
  mServices.Copy := CopyWithoutOverwrite;
  mServices.Exists :=
    function(AFileName: string): Boolean
    begin
      Result := FileExists(AFileName);
    end;
  mServices.Message := HostMessage;
  TAtlasIdeRuntimeFiles.Install(mServices);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TReleaseParticipant.Create;
    mEvents.Add(GParticipant);
  end;
  GStarted := True;
end;

class procedure TAtlasBuildShellRuntimeFiles.Stop;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GParticipant <> nil) then
  begin
    mEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
  TAtlasIdeRuntimeFiles.Uninstall;
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellRuntimeFiles.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellRuntimeFiles.Show;
begin
  TAtlasIdeRuntimeFiles.Execute;
end;

end.
