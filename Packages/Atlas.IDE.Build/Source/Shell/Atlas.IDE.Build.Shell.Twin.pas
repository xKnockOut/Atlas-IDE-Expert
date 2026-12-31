/// <summary>Bau-Zwilling in der IDE: setzt den Ablauf aus Kopie des Arbeitsstands, Bauprozess, Tests, Anzeige und
/// Auslösern zusammen.</summary>
/// <remarks>
/// Bau-Zwilling (#2303) in der IDE: setzt den Ablauf (Atlas.IDE.Build.Twin.Hosting.Service) mit allem zusammen, was nur
/// die IDE und Windows können: AtlasServer --build als eigener Prozess (Atlas.IDE.Build.Shell.TwinProcess),
/// die Kopie des Arbeitsstands vor dem ersten Ziel und die Tests nach dem Bau (Atlas.IDE.Build.Shell.TwinJobs), Fenster
/// und Statusfeld (Atlas.IDE.Build.Shell.TwinWindow). Ein Zeitgeber fragt während eines Laufs jede Sekunde den Prozess
/// ab und führt die Anzeige nach. Nur im Hauptthread.
/// Auslöser commit und idle (build.twin.trigger): Ein zweiter Zeitgeber fragt alle cAutoPollMs den Stand (Ordner des
/// Projekts, Marke der Arbeitskopie aus .git bzw. .svn, Zahl der Speichervorgänge, Zeit seit der letzten Eingabe,
/// eigener Build oder Debugger) und lässt TAtlasTwinAuto entscheiden. Zu einer neuen Marke fragt
/// TAtlasTwinRevisionWatch im Hintergrund nach Branch und Revision, der nächste Takt entscheidet damit. Ein Lauf auf
/// Befehl gilt auch der Entscheidung als gebaut. Er öffnet das Fenster, ein automatischer nicht: Ihn zeigt nur das
/// Statusfeld. In der Bau-IDE selbst (Tools\Build-Ide.ps1) ruhen die Auslöser, sonst startete sie bei einem neuen
/// Stand eine dritte IDE.</remarks>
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
  Vcl.ExtCtrls,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Twin,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.UserIdle,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.SafeMode,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.IDE.Build.Shell.Matrix,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Shell.TwinJobs,
  Atlas.IDE.Build.Shell.TwinProcess,
  Atlas.IDE.Build.Shell.TwinWindow,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Hosting.Auto,
  Atlas.IDE.Build.Twin.Hosting.Revision,
  Atlas.IDE.Build.Twin.Hosting.Service,
  Atlas.IDE.Build.Twin.Hosting.Texts;

type
  /// <summary>Zeitgeber des Bau-Zwillings mit den beiden Ereignissen.</summary>
  TTwinTimer = class(TTimer)
  public
    /// <summary>Während eines Laufs: fragt den Prozess ab und führt die Anzeige nach.</summary>
    procedure Tick(ASender: TObject);
    /// <summary>Prüft die Auslöser und führt das Alter des letzten Ergebnisses nach.</summary>
    procedure AutoTick(ASender: TObject);
  end;

  /// <summary>Auslöser commit/idle: Einstellung, Entscheidung und Stand der Arbeitskopie.</summary>
  TTwinAutoState = record
    /// <summary>Einstellung, für die Auto gilt.</summary>
    Trigger: TAtlasTwinTrigger;
    /// <summary>Entscheidung; nil vor der ersten Prüfung.</summary>
    Auto: TAtlasTwinAuto;
    /// <summary>Arbeitskopie des Projektordners: Marke, Branch und Revision.</summary>
    Watch: TAtlasTwinRevisionWatch;
    /// <summary>Speichervorgänge seit dem Start.</summary>
    Saves: Integer;
  end;

const
  /// <summary>Ort des Skripts unter dem Projektordner oder einem Ordner darüber.</summary>
  cScriptRelative = 'Tools\Build-Ide.ps1';
  /// <summary>Takt der Anzeige und der Abfrage des Prozesses während eines Laufs.</summary>
  cPollMs = 1000;
  /// <summary>So viele Ordner ab dem Projekt aufwärts sucht FindScript.</summary>
  cMaxFolderLevels = 8;
  /// <summary>Takt, in dem die Auslöser geprüft werden.</summary>
  cAutoPollMs = 5000;
  /// <summary>Ruhezeit für den Auslöser idle: eine Minute ohne Eingabe.</summary>
  cQuietMs = 60000;

