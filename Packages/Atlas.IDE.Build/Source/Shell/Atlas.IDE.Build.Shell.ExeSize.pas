/// <summary>Größe der exe nach Units in der IDE: setzt die Dienste aus Serverbefehl, Ziel und Meldungen zusammen, dazu
/// den Teilnehmer nach dem Build.</summary>
/// <remarks>
/// Größe der exe nach Units (#559) in der IDE: setzt die Dienste des Fensters „Größe der exe“
/// (Atlas.IDE.Build.ExeSize.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (gebunden an den Scope des Moduls), das aktive Projekt mit Konfiguration und Plattform und die
/// Meldungsansicht. Dazu der Teilnehmer an den Compile-Ereignissen (Atlas.IDE.Build.ExeSize.Adapters.Participant), der
/// nach einem Build des Benutzers die Größe meldet. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ExeSize;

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
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Größe der exe …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Build.Shell.ProjectTarget,
  Atlas.IDE.Build.ExeSize.Contract,
  Atlas.IDE.Build.ExeSize.Adapters.Participant,
  Atlas.IDE.Build.ExeSize.Providers.View,
  Atlas.IDE.Build.ExeSize.Hosting.Service,
  Atlas.IDE.Build.Shell.Settings;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;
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

/// <summary>Einstellung build.analyzeExeSize.</summary>
function AnalyzeWanted: Boolean;
begin
  Result := TAtlasBuildShellSettings.Current.BuildAnalyzeExeSize;
end;

{ TAtlasBuildShellExeSize }

class procedure TAtlasBuildShellExeSize.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasExeSizeServices;
  mEvents: TAtlasCompileEvents;
begin
  GScope := AScope;
  mServices := Default(TAtlasExeSizeServices);
  mServices.Logic := TAtlasExeSizeReader.Create;
  mServices.Run := RunCommand;
  mServices.Target := TAtlasBuildShellProjectTarget.Active;
  mServices.Message := HostMessage;
  TAtlasIdeExeSize.Install(mServices);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TAtlasExeSizeParticipant.Create(AnalyzeWanted, TAtlasIdeExeSize.AfterBuild);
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
