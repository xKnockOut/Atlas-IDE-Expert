/// <summary>Durchgang im Takt eines andockbaren Designer-Fensters: geschützt, solange die Funktion läuft, sonst Ruhe.
/// </summary>
/// <remarks>
/// Durchgang der Fenster „Atlas-Struktur“ und „Ereignis-Karte“ (#4009), ohne VCL und Open Tools API; den Zeitgeber
/// stellt TAtlasDesignerPulse:
/// - Jeder Durchgang läuft über TAtlasGuard unter der Funktion der Bremse. So nennt der Einfrier-Wächter bei einem
///   Hänger das Fenster, und ein Fehler schaltet nur diese Funktion ab. Run schützt genauso, was das Fenster außerhalb
///   des Takts am Formular liest.
/// - Ist die Funktion abgeschaltet, ruft jeder Durchgang stattdessen OnSwitchedOff: Das Fenster gibt zurück, was es am
///   Formular verändert hat. Wieder eingeschaltet, läuft der nächste Durchgang normal.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Beat;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Throttle;

type
  /// <summary>Durchgang eines Fensters; gehört seinem Takt.</summary>
  TAtlasDesignerBeat = class
  private
    FThrottle: IAtlasThrottle;
    FOnTick: TProc;
    FOnSwitchedOff: TProc;
    /// <summary>OnSwitchedOff mit eigenem Schutz: TAtlasGuard.Run übergeht eine abgeschaltete Funktion.</summary>
    procedure Rest;
  public
    /// <summary>Durchgang unter der Funktion der Bremse AThrottle.</summary>
    constructor Create(const AThrottle: IAtlasThrottle);
    /// <summary>Führt ABody geschützt unter der Funktion der Bremse aus; abgeschaltet geschieht nichts.</summary>
    procedure Run(const ABody: TProc);
    /// <summary>Ein Durchgang: OnTick oder, wenn die Funktion abgeschaltet ist, OnSwitchedOff.</summary>
    procedure Tick;
    /// <summary>Durchgang der laufenden Funktion; geschützt gerufen.</summary>
    property OnTick: TProc read FOnTick write FOnTick;
    /// <summary>Durchgang der abgeschalteten Funktion; geschützt gerufen, nil = nichts zu tun.</summary>
    property OnSwitchedOff: TProc read FOnSwitchedOff write FOnSwitchedOff;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasDesignerBeat }

constructor TAtlasDesignerBeat.Create(const AThrottle: IAtlasThrottle);
begin
  inherited Create;
  FThrottle := AThrottle;
end;

procedure TAtlasDesignerBeat.Run(const ABody: TProc);
begin
  TAtlasGuard.Run(FThrottle.Feature, ABody);
end;

procedure TAtlasDesignerBeat.Tick;
begin
  if TAtlasGuard.Disabled(FThrottle.Feature) then
  begin
    Rest;
  end
  else if Assigned(FOnTick) then
  begin
    Run(FOnTick);
  end;
end;

procedure TAtlasDesignerBeat.Rest;
begin
  if not Assigned(FOnSwitchedOff) then
  begin
    Exit;
  end;
  try
    FOnSwitchedOff();
  except
    on E: EAbort do
    begin
      // Gewollter Abbruch, kein Fehler.
    end;
    on E: Exception do
    begin
      TAtlasGuard.Report(FThrottle.Feature, E);
    end;
  end;
end;

end.
