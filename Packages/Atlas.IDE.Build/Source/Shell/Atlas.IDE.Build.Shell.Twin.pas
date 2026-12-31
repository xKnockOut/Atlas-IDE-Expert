/// <summary>Bau-Zwilling in der IDE: setzt den Ablauf aus Kopie des Arbeitsstands, Bauprozess, Tests, Anzeige und
/// Auslösern zusammen.</summary>
/// <remarks>
/// Bau-Zwilling (#2303) in der IDE: erzeugt den Ablauf (Atlas.IDE.Build.Twin.Providers.Flow) und seine Teile und
/// reicht ihnen, was nur die IDE kann: AtlasServer --build als eigener Prozess (…Providers.Process), die Kopie des
/// Arbeitsstands und die Tests im Hintergrund (…Providers.Jobs, ungespeicherte Dateien aus
/// Atlas.IDE.Build.Adapters.TwinBuffers), die Auslöser (…Providers.Triggers), Fenster und Statusfeld
/// (Atlas.IDE.Build.Shell.TwinWindow). Ein Zeitgeber fragt während eines Laufs jede Sekunde den Prozess ab und führt
/// die Anzeige nach, ein zweiter fragt alle cAutoPollMs die Auslöser. Ein Lauf auf Befehl öffnet das Fenster, ein
/// automatischer nicht: Ihn zeigt nur das Statusfeld. In der Bau-IDE selbst (Tools\Build-Ide.ps1) ruhen die Auslöser,
/// sonst startete sie bei einem neuen Stand eine dritte IDE. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Twin;

interface

type
  /// <summary>Der Bau-Zwilling des Moduls: Befehle, Zeitgeber und Auslöser.</summary>
  TAtlasBuildShellTwin = class
  public
    /// <summary>Befehl „Bau-Zwilling starten“: startet den Lauf und öffnet das Fenster; läuft schon einer, bricht er
    /// ihn ab.</summary>
    class procedure Run; static;
    /// <summary>Befehl „Bau-Zwilling anzeigen“: öffnet das Fenster, ohne zu bauen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Farben des Fensters nach einem Themenwechsel neu setzen.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Befehl und Zeitgeber freigeben (Teil der Feature-Tabelle).</summary>
    class procedure Start; static;
    /// <summary>Lauf, Prozess, Zeitgeber und Statusfeld weg.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Bau-Zwilling angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Eine Datei wurde gespeichert (Auslöser idle).</summary>
    class procedure FileSaved; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Twin,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.UserIdle,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.SafeMode,
  Atlas.IDE.Base.Core.Session.Paths,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.IDE.Build.Adapters.TwinBuffers,
  Atlas.IDE.Build.Shell.Matrix,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Shell.TwinWindow,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Jobs,
  Atlas.IDE.Build.Twin.Contract.Process,
  Atlas.IDE.Build.Twin.Contract.Triggers,
  Atlas.IDE.Build.Twin.Providers.Flow,
  Atlas.IDE.Build.Twin.Providers.Jobs,
  Atlas.IDE.Build.Twin.Providers.Process,
  Atlas.IDE.Build.Twin.Providers.Script,
  Atlas.IDE.Build.Twin.Providers.Triggers,
  Atlas.IDE.Build.Twin.Hosting.Ticker;

const
  /// <summary>Ordner der Kopien unter %LOCALAPPDATA%.</summary>
  cCopiesFolder = 'Atlas\twin';
  /// <summary>Takt der Anzeige und der Abfrage des Prozesses während eines Laufs.</summary>
  cPollMs = 1000;
  /// <summary>Takt, in dem die Auslöser geprüft werden.</summary>
  cAutoPollMs = 5000;

