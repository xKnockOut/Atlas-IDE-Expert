/// <summary>Zeitgeber des Bau-Zwillings: ruft im Hauptthread eine Arbeit im festen Takt.</summary>
/// <remarks>
/// Die Shell legt zwei davon an (#2303): einen für die Dauer eines Laufs und einen für die Auslöser. Jeder Takt läuft
/// unter der Sicherung des Features Build. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Ticker;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls;

type
  /// <summary>Ein Zeitgeber mit seiner Arbeit.</summary>
  TAtlasTwinTicker = class
  private
    /// <summary>Zeitgeber der VCL.</summary>
    FTimer: TTimer;
    /// <summary>Arbeit eines Takts.</summary>
    FAction: TProc;
    /// <summary>Läuft der Takt?</summary>
    function GetEnabled: Boolean;
    /// <summary>Startet bzw. hält den Takt an.</summary>
    procedure SetEnabled(AValue: Boolean);
    /// <summary>Ereignis des Zeitgebers.</summary>
    procedure TimerTick(ASender: TObject);
  public
    /// <summary>Ruft AAction alle AIntervalMs Millisekunden, sobald Enabled gesetzt ist.</summary>
    constructor Create(AIntervalMs: Cardinal; const AAction: TProc);
    /// <summary>Hält den Takt an und gibt den Zeitgeber frei.</summary>
    destructor Destroy; override;
    /// <summary>Ein Takt; eine Ausnahme der Arbeit zählt für das Feature und kommt nicht zurück.</summary>
    procedure Tick;
    /// <summary>Läuft der Takt? Anfangs nicht.</summary>
    property Enabled: Boolean read GetEnabled write SetEnabled;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasTwinTicker }

constructor TAtlasTwinTicker.Create(AIntervalMs: Cardinal; const AAction: TProc);
begin
  inherited Create;
  FAction := AAction;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := AIntervalMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasTwinTicker.Destroy;
begin
  FTimer.Free;
  inherited Destroy;
end;

function TAtlasTwinTicker.GetEnabled: Boolean;
begin
  Result := FTimer.Enabled;
end;

procedure TAtlasTwinTicker.SetEnabled(AValue: Boolean);
begin
  FTimer.Enabled := AValue;
end;

procedure TAtlasTwinTicker.TimerTick(ASender: TObject);
begin
  Tick;
end;

procedure TAtlasTwinTicker.Tick;
begin
  TAtlasGuard.Run(TAtlasFeature.Build, FAction);
end;

end.
