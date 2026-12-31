/// <summary>Phasen einer Debug-Sitzung ohne Open Tools API: Prozesse, Halt, Weiterlaufen, Ende, Filter und
/// Zuhörer.</summary>
/// <remarks>
/// Phasen einer Debug-Sitzung ohne Open Tools API (#517 und folgende): Prozesse zählen, Halt, Weiterlaufen, Ende,
/// verzögert gemeldeter Halt, Filter für Halte, Zuhörer benachrichtigen. Die IDE-Schicht
/// (Atlas.IDE.Debugger.Debug.Hosting.Session) übersetzt den Notifier des Debuggers in die Ereignisse ProcessCreated,
/// ProcessDestroyed und StateChanged und gibt über IAtlasDebugTarget (Atlas.IDE.Debugger.Debug.Contract) Auskunft über
/// den Debugger. Tests ersetzen ihn durch eine Fälschung.
///   - Gestartet: erster Prozess angelegt.
///   - Angehalten: StateChanged mit Stopped (Haltepunkt, Schritt, Pause), Exception (Sprach-Exception) bzw.
///     Fault (Exception des Betriebssystems). Gemeldet wird erst beim nächsten Tick nach der Benachrichtigung
///     des Debuggers (RequestTick); läuft der Prozess bis dahin weiter, hat er einen neuen Halt oder keinen
///     angehaltenen Thread, entfällt die Meldung.
///   - Fortgesetzt: Running nach einem Halt.
///   - Beendet: letzter Prozess abgebaut.
/// Zustandswechsel zwischen BeginInternal und EndInternal (eigene Auswertungen) zählen nicht; hält ihr Aufruf
/// selbst an, holt CatchUpStop den Halt nach. Ein Halt, den
/// ein Filter erledigt, erreicht die Zuhörer nicht, auch nicht das Weiterlaufen danach. Filter stehen unter einem
/// Namen (je Funktion einer); der erste, der den Halt erledigt, beendet die Runde. Jeder Zuhörer und jeder Filter
/// läuft einzeln über IAtlasDebugTarget.Run (in der IDE unter der Sicherung).
/// Laufzeit (#579): Mit Uhr (Clock) zählen die Phasen die Zeit, in der der Prozess läuft. Halte, die der Filter
/// erledigt, unterbrechen die Zählung nur; eigene Auswertungen zählen nicht. Beim gemeldeten Halt steht die Summe
/// seit dem vorigen gemeldeten Halt bzw. dem Start in RunTimeBeforeStop. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.Phases;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Session;

