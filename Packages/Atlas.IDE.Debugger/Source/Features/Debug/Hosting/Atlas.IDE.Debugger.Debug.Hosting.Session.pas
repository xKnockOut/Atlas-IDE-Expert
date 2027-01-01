/// <summary>Debug-Sitzung der IDE für alle Debugger-Funktionen von Atlas (#517 und folgende): ein Notifier für alle,
/// die Ereignisse gehen an angemeldete Zuhörer.</summary>
/// <remarks>
/// Debug-Sitzung der IDE für alle Debugger-Funktionen von Atlas (#517 und
/// folgende): ein IOTADebuggerNotifier für alle, die Ereignisse gehen an
/// angemeldete Zuhörer.
///   - Gestartet: erster Prozess angelegt (ProcessCreated). Projekt,
///     Konfiguration und Plattform des Starts merkt BeforeProgramLaunch (#840),
///     dazu die Projektoptionen TAtlasDebugLaunch.cOptionNames dieser Konfiguration: Wechselt
///     der Anwender danach die Konfiguration, gilt für den laufenden Prozess
///     weiter der Stand beim Start.
///   - Angehalten: ProcessStateChanged mit psStopped (Haltepunkt, Schritt,
///     Pause), psException (Sprach-Exception) bzw. psFault/psResFault
///     (Exception des Betriebssystems, etwa Zugriffsverletzung).
///   - Fortgesetzt: psRunning nach einem Halt.
///   - Beendet: letzter Prozess abgebaut (ProcessDestroyed).
///   - Haltepunkte geändert (#863): Zuhörer mit IAtlasIdeDebugBreakpointListener
///     erfahren im Notifier, dass Haltepunkte angelegt, gelöscht oder geändert
///     wurden, und lesen später neu.
///   - Vor dem Start: Zuhörer, die IAtlasIdeDebugLaunchCheck können, fragt
///     BeforeProgramLaunch der Reihe nach (#577: Haltepunkte prüfen); lehnt
///     einer ab, startet die IDE nicht. Nur hier läuft ein Zuhörer im Notifier
///     selbst: Es gibt noch keinen Prozess, und nur hier lässt sich der Start
///     anhalten. Fehler darin lassen den Start zu. Wie es ausging, erfahren
///     Zuhörer mit IAtlasIdeDebugLaunchListener (LaunchDecided).
/// Die Phasen selbst (Prozesse zählen, Halt, Weiterlaufen, Ende, Filter, Zuhörer)
/// stehen ohne Open Tools API in TAtlasDebugPhases (Atlas.IDE.Debugger.Debug.Internals.Phases) und
/// sind dort getestet. Diese Unit verbindet sie mit der IDE: Der Notifier übersetzt
/// IOTAProcess.ProcessState in TAtlasDebugProcessState, das Ziel aus UseAdapters
/// (Atlas.IDE.Debugger.Debug.Hosting.SessionTargetAdapter) beantwortet die Fragen der Phasen
/// über IOTADebuggerServices, ein Zeitgeber liefert den Tick
/// nach der Benachrichtigung des Debuggers, und jeder Zuhörer läuft unter der
/// Sicherung (Feature Debugger, #493).
/// Ein Halt, den der Filter (SetStopFilter) erledigt, etwa ein Haltepunkt der Herkunft eingereihter Methoden (#859),
/// der den Stapel merkt und gleich fortsetzt, erreicht die Zuhörer nicht, auch nicht das Weiterlaufen danach.
/// Laufzeit vor einem Halt (#579): Die Phasen zählen mit einer Uhr in Mikrosekunden (TStopwatch), wie lange der
/// Prozess vor dem gemeldeten Halt lief (RunTimeBeforeStop).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Session;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Session,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.Services;

