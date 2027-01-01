/// <summary>Mehrere Programme gemeinsam debuggen in der IDE: Startverbünde bauen, nacheinander starten und
/// verfolgen.</summary>
/// <remarks>
/// Mehrere Programme gemeinsam debuggen (#867) in der IDE:
/// - Verbünde aus der Projektdatei .atlas ("launchGroups", TAtlasDebugHost.Team;
///   Pfade ab ihrem Ordner). Der aktive Verbund ist persönlich und gilt je
///   Projektgruppe (Atlas.IDE.Debugger.Debug.Hosting.LaunchActive).
/// - Starten (F9 ohne laufende Sitzung, Befehl, Fenster): erst baut Atlas die
///   Projekte, die die IDE als geändert meldet (ShouldBuild), dann startet es
///   sie in Reihenfolge, ein Schritt je Takt (cTickMs): mit Debugger über
///   IOTADebuggerServices.CreateProcess (Parameter aus dem Startprofil bzw. den
///   Startoptionen des Projekts), ohne über CreateProcess von Windows (auch mit
///   Arbeitsordner und Umgebung). Projekt und Startprofil eines Programms mit
///   Debugger bekommt vorher das Ereignisprotokoll, damit es dessen
///   Logdateien mitliest. Danach die Wartebedingung
///   (IAtlasLaunchProbe im Hintergrund, abgelaufen nach Timeout).
/// - Scheitert ein Schritt, hält der Lauf an; eine Rückfrage bietet „Trotzdem
///   weiter“ und „Alle beenden“. Eine Leiste (TAtlasStepsBar) zeigt den Lauf.
/// - Strg+F2 bzw. „Startverbund beenden“: alle Programme des Verbunds enden
///   (Debugger: IOTAProcess.Terminate, sonst TerminateProcess).
/// - Statusfeld: je Programm „läuft“, „angehalten“ oder „beendet“; ein Klick
///   macht den nächsten Prozess des Verbunds zum aktuellen der IDE. Beim Halt
///   nennt die Meldung den Prozess.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LaunchGroups;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Launch,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.StepsBar,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.LaunchActive;

