/// <summary>Aufgaben vor dem Start und nach dem Ende des Programms in der IDE: Plan aus dem aktiven Startprofil und
/// Start über den Läufer.</summary>
/// <remarks>
/// Aufgaben vor dem Start und nach dem Ende des Programms (#2300) in der IDE: setzt TAtlasStartLaunch
/// (Atlas.IDE.Build.StartProfiles.Launch) mit dem zusammen, was nur die IDE und der Läufer wissen:
/// - Plan: das aktive Startprofil des aktiven Projekts mit seinen Feldern before und after; keiner, wenn die
///   Projektaufgaben oder taskRunner.startProfiles aus sind, ein Debug-Lauf besteht („Start“ setzt dann nur fort), das
///   Projekt vorübergehende Startparameter hat (Test debuggen, #585) oder kein Profil gilt.
/// - Aufgaben prüfen und starten über den Läufer (Atlas.IDE.Build.Tasks.Runner), mit dem Auslöser in der Kopfzeile.
/// - Der Haken an „Start“ und „Ohne Debugger starten“ (Atlas.IDE.Build.StartProfiles.Hosting.Hook) ruft Intercept; ein
///   fertiger Lauf kommt von Runner.OnFinished (TaskFinished) und wird erst im nächsten Durchgang des Hauptthreads
///   bearbeitet, damit der Start nicht mitten in der Meldung des Läufers beginnt.
/// - Poll kommt vom Takt der Shell (Atlas.IDE.Build.Tasks.Hosting.Ticker, alle 500 ms) und tut nur etwas, solange ein
///   Programm beobachtet wird; erst dann fragt es die Prozessliste.
/// - Ende des Programms: Bei „Start“ (mit Debugger) melden die Prozesse des Debuggers Anfang und Ende
///   (Atlas.ToolsApi.Debugger.ProcessEvents), auch bei einem Programm, das nur Millisekunden läuft. Bei „Ohne Debugger
///   starten“ gibt es kein Ereignis: Von dort an, bis das Programm erscheint (nach dem Übersetzen höchstens 5 s),
///   fragt ein schneller Takt (Atlas.IDE.Build.StartProfiles.Hosting.FastTimer, alle 25 ms) die Prozessliste; ist das
///   Programm da, genügt der Grundtakt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.StartTasks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Runner;

type
  TAtlasBuildShellStartTasks = class
  public
    /// <summary>Haken setzen; AGetRunner liefert den Läufer (nil, solange der Teil Tasks nicht läuft), ASay eine
    /// Meldung in der Meldungsansicht (Gruppe Atlas).</summary>
    class procedure Start(const AGetRunner: TFunc<TAtlasTaskRunner>; const ASay: TProc<string>); static;
    /// <summary>Haken lösen, Wartendes verwerfen.</summary>
    class procedure Stop; static;
    /// <summary>Ein Lauf ist fertig (Runner.OnFinished).</summary>
    class procedure TaskFinished(const ARun: TAtlasTaskRun); static;
    /// <summary>Takt: Ende des Programms prüfen.</summary>
    class procedure Poll; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.IDE.Build.RunningProgram.Plan,
  Atlas.IDE.Build.RunningProgram.Processes,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.StartProfiles.AfterWatch,
  Atlas.IDE.Build.StartProfiles.Coordinator,
  Atlas.IDE.Build.StartProfiles.Launch,
  Atlas.IDE.Build.StartProfiles.Hosting.Hook,
  Atlas.IDE.Build.StartProfiles.Hosting.FastTimer,
  Atlas.IDE.Build.Shell.StartProfiles,
  Atlas.ToolsApi.Debugger.ProcessEvents;

var
  GLaunch: TAtlasStartLaunch;
  GHooks: TAtlasIdeStartHooks;
  GFastTimer: TAtlasIdeStartFastTimer;
  GProcessEvents: TAtlasIdeDebugProcessEvents;

