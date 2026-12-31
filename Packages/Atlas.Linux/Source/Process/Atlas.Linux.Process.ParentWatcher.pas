/// <summary>Merkt unter Linux, dass der Elternprozess beendet ist, durch regelmäßiges kill(pid, 0) (Framework-Feature
/// Process, #1109).</summary>
/// <remarks>
/// Framework-Feature "Process" für Linux (#1109): Gegenstück zu
/// Atlas.Windows.Process.ParentWatcher. Linux kennt kein Warten auf einen
/// fremden Prozess über ein Handle; der Beobachter fragt deshalb alle cPollMs
/// mit kill(pid, 0) nach. ESRCH heißt: der Prozess ist beendet. Fehlt das Recht
/// (EPERM), läuft er noch.</remarks>
unit Atlas.Linux.Process.ParentWatcher;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs;

type
  /// <summary>Ruft AOnExited einmal auf, sobald der Prozess AProcessId endet (im Beobachter-Thread).</summary>
  TParentWatcher = class
  public const
    cPollMs = 500;
  private
    FStop: TEvent;
    FThread: TThread;
  public
    /// <summary>Beobachtet AProcessId alle cPollMs in einem eigenen Thread. Läuft der Prozess schon beim Anlegen nicht
    /// mehr, ruft Create AOnExited sofort im aufrufenden Thread auf und startet keinen Thread.</summary>
    constructor Create(AProcessId: Cardinal; const AOnExited: TProc);
    destructor Destroy; override;
    /// <summary>Prozesskennung des eigenen Prozesses (getpid).</summary>
    class function CurrentProcessId: Cardinal; static;
    /// <summary>True, solange der Prozess APid läuft.</summary>
    class function Running(APid: Cardinal): Boolean; static;
  end;

implementation

uses
  BaseUnix;

{ TParentWatcher }

constructor TParentWatcher.Create(AProcessId: Cardinal; const AOnExited: TProc);
var
  mStop: TEvent;
  mOnExited: TProc;
  mProcessId: Cardinal;
begin
  inherited Create;
  if not Running(AProcessId) then
  begin
    AOnExited();
    Exit;
  end;
  FStop := TEvent.Create(nil, True, False, '');
  mStop := FStop;
  mOnExited := AOnExited;
  mProcessId := AProcessId;
  FThread := TThread.CreateAnonymousThread(
    procedure
    begin
      while mStop.WaitFor(cPollMs) = wrTimeout do
      begin
        if not TParentWatcher.Running(mProcessId) then
        begin
          mOnExited();
          Exit;
        end;
      end;
    end);
  FThread.FreeOnTerminate := False;
  FThread.Start;
end;

destructor TParentWatcher.Destroy;
begin
  if FThread <> nil then
  begin
    FStop.SetEvent;
    FThread.WaitFor;
    FThread.Free;
  end;
  FStop.Free;
  inherited;
end;

class function TParentWatcher.CurrentProcessId: Cardinal;
begin
  Result := Cardinal(FpGetPid);
end;

class function TParentWatcher.Running(APid: Cardinal): Boolean;
begin
  if APid = 0 then
  begin
    Exit(False);
  end;
  Result := (FpKill(TPid(APid), 0) = 0) or (FpGetErrno = ESysEPERM);
end;

end.
