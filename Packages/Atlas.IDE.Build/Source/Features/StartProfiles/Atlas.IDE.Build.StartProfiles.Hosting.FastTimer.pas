/// <summary>Schneller Takt für den Wächter des Programmendes, der sich ausschaltet, sobald der Aufruf False
/// liefert.</summary>
/// <remarks>
/// Schneller Takt für den Wächter des Programmendes (#2300): Ein Zeitgeber im Hauptthread, der alle cTickMs ruft und
/// sich selbst ausschaltet, sobald der Aufruf False liefert. Ohne Debugger kennt die IDE kein Ereignis für den
/// Programmstart; kurz nach „Ohne Debugger starten“ fragt die Shell darum die Prozessliste im schnellen Takt, damit ein
/// Programm, das nur Millisekunden läuft, nicht entgeht (Atlas.IDE.Build.StartProfiles.Internals.AfterWatch). Den Rest
/// der Zeit ruht der Zeitgeber; den Grundtakt von 500 ms liefert Atlas.IDE.Build.Tasks.Hosting.Ticker. Nur im
/// Hauptthread. </remarks>
unit Atlas.IDE.Build.StartProfiles.Hosting.FastTimer;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls;

type
  TAtlasIdeStartFastTimer = class
  public const
    cTickMs = 25;
  private
    FTimer: TTimer;
    FOnTick: TFunc<Boolean>;
    /// <summary>Ruft den Aufruf und schaltet den Zeitgeber aus, wenn er fehlt oder False liefert.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>AOnTick liefert, ob der Takt weiterlaufen soll.</summary>
    constructor Create(const AOnTick: TFunc<Boolean>);
    destructor Destroy; override;
    /// <summary>Takt einschalten (ein laufender bleibt).</summary>
    procedure Start;
  end;

implementation

{ TAtlasIdeStartFastTimer }

constructor TAtlasIdeStartFastTimer.Create(const AOnTick: TFunc<Boolean>);
begin
  inherited Create;
  FOnTick := AOnTick;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasIdeStartFastTimer.Destroy;
begin
  FOnTick := nil;
  FreeAndNil(FTimer);
  inherited Destroy;
end;

procedure TAtlasIdeStartFastTimer.Start;
begin
  FTimer.Enabled := True;
end;

procedure TAtlasIdeStartFastTimer.TimerTick(Sender: TObject);
var
  mOnTick: TFunc<Boolean>;
begin
  mOnTick := FOnTick;
  if not Assigned(mOnTick) or not mOnTick() then
  begin
    FTimer.Enabled := False;
  end;
end;

end.