type
  /// <summary>Grund eines Halts (aus Atlas.IDE.Debugger.Debug.Contract).</summary>
  TAtlasDebugStop = Atlas.IDE.Debugger.Debug.Contract.TAtlasDebugStop;
  /// <summary>Filter für Halte (aus Atlas.IDE.Debugger.Debug.Contract).</summary>
  TAtlasIdeDebugStopFilter = TAtlasDebugStopFilter;

  {$SCOPEDENUMS ON}
  /// <summary>Ergebnis beim Lesen des Aufrufstapels: Ready, Wait (der Debugger liefert ihn später, LLDB), None.
  /// </summary>
  TAtlasDebugStackRead = (Ready, Wait, None);
  {$SCOPEDENUMS OFF}

  /// <summary>Zusatz eines Zuhörers: Vor dem Start einer Debug-Sitzung gefragt (im Notifier, kein Prozess).
  /// </summary>
  IAtlasIdeDebugLaunchCheck = interface
    ['{3B7E91D2-5C4A-4F08-A6E3-8D2F1B07C95E}']
    /// <summary>False verhindert den Start von AProject.</summary>
    function AllowLaunch(const AProject: IOTAProject): Boolean;
  end;

  /// <summary>Zusatz eines Zuhörers: erfährt vor dem Start einer Debug-Sitzung, ob alle Prüfungen ihn erlauben.
  /// </summary>
  IAtlasIdeDebugLaunchListener = interface
    ['{5E0C7A94-31DB-4C62-9F58-B7A1D3E6428C}']
    /// <summary>ALaunches: Die IDE startet das Programm jetzt; False, wenn eine Prüfung abgelehnt hat.</summary>
    procedure LaunchDecided(ALaunches: Boolean);
  end;

  /// <summary>Zusatz eines Zuhörers: Quelltext-Haltepunkte angelegt, gelöscht oder geändert (#863). Läuft im
  /// Notifier; der Zuhörer merkt sich nur, dass er neu lesen muss.</summary>
  IAtlasIdeDebugBreakpointListener = interface
    ['{9C3D5E71-2A4B-4F86-B1E0-7D58C2A94F13}']
    /// <summary>Haltepunkte wurden hinzugefügt, gelöscht oder geändert.</summary>
    procedure BreakpointsChanged;
  end;

  /// <summary>Womit das Programm gestartet wurde; '' = unbekannt.</summary>
  TAtlasDebugLaunch = record
  public const
    /// <summary>Beim Start festgehaltene Projektoptionen (#840): Debug-Informationen, lokale Symbole,
    /// Optimierung, Debug-DCUs.</summary>
    cOptionNames: array[0..3] of string = ('DCC_DebugInformation', 'DCC_LocalDebugSymbols', 'DCC_Optimize',
      'DCC_DebugDCUs');
  public
    /// <summary>Projekt (.dproj).</summary>
    Project: string;
    /// <summary>Konfiguration, etwa Debug.</summary>
    Configuration: string;
    /// <summary>Plattform, etwa Win64.</summary>
    Target: string;
    /// <summary>Werte zu cOptionNames.</summary>
    Values: array[0..3] of string;
    /// <summary>Wert der Projektoption AName (aus cOptionNames) beim Start; '' = unbekannt oder Vorgabe.</summary>
    function Value(const AName: string): string;
  end;

  /// <summary>Debug-Sitzung der IDE: Notifier, Zuhörer, Startwerte und Zugriff auf Prozess, Thread und Stapel.
  /// </summary>
  TAtlasIdeDebugSession = class
  private
    FServices: TAtlasDebugServices;
    /// <summary>Halt, an dem der zuletzt gestartete Schritt endet; Session 0 ohne Schritt.</summary>
    FStepEnd: TAtlasDebugStopId;
    /// <summary>Zuhörer mit IAtlasIdeDebugBreakpointListener benachrichtigen (#863).</summary>
    procedure NotifyBreakpointsChanged;
    /// <summary>Zuhörer mit IAtlasIdeDebugLaunchListener über den Ausgang der Prüfungen benachrichtigen.</summary>
    procedure NotifyLaunchDecided(ALaunches: Boolean);
  private type
    TNotifier = class(TNotifierObject, IOTADebuggerNotifier, IOTADebuggerNotifier90)
    private
      FOwner: TAtlasIdeDebugSession;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugSession);
      { IOTADebuggerNotifier }
      /// <summary>Prozess gestartet: an die Phasen melden.</summary>
      procedure ProcessCreated(const Process: IOTAProcess);
      /// <summary>Prozess beendet: an die Phasen melden.</summary>
      procedure ProcessDestroyed(const Process: IOTAProcess);
      /// <summary>Haltepunkt hinzugefügt: Zuhörer der Haltepunkte benachrichtigen.</summary>
      procedure BreakpointAdded(const Breakpoint: IOTABreakpoint);
      /// <summary>Haltepunkt gelöscht: Zuhörer der Haltepunkte benachrichtigen.</summary>
      procedure BreakpointDeleted(const Breakpoint: IOTABreakpoint);
      { IOTADebuggerNotifier90 }
      /// <summary>Haltepunkt geändert: Zuhörer der Haltepunkte benachrichtigen.</summary>
      procedure BreakpointChanged(const Breakpoint: IOTABreakpoint);
      /// <summary>Ohne Wirkung; der Zustand kommt über ProcessStateChanged.</summary>
      procedure CurrentProcessChanged(const Process: IOTAProcess);
      /// <summary>Zustand des Prozesses geändert: an die Phasen melden.</summary>
      procedure ProcessStateChanged(const Process: IOTAProcess);
      /// <summary>Vor dem Start: Projekt, Konfiguration und Plattform merken; False, wenn eine Prüfung
      /// (AllowLaunch) den Start ablehnt.</summary>
      function BeforeProgramLaunch(const Project: IOTAProject): Boolean;
      /// <summary>Ohne Wirkung.</summary>
      procedure ProcessMemoryChanged;
    end;
  private
    FNotifierIndex: Integer;
    FTarget: IAtlasDebugTarget;
    FNewEvaluator: TAtlasDebugEvaluatorFactory;
    FPhases: IAtlasDebugPhases;
    FLaunch: TAtlasDebugLaunch;
    // Meldet einen Halt nach dem Notifier. Ein Zeitgeber statt ForceQueue: Er feuert auch in der Nachrichtenschleife
    // des Exception-Dialogs der IDE, die Warteschlange erst nach dessen Schließen (#783: Dialog erkennen).
    FTicker: TObject;
    /// <summary>Phasen der Sitzung; beim ersten Aufruf angelegt.</summary>
    function Phases: IAtlasDebugPhases;
    /// <summary>Zuhörer mit IAtlasIdeDebugLaunchCheck fragen; False, wenn einer ablehnt.</summary>
    function AllowLaunch(const AProject: IOTAProject): Boolean;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(AServices: TAtlasDebugServices);
    /// <summary>Meldet den Notifier ab, falls noch ein Zuhörer angemeldet war.</summary>
    destructor Destroy; override;
    /// <summary>Adapter der Sitzung; setzt die Komposition des Moduls bei der Anmeldung, vor jedem Teil, und beim
    /// Abmelden mit nil: ATarget ist der Debugger der IDE für die Phasen
    /// (Atlas.IDE.Debugger.Debug.Hosting.SessionTargetAdapter), ANewEvaluator die Fabrik der Auswertungen im
    /// angehaltenen Thread (TAtlasIdeDebugThreadEvaluator).</summary>
    procedure UseAdapters(ATarget: IAtlasDebugTarget; const ANewEvaluator: TAtlasDebugEvaluatorFactory);
    /// <summary>Neue Auswertung im angehaltenen Thread über die Fabrik.</summary>
    function NewEvaluator: IAtlasDebugEvaluator;
    /// <summary>Tick der Phasen nach der Benachrichtigung des Debuggers anfordern (Zeitgeber, nicht ForceQueue).
    /// </summary>
    procedure RequestTick;
    /// <summary>Notifier anmelden; mehrfacher Aufruf schadet nicht.</summary>
    procedure Start;
    /// <summary>Notifier abmelden, Zuhörer vergessen; RemoveListener ruft es beim letzten Zuhörer.</summary>
    procedure Stop;
    /// <summary>Meldet AListener für die Ereignisse der Sitzung an.</summary>
    procedure AddListener(const AListener: IAtlasDebugListener);
    /// <summary>Meldet AListener ab; ohne Zuhörer endet die Sitzung.</summary>
    procedure RemoveListener(const AListener: IAtlasDebugListener);
    /// <summary>Filter für Halte ohne Namen setzen (nil = keiner).</summary>
    procedure SetStopFilter(const AFilter: TAtlasIdeDebugStopFilter);
    /// <summary>Filter für Halte unter AName (neben dem ohne Namen); nil entfernt ihn.</summary>
    procedure SetNamedStopFilter(const AName: string; const AFilter: TAtlasIdeDebugStopFilter);
    /// <summary>Läuft eine Debug-Sitzung (mindestens ein Prozess)?</summary>
    function Active: Boolean;
    /// <summary>Aktueller Prozess der IDE oder nil.</summary>
    class function Process: IOTAProcess; static;
    /// <summary>Aktueller Thread, wenn der Prozess angehalten ist (psStopped, psFault, psResFault,
    /// psException); sonst nil.</summary>
    class function StoppedThread: IOTAThread; static;
    /// <summary>Halt Nummer n der Sitzung (zählt jeden gemeldeten Halt); 0 vor dem ersten.</summary>
    function StopCount: Integer;
    /// <summary>Ein Schritt beginnt (auch „Bis zum Cursor“). RunMode meldet die von Atlas selbst.</summary>
    procedure StepStarted;
    /// <summary>Endete am zuletzt gezählten Halt ein Schritt (TAtlasDebugStopId.StepEnd)?</summary>
    function AfterStep: Boolean;
    /// <summary>Nummer der Sitzung (IAtlasDebugPhases.SessionNumber); 0 vor der ersten. Ändert sie sich, gilt nichts
    /// mehr, was je Sitzung gemerkt ist.</summary>
    function SessionNumber: Integer;
    /// <summary>Laufzeit in Mikrosekunden vor dem zuletzt gemeldeten Halt (#579), ohne angehaltene Zeit; 0 ohne.
    /// </summary>
    function RunTimeBeforeStop: Int64;
    /// <summary>Womit das Programm der Sitzung gestartet wurde.</summary>
    property Launch: TAtlasDebugLaunch read FLaunch;
    /// <summary>Um eigene Auswertungen: Zustandswechsel dazwischen werden nicht gemeldet.</summary>
    procedure BeginInternal;
    /// <summary>Ende einer Auswertung durch Atlas selbst.</summary>
    procedure EndInternal;
    /// <summary>Nach EndInternal: Der Aufruf der Auswertung hielt selbst an (Exception, Haltepunkt) und kommt nicht
    /// zurück; diesen Halt melden.</summary>
    procedure CatchUpStop;
    /// <summary>Bis zu AMax Rahmen des Aufrufstapels von AThread (oberster zuerst).</summary>
    class function ReadStack(const AThread: IOTAThread; AMax: Integer;
      out AFrames: TAtlasDebugFrames): TAtlasDebugStackRead; static;
    /// <summary>Anzahl der Rahmen des Aufrufstapels von AThread, ohne sie zu lesen (Schrittfilter #850: Ist der
    /// Schritt in eine neue Routine gegangen?).</summary>
    class function StackDepth(const AThread: IOTAThread; out ADepth: Integer): TAtlasDebugStackRead; static;
    /// <summary>Name des Threads ('' ohne).</summary>
    class function ThreadName(const AThread: IOTAThread): string; static;
    /// <summary>Prozess fortsetzen (F9); False ohne angehaltenen Prozess.</summary>
    function Resume: Boolean;
    /// <summary>Prozess mit ARunMode fortsetzen (etwa ormRunUntilReturn, #578); False ohne angehaltenen Prozess.
    /// </summary>
    function RunMode(ARunMode: TOTARunMode): Boolean;
  end;

