unit Atlas.IDE.Build.Tasks.Hosting.Ticker;

// Takt der Projektaufgaben (#900): ein Zeitgeber im Hauptthread, der alle 2 s den Läufer
// (Atlas.IDE.Build.Tasks.Runner.Tick) fragt, ob sich Projekt oder Dateien geändert haben. Die Shell legt ihn mit
// dem Läufer an und gibt ihn vor ihm frei. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls;

type
  TAtlasIdeTaskTicker = class
  public const
    cRefreshMs = 2000;
  private
    FTimer: TTimer;
    FOnTick: TProc;
    procedure TimerTick(Sender: TObject);
  public
    constructor Create(const AOnTick: TProc);
    destructor Destroy; override;
  end;

implementation

{ TAtlasIdeTaskTicker }

constructor TAtlasIdeTaskTicker.Create(const AOnTick: TProc);
begin
  inherited Create;
  FOnTick := AOnTick;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cRefreshMs;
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
