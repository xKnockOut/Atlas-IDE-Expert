/// <summary>Takt eines andockbaren Designer-Fensters: Zeitgeber, der geschützt läuft und nach Hängern langsamer wird.
/// </summary>
/// <remarks>
/// Gemeinsamer Takt der Fenster „Atlas-Struktur“ und „Ereignis-Karte“ (#4009), die dem offenen Formular folgen:
/// - Jeder Durchgang läuft über TAtlasGuard unter der Funktion der Bremse. So nennt der Einfrier-Wächter bei einem
///   Hänger das Fenster, und ein Fehler schaltet nur diese Funktion ab. Run schützt genauso, was das Fenster außerhalb
///   des Takts am Formular liest.
/// - Vor jedem Durchgang gilt der Takt der Bremse; Due streckt auch den Abstand, nach dem das Formular ohne Meldung des
///   Designers neu gelesen wird.
/// - Ohne Meldung des Designers (TAtlasDesignerChanges) ist nichts fällig.
/// Beginnt ausgeschaltet. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Pulse;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch;

type
  /// <summary>Takt eines Fensters; gehört dem Fenster.</summary>
  TAtlasDesignerPulse = class
  private
    FThrottle: IAtlasThrottle;
    FTimer: TTimer;
    /// <summary>Meldungen des Designers.</summary>
    FChanges: TAtlasDesignerChanges;
    FOnTick: TProc;
    /// <summary>Ereignis des Zeitgebers.</summary>
    procedure TimerTick(ASender: TObject);
    function GetEnabled: Boolean;
    procedure SetEnabled(AValue: Boolean);
  public
    /// <summary>Ruhender Takt mit der Bremse AThrottle.</summary>
    constructor Create(const AThrottle: IAtlasThrottle);
    destructor Destroy; override;
    /// <summary>Führt ABody geschützt unter der Funktion der Bremse aus.</summary>
    procedure Run(const ABody: TProc);
    /// <summary>Fällig für das Formular AKey: neues Formular, Meldung des Designers seit dem letzten Mal oder AFullMs
    /// vergangen (gebremst später).</summary>
    function Due(const AKey: string; AFullMs: Integer): Boolean;
    /// <summary>Der nächste Aufruf von Due ist fällig.</summary>
    procedure Reset;
    /// <summary>Läuft der Zeitgeber?</summary>
    property Enabled: Boolean read GetEnabled write SetEnabled;
    /// <summary>Ein Durchgang; geschützt gerufen.</summary>
    property OnTick: TProc read FOnTick write FOnTick;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasDesignerPulse }

constructor TAtlasDesignerPulse.Create(const AThrottle: IAtlasThrottle);
begin
  inherited Create;
  FThrottle := AThrottle;
  FChanges := TAtlasDesignerChanges.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := FThrottle.TickMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasDesignerPulse.Destroy;
begin
  FTimer.Free;
  FChanges.Free;
  inherited Destroy;
end;

procedure TAtlasDesignerPulse.TimerTick(ASender: TObject);
begin
  FTimer.Interval := FThrottle.TickMs;
  Run(FOnTick);
end;

procedure TAtlasDesignerPulse.Run(const ABody: TProc);
begin
  TAtlasGuard.Run(FThrottle.Feature, ABody);
end;

function TAtlasDesignerPulse.Due(const AKey: string; AFullMs: Integer): Boolean;
begin
  Result := FChanges.Due(AKey, FThrottle.Stretched(AFullMs));
end;

procedure TAtlasDesignerPulse.Reset;
begin
  FChanges.Reset;
end;

function TAtlasDesignerPulse.GetEnabled: Boolean;
begin
  Result := FTimer.Enabled;
end;

procedure TAtlasDesignerPulse.SetEnabled(AValue: Boolean);
begin
  FTimer.Enabled := AValue;
end;

end.
