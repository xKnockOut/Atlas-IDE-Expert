/// <summary>Erneut anhängen (#2171): wartet in einem Hintergrundthread auf den Start eines Programms und meldet den
/// ersten neuen Prozess.</summary>
/// <remarks>
/// Erneut anhängen (#2171): Warten auf den Start eines Programms in einem
/// Hintergrundthread. Fragt alle AIntervalMs die Prozesse mit dem Namen der
/// EXE ab (IAtlasDebugReattachLogic.Named, nur Pfade) und meldet den ersten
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
  Atlas.IDE.Debugger.Debug.Contract.Reattach,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeReattachWaiter = class(TThread)
  private
    FDebug: TAtlasDebugContext;
    FTarget: string;
    FName: string;
    FIntervalMs: Integer;
    FKnown: TArray<Cardinal>;
    FWake: TEvent;
    FOnFound: TProc<Cardinal>;
    /// <summary>Logik für Namen und Kennungen der Prozesse; der Thread liest sie ohne Hauptthread.</summary>
    FLogic: IAtlasDebugReattachLogic;
    /// <summary>Meldet APid im Hauptthread an OnFound.</summary>
    procedure Report(APid: Cardinal);
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public
    /// <summary>Wartet auf ATarget (Pfad der EXE); AOnFound bekommt im Hauptthread die Kennung.</summary>
    constructor Create(ADebug: TAtlasDebugContext; const ATarget: string; AIntervalMs: Integer;
      const AOnFound: TProc<Cardinal>);
    destructor Destroy; override;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeReattachWaiter }

constructor TAtlasIdeReattachWaiter.Create(ADebug: TAtlasDebugContext; const ATarget: string; AIntervalMs: Integer;
  const AOnFound: TProc<Cardinal>);
begin
  FDebug := ADebug;
  FLogic := FDebug.RunLogic.Reattach;
  FTarget := ATarget;
  FName := FLogic.NameOf(ATarget);
  FIntervalMs := AIntervalMs;
  FOnFound := AOnFound;
  FWake := TEvent.Create(nil, True, False, '');
  // Stand beim Beginn: Diese Prozesse laufen schon und zählen nicht als Start.
  FKnown := FLogic.Pids(FLogic.Named(FName, False));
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
      if FLogic.Arrival(FTarget, FLogic.Named(FName, False), FKnown, mProcess) then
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
  FDebug.Queue(
    procedure
    begin
      mFound(APid);
    end);
end;

end.