type
  TAtlasIdeLaunchGroups = class
  private
    FDebug: TAtlasDebugContext;
    FEventLog: TAtlasIdeDebugEventLog;
    FLaunchActive: TAtlasIdeLaunchActive;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeLaunchGroups;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeLaunchGroups);
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    THandler = class
    private
      FOwner: TAtlasIdeLaunchGroups;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeLaunchGroups);
      /// <summary>Zeitgeber: gibt den Takt an den Ablauf weiter.</summary>
      procedure Tick(Sender: TObject);
    end;
    /// <summary>Gestartetes Programm des Verbunds.</summary>
  private
    FListener: IAtlasDebugListener;
    FHandler: THandler;
    FTimer: TTimer;
    FMessage: TProc<string>;
    /// <summary>Anzeige in der Statusleiste.</summary>
    FLine: record
      /// <summary>Statusleiste der IDE.</summary>
      Registry: IAtlasStatusRegistry;
      /// <summary>Angemeldeter Eintrag; nil ohne.</summary>
      Item: IAtlasStatusItem;
      /// <summary>Gezeigter Text.</summary>
      Text: string;
    end;
    /// <summary>Laufende oder gerade beendete Startgruppe.</summary>
    FGroupRun: record
      /// <summary>Ablauf; nil ohne.</summary>
      Steps: IAtlasLaunchRun;
      /// <summary>Projektordner.</summary>
      Folder: string;
      /// <summary>Ende des Ablaufs (Ticks).</summary>
      DoneAt: UInt64;
    end;
    FProbe: IAtlasLaunchProbe;
    FBar: TAtlasStepsBar;
    FStarted: TAtlasLaunchStartedList;
    FKnown: TArray<Cardinal>;
    FAsking: Boolean;
    /// <summary>Gibt AText an die Meldungsausgabe.</summary>
    procedure Say(const AText: string);
    /// <summary>Baut die geänderten Projekte des Verbunds AGroup; False, wenn eins fehlt oder ein Bau
    /// scheitert.</summary>
    function BuildChanged(const AGroup: TAtlasLaunchGroup): Boolean;
    /// <summary>Takt: verfolgt den gestarteten Prozess und startet das nächste Projekt, sobald das vorige bereit
    /// ist.</summary>
    procedure Tick;
    /// <summary>Startet das Projekt AIndex des Verbunds, mit oder ohne Debugger.</summary>
    procedure StartItem(AIndex: Integer);
    /// <summary>Merkt die Prozesskennung des zuletzt gestarteten Programms, sobald es erscheint.</summary>
    procedure TrackPid;
    /// <summary>Meldet den Fehler AText und markiert den Ablauf als gescheitert.</summary>
    procedure Fail(const AText: string);
    /// <summary>Fragt nach einem Fehler, ob der Ablauf weitergeht oder abbricht.</summary>
    procedure AskOnFailure;
    /// <summary>Beendet den Ablauf, wenn er lange genug fertig ist, und schließt die Leiste.</summary>
    procedure FinishRun;
    /// <summary>Zeigt die Leiste mit den Schritten des Ablaufs.</summary>
    procedure ShowBar;
    /// <summary>Gibt die Prüfung auf Port und Fenster frei.</summary>
    procedure FreeProbe;
    /// <summary>Aktualisiert den Eintrag in der Statusleiste mit dem Zustand der Programme.</summary>
    procedure UpdateStatus;
    /// <summary>Wechselt im Debugger zum nächsten Prozess des Verbunds.</summary>
    procedure SwitchProcess;
    /// <summary>Läuft noch ein Programm des Verbunds?</summary>
    function AnyRunning: Boolean;
    /// <summary>Zustände aller gestarteten Programme in ihrer Reihenfolge.</summary>
    function StartedStates: TArray<TAtlasLaunchProcessState>;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AEventLog: TAtlasIdeDebugEventLog;
      ALaunchActive: TAtlasIdeLaunchActive);
    /// <summary>Startet die Verbünde mit der Meldungsausgabe AMessage und der Statusleiste ARegistry.</summary>
    procedure Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
    /// <summary>Meldet ab und gibt alles frei.</summary>
    procedure Release;
    /// <summary>Sind die Verbünde gestartet?</summary>
    function Started: Boolean;
    /// <summary>Übernimmt die Farben des IDE-Themas in die Leiste.</summary>
    procedure ThemeChanged;
    /// <summary>Verbünde der Projektdatei; AProblems nennt übergangene Einträge.</summary>
    function Groups(out AProblems: TArray<string>): TAtlasLaunchGroupList;
    /// <summary>Befehl Atlas.LaunchGroups: Fenster „Startverbünde“.</summary>
    procedure ShowWindow;
    /// <summary>Befehl Atlas.LaunchGroupRun: aktiven Verbund starten.</summary>
    procedure RunActive;
    /// <summary>Verbund AName starten.</summary>
    procedure RunGroup(const AName: string);
    /// <summary>Befehl Atlas.LaunchGroupStop: alle Programme des Verbunds beenden.</summary>
    procedure StopAll;
    /// <summary>F9: ohne laufende Sitzung und mit aktivem Verbund diesen starten; False = die IDE startet.</summary>
    function TryRun: Boolean;
    /// <summary>Strg+F2: laufen Programme des Verbunds, alle beenden; False = die IDE beendet.</summary>
    function TryStop: Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  System.Classes,
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Status.Registry,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Debugger.Debug.Contract.Reattach,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Debugger.Debug.Hosting.LaunchGroupsDialog,
  Atlas.IDE.Debugger.Debug.Hosting.SessionTexts,
  Atlas.Plugin.Calls.Optional,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  cStatusId = 'atlas.debug.launchGroups';
  cStatusOrder = 87;
  /// <summary>Takt des Laufs.</summary>
  cTickMs = 100;
  /// <summary>So lange bleibt die Leiste nach dem Ende stehen.</summary>
  cDoneMs = 3000;
  cDoneMark = '✓';
  cFailedMark = '✗';

function NowMs: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