/// <summary>Der Lauf des Läufers, wie der Start ihn braucht.</summary>
function RunEndOf(const ARun: TAtlasTaskRun): TAtlasStartRunEnd;
begin
  Result := Default(TAtlasStartRunEnd);
  Result.Name := ARun.Name;
  Result.Trigger := ARun.Trigger;
  Result.ExitCode := ARun.ExitCode;
  Result.Error := ARun.Error;
  case ARun.Outcome of
    TAtlasTaskOutcome.Finished:
      Result.Outcome := TAtlasStartRunOutcome.Finished;
    TAtlasTaskOutcome.TimedOut:
      Result.Outcome := TAtlasStartRunOutcome.TimedOut;
    TAtlasTaskOutcome.Cancelled:
      Result.Outcome := TAtlasStartRunOutcome.Cancelled;
  else
    Result.Outcome := TAtlasStartRunOutcome.NotRun;
  end;
end;

/// <summary>Gelten Aufgaben für Startprofile gerade (Einstellungen)?</summary>
function TasksEnabled: Boolean;
begin
  Result := TAtlasSettings.Current.TasksEnabled and TAtlasBuildShellSettings.Current.TasksStartProfiles;
end;

/// <summary>Gibt es für diesen Start keine Aufgaben? Nicht mit abgeschalteten Aufgaben, nicht mit Debug-Sitzung
/// („Start“ setzt sie nur fort) und nicht mit vorübergehenden Startparametern (Test debuggen).</summary>
function WithoutTasks: Boolean;
begin
  Result := not TasksEnabled or TAtlasIdeStartOptions.Debugging or (TAtlasIdeStartOptions.TemporaryProject <> '');
end;

/// <summary>Plan für das aktive Startprofil des Projekts AProject; False ohne Profil.</summary>
function PlanOf(const AProject: IOTAProject; out APlan: TAtlasStartPlan): Boolean;
var
  mCoordinator: TAtlasStartProfileCoordinator;
  mEntry: TAtlasStartProfileEntry;
  mName: string;
begin
  APlan := Default(TAtlasStartPlan);
  mCoordinator := TAtlasBuildShellStartProfiles.Coordinator;
  mName := mCoordinator.ActiveName(AProject.FileName);
  Result := (mName <> '') and TAtlasStartProfiles.Find(mCoordinator.Profiles(AProject.FileName), mName, mEntry);
  if not Result then
  begin
    Exit;
  end;
  APlan.Project := AProject.FileName;
  APlan.Profile := mEntry.Profile.Name;
  APlan.Before := mEntry.Profile.Before;
  APlan.After := mEntry.Profile.After;
  APlan.ProgramName := TAtlasStartLaunch.ProgramOf(mEntry.Profile.Host, TAtlasIdeStartOptions.TargetFile(AProject),
    AProject.FileName);
end;

/// <summary>Plan für den Start jetzt; False: das Programm startet wie sonst.</summary>
function ActivePlan(out APlan: TAtlasStartPlan): Boolean;
var
  mProject: IOTAProject;
begin
  APlan := Default(TAtlasStartPlan);
  mProject := nil;
  if not WithoutTasks then
  begin
    mProject := TAtlasIdeStartOptions.ActiveProject;
  end;
  Result := (mProject <> nil) and PlanOf(mProject, APlan);
end;

function NamesOf(const AGetRunner: TFunc<TAtlasTaskRunner>; const AProject: string): TArray<string>;
var
  mRunner: TAtlasTaskRunner;
begin
  Result := nil;
  mRunner := AGetRunner();
  if mRunner <> nil then
  begin
    Result := mRunner.TaskNamesOf(AProject);
  end;
end;

/// <summary>Kennungen der laufenden Prozesse, deren Programm AProgram heißt.</summary>
function PidsOf(const AProgram: string): TArray<Cardinal>;
var
  mProcess: TAtlasRunningProcess;
begin
  Result := nil;
  for mProcess in TAtlasIdeRunningProcesses.Programs do
  begin
    if SameText(mProcess.Name, AProgram) then
    begin
      Result := Result + [mProcess.Pid];
    end;
  end;
end;

/// <summary>Übersetzt die IDE gerade (die Compile-Ereignisse zählen Build, Make und Prüfung)?</summary>
function Compiling: Boolean;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  Result := (mEvents <> nil) and mEvents.Compiling;
end;

