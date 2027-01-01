/// <summary>Laufzeitdateien ermitteln in der IDE: setzt die Dienste zusammen, dazu den Teilnehmer nach dem
/// Release-Build.</summary>
/// <remarks>
/// Laufzeitdateien ermitteln (#573) in der IDE: setzt die Dienste des Fensters „Laufzeitdateien“
/// (Atlas.IDE.Build.RuntimeFiles.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (gebunden an den Scope des Moduls), das aktive Projekt mit Konfiguration und Plattform, das Kopieren
/// einer Datei und die Meldungsansicht. Dazu der Teilnehmer an den Compile-Ereignissen
/// (Atlas.IDE.Build.RuntimeFiles.Adapters.Participant), der nach einem Release-Build des Benutzers meldet, was fehlt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.RuntimeFiles;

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
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Laufzeitdateien ermitteln …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Build.Shell.ProjectTarget,
  Atlas.IDE.Build.RuntimeFiles.Contract,
  Atlas.IDE.Build.RuntimeFiles.Adapters.Participant,
  Atlas.IDE.Build.RuntimeFiles.Providers.View,
  Atlas.IDE.Build.RuntimeFiles.Hosting.Service,
  Atlas.IDE.Build.Shell.Settings;

var
  GScope: IAtlasModuleScope;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasRuntimeFilesService;
  GParticipant: IAtlasCompileParticipant;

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

/// <summary>Kopiert ohne zu überschreiben; False bei Fehler oder wenn das Ziel schon da ist.</summary>
function CopyWithoutOverwrite(ASource, ADestination: string): Boolean;
begin
  Result := Winapi.Windows.CopyFile(PChar(ASource), PChar(ADestination), True);
end;

/// <summary>Einstellung build.runtimeFilesAfterRelease.</summary>
function AfterReleaseWanted: Boolean;
begin
  Result := TAtlasBuildShellSettings.Current.BuildRuntimeFilesAfterRelease;
end;

/// <summary>Reicht das Ende eines Builds an den Dienst; nach dem Abmelden ohne Wirkung.</summary>
procedure AfterRelease(const AProject, AConfig, APlatform: string);
begin
  if GService <> nil then
  begin
    GService.AfterRelease(AProject, AConfig, APlatform);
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
  mServices.Logic := TAtlasRuntimeFilesReader.Create;
  mServices.Run := RunCommand;
  mServices.Target := TAtlasBuildShellProjectTarget.Active;
  mServices.Copy := CopyWithoutOverwrite;
  mServices.Exists :=
    function(AFileName: string): Boolean
    begin
      Result := FileExists(AFileName);
    end;
  mServices.Message := HostMessage;
  GService := TAtlasRuntimeFilesService.Create(mServices);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TAtlasRuntimeFilesParticipant.Create(AfterReleaseWanted, AfterRelease);
    mEvents.Add(GParticipant);
  end;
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
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
  GScope := nil;
end;

class function TAtlasBuildShellRuntimeFiles.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellRuntimeFiles.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

end.