/// <summary>Prozess des Debuggers mit Kennung APid oder nil.</summary>
function DebuggedProcess(APid: Cardinal): IOTAProcess;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if (mServices = nil) or (APid = 0) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ProcessCount - 1 do
  begin
    if mServices.Processes[mIndex].ProcessId = APid then
    begin
      Exit(mServices.Processes[mIndex]);
    end;
  end;
end;

/// <summary>Projektdatei von AItem ab dem Ordner AFolder der Projektdatei .atlas.</summary>
function ProjectPath(const AFolder: string; const AItem: TAtlasLaunchItem): string;
begin
  Result := TAtlasTeamFile.Combine(AFolder, StringReplace(AItem.Project, '/', '\', [rfReplaceAll]));
end;

/// <summary>Parameter, Arbeitsordner und Umgebung aus dem Startprofil bzw. den Startoptionen.</summary>
function StartArguments(ADebug: TAtlasDebugContext; const AItem: TAtlasLaunchItem; const AProject: string;
  out AWorkingDir: string; out AEnvironment: string): string;
var
  mEntry: TAtlasStartProfileEntry;
  mOptions: TAtlasStartOptions;
  mProject: IOTAProject;
begin
  mOptions := Default(TAtlasStartOptions);
  if (AItem.Profile <> '') and TAtlasStartProfiles.Find(TAtlasStartProfiles.ForProject(
    ADebug.Host.StartFolder(), AProject, ADebug.Host.TeamFor(AProject)), AItem.Profile,
    mEntry) then
  begin
    mOptions := TAtlasStartProfiles.OptionsOf(mEntry);
  end
  else
  begin
    mProject := ADebug.Host.FindProject(AProject);
    if mProject <> nil then
    begin
      ADebug.Host.ReadStartOptions(mProject, mOptions);
    end;
  end;
  AWorkingDir := mOptions.WorkingDir;
  AEnvironment := mOptions.Environment;
  Result := mOptions.Parameters;
end;

{ TAtlasIdeLaunchGroups.TListener }

constructor TAtlasIdeLaunchGroups.TListener.Create(AOwner: TAtlasIdeLaunchGroups);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeLaunchGroups.TListener.DebugStopped(AStop: TAtlasDebugStop);
var
  mProcess: IOTAProcess;
  mStarted: TAtlasLaunchStarted;
begin
  FOwner.UpdateStatus;
  mProcess := TAtlasIdeDebugSession.Process;
  // Beim Halt nennt die Meldung den Prozess des Verbunds.
  if (mProcess <> nil) and FOwner.FDebug.RunLogic.Launch.FindDebugged(FOwner.FStarted, mProcess.ProcessId,
    mStarted) then
  begin
    FOwner.Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchStoppedAt,
      [mStarted.Caption, mStarted.Pid]));
  end;
end;

procedure TAtlasIdeLaunchGroups.TListener.DebugResumed;
begin
  FOwner.UpdateStatus;
end;

procedure TAtlasIdeLaunchGroups.TListener.DebugEnded;
begin
  FOwner.UpdateStatus;
end;

{ TAtlasIdeLaunchGroups.THandler }

constructor TAtlasIdeLaunchGroups.THandler.Create(AOwner: TAtlasIdeLaunchGroups);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeLaunchGroups.THandler.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Tick);
end;

{ TAtlasIdeLaunchGroups }

constructor TAtlasIdeLaunchGroups.Create(ADebug: TAtlasDebugContext; AEventLog: TAtlasIdeDebugEventLog;
  ALaunchActive: TAtlasIdeLaunchActive);
begin
  inherited Create;
  FDebug := ADebug;
  FEventLog := AEventLog;
  FLaunchActive := ALaunchActive;
end;

procedure TAtlasIdeLaunchGroups.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

function TAtlasIdeLaunchGroups.BuildChanged(const AGroup: TAtlasLaunchGroup): Boolean;
var
  mItem: TAtlasLaunchItem;
  mProject: IOTAProject;
begin
  for mItem in AGroup.Items do
  begin
    mProject := FDebug.Host.FindProject(ProjectPath(FGroupRun.Folder, mItem));
    if mProject = nil then
    begin
      Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchNotInGroup, [mItem.Caption]));
      Exit(False);
    end;
    if (mProject.ProjectBuilder <> nil) and mProject.ProjectBuilder.ShouldBuild and
      not mProject.ProjectBuilder.BuildProject(cmOTAMake, True, True) then
    begin
      Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchBuildFailed, [mItem.Caption]));
      Exit(False);
    end;
  end;
  Result := True;