/// <summary>Zustand der Open Tools API für die Phasen.</summary>
function DebugPhaseState(AState: TOTAProcessState): TAtlasDebugProcessState;

implementation

uses
  System.Math,
  System.Diagnostics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Debugger.Services;

function IsStoppedState(AState: TOTAProcessState): Boolean;
begin
  Result := AState in [psStopped, psFault, psResFault, psException];
end;

{ TAtlasDebugLaunch }

function TAtlasDebugLaunch.Value(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := Low(cOptionNames) to High(cOptionNames) do
  begin
    if SameText(cOptionNames[mIndex], AName) then
    begin
      Exit(Values[mIndex]);
    end;
  end;
end;

{ TAtlasIdeDebugSession }

constructor TAtlasIdeDebugSession.Create(AServices: TAtlasDebugServices);
begin
  inherited Create;
  FServices := AServices;
end;

destructor TAtlasIdeDebugSession.Destroy;
begin
  Stop;
  inherited Destroy;
end;

function DebugPhaseState(AState: TOTAProcessState): TAtlasDebugProcessState;
begin
  case AState of
    psRunning:
      Result := TAtlasDebugProcessState.Running;
    psStopped:
      Result := TAtlasDebugProcessState.Stopped;
    psException:
      Result := TAtlasDebugProcessState.Exception;
    psFault, psResFault:
      Result := TAtlasDebugProcessState.Fault;
  else
    Result := TAtlasDebugProcessState.Other;
  end;
end;

type
  /// <summary>Takt nach einem Halt mit seinem Zeitgeber.</summary>
  TStopTicker = class
  private
    FOwner: TAtlasIdeDebugSession;
    FTimer: TTimer;
    /// <summary>Hält den Zeitgeber an und meldet den Takt an die Phasen.</summary>
    procedure Elapsed;
    procedure Tick(Sender: TObject);
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeDebugSession);
    destructor Destroy; override;
    /// <summary>Ein Takt, sobald die Nachrichtenschleife läuft.</summary>
    procedure Arm;
  end;

