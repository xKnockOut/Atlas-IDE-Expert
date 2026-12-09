unit Atlas.IDE.Build.Tasks.Hosting.Ticker;

// Takt der Projektaufgaben (#900): ein Zeitgeber im Hauptthread, der alle 2 s den Läufer
// (Atlas.IDE.Build.Tasks.Runner.Tick) fragt, ob sich Projekt oder Dateien geändert haben. Ein zweiter, schnellerer
// (cSaveMs) fragt, ob vorgemerkte Aufgaben nach dem Speichern fällig sind (Runner.PollSaves, #2299). Die Shell legt
// sie mit dem Läufer an und gibt sie vor ihm frei. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls;

type
  TAtlasIdeTaskTicker = class
  public const
    cRefreshMs = 2000;
    /// <summary>Takt der Aufgaben nach dem Speichern: fein genug für die 2 s Entprellen.</summary>
    cSaveMs = 500;
  private
    FTimer: TTimer;
    FOnTick: TProc;
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>AIntervalMs: Abstand der Takte (cRefreshMs bzw. cSaveMs).</summary>
    constructor Create(const AOnTick: TProc; AIntervalMs: Integer = cRefreshMs);
    destructor Destroy; override;
  end;

implementation

{ TAtlasIdeTaskTicker }

constructor TAtlasIdeTaskTicker.Create(const AOnTick: TProc; AIntervalMs: Integer);
begin
  inherited Create;
  FOnTick := AOnTick;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := AIntervalMs;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeTaskTicker.Destroy;
begin
  FreeAndNil(FTimer);
  FOnTick := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTaskTicker.TimerTick(Sender: TObject);
var
  mOnTick: TProc;
begin
  mOnTick := FOnTick;
  if Assigned(mOnTick) then
  begin
    mOnTick();
  end;
end;

end.