end;

procedure TAtlasIdeLaunchGroups.Tick;
var
  mIndex: Integer;
  mWaitingBefore: Boolean;
begin
  if (FGroupRun.Steps = nil) or FAsking then
  begin
    UpdateStatus;
    Exit;
  end;
  TrackPid;
  mWaitingBefore := (FGroupRun.Steps.Current >= 0) and
    (FGroupRun.Steps.State(FGroupRun.Steps.Current) = TAtlasLaunchItemState.Waiting);
  if mWaitingBefore and (FProbe <> nil) then
  begin
    FGroupRun.Steps.Check(NowMs, FProbe.PortOpen, FProbe.WindowFound);
  end
  else if mWaitingBefore then
  begin
    FGroupRun.Steps.Check(NowMs, False, False);
  end;
  if FGroupRun.Steps.Halted then
  begin
    FreeProbe;
    if mWaitingBefore then
    begin
      Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchTimedOut,
        [FGroupRun.Steps.Group.Items[FGroupRun.Steps.Current].Caption]));
    end;
    AskOnFailure;
    Exit;
  end;
  if FGroupRun.Steps.Advance(NowMs, mIndex) then
  begin
    FreeProbe;
    StartItem(mIndex);
  end;
  ShowBar;
  UpdateStatus;
  if FGroupRun.Steps.Finished then
  begin
    FinishRun;
  end;
end;

procedure TAtlasIdeLaunchGroups.StartItem(AIndex: Integer);
var
  mItem: TAtlasLaunchItem;
  mProject: IOTAProject;
  mStarted: TAtlasLaunchStarted;
  mArgs, mDir, mEnvironment: string;
  mPort: Integer;
begin
  mItem := FGroupRun.Steps.Group.Items[AIndex];
  mProject := FDebug.Host.FindProject(ProjectPath(FGroupRun.Folder, mItem));
  mStarted := Default(TAtlasLaunchStarted);
  mStarted.Caption := mItem.Caption;
  mStarted.Debug := mItem.Debug;
  if (mProject <> nil) and (mProject.ProjectOptions <> nil) then
  begin
    mStarted.Exe := mProject.ProjectOptions.TargetName;
  end;
  if (mStarted.Exe = '') or not FileExists(mStarted.Exe) then
  begin
    Fail(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchStartFailed, [mItem.Caption]));
    Exit;
  end;
  mArgs := StartArguments(FDebug, mItem, ProjectPath(FGroupRun.Folder, mItem), mDir, mEnvironment);
  if mItem.Debug then
  begin
    // Die Kennung kennt erst die Prozessliste: neuer Prozess mit diesem Pfad (TrackPid).
    FKnown := FDebug.RunLogic.Reattach.Pids(
      FDebug.RunLogic.Reattach.Named(FDebug.RunLogic.Reattach.NameOf(mStarted.Exe), False));
    FEventLog.ProgramLaunching(ProjectPath(FGroupRun.Folder, mItem), mItem.Profile);
    TAtlasIdeDebugger.Services.CreateProcess(mStarted.Exe, mArgs);
  end
  else
  begin
    mStarted.Pid := FDebug.RunLogic.Launch.StartProgram(mStarted.Exe, mArgs, mDir, mEnvironment);
    if mStarted.Pid = 0 then
    begin
      Fail(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchStartFailed, [mItem.Caption]));
      Exit;
    end;
  end;
  FStarted := FStarted + [mStarted];
  if FDebug.RunLogic.Launch.NeedsProbe(mItem, mPort) then
  begin
    FProbe := FDebug.RunLogic.Launch.NewProbe(mPort, mStarted.Pid);
  end;
  FGroupRun.Steps.Launched(NowMs);
end;

procedure TAtlasIdeLaunchGroups.TrackPid;
var
  mProcess: TAtlasReattachProcess;
  mLast: Integer;
