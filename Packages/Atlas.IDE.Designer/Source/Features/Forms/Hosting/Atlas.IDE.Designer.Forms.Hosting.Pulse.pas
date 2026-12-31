/// <summary>Takt eines andockbaren Designer-Fensters: Zeitgeber, der geschützt läuft und nach Hängern langsamer wird.
/// </summary>
/// <remarks>
/// Gemeinsamer Takt der Fenster „Atlas-Struktur“ und „Ereignis-Karte“ (#4009), die dem offenen Formular folgen:
/// - Den Durchgang führt Beat aus (geschützt; abgeschaltet nur das Aufräumen des Fensters). Auch abgeschaltet läuft der
///   Zeitgeber weiter: So folgt das Fenster dem Formular wieder, sobald die Funktion eingeschaltet ist.
/// - Vor jedem Durchgang gilt der Takt der Bremse; Due streckt auch den Abstand, nach dem das Formular ohne Meldung des
///   Designers neu gelesen wird.
/// - Ohne Meldung des Designers (TAtlasDesignerChanges) ist nichts fällig.
/// Beginnt ausgeschaltet. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Pulse;

interface

uses
  Vcl.ExtCtrls,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Designer.Forms.Hosting.Beat,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch;

type
  /// <summary>Takt eines Fensters; gehört dem Fenster.</summary>
  TAtlasDesignerPulse = class
  private
    FThrottle: IAtlasThrottle;
    FTimer: TTimer;
    /// <summary>Meldungen des Designers.</summary>
    FChanges: TAtlasDesignerChanges;
    FBeat: TAtlasDesignerBeat;
    /// <summary>Ereignis des Zeitgebers.</summary>
    procedure TimerTick(ASender: TObject);
    /// <summary>Läuft der Zeitgeber?</summary>
    function GetEnabled: Boolean;
    /// <summary>Hält den Zeitgeber an oder lässt ihn weiterlaufen.</summary>
    procedure SetEnabled(AValue: Boolean);
  public
    /// <summary>Ruhender Takt mit der Bremse AThrottle.</summary>
    constructor Create(const AThrottle: IAtlasThrottle);
    destructor Destroy; override;
    /// <summary>Fällig für das Formular AKey: neues Formular, Meldung des Designers seit dem letzten Mal oder AFullMs
    /// vergangen (gebremst später).</summary>
    function Due(const AKey: string; AFullMs: Integer): Boolean;
    /// <summary>Der nächste Aufruf von Due ist fällig.</summary>
    procedure Reset;
    /// <summary>Läuft der Zeitgeber?</summary>
    property Enabled: Boolean read GetEnabled write SetEnabled;
    /// <summary>Der Durchgang: seine Ereignisse und der Schutz für Arbeit außerhalb des Takts.</summary>
    property Beat: TAtlasDesignerBeat read FBeat;
  end;

implementation

{ TAtlasDesignerPulse }

constructor TAtlasDesignerPulse.Create(const AThrottle: IAtlasThrottle);
begin
  inherited Create;
  FThrottle := AThrottle;
  FBeat := TAtlasDesignerBeat.Create(AThrottle);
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
  FBeat.Free;
  inherited Destroy;
end;

procedure TAtlasDesignerPulse.TimerTick(ASender: TObject);
begin
  FTimer.Interval := FThrottle.TickMs;
  FBeat.Tick;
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