var
  /// <summary>Ablauf; nil, solange der Bau-Zwilling aus ist.</summary>
  GService: TAtlasTwinService;
  /// <summary>Takt während eines Laufs.</summary>
  GTimer: TTwinTimer;
  /// <summary>Takt der Auslöser.</summary>
  GAutoTimer: TTwinTimer;
  /// <summary>Stand der Auslöser.</summary>
  GAutoState: TTwinAutoState;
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

/// <summary>Build-Ide.ps1: die Einstellung, sonst Tools\Build-Ide.ps1 im Ordner des Projekts oder darüber.</summary>
function FindScript: string;
var
  mFolder, mCandidate: string;
  mLevel: Integer;
begin
  Result := TAtlasBuildShellSettings.Current.BuildTwinScript;
  if (Result <> '') and FileExists(Result) then
  begin
    Exit;
  end;
  Result := '';
  mFolder := ExtractFilePath(ProjectToBuild);
  for mLevel := 1 to cMaxFolderLevels do
  begin
    if mFolder = '' then
    begin
      Exit;
    end;
    mCandidate := TPath.Combine(mFolder, cScriptRelative);
    if FileExists(mCandidate) then
    begin
      Result := mCandidate;
      Exit;
    end;
    mFolder := ExtractFilePath(ExcludeTrailingPathDelimiter(mFolder));
  end;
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

/// <summary>Startet den Server mit AArguments im Ordner des Projekts.</summary>
function RunServer(const AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean;
begin
  Result := TAtlasBuildShellTwinProcess.Run(ExtractFilePath(ProjectToBuild), AArguments, ADone, AReason);
end;

/// <summary>Bricht ab, was gerade läuft: die Vorbereitung der Kopie, den Bau oder die Tests.</summary>
procedure StopRun;
var
  mReason: string;
begin
  TAtlasBuildShellTwinJobs.Cancel;
  if not TAtlasBuildShellTwinProcess.Kill(mReason) then
  begin
    TAtlasIdeHost.Message(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgStopFailed, [mReason]));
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
  Result.Prepare := TAtlasBuildShellTwinJobs.Prepare;
  Result.Run := RunServer;
  Result.Tests := TestProjects;
  Result.Test := TAtlasBuildShellTwinJobs.RunTests;
  Result.Stop := StopRun;
  Result.Changed := StateChanged;
  Result.Message := HostMessage;
end;

{ TTwinTimer }

/// <summary>Fortschritt des Baus an den Ablauf.</summary>
procedure TakeProgress(AText: string);
begin
  GService.TakeProgress(AText);
end;

/// <summary>Arbeit eines Takts während des Laufs.</summary>
procedure PollRun;
begin
  TAtlasBuildShellTwinProcess.Poll(TakeProgress);
  GService.Tick;
  TAtlasBuildShellTwinWindow.Refresh;
end;

procedure TTwinTimer.Tick(ASender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Build, PollRun);
end;

{ Auslöser commit und idle }

/// <summary>Eigener Build, Compilerprüfung oder Debugger: der Zwilling wartet.</summary>
function OwnIdeBusy: Boolean;
begin
  Result := OwnBuildRuns or TAtlasIdeStartOptions.Debugging;
end;

/// <summary>Arbeitskopie des Projektordners AFolder; ihre Aufrufe enden mit dem Bau-Zwilling.</summary>
function OpenWorkingCopy(AFolder: string): IAtlasVersionControl;
begin
  Result := TAtlasVersionControl.Open(AFolder, TAtlasVcsProvider.Auto, TAtlasVcsProcessRunner.Create);
end;

/// <summary>Die Entscheidung passend zur Einstellung; bei geänderter Einstellung neu, ohne Gedächtnis.</summary>
procedure FollowTriggerSetting;
var
  mTrigger: TAtlasTwinTrigger;