begin
  mLast := High(FStarted);
  if (mLast < 0) or (FStarted[mLast].Pid <> 0) then
  begin
    Exit;
  end;
  if FDebug.RunLogic.Reattach.Arrival(FStarted[mLast].Exe, FDebug.RunLogic.Reattach.Named(
    FDebug.RunLogic.Reattach.NameOf(FStarted[mLast].Exe), False), FKnown, mProcess) then
  begin
    FStarted[mLast].Pid := mProcess.Pid;
    if FProbe <> nil then
    begin
      FProbe.SetPid(mProcess.Pid);
    end;
  end;
end;

procedure TAtlasIdeLaunchGroups.Fail(const AText: string);
begin
  Say(AText);
  FGroupRun.Steps.Fail;
  ShowBar;
end;

procedure TAtlasIdeLaunchGroups.AskOnFailure;
var
  mDialog: TTaskDialog;
  mButton: TTaskDialogBaseButtonItem;
  mContinue: Boolean;
begin
  ShowBar;
  FAsking := True;
  mDialog := TTaskDialog.Create(nil);
  try
    mDialog.Caption := TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchTitle, [FGroupRun.Steps.Group.Name]);
    mDialog.Title := mDialog.Caption;
    mDialog.Text := FGroupRun.Steps.Text(Default(TAtlasLaunchTexts));
    mDialog.CommonButtons := [];
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchContinue);
    mButton.ModalResult := mrRetry;
    mButton := mDialog.Buttons.Add;
    mButton.Caption := TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchStopAll);
    mButton.ModalResult := mrAbort;
    mContinue := mDialog.Execute and (mDialog.ModalResult = mrRetry);
  finally
    mDialog.Free;
    FAsking := False;
  end;
  if FGroupRun.Steps = nil then
  begin
    Exit;
  end;
  if mContinue then
  begin
    FGroupRun.Steps.Proceed;
    Exit;
  end;
  StopAll;
end;

procedure TAtlasIdeLaunchGroups.FinishRun;
begin
  if not FDebug.RunLogic.Launch.DoneLongEnough(FGroupRun.DoneAt, NowMs, cDoneMs) then
  begin
    Exit;
  end;
  FGroupRun.Steps := nil;
  FEventLog.LaunchingDone;
  if FBar <> nil then
  begin
    FBar.Dismiss;
  end;
  // Weiter je Takt nur für das Statusfeld, solange Programme des Verbunds laufen.
  FTimer.Enabled := AnyRunning;
end;

procedure TAtlasIdeLaunchGroups.ShowBar;
var
  mTexts: TAtlasLaunchTexts;
begin
  if FGroupRun.Steps = nil then
  begin
    Exit;
  end;
  if FBar = nil then
  begin
    FBar := TAtlasStepsBar.Create(nil);
  end;
  FBar.Colors := TAtlasIdeStyle.Colors;
  mTexts.Done := cDoneMark;
  mTexts.Failed := cFailedMark;
  mTexts.Starting := TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchStarting);
  mTexts.Waiting := TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchWaiting);
  FBar.ShowSteps(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchTitle, [FGroupRun.Steps.Group.Name]),
    FGroupRun.Steps.Text(mTexts),
    TAtlasStepsBar.ActiveCorner);
end;

procedure TAtlasIdeLaunchGroups.FreeProbe;
begin
  // Die Freigabe wartet auf das Ende ihres Threads und weckt ihn dafür sofort.
  FProbe := nil;
end;

/// <summary>Zustand eines gestarteten Programms: mit Debugger über den Prozess der IDE, sonst über Windows.</summary>
function StartedState(ADebug: TAtlasDebugContext; const AStarted: TAtlasLaunchStarted): TAtlasLaunchProcessState;
var
  mProcess: IOTAProcess;
begin
  if not AStarted.Debug then
  begin
    Exit(ADebug.RunLogic.Launch.StateOf(ADebug.RunLogic.Launch.ProgramRunning(AStarted.Pid), False));
  end;
  mProcess := DebuggedProcess(AStarted.Pid);
  Result := ADebug.RunLogic.Launch.StateOf(mProcess <> nil, (mProcess <> nil) and
    (mProcess.ProcessState in [psStopped, psFault, psResFault, psException]));