type
  /// <summary>Uhr für die Laufzeit in Mikrosekunden (monoton).</summary>
  TAtlasDebugClock = Atlas.IDE.Debugger.Debug.Contract.Session.TAtlasDebugClock;

  /// <summary>Laufzeit des Prozesses (#579): summiert die Abschnitte zwischen Run und Pause; TakeAtStop legt die Summe
  /// als Laufzeit vor dem gemeldeten Halt ab und beginnt neu. Ohne Clock bleibt alles 0.</summary>
  TAtlasDebugRunTime = record
  private
    FRunning: Boolean;
    FSince: Int64;
    FSum: Int64;
    FAtStop: Int64;
    /// <summary>Jetzige Zeit der Uhr in Millisekunden; 0 ohne Uhr.</summary>
    function Now: Int64;
  public
    Clock: TAtlasDebugClock;
    /// <summary>Neue Sitzung: alles auf 0, nicht laufend.</summary>
    procedure Reset;
    /// <summary>Der Prozess läuft (ab jetzt, wenn er stand).</summary>
    procedure Run;
    /// <summary>Der Prozess steht: Abschnitt bis jetzt zählen.</summary>
    procedure Pause;
    /// <summary>Gemeldeter Halt: Summe nach AtStop, neu beginnen.</summary>
    procedure TakeAtStop;
    /// <summary>Laufzeit vor dem zuletzt gemeldeten Halt in Mikrosekunden.</summary>
    function AtStop: Int64;
  end;

  /// <summary>Eigene Auswertungen von Atlas und der Halt, den sie verdecken.</summary>
  TAtlasDebugInternalRuns = record
    /// <summary>So viele laufen gerade.</summary>
    Count: Integer;
    /// <summary>Hält das Programm nach dem letzten Zustandswechsel in einer von ihnen?</summary>
    Covered: Boolean;
    /// <summary>Zustand dieses Halts.</summary>
    State: TAtlasDebugProcessState;
    /// <summary>Den Halt mit dem Ende der letzten melden?</summary>
    CatchUp: Boolean;
  end;

  /// <summary>Vorgemerkter Halt, den der nächste Tick meldet.</summary>
  TAtlasDebugPendingStop = record
    Stop: TAtlasDebugStop;
    /// <summary>StopCount beim Vormerken.</summary>
    Count: Integer;
  end;

  TAtlasDebugPhases = class(TInterfacedObject, IAtlasDebugPhases)
  private type
    TNamedFilter = record
      Name: string;
      Filter: TAtlasDebugStopFilter;
    end;
  private
    FTarget: IAtlasDebugTarget;
    FListeners: TList<IAtlasDebugListener>;
    FFilters: TArray<TNamedFilter>;
    FProcesses: Integer;
    FStopped: Boolean;
    FInternal: TAtlasDebugInternalRuns;
    FStop: TAtlasDebugStopId;
    FPending: TAtlasDebugPendingStop;
    FRunTime: TAtlasDebugRunTime;
    /// <inheritdoc/>
    function GetClock: TAtlasDebugClock;
    /// <inheritdoc/>
    procedure SetClock(const AClock: TAtlasDebugClock);
    /// <summary>Der Prozess hält im Zustand AState: zählt den Halt, merkt ihn vor und fordert einen Tick an; erst
    /// dort wird er gemeldet.</summary>
    procedure Halted(AState: TAtlasDebugProcessState);
    /// <summary>Fragt die Filter der Reihe nach, bis einer den Halt AStop erledigt; True, wenn einer ihn erledigt
    /// hat.</summary>
    function Filtered(AStop: TAtlasDebugStop): Boolean;
  public
    /// <summary>Phasen für den Debugger ATarget.</summary>
    constructor Create(const ATarget: IAtlasDebugTarget);
    destructor Destroy; override;
    /// <summary>Ist AState ein Halt (angehalten, Exception oder Fehler)?</summary>
    class function IsStop(AState: TAtlasDebugProcessState): Boolean; static;
    /// <summary>Art des Halts zum Zustand AState.</summary>
    class function StopOf(AState: TAtlasDebugProcessState): TAtlasDebugStop; static;
    /// <inheritdoc/>
    procedure Attach;
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    procedure AddListener(const AListener: IAtlasDebugListener);
    /// <inheritdoc/>
    procedure RemoveListener(const AListener: IAtlasDebugListener);
    /// <inheritdoc/>
    function ListenerCount: Integer;
    /// <inheritdoc/>
    function Listeners: TArray<IAtlasDebugListener>;
    /// <inheritdoc/>
    procedure Notify(const AEvent: TProc<IAtlasDebugListener>);
    /// <inheritdoc/>
    procedure SetStopFilter(const AFilter: TAtlasDebugStopFilter);
    /// <inheritdoc/>
    procedure SetNamedStopFilter(const AName: string; const AFilter: TAtlasDebugStopFilter);
    /// <inheritdoc/>
    function StopFilterCount: Integer;
    { Ereignisse des Debuggers }
    /// <inheritdoc/>
    procedure ProcessCreated;
    /// <inheritdoc/>
    procedure ProcessDestroyed;
    /// <inheritdoc/>
    procedure StateChanged(AState: TAtlasDebugProcessState);
    /// <inheritdoc/>
    procedure Tick;
    { Eigene Auswertungen }
    /// <inheritdoc/>
    procedure BeginInternal;
    /// <inheritdoc/>
    procedure EndInternal;
    /// <inheritdoc/>
    procedure CatchUpStop;
    { Zustand }
    /// <inheritdoc/>
    function Active: Boolean;
    /// <inheritdoc/>
    function Stopped: Boolean;
    /// <inheritdoc/>
    function StopCount: Integer;
    /// <inheritdoc/>
    function SessionNumber: Integer;
    /// <summary>Laufzeit in Mikrosekunden vor dem zuletzt gemeldeten Halt (#579): seit dem vorigen gemeldeten Halt
    /// bzw. dem Start, ohne angehaltene Zeit und ohne eigene Auswertungen; 0 ohne Uhr.</summary>
    function RunTimeBeforeStop: Int64;
    /// <inheritdoc/>
    property Clock: TAtlasDebugClock read GetClock write SetClock;
  end;