/// <summary>Monotone Uhr in Mikrosekunden für die Laufzeit (#579); ohne Überlauf bei langer Laufzeit des Rechners.
/// </summary>
function MicrosecondsNow: Int64;
const
  cMicrosPerSecond = 1000000;
var
  mStamp, mFrequency: Int64;
begin
  mStamp := TStopwatch.GetTimeStamp;
  mFrequency := TStopwatch.Frequency;
  Result := 0;
  if mFrequency > 0 then
  begin
    Result := (mStamp div mFrequency) * cMicrosPerSecond + ((mStamp mod mFrequency) * cMicrosPerSecond) div mFrequency;
  end;
end;

{ TStopTicker }

constructor TStopTicker.Create(AOwner: TAtlasIdeDebugSession);
begin
  inherited Create;
  FOwner := AOwner;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := 1;
  FTimer.OnTimer := Tick;
end;

destructor TStopTicker.Destroy;
begin
  FreeAndNil(FTimer);
  inherited Destroy;
end;

procedure TStopTicker.Arm;
begin
  FTimer.Enabled := True;
end;

procedure TStopTicker.Elapsed;
begin
  FTimer.Enabled := False;
  // Als Letztes: Ein Zuhörer darf die Sitzung beenden, und die gibt diesen Takt frei.
  FOwner.Phases.Tick;