end;

{ TAtlasIdeLaunchGroups }

function TAtlasIdeLaunchGroups.StartedStates: TArray<TAtlasLaunchProcessState>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(FStarted));
  for mIndex := 0 to High(FStarted) do
  begin
    Result[mIndex] := StartedState(FDebug, FStarted[mIndex]);
  end;
end;

procedure TAtlasIdeLaunchGroups.UpdateStatus;
var
  mTexts: TAtlasLaunchStateTexts;
  mText: string;
  mLine: TAtlasStatusLine;
begin
  if FLine.Registry = nil then
  begin
    Exit;
  end;
  mTexts.Running := TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchStateRunning);
  mTexts.Paused := TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchStatePaused);
  mTexts.Ended := TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchStateEnded);
  mText := FDebug.RunLogic.Launch.StatusText(FStarted, StartedStates, mTexts);
  if (mText = FLine.Text) and ((FLine.Item <> nil) = (mText <> '')) then
  begin
    Exit;
  end;
  FLine.Text := mText;
  if FLine.Item <> nil then
  begin
    FLine.Registry.Remove(cStatusId);
    FLine.Item := nil;
  end;
  if (mText = '') or not AnyRunning then
  begin
    Exit;
  end;
  mLine := TAtlasStatusLine.Create(FLine.Registry, cStatusId, cStatusOrder,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger, SwitchProcess);
    end);
  FLine.Item := mLine;
  mLine.Update(mText, TAtlasStatusState.Neutral, mText);
  FLine.Registry.Add(FLine.Item);
end;

procedure TAtlasIdeLaunchGroups.SwitchProcess;
var
  mServices: IOTADebuggerServices;
  mCurrent: IOTAProcess;
  mIndex: Integer;
  mCandidates: TArray<IOTAProcess>;
  mPids: TArray<Cardinal>;
  mStarted: TAtlasLaunchStarted;
  mProcess: IOTAProcess;
  mCurrentPid: Cardinal;
begin
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  mCandidates := nil;
  for mStarted in FStarted do
  begin
    mProcess := DebuggedProcess(mStarted.Pid);
    if mStarted.Debug and (mProcess <> nil) then
    begin
      mCandidates := mCandidates + [mProcess];
    end;
  end;
  if mCandidates = nil then
  begin
    Exit;
  end;
  // Nächster Prozess des Verbunds nach dem aktuellen der IDE.
  SetLength(mPids, Length(mCandidates));
  for mIndex := 0 to High(mCandidates) do
  begin
    mPids[mIndex] := mCandidates[mIndex].ProcessId;
  end;
  mCurrent := mServices.CurrentProcess;
  mCurrentPid := 0;
  if mCurrent <> nil then
  begin
    mCurrentPid := mCurrent.ProcessId;
  end;
  mServices.CurrentProcess := mCandidates[FDebug.RunLogic.Launch.NextIndex(mPids, mCurrentPid)];
  UpdateStatus;
end;

function TAtlasIdeLaunchGroups.AnyRunning: Boolean;
begin
  Result := FDebug.RunLogic.Launch.AnyRunning(StartedStates);
end;

procedure TAtlasIdeLaunchGroups.Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
begin
  FMessage := AMessage;
  FLine.Registry := ARegistry;
  if FHandler = nil then
  begin
    FHandler := THandler.Create(Self);
  end;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cTickMs;
    FTimer.OnTimer := FHandler.Tick;
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeLaunchGroups.Release;
begin
  // Regel 3 der Module: Thread, Zeitgeber, Leiste und Statusfeld gehen mit.
  FreeProbe;
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  if (FLine.Registry <> nil) and (FLine.Item <> nil) then
  begin
    FLine.Registry.Remove(cStatusId);
  end;
  FLine.Item := nil;
  FLine.Text := '';
  FLine.Registry := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FHandler);
  FreeAndNil(FBar);
  FGroupRun.Steps := nil;
  FEventLog.LaunchingDone;
  FLaunchActive.Release;
  FMessage := nil;
  FStarted := nil;
  FKnown := nil;
  FGroupRun.Folder := '';
end;