implementation

{ TAtlasDebugPhases }

constructor TAtlasDebugPhases.Create(const ATarget: IAtlasDebugTarget);
begin
  inherited Create;
  FTarget := ATarget;
  FListeners := TList<IAtlasDebugListener>.Create;
end;

destructor TAtlasDebugPhases.Destroy;
begin
  FListeners.Free;
  FFilters := nil;
  FRunTime.Clock := nil;
  FTarget := nil;
  inherited Destroy;
end;

class function TAtlasDebugPhases.IsStop(AState: TAtlasDebugProcessState): Boolean;
begin
  Result := AState in [TAtlasDebugProcessState.Stopped, TAtlasDebugProcessState.Exception,
    TAtlasDebugProcessState.Fault];
end;

class function TAtlasDebugPhases.StopOf(AState: TAtlasDebugProcessState): TAtlasDebugStop;
begin
  case AState of
    TAtlasDebugProcessState.Exception:
      Result := TAtlasDebugStop.Exception;
    TAtlasDebugProcessState.Fault:
      Result := TAtlasDebugStop.Fault;
  else
    Result := TAtlasDebugStop.Paused;
  end;
end;

procedure TAtlasDebugPhases.Attach;
begin
  // Solange kein Notifier angemeldet war, kann eine Sitzung begonnen haben.
  Inc(FStop.Session);
  FProcesses := FTarget.ProcessCount;
  FStopped := IsStop(FTarget.CurrentState);
  FRunTime.Reset;
  if (FProcesses > 0) and not FStopped then
  begin
    FRunTime.Run;
  end;
end;

procedure TAtlasDebugPhases.Reset;
begin
  FListeners.Clear;
  FProcesses := 0;
  FStopped := False;
  FInternal := Default(TAtlasDebugInternalRuns);
end;

procedure TAtlasDebugPhases.AddListener(const AListener: IAtlasDebugListener);
begin
  if (AListener <> nil) and (FListeners.IndexOf(AListener) < 0) then
  begin
    FListeners.Add(AListener);
  end;
end;

procedure TAtlasDebugPhases.RemoveListener(const AListener: IAtlasDebugListener);
begin
  FListeners.Remove(AListener);
end;

function TAtlasDebugPhases.ListenerCount: Integer;
begin
  Result := FListeners.Count;
end;

function TAtlasDebugPhases.Listeners: TArray<IAtlasDebugListener>;
begin
  Result := FListeners.ToArray;
end;

procedure TAtlasDebugPhases.Notify(const AEvent: TProc<IAtlasDebugListener>);
var
  mListener: IAtlasDebugListener;
begin
  for mListener in Listeners do
  begin
    FTarget.Run(
      procedure
      begin
        if FListeners.IndexOf(mListener) >= 0 then
        begin
          AEvent(mListener);
        end;
      end);
  end;
end;