end;

procedure TStopTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, Elapsed);
end;

{ TAtlasIdeDebugSession }

procedure TAtlasIdeDebugSession.NotifyBreakpointsChanged;
begin
  Phases.Notify(
    procedure(AListener: IAtlasDebugListener)
    var
      mBreakpoints: IAtlasIdeDebugBreakpointListener;
    begin
      if Supports(AListener, IAtlasIdeDebugBreakpointListener, mBreakpoints) then
      begin
        mBreakpoints.BreakpointsChanged;
      end;
    end);
end;

procedure TAtlasIdeDebugSession.NotifyLaunchDecided(ALaunches: Boolean);
begin
  Phases.Notify(
    procedure(AListener: IAtlasDebugListener)
    var
      mLaunch: IAtlasIdeDebugLaunchListener;
    begin
      if Supports(AListener, IAtlasIdeDebugLaunchListener, mLaunch) then
      begin
        mLaunch.LaunchDecided(ALaunches);
      end;
    end);
end;

{ TAtlasIdeDebugSession.TNotifier }

constructor TAtlasIdeDebugSession.TNotifier.Create(AOwner: TAtlasIdeDebugSession);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugSession.TNotifier.ProcessCreated(const Process: IOTAProcess);
begin
  FOwner.Phases.ProcessCreated;
end;

procedure TAtlasIdeDebugSession.TNotifier.ProcessDestroyed(const Process: IOTAProcess);
begin
  FOwner.Phases.ProcessDestroyed;
end;

procedure TAtlasIdeDebugSession.TNotifier.BreakpointAdded(const Breakpoint: IOTABreakpoint);
begin
  FOwner.NotifyBreakpointsChanged;
end;

procedure TAtlasIdeDebugSession.TNotifier.BreakpointDeleted(const Breakpoint: IOTABreakpoint);
begin
  FOwner.NotifyBreakpointsChanged;
end;

procedure TAtlasIdeDebugSession.TNotifier.BreakpointChanged(const Breakpoint: IOTABreakpoint);
begin
  FOwner.NotifyBreakpointsChanged;
end;

procedure TAtlasIdeDebugSession.TNotifier.CurrentProcessChanged(const Process: IOTAProcess);
begin
end;

procedure TAtlasIdeDebugSession.TNotifier.ProcessStateChanged(const Process: IOTAProcess);
begin
  if Process <> nil then
  begin
    FOwner.Phases.StateChanged(DebugPhaseState(Process.ProcessState));
  end;