/// <summary>Takt des schnellen Zeitgebers: Programmende prüfen; True, solange der schnelle Takt nötig ist.</summary>
function FastTick: Boolean;
begin
  Result := False;
  if GLaunch <> nil then
  begin
    GLaunch.Poll;
    Result := (GLaunch <> nil) and GLaunch.FastWatching;
  end;
end;

/// <summary>Schnellen Takt einschalten, wenn der Wächter ein Programm ohne Debugger erwartet.</summary>
procedure StartFastWatch;
begin
  if (GFastTimer <> nil) and (GLaunch <> nil) and GLaunch.FastWatching then
  begin
    GFastTimer.Start;
  end;
end;

function WatchHost: TAtlasStartAfterHost;
begin
  Result := Default(TAtlasStartAfterHost);
  Result.Pids := PidsOf;
  Result.Busy := Compiling;
end;

function LaunchHost(const AGetRunner: TFunc<TAtlasTaskRunner>; const ASay: TProc<string>): TAtlasStartLaunchHost;
begin
  Result := Default(TAtlasStartLaunchHost);
  Result.Plan := ActivePlan;
  Result.TaskExists :=
    function(const AProject, AName: string): Boolean
    var
      mName: string;
    begin
      Result := False;
      for mName in NamesOf(AGetRunner, AProject) do
      begin
        Result := Result or SameText(mName, AName);
      end;
    end;
  Result.RunTask :=
    function(const AProject, AName, ATrigger: string; out AReason: string): Boolean
    var
      mRunner: TAtlasTaskRunner;
    begin
      AReason := '';
      mRunner := AGetRunner();
      // F-13: Aufgaben des Startprofils starten von selbst, also nur mit Zustimmung des Benutzers.
      Result := (mRunner <> nil) and mRunner.RunInProject(AProject, AName, ATrigger, AReason,
        TAtlasTaskTrustKind.StartProfile);
    end;
  Result.Proceed :=
    procedure(ADebugger: Boolean)
    begin
      // Der schnelle Takt läuft schon vor der Aktion, denn das Übersetzen und der Start laufen innerhalb von ihr.
      StartFastWatch;
      if GHooks <> nil then
      begin
        GHooks.Proceed(ADebugger);
      end;
    end;
  Result.Say := ASay;
  Result.Watch := WatchHost;
end;

{ TAtlasBuildShellStartTasks }

class procedure TAtlasBuildShellStartTasks.Start(const AGetRunner: TFunc<TAtlasTaskRunner>;
  const ASay: TProc<string>);
begin
  GLaunch := TAtlasStartLaunch.Create(LaunchHost(AGetRunner, ASay));
  GFastTimer := TAtlasIdeStartFastTimer.Create(FastTick);
  GProcessEvents := TAtlasIdeDebugProcessEvents.Create(
    procedure(APid: Cardinal)
    begin
      if GLaunch <> nil then
      begin
        GLaunch.DebugProcessCreated(APid);
      end;
    end,
    procedure(APid: Cardinal)
    begin
      if GLaunch <> nil then
      begin
        GLaunch.DebugProcessDestroyed(APid);
      end;
    end);
  GHooks := TAtlasIdeStartHooks.Create(
    TAtlasIdeStartOptions.FindAction(True), TAtlasIdeStartOptions.FindAction(False),
    procedure(ADebugger: Boolean)
    begin
      GLaunch.Intercept(ADebugger);
    end);
end;

class procedure TAtlasBuildShellStartTasks.Stop;
begin
  FreeAndNil(GProcessEvents);
  FreeAndNil(GFastTimer);
  FreeAndNil(GHooks);
  FreeAndNil(GLaunch);
end;

class procedure TAtlasBuildShellStartTasks.TaskFinished(const ARun: TAtlasTaskRun);
var
  mRun: TAtlasStartRunEnd;
begin
  if GLaunch = nil then
  begin
    Exit;
  end;
  mRun := RunEndOf(ARun);
  // Immer eingereiht: Der Start beginnt nach der Meldung des Läufers, nicht mitten in ihr.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tasks,
    procedure
    begin
      if GLaunch <> nil then
      begin
        GLaunch.TaskFinished(mRun);
      end;
    end);
end;

class procedure TAtlasBuildShellStartTasks.Poll;
begin
  if GLaunch <> nil then
  begin
    GLaunch.Poll;
  end;
end;

end.