procedure TAtlasDebugPhases.SetStopFilter(const AFilter: TAtlasDebugStopFilter);
begin
  SetNamedStopFilter('', AFilter);
end;

procedure TAtlasDebugPhases.SetNamedStopFilter(const AName: string; const AFilter: TAtlasDebugStopFilter);
var
  mIndex: Integer;
  mEntry: TNamedFilter;
begin
  for mIndex := High(FFilters) downto 0 do
  begin
    if SameText(FFilters[mIndex].Name, AName) then
    begin
      FFilters[mIndex].Filter := nil;
      Delete(FFilters, mIndex, 1);
    end;
  end;
  if Assigned(AFilter) then
  begin
    mEntry.Name := AName;
    mEntry.Filter := AFilter;
    SetLength(FFilters, Length(FFilters) + 1);
    FFilters[High(FFilters)] := mEntry;
  end;
end;

function TAtlasDebugPhases.StopFilterCount: Integer;
begin
  Result := Length(FFilters);
end;

procedure TAtlasDebugPhases.ProcessCreated;
begin
  Inc(FProcesses);
  if FProcesses <> 1 then
  begin
    Exit;
  end;
  Inc(FStop.Session);
  FStopped := False;
  FStop.Stop := 0;
  FRunTime.Reset;
  FRunTime.Run;
  Notify(
    procedure(AListener: IAtlasDebugListener)
    begin
      AListener.DebugStarted;
    end);
end;

procedure TAtlasDebugPhases.ProcessDestroyed;
begin
  if FProcesses > 0 then
  begin
    Dec(FProcesses);
  end;
  if FProcesses > 0 then
  begin
    Exit;
  end;
  FStopped := False;
  Notify(
    procedure(AListener: IAtlasDebugListener)
    begin
      AListener.DebugEnded;
    end);
end;

procedure TAtlasDebugPhases.StateChanged(AState: TAtlasDebugProcessState);
begin
  FInternal.Covered := (FInternal.Count > 0) and IsStop(AState);
  FInternal.State := AState;
  if FInternal.Count > 0 then
  begin
    Exit;
  end;
  if IsStop(AState) then
  begin
    FRunTime.Pause;
    Halted(AState);
  end
  else if AState = TAtlasDebugProcessState.Running then
  begin
    FRunTime.Run;
  end;
  if (AState = TAtlasDebugProcessState.Running) and FStopped then
  begin
    FStopped := False;
    Notify(
      procedure(AListener: IAtlasDebugListener)
      begin
        AListener.DebugResumed;
      end);
  end;
end;

procedure TAtlasDebugPhases.Halted(AState: TAtlasDebugProcessState);
begin
  FStopped := True;
  Inc(FStop.Stop);
  // Erst nach der Benachrichtigung des Debuggers melden: Dort darf weder ausgewertet noch fortgesetzt werden.
  FPending.Stop := StopOf(AState);
  FPending.Count := FStop.Stop;
  FTarget.RequestTick;
end;

/// <summary>AFilter für AStop über ATarget.Run fragen; ein Fehler gilt als nicht erledigt.</summary>
function AskFilter(const ATarget: IAtlasDebugTarget; const AFilter: TAtlasDebugStopFilter;
  AStop: TAtlasDebugStop): Boolean;
var
  mHandled: Boolean;
begin
  mHandled := False;
  ATarget.Run(
    procedure
    begin
      mHandled := AFilter(AStop);
    end);
  Result := mHandled;
end;

function TAtlasDebugPhases.Filtered(AStop: TAtlasDebugStop): Boolean;
var
  mFilters: TArray<TNamedFilter>;
  mIndex: Integer;
  mHandled: Boolean;
