/// <summary>Takt für Debugger-Helfer: Zeitgeber, der seine Aufgabe unter der Sicherung des Debuggers ruft.</summary>
/// <remarks>Für Helfer aus Klassenmethoden (Schritt hinein, Neustart, Ereignis, Code ohne Quelltext), denn ein TTimer
/// braucht eine Methode eines Objekts. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Pace;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls;

type
  /// <summary>Takt eines Debugger-Helfers aus Klassenmethoden: ein TTimer, anfangs aus, der ATick über
  /// TAtlasGuard ruft (ein TTimer braucht eine Methode eines Objekts). Der Besitzer schaltet Timer.Enabled und gibt
  /// den Takt in Release frei.</summary>
  TAtlasIdeDebugPace = class
  private
    /// <summary>Zeitgeber des Takts.</summary>
    FTimer: TTimer;
    /// <summary>Aufgabe je Takt.</summary>
    FTick: TProc;
    /// <summary>Takt: ruft die Aufgabe unter der Sicherung des Debuggers.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>Legt den Takt mit AIntervalMs an, zunächst aus; jeder Takt ruft ATick.</summary>
    constructor Create(AIntervalMs: Integer; const ATick: TProc);
    /// <summary>Hält den Takt an und gibt ihn frei.</summary>
    destructor Destroy; override;
    /// <summary>Zeitgeber des Takts.</summary>
    property Timer: TTimer read FTimer;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeDebugPace }

constructor TAtlasIdeDebugPace.Create(AIntervalMs: Integer; const ATick: TProc);
begin
  inherited Create;
  FTick := ATick;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := AIntervalMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasIdeDebugPace.Destroy;
begin
  FTimer.Free;
  inherited Destroy;
end;

procedure TAtlasIdeDebugPace.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FTick);
end;

end.