var
  /// <summary>Ablauf; nil, solange der Bau-Zwilling aus ist.</summary>
  GFlow: IAtlasTwinFlow;
  /// <summary>Bauprozess.</summary>
  GProcess: IAtlasTwinProcess;
  /// <summary>Suche nach Build-Ide.ps1.</summary>
  GScript: IAtlasTwinScript;
  /// <summary>Kopie des Arbeitsstands und Tests.</summary>
  GJobs: IAtlasTwinJobs;
  /// <summary>Auslöser commit und idle.</summary>
  GTriggers: IAtlasTwinTriggers;
  /// <summary>Threads für Kopie, Tests und Fragen der Auslöser.</summary>
  GBackground: TAtlasBackgroundJobs;
  /// <summary>Takt während eines Laufs.</summary>
  GTimer: TAtlasTwinTicker;
  /// <summary>Takt der Auslöser.</summary>
  GAutoTimer: TAtlasTwinTicker;
  /// <summary>Ist der Bau-Zwilling angemeldet?</summary>
  GStarted: Boolean;

{ Dienste der IDE }

/// <summary>Offene und gespeicherte Projektgruppe, sonst das aktive Projekt; '' ohne.</summary>
function ProjectToBuild: string;
begin
  Result := TAtlasBuildTwin.ProjectToBuild(TAtlasIdeFiles.GroupFile, TAtlasIdeFiles.ActiveProjectFile);
end;

/// <summary>Läuft in der eigenen IDE ein Build, von Atlas oder vom Benutzer gestartet?</summary>
function OwnBuildRuns: Boolean;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  Result := TAtlasBuildShellMatrix.OwnBuildRunning or ((mEvents <> nil) and mEvents.Compiling);
end;

/// <summary>Ist diese IDE selbst die Bau-IDE? Tools\Build-Ide.ps1 startet sie ohne Sitzungsbuch.</summary>
function IsBuildIde: Boolean;
begin
  Result := TAtlasSafeMode.IsSwitchOn(GetEnvironmentVariable(TAtlasSafeMode.cNoMarkerEnvironmentName));
end;

/// <summary>Build-Ide.ps1 nach der Einstellung build.twin.script bzw. beim Projekt; '' = nicht gefunden.</summary>
function FindScript: string;
begin
  Result := GScript.Find(TAtlasBuildShellSettings.Current.BuildTwinScript, ProjectToBuild);
end;

/// <summary>Einstellung build.twin.way.</summary>
function Way: string;
begin
  Result := TAtlasBuildShellSettings.Current.BuildTwinWay;
end;

/// <summary>Einstellung build.twin.targets.</summary>
function Targets: string;
begin
  Result := TAtlasBuildShellSettings.Current.BuildTwinTargets;
end;

/// <summary>Testprojekte, die nach dem Bau laufen.</summary>
function TestProjects: string;
begin
  Result := TAtlasBuildShellSettings.Current.BuildTwinTests;
end;

/// <summary>Einstellung build.twin.trigger.</summary>
function Trigger: string;
begin
  Result := TAtlasBuildShellSettings.Current.BuildTwinTrigger;
end;

/// <summary>Einstellung build.twin.snapshot.</summary>
function Snapshot: Boolean;
begin
  Result := TAtlasBuildShellSettings.Current.BuildTwinSnapshot;
end;

/// <summary>Pfad von AtlasServer.exe.</summary>
function ServerPath: string;
var
  mLspArguments: string;
begin
  // Die Argumente aus den Optionen gelten dem Sprachserver, nicht diesem Lauf.
  Result := TAtlasCodeInsightPaths.ServerPath(mLspArguments);
end;