begin
  mTrigger := TAtlasTwinAuto.ParseTrigger(TAtlasBuildShellSettings.Current.BuildTwinTrigger);
  if (GAutoState.Auto <> nil) and (mTrigger = GAutoState.Trigger) then
  begin
    Exit;
  end;
  FreeAndNil(GAutoState.Auto);
  GAutoState.Trigger := mTrigger;
  GAutoState.Auto := TAtlasTwinAuto.Create(mTrigger, cQuietMs);
end;

/// <summary>Was die Entscheidung über einen automatischen Lauf wissen muss.</summary>
function AutoState: TAtlasTwinAutoState;
var
  mIdle: Cardinal;
begin
  Result := Default(TAtlasTwinAutoState);
  GAutoState.Watch.Describe(ExtractFilePath(ProjectToBuild), Result);
  Result.Saves := GAutoState.Saves;
  if TAtlasUserIdle.IdleMs(mIdle) then
  begin
    Result.IdleMs := mIdle;
  end;
  Result.Busy := OwnIdeBusy;
end;

/// <summary>Arbeit eines Takts der Auslöser.</summary>
procedure PollTrigger;
begin
  TAtlasBuildShellTwinWindow.Refresh;
  FollowTriggerSetting;
  if GAutoState.Trigger = TAtlasTwinTrigger.Manual then
  begin
    Exit;
  end;
  if GAutoState.Auto.Poll(AutoState) then
  begin
    GService.Retrigger;
  end;
  GAutoState.Watch.Ask;
end;

procedure TTwinTimer.AutoTick(ASender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Build, PollTrigger);
end;

/// <summary>Startet einen Lauf auf Wunsch des Benutzers und zeigt ihn im Fenster. Der Stand gilt dann auch den
/// Auslösern als gebaut: Sonst bräche der nächste Takt den Lauf ab oder baute denselben Stand noch einmal.</summary>
procedure Build;
var
  mState: TAtlasTwinAutoState;
begin
  // Vor dem Start gelesen: Was sich danach ändert, ist noch nicht gebaut.
  FollowTriggerSetting;
  mState := AutoState;
  if GService.Start then
  begin
    GAutoState.Auto.Remember(mState);
    TAtlasBuildShellTwinWindow.Show;
  end;
end;

/// <summary>Bricht den Lauf ab.</summary>
procedure CancelRun;
begin
  GService.Cancel;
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
  Inc(GAutoState.Saves);
end;

class procedure TAtlasBuildShellTwin.Run;
begin
  if GService = nil then
  begin
    Exit;
  end;
  if GService.Running then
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
  if GService <> nil then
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
  TAtlasBuildShellTwinJobs.Start;
  GTimer := TTwinTimer.Create(nil);
  GTimer.Interval := cPollMs;
  GTimer.OnTimer := GTimer.Tick;
  GTimer.Enabled := False;
  GService := TAtlasTwinService.Create(Services);
  TAtlasBuildShellTwinWindow.Start(WindowActions);
  GAutoState.Watch := TAtlasTwinRevisionWatch.Create(OpenWorkingCopy, TAtlasBuildShellTwinJobs.Background);
  GAutoTimer := TTwinTimer.Create(nil);
  GAutoTimer.Interval := cAutoPollMs;
  GAutoTimer.OnTimer := GAutoTimer.AutoTick;
  GAutoTimer.Enabled := not IsBuildIde;
  GStarted := True;
end;

class procedure TAtlasBuildShellTwin.Stop;
begin
  GStarted := False;
  FreeAndNil(GAutoTimer);
  FreeAndNil(GAutoState.Auto);
  FreeAndNil(GAutoState.Watch);
  GAutoState := Default(TTwinAutoState);
  // Das Fenster zuerst: Es ruft den Ablauf. Der Ablauf danach beendet einen laufenden Bau.
  TAtlasBuildShellTwinWindow.Stop;
  FreeAndNil(GService);
  FreeAndNil(GTimer);
  TAtlasBuildShellTwinJobs.Stop;
  TAtlasBuildShellTwinProcess.Release;
end;

class function TAtlasBuildShellTwin.Started: Boolean;
begin
  Result := GStarted;
end;

end.
