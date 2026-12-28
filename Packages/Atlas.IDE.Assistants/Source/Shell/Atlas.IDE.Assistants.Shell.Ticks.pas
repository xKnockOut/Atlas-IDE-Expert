/// <summary>Takt für die Teile des Moduls KI-Assistenten über einen Zeitgeber im Hauptthread.</summary>
/// <remarks>
/// Takt für die Teile des Moduls KI-Assistenten (#3093): Eingänge, Anzeige, IDE-Zustand und Kopplung haben keinen
/// eigenen Zeitgeber, sondern eine Methode Tick; die Shell ruft sie über einen TAtlasAssistantsTick im Hauptthread
/// auf. Freigeben hält den Zeitgeber an; danach erreicht er das Modul nicht mehr (Modulregel 3 in
/// docs/Architektur.md).</remarks>
unit Atlas.IDE.Assistants.Shell.Ticks;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls;

type
  TAtlasAssistantsTick = class
  private
    FTimer: TTimer;
    FOnTick: TProc;
    /// <summary>Zeitgeber abgelaufen: OnTick aufrufen.</summary>
    procedure Fired(Sender: TObject);
  public
    /// <summary>AOnTick alle AIntervalMs im Hauptthread.</summary>
    constructor Create(AIntervalMs: Cardinal; const AOnTick: TProc);
    destructor Destroy; override;
  end;

implementation

{ TAtlasAssistantsTick }

constructor TAtlasAssistantsTick.Create(AIntervalMs: Cardinal; const AOnTick: TProc);
begin
  inherited Create;
  FOnTick := AOnTick;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := AIntervalMs;
  FTimer.OnTimer := Fired;
  FTimer.Enabled := True;
end;

destructor TAtlasAssistantsTick.Destroy;
begin
  FreeAndNil(FTimer);
  FOnTick := nil;
  inherited Destroy;
end;

procedure TAtlasAssistantsTick.Fired(Sender: TObject);
begin
  if Assigned(FOnTick) then
  begin
    FOnTick();
  end;
end;

end.