begin
  // Kopie: Ein Filter darf sich dabei ab- oder einen anderen anmelden.
  mFilters := Copy(FFilters);
  if Length(mFilters) = 0 then
  begin
    Exit(False);
  end;
  // Vorher als weitergelaufen markieren: Setzt ein Filter fort, meldet StateChanged kein DebugResumed.
  FStopped := False;
  mHandled := False;
  mIndex := 0;
  while not mHandled and (mIndex <= High(mFilters)) do
  begin
    mHandled := AskFilter(FTarget, mFilters[mIndex].Filter, AStop);
    Inc(mIndex);
  end;
  if not mHandled then
  begin
    FStopped := True;
  end;
  Result := mHandled;
end;

procedure TAtlasDebugPhases.Tick;
var
  mStop: TAtlasDebugStop;
begin
  // Weitergelaufen oder schon ein neuer Halt (der meldet sich selbst): dieser entfällt.
  if not FStopped or (FPending.Count <> FStop.Stop) or not FTarget.HasStoppedThread then
  begin
    Exit;
  end;
  mStop := FPending.Stop;
  if Filtered(mStop) then
  begin
    Exit;
  end;
  // Laufzeit bis zu diesem Halt; ein vom Filter erledigter Halt hat die Zählung nur unterbrochen.
  FRunTime.TakeAtStop;
  Notify(
    procedure(AListener: IAtlasDebugListener)
    begin
      AListener.DebugStopped(mStop);
    end);
end;

procedure TAtlasDebugPhases.BeginInternal;
begin
  if FInternal.Count = 0 then
  begin
    FInternal.Covered := False;
  end;
  Inc(FInternal.Count);
end;

procedure TAtlasDebugPhases.EndInternal;
begin
  if FInternal.Count > 0 then
  begin
    Dec(FInternal.Count);
  end;
  if FInternal.CatchUp then
  begin
    CatchUpStop;
  end;
end;

procedure TAtlasDebugPhases.CatchUpStop;
begin
  FInternal.CatchUp := FInternal.Count > 0;
  if FInternal.Covered and not FInternal.CatchUp then
  begin
    StateChanged(FInternal.State);
  end;
end;

function TAtlasDebugPhases.Active: Boolean;
begin
  Result := FProcesses > 0;
end;

function TAtlasDebugPhases.Stopped: Boolean;
begin
  Result := FStopped;
end;

function TAtlasDebugPhases.StopCount: Integer;
begin
  Result := FStop.Stop;
end;

function TAtlasDebugPhases.SessionNumber: Integer;
begin
  Result := FStop.Session;
end;

function TAtlasDebugPhases.RunTimeBeforeStop: Int64;
begin
  Result := FRunTime.AtStop;
end;

function TAtlasDebugPhases.GetClock: TAtlasDebugClock;
begin
  Result := FRunTime.Clock;
end;

procedure TAtlasDebugPhases.SetClock(const AClock: TAtlasDebugClock);
begin
  FRunTime.Clock := AClock;
end;

{ TAtlasDebugRunTime }

function TAtlasDebugRunTime.Now: Int64;
begin
  Result := 0;
  if Assigned(Clock) then
  begin
    Result := Clock();
  end;
end;

procedure TAtlasDebugRunTime.Reset;
begin
  FRunning := False;
  FSince := 0;
  FSum := 0;
  FAtStop := 0;
end;

procedure TAtlasDebugRunTime.Run;
begin
  if FRunning then
  begin
    Exit;
  end;
  FRunning := True;
  FSince := Now;
end;

procedure TAtlasDebugRunTime.Pause;
var
  mNow: Int64;
begin
  if not FRunning then
  begin
    Exit;
  end;
  FRunning := False;
  mNow := Now;
  if mNow > FSince then
  begin
    Inc(FSum, mNow - FSince);
  end;
end;

procedure TAtlasDebugRunTime.TakeAtStop;
begin
  FAtStop := FSum;
  FSum := 0;
end;

function TAtlasDebugRunTime.AtStop: Int64;
begin
  Result := FAtStop;
end;

end.