function TAtlasIdeLaunchGroups.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeLaunchGroups.ThemeChanged;
begin
  TAtlasStepsBar.Recolor(FBar, TAtlasIdeStyle.Colors);
end;

function TAtlasIdeLaunchGroups.Groups(out AProblems: TArray<string>): TAtlasLaunchGroupList;
var
  mTeam: TAtlasTeamSettings;
begin
  mTeam := FDebug.Host.Team();
  FGroupRun.Folder := mTeam.Folder;
  Result := FDebug.RunLogic.Launch.Parse(mTeam.LaunchGroups, AProblems);
end;

procedure TAtlasIdeLaunchGroups.ShowWindow;
var
  mProblems: TArray<string>;
  mGroups: TAtlasLaunchGroupList;
  mChosen: string;
begin
  mGroups := Groups(mProblems);
  if mProblems <> nil then
  begin
    Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.LaunchProblems, [string.Join(', ', mProblems)]));
  end;
  case TAtlasLaunchGroupsDialog.Execute(mGroups, FLaunchActive.Name, mChosen) of
    TAtlasLaunchGroupsChoice.Activate:
      FLaunchActive.SetName(mChosen);
    TAtlasLaunchGroupsChoice.Start:
      begin
        FLaunchActive.SetName(mChosen);
        RunGroup(mChosen);
      end;
    TAtlasLaunchGroupsChoice.Edit:
      FDebug.Host.OpenTeamFile();
  end;
end;

procedure TAtlasIdeLaunchGroups.RunActive;
begin
  if FLaunchActive.Name = '' then
  begin
    Say(TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchNoActive));
    Exit;
  end;
  RunGroup(FLaunchActive.Name);
end;

procedure TAtlasIdeLaunchGroups.RunGroup(const AName: string);
var
  mProblems: TArray<string>;
  mGroups: TAtlasLaunchGroupList;
  mIndex: Integer;
begin
  mGroups := Groups(mProblems);
  mIndex := FDebug.RunLogic.Launch.IndexOf(mGroups, AName);
  if mIndex < 0 then
  begin
    Say(TAtlasSessionStrings.Text(TAtlasSessionTextId.LaunchNoActive));
    Exit;
  end;
  if (FGroupRun.Steps <> nil) and not FGroupRun.Steps.Finished then
  begin
    Exit;
  end;
  FreeProbe;
  FGroupRun.Steps := nil;
  FStarted := nil;
  FEventLog.LaunchingDone;
  if not BuildChanged(mGroups[mIndex]) then
  begin
    Exit;
  end;
  FGroupRun.Steps := FDebug.RunLogic.Launch.NewRun(mGroups[mIndex]);
  FGroupRun.DoneAt := 0;
  FTimer.Enabled := True;
  ShowBar;
end;

procedure TAtlasIdeLaunchGroups.StopAll;
var
  mStarted: TAtlasLaunchStarted;
  mProcess: IOTAProcess;
begin
  if FGroupRun.Steps <> nil then
  begin
    FGroupRun.Steps.Cancel;
  end;
  FreeProbe;
  for mStarted in FStarted do
  begin
    if mStarted.Debug then
    begin
      mProcess := DebuggedProcess(mStarted.Pid);
      if mProcess <> nil then
      begin
        mProcess.Terminate;
      end;
    end
    else if mStarted.Pid <> 0 then
    begin
      FDebug.RunLogic.Launch.KillProgram(mStarted.Pid);
    end;
  end;
  ShowBar;
  UpdateStatus;
end;

function TAtlasIdeLaunchGroups.TryRun: Boolean;
begin
  Result := Started and TAtlasDebuggerSettings.Current.DebugLaunchGroups and not FDebug.Session.Active and
    (FLaunchActive.Name <> '');
  if Result then
  begin
    TAtlasGuard.Run(TAtlasFeature.Debugger, RunActive);
  end;
end;

function TAtlasIdeLaunchGroups.TryStop: Boolean;
begin
  Result := Started and TAtlasDebuggerSettings.Current.DebugLaunchGroups and AnyRunning;
  if Result then
  begin
    TAtlasGuard.Run(TAtlasFeature.Debugger, StopAll);
  end;
end;

end.
