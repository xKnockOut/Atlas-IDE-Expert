/// <summary>Erneut anhängen (#2171): wartet in einem Hintergrundthread auf den Start eines Programms und meldet den
/// ersten neuen Prozess.</summary>
/// <remarks>
/// Erneut anhängen (#2171): Warten auf den Start eines Programms in einem
/// Hintergrundthread. Fragt alle AIntervalMs die Prozesse mit dem Namen der
/// EXE ab (TAtlasIdeDebugProcesses.Named, nur Pfade) und meldet den ersten
/// neuen mit passendem Pfad (TAtlasReattach.Arrival) über TAtlasMainThread an
/// AOnFound; danach endet der Thread. Prozesse, die beim Anlegen schon liefen,
/// zählen nicht. Terminate weckt ihn sofort; der Besitzer gibt ihn mit Free
/// frei (wartet auf das Ende), bevor das Modul geht.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ReattachWait;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.IDE.Debugger.Debug.Contract.Reattach;

type
  TAtlasIdeReattachWaiter = class(TThread)
  private
    FTarget: string;
    FName: string;
    FIntervalMs: Integer;
    FKnown: TArray<Cardinal>;
    FWake: TEvent;
    FOnFound: TProc<Cardinal>;
    /// <summary>Logik aus dem Hauptthread, beim Anlegen geholt: Der Thread liest den Platz nicht.</summary>
    FLogic: TAtlasDebugReattachLogic;
    /// <summary>Meldet APid im Hauptthread an OnFound.</summary>
    procedure Report(APid: Cardinal);
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public
    /// <summary>Wartet auf ATarget (Pfad der EXE); AOnFound bekommt im Hauptthread die Kennung.</summary>
    constructor Create(const ATarget: string; AIntervalMs: Integer; const AOnFound: TProc<Cardinal>);
    destructor Destroy; override;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Processes;

{ TAtlasIdeReattachWaiter }

constructor TAtlasIdeReattachWaiter.Create(const ATarget: string; AIntervalMs: Integer;
  const AOnFound: TProc<Cardinal>);
begin
  FLogic := TAtlasDebugReattachSlot.Get;
  FTarget := ATarget;
  FName := FLogic.NameOf(ATarget);
  FIntervalMs := AIntervalMs;
  FOnFound := AOnFound;
  FWake := TEvent.Create(nil, True, False, '');
  // Stand beim Beginn: Diese Prozesse laufen schon und zählen nicht als Start.
  FKnown := FLogic.Pids(TAtlasIdeDebugProcesses.Named(FName, False));
  inherited Create(False);
end;

destructor TAtlasIdeReattachWaiter.Destroy;
begin
  Terminate;
  inherited Destroy;
  FWake.Free;
end;

procedure TAtlasIdeReattachWaiter.Execute;
var
  mProcess: TAtlasReattachProcess;
begin
  // Ein Fehler beim Abfragen der Prozesse wird protokolliert, statt das Warten still zu beenden.
  try
    while not Terminated do
    begin
      if FLogic.Arrival(FTarget, TAtlasIdeDebugProcesses.Named(FName, False), FKnown, mProcess) then
      begin
        Report(mProcess.Pid);
        Exit;
      end;
      FWake.WaitFor(FIntervalMs);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

procedure TAtlasIdeReattachWaiter.TerminatedSet;
begin
  inherited;
  FWake.SetEvent;
end;

procedure TAtlasIdeReattachWaiter.Report(APid: Cardinal);
var
  mFound: TProc<Cardinal>;
begin
  mFound := FOnFound;
  TAtlasMainThread.Queue(TAtlasFeature.Debugger,
    procedure
    begin
      mFound(APid);
    end);
end;

end.