end;

function TAtlasIdeDebugSession.TNotifier.BeforeProgramLaunch(const Project: IOTAProject): Boolean;
var
  mOptions: IOTAProjectOptionsConfigurations;
  mIndex: Integer;
begin
  // Merkwerte verhindern den Start nie; ablehnen kann nur eine Prüfung (AllowLaunch).
  Result := True;
  try
    FOwner.FLaunch.Project := '';
    FOwner.FLaunch.Configuration := '';
    FOwner.FLaunch.Target := '';
    for mIndex := Low(FOwner.FLaunch.Values) to High(FOwner.FLaunch.Values) do
    begin
      FOwner.FLaunch.Values[mIndex] := '';
    end;
    if Project = nil then
    begin
      Exit;
    end;
    FOwner.FLaunch.Project := Project.FileName;
    FOwner.FLaunch.Target := Project.CurrentPlatform;
    if Supports(Project.ProjectOptions, IOTAProjectOptionsConfigurations, mOptions) and
      (mOptions.ActiveConfiguration <> nil) then
    begin
      FOwner.FLaunch.Configuration := mOptions.ActiveConfiguration.Name;
    end;
    for mIndex := Low(TAtlasDebugLaunch.cOptionNames) to High(TAtlasDebugLaunch.cOptionNames) do
    begin
      FOwner.FLaunch.Values[mIndex] := Trim(FOwner.FServices.Host.ConfigurationValue(Project,
        FOwner.FLaunch.Configuration, FOwner.FLaunch.Target,
        TAtlasDebugLaunch.cOptionNames[mIndex]));
    end;
  except
    // Nur Merkwerte; der Start geht in jedem Fall weiter, der Grund steht im Protokoll.
    on E: Exception do
      TAtlasGuard.Log('Debugsitzung: Startwerte fehlen: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
  end;
  if Project <> nil then
  begin
    Result := FOwner.AllowLaunch(Project);
    FOwner.NotifyLaunchDecided(Result);
  end;
end;

procedure TAtlasIdeDebugSession.TNotifier.ProcessMemoryChanged;
begin
end;

{ TAtlasIdeDebugSession }

procedure TAtlasIdeDebugSession.UseAdapters(ATarget: IAtlasDebugTarget;
  const ANewEvaluator: TAtlasDebugEvaluatorFactory);
begin
  // Die Phasen behalten ihr Ziel bis zum Entladen der Unit.
  FTarget := ATarget;
  FNewEvaluator := ANewEvaluator;
end;

function TAtlasIdeDebugSession.NewEvaluator: IAtlasDebugEvaluator;
begin
  Result := FNewEvaluator();
end;

function TAtlasIdeDebugSession.Phases: IAtlasDebugPhases;
begin
  // Bleibt bis zum Entladen der Unit: Stop darf aus einem Zuhörer kommen, während Phases benachrichtigt.
  if FPhases = nil then
  begin
    Assert(FTarget <> nil);
    FPhases := FServices.StopLogic.Session.NewPhases(FTarget);
    FPhases.Clock := MicrosecondsNow;
  end;
  Result := FPhases;
end;

procedure TAtlasIdeDebugSession.RequestTick;
begin
  if FTicker = nil then
  begin
    FTicker := TStopTicker.Create(Self);
  end;
  TStopTicker(FTicker).Arm;
end;

function TAtlasIdeDebugSession.AllowLaunch(const AProject: IOTAProject): Boolean;
var
  mListener: IAtlasDebugListener;
  mCheck: IAtlasIdeDebugLaunchCheck;
begin
  Result := True;
  for mListener in Phases.Listeners do
  begin
    if not Supports(mListener, IAtlasIdeDebugLaunchCheck, mCheck) then
    begin
      Continue;
    end;
    try
      if not mCheck.AllowLaunch(AProject) then
      begin
        Exit(False);
      end;
    except
      // Ein Fehler in der Prüfung darf den Start nicht verhindern.
      on E: Exception do
        TAtlasGuard.Log(Format('Launch check failed: %s: %s', [E.ClassName, TAtlasGuard.MessageText(E.Message)]));
    end;
  end;
end;

procedure TAtlasIdeDebugSession.Start;
var
  mServices: IOTADebuggerServices;
  mNotifier: IOTADebuggerNotifier;
begin
  if FNotifierIndex > 0 then
  begin
    Exit;
  end;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  // Index + 1, damit 0 „nicht angemeldet“ heißt.
  mNotifier := TNotifier.Create(Self);
  FNotifierIndex := mServices.AddNotifier(mNotifier) + 1;
  Phases.Attach;
end;

procedure TAtlasIdeDebugSession.Stop;
var
  mServices: IOTADebuggerServices;
begin
  if FNotifierIndex > 0 then
  begin
    mServices := TAtlasIdeDebugger.Services;
    if mServices <> nil then
    begin
      mServices.RemoveNotifier(FNotifierIndex - 1);
    end;
    FNotifierIndex := 0;
  end;
  FreeAndNil(FTicker);
  if FPhases <> nil then
  begin
    FPhases.Reset;
  end;
end;

procedure TAtlasIdeDebugSession.AddListener(const AListener: IAtlasDebugListener);
begin
  Phases.AddListener(AListener);
end;

procedure TAtlasIdeDebugSession.RemoveListener(const AListener: IAtlasDebugListener);
begin
  if FPhases = nil then
  begin
    Exit;
  end;
  FPhases.RemoveListener(AListener);
  // Ohne Zuhörer braucht Atlas keinen Notifier beim Debugger: Der letzte meldet ihn ab.
  if FPhases.ListenerCount = 0 then
  begin
    Stop;
  end;
end;

procedure TAtlasIdeDebugSession.SetStopFilter(const AFilter: TAtlasIdeDebugStopFilter);
begin
  Phases.SetStopFilter(AFilter);
end;

procedure TAtlasIdeDebugSession.SetNamedStopFilter(const AName: string;
  const AFilter: TAtlasIdeDebugStopFilter);
begin
  Phases.SetNamedStopFilter(AName, AFilter);
end;

function TAtlasIdeDebugSession.Active: Boolean;
begin
  Result := (FPhases <> nil) and FPhases.Active;
end;

class function TAtlasIdeDebugSession.Process: IOTAProcess;
var
  mServices: IOTADebuggerServices;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices <> nil then
  begin
    Result := mServices.CurrentProcess;
  end;
end;

class function TAtlasIdeDebugSession.StoppedThread: IOTAThread;
var
  mCurrent: IOTAProcess;
begin
  Result := nil;
  mCurrent := Process;
  if (mCurrent <> nil) and IsStoppedState(mCurrent.ProcessState) then
  begin
    Result := mCurrent.CurrentThread;
  end;
end;

function TAtlasIdeDebugSession.StopCount: Integer;
begin
  Result := 0;
  if FPhases <> nil then
  begin
    Result := FPhases.StopCount;
  end;
end;

procedure TAtlasIdeDebugSession.StepStarted;
begin
  FStepEnd := TAtlasDebugStopId.Create(SessionNumber, StopCount).StepEnd(Active);
end;

function TAtlasIdeDebugSession.AfterStep: Boolean;
begin
  Result := TAtlasDebugStopId.Create(SessionNumber, StopCount).Same(FStepEnd);
end;

function TAtlasIdeDebugSession.SessionNumber: Integer;
begin
  Result := 0;
  if FPhases <> nil then
  begin
    Result := FPhases.SessionNumber;
  end;
end;

function TAtlasIdeDebugSession.RunTimeBeforeStop: Int64;
begin
  Result := 0;
  if FPhases <> nil then
  begin
    Result := FPhases.RunTimeBeforeStop;
  end;
end;

procedure TAtlasIdeDebugSession.BeginInternal;
begin
  Phases.BeginInternal;
end;

procedure TAtlasIdeDebugSession.EndInternal;
begin
  Phases.EndInternal;
end;

procedure TAtlasIdeDebugSession.CatchUpStop;
begin
  Phases.CatchUpStop;
end;

/// <summary>Höchstens AMax Rahmen von AThread (Zugriff schon begonnen); None, wenn der Halt unterwegs endet
/// oder der Debug-Kernel nicht antwortet.</summary>
function ReadFrames(const AThread: IOTAThread; AMax: Integer; out AFrames: TAtlasDebugFrames):
  TAtlasDebugStackRead;
var
  mIndex, mLine, mCount: Integer;
  mFileName: string;
begin
  AFrames := nil;
  Result := TAtlasDebugStackRead.Ready;
  try
    mCount := Min(AThread.GetCallCount, AMax);
    mIndex := 0;
    while (Result = TAtlasDebugStackRead.Ready) and (mIndex < mCount) do
    begin
      // Endet die Sitzung während des Lesens (Programm beendet sich nach der Exception), meldet der Kernel
      // jeden weiteren Zugriff mit "Disconnected session": vor jedem Frame prüfen, ob der Halt noch gilt.
      if TAtlasIdeDebugSession.StoppedThread = nil then
      begin
        AFrames := nil;
        Result := TAtlasDebugStackRead.None;
        Continue;
      end;
      mFileName := '';
      mLine := 0;
      // Die Rahmen der Open Tools API zählen ab 1 (ToolsAPI: "CallHeaders are one-based"). Index 0 nimmt der
      // Win32-Debugger hin; der Win64-Debugger meldet darauf "disconnected session".
      AThread.GetCallPos(mIndex + 1, mFileName, mLine);
      AFrames := AFrames + [TAtlasDebugFrame.Create(AThread.GetCallHeader(mIndex + 1), mFileName, mLine)];
      Inc(mIndex);
    end;
  except
    // Verbindung zum Debug-Kernel weg: ohne Stack weiter, nicht die IDE stören.
    on E: Exception do
    begin
      AFrames := nil;
      TAtlasGuard.Log(Format('Debugger-Stack nicht lesbar: %s: %s', [E.ClassName, TAtlasGuard.MessageText(E.Message)]));
      Result := TAtlasDebugStackRead.None;
    end;
  end;
end;

{ TAtlasIdeDebugSession }

class function TAtlasIdeDebugSession.ReadStack(const AThread: IOTAThread; AMax: Integer;
  out AFrames: TAtlasDebugFrames): TAtlasDebugStackRead;
begin
  AFrames := nil;
  Result := TAtlasDebugStackRead.None;
  if AThread = nil then
  begin
    Exit;
  end;
  try
    case AThread.StartCallStackAccess of
      csWait:
        Result := TAtlasDebugStackRead.Wait;
      csInaccessible:
        ;
    else
      Result := ReadFrames(AThread, AMax, AFrames);
    end;
  finally
    AThread.EndCallStackAccess;
  end;
end;

class function TAtlasIdeDebugSession.StackDepth(const AThread: IOTAThread; out ADepth: Integer): TAtlasDebugStackRead;
var
  mAccess: TOTACallStackState;
begin
  ADepth := 0;
  Result := TAtlasDebugStackRead.None;
  if AThread = nil then
  begin
    Exit;
  end;
  mAccess := AThread.StartCallStackAccess;
  try
    case mAccess of
      csWait:
        Exit(TAtlasDebugStackRead.Wait);
      csInaccessible:
        Exit;
      csAccessible:
        ; // Lesbar: Tiefe unten holen.
    end;
    try
      ADepth := AThread.GetCallCount;
    except
      // Verbindung zum Debug-Kernel weg (siehe ReadStack).
      on E: Exception do
      begin
        ADepth := 0;
        TAtlasGuard.Log(Format('Debugger-Stacktiefe nicht lesbar: %s: %s', [E.ClassName,
          TAtlasGuard.MessageText(E.Message)]));
        Exit(TAtlasDebugStackRead.None);
      end;
    end;
    Result := TAtlasDebugStackRead.Ready;
  finally
    AThread.EndCallStackAccess;
  end;
end;

class function TAtlasIdeDebugSession.ThreadName(const AThread: IOTAThread): string;
begin
  Result := '';
  if AThread = nil then
  begin
    Exit;
  end;
  try
    Result := AThread.GetThreadName;
  except
    // Ältere Debugger kennen keine Thread-Namen.
    on E: Exception do
    begin
      TAtlasGuard.Log('Debugger: Thread-Name nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := '';
    end;
  end;
end;

function TAtlasIdeDebugSession.Resume: Boolean;
begin
  Result := RunMode(ormRun);
end;

function TAtlasIdeDebugSession.RunMode(ARunMode: TOTARunMode): Boolean;
var
  mCurrent: IOTAProcess;
begin
  mCurrent := Process;
  Result := (mCurrent <> nil) and IsStoppedState(mCurrent.ProcessState);
  if Result then
  begin
    if ARunMode <> ormRun then
    begin
      StepStarted;
    end;
    mCurrent.Run(ARunMode);
  end;
end;

end.