/// <summary>Startet den Server mit AArguments im Ordner des Projekts.</summary>
function RunServer(const AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean;
begin
  Result := GProcess.Run(ExtractFilePath(ProjectToBuild), AArguments, ADone, AReason);
end;

/// <summary>Bereitet den Lauf für AProject vor.</summary>
procedure PrepareRun(const AProject: string; const ADone: TAtlasTwinPreparedProc);
begin
  GJobs.Prepare(AProject, ADone);
end;

/// <summary>Führt das Testprogramm aus, das ABuilt gebaut hat.</summary>
procedure RunTests(const ABuilt: TAtlasMatrixRow; const ADone: TAtlasTwinTested);
begin
  GJobs.RunTests(ABuilt, ADone);
end;

/// <summary>Bricht ab, was gerade läuft: die Vorbereitung der Kopie, den Bau oder die Tests.</summary>
procedure StopRun;
var
  mMessage: string;
begin
  GJobs.Cancel;
  if not GProcess.Kill(mMessage) then
  begin
    TAtlasIdeHost.Message(mMessage);
  end;
end;

/// <summary>Neuer Stand des Laufs: Anzeige nachführen; der Takt läuft nur, solange gebaut wird.</summary>
procedure StateChanged(const AState: TAtlasTwinRunState);
begin
  GTimer.Enabled := AState.Phase <> TAtlasTwinPhase.Idle;
  TAtlasBuildShellTwinWindow.Update(AState);
end;

/// <summary>Zeile in das Meldungsfenster.</summary>
procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Dienste für den Ablauf.</summary>
function Services: TAtlasTwinServices;
begin
  Result := Default(TAtlasTwinServices);
  Result.Project := ProjectToBuild;
  Result.Way := Way;
  Result.Script := FindScript;
  Result.Targets := Targets;
  Result.Busy := OwnBuildRuns;
  Result.Prepare := PrepareRun;
  Result.Run := RunServer;
  Result.Tests := TestProjects;
  Result.Test := RunTests;
  Result.Stop := StopRun;
  Result.Changed := StateChanged;
  Result.Message := HostMessage;
end;

{ Arbeit im Hintergrund }

/// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde. Endet mit dem
/// Bau-Zwilling.</summary>
function RunInBackground(const AWork, ADone: TProc): Boolean;
begin
  Result := (GBackground <> nil) and GBackground.Run(AWork, ADone);
end;

/// <summary>Arbeitskopie des Ordners AFolder; ihre Aufrufe von git bzw. svn enden mit ACancelled.</summary>
function OpenCancellable(const AFolder: string; const ACancelled: TFunc<Boolean>): IAtlasVersionControl;
begin
  Result := TAtlasVersionControl.Open(AFolder, TAtlasVcsProvider.Auto, TAtlasVcsProcessRunner.Create(False,
    ACancelled));
end;

/// <summary>Arbeitskopie des Projektordners AFolder; ihre Aufrufe enden mit dem Bau-Zwilling.</summary>
function OpenWorkingCopy(AFolder: string): IAtlasVersionControl;
begin
  Result := TAtlasVersionControl.Open(AFolder, TAtlasVcsProvider.Auto, TAtlasVcsProcessRunner.Create);
end;

/// <summary>Prozessläufer, dessen Prozesse mit ACancelled enden.</summary>
function NewRunner(const ACancelled: TFunc<Boolean>): IAtlasVcsRunner;
begin
  Result := TAtlasVcsProcessRunner.Create(False, ACancelled);
end;

/// <summary>Dienste für Kopie und Tests.</summary>
function JobsHost: TAtlasTwinJobsHost;
begin
  Result := Default(TAtlasTwinJobsHost);
  Result.Snapshot := Snapshot;
  Result.CopiesFolder := TPath.Combine(TAppData.Local, cCopiesFolder);
  Result.Buffers := TAtlasTwinIdeBuffers.Create;
  Result.Background := RunInBackground;
  Result.OpenCopy := OpenCancellable;
  Result.NewRunner := NewRunner;
  Result.Message := HostMessage;
end;

{ Auslöser commit und idle }

/// <summary>Eigener Build, Compilerprüfung oder Debugger: der Zwilling wartet.</summary>
function OwnIdeBusy: Boolean;
begin
  Result := OwnBuildRuns or TAtlasIdeStartOptions.Debugging;
end;

/// <summary>Millisekunden seit der letzten Eingabe; 0, wenn Windows sie nicht nennt.</summary>
function UserIdleMs: Cardinal;
begin
  if not TAtlasUserIdle.IdleMs(Result) then
  begin
    Result := 0;
  end;
end;

/// <summary>Dienste für die Auslöser.</summary>
function TriggersHost: TAtlasTwinTriggersHost;
begin
  Result := Default(TAtlasTwinTriggersHost);
  Result.Trigger := Trigger;
  Result.Project := ProjectToBuild;
  Result.Busy := OwnIdeBusy;
  Result.IdleMs := UserIdleMs;
  Result.OpenCopy := OpenWorkingCopy;
  Result.Background := RunInBackground;
end;

{ Zeitgeber }

/// <summary>Fortschritt des Baus an den Ablauf.</summary>
procedure TakeProgress(AText: string);
begin
  GFlow.TakeProgress(AText);
end;

/// <summary>Arbeit eines Takts während des Laufs.</summary>
procedure PollRun;
begin
  GProcess.Poll(TakeProgress);
  GFlow.Tick;
  TAtlasBuildShellTwinWindow.Refresh;
end;

/// <summary>Arbeit eines Takts der Auslöser: führt das Alter des letzten Ergebnisses nach und prüft sie.</summary>
procedure PollTrigger;
begin
  TAtlasBuildShellTwinWindow.Refresh;
  GTriggers.Poll(GFlow);
end;

/// <summary>Startet einen Lauf auf Wunsch des Benutzers und zeigt ihn im Fenster.</summary>
procedure Build;
begin
  if GTriggers.Start(GFlow) then
  begin
    TAtlasBuildShellTwinWindow.Show;
  end;
end;

/// <summary>Bricht den Lauf ab.</summary>
procedure CancelRun;
begin
  GFlow.Cancel;
end;

/// <summary>Befehle für das Fenster.</summary>
function WindowActions: TAtlasBuildShellTwinActions;
begin
  Result.Build := Build;
  Result.Cancel := CancelRun;
  Result.Project := ProjectToBuild;
end;

{ TAtlasBuildShellTwin }

class procedure TAtlasBuildShellTwin.FileSaved;
begin
  if GTriggers <> nil then
  begin
    GTriggers.FileSaved;
  end;
end;

class procedure TAtlasBuildShellTwin.Run;
begin
  if GFlow = nil then
  begin
    Exit;
  end;
  if GFlow.Running then
  begin
    CancelRun;
  end
  else
  begin
    Build;
  end;
end;

class procedure TAtlasBuildShellTwin.ShowWindow;
begin
  if GFlow <> nil then
  begin
    TAtlasBuildShellTwinWindow.Show;
  end;
end;

class procedure TAtlasBuildShellTwin.ThemeChanged;
begin
  TAtlasBuildShellTwinWindow.ThemeChanged;
end;

class procedure TAtlasBuildShellTwin.Start;
begin
  GBackground := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Build);
  GScript := TAtlasTwinScript.Create;
  GProcess := TAtlasTwinProcess.Create(ServerPath);
  GJobs := TAtlasTwinJobs.Create(JobsHost);
  GTimer := TAtlasTwinTicker.Create(cPollMs, PollRun);
  GFlow := TAtlasTwinFlow.Create(Services);
  TAtlasBuildShellTwinWindow.Start(WindowActions);
  GTriggers := TAtlasTwinTriggers.Create(TriggersHost);
  GAutoTimer := TAtlasTwinTicker.Create(cAutoPollMs, PollTrigger);
  GAutoTimer.Enabled := not IsBuildIde;
  GStarted := True;
end;

class procedure TAtlasBuildShellTwin.Stop;
begin
  GStarted := False;
  FreeAndNil(GAutoTimer);
  GTriggers := nil;
  // Das Fenster zuerst: Es ruft den Ablauf. Der Ablauf danach beendet einen laufenden Bau.
  TAtlasBuildShellTwinWindow.Stop;
  GFlow := nil;
  FreeAndNil(GTimer);
  // Erst abbrechen, dann auf die Threads warten.
  if GJobs <> nil then
  begin
    GJobs.Cancel;
  end;
  FreeAndNil(GBackground);
  GJobs := nil;
  GProcess := nil;
  GScript := nil;
end;

class function TAtlasBuildShellTwin.Started: Boolean;
begin
  Result := GStarted;
end;

end.
