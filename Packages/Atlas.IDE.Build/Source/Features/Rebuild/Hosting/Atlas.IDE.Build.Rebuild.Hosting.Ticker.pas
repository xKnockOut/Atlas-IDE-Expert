/// <summary>Takt des sauberen Neubaus (#569): ein Zeitgeber im Hauptthread.</summary>
/// <remarks>
/// Alle 5 s ruft er die Shell, die den Ablauf nach dem Stand des aktiven Projekts fragen lässt; so liegt der Befund
/// vor, wenn gebaut wird. Die Shell legt ihn nach dem Ablauf an und gibt ihn vor ihm frei. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Build.Rebuild.Hosting.Ticker;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls;

type
  /// <summary>Zeitgeber, der AOnTick alle cPollMs ruft.</summary>
  TAtlasIdeRebuildTicker = class
  public const
    /// <summary>Wie oft das aktive Projekt gefragt wird.</summary>
    cPollMs = 5000;
  private
    FTimer: TTimer;
    FOnTick: TProc;
  public
    /// <summary>Startet den Zeitgeber mit AOnTick.</summary>
    constructor Create(const AOnTick: TProc);
    destructor Destroy; override;
    /// <summary>Takt des Zeitgebers: ruft AOnTick.</summary>
    procedure Tick(Sender: TObject);
  end;

implementation

{ TAtlasIdeRebuildTicker }

constructor TAtlasIdeRebuildTicker.Create(const AOnTick: TProc);
begin
  inherited Create;
  FOnTick := AOnTick;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cPollMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeRebuildTicker.Destroy;
begin
  FreeAndNil(FTimer);
  FOnTick := nil;
  inherited Destroy;
end;

procedure TAtlasIdeRebuildTicker.Tick(Sender: TObject);
begin
  if Assigned(FOnTick) then
  begin
    FOnTick();
  end;
end;

end.
