/// <summary>Probelauf des Entwurfs im Dialog „Regel aus Beispiel“ nach einer kurzen Pause, reine VCL.</summary>
/// <remarks>
/// Probelauf des Entwurfs im Dialog „Regel aus Beispiel“ (#2609): Jede Eingabe startet nach einer kurzen Pause einen
/// neuen Probelauf nur dieser Regel mit dem Entwurf und bricht den laufenden ab, damit nicht jeder Tastendruck den
/// Server fragt. Der Lauf (IAtlasRuleDraftRun) kommt vom Aufrufer; sein Hörer ist die Aktualisierung des Dialogs.
/// Reine VCL (TTimer).</remarks>
unit Atlas.IDE.Rules.RuleFromExample.Hosting.Probe;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Rules.RuleFromExample.Contract;

type
  TAtlasRuleDraftProbe = class
  public const
    /// <summary>Pause nach der letzten Eingabe, bevor der Probelauf neu startet (Millisekunden).</summary>
    cDelayMs = 450;
  private
    FNewRun: TAtlasRuleDraftNewRun;
    FDraft: TFunc<TAtlasRuleDraft>;
    FChanged: TProc;
    FRun: IAtlasRuleDraftRun;
    FTimer: TTimer;
    /// <summary>Pause abgelaufen: Probelauf starten.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>ANewRun: Probelauf zu einem Entwurf, ADraft: der Entwurf jetzt, AChanged: der Lauf hat sich
    /// geändert (Hauptthread).</summary>
    constructor Create(const ANewRun: TAtlasRuleDraftNewRun; const ADraft: TFunc<TAtlasRuleDraft>;
      const AChanged: TProc);
    destructor Destroy; override;
    /// <summary>Der Entwurf hat sich geändert: nach der Pause neu starten.</summary>
    procedure Schedule;
    /// <summary>Jetzt neu starten, ohne die Pause abzuwarten; ein laufender Lauf wird abgebrochen.</summary>
    procedure Start;
    /// <summary>Den Lauf abbrechen und loslassen: eine späte Antwort erreicht den Dialog nicht mehr.</summary>
    procedure Stop;
    /// <summary>Die Pause läuft: Ein neuer Lauf ist angemeldet.</summary>
    function Pending: Boolean;
    /// <summary>Der Lauf zum letzten Start; nil ohne (kein brauchbarer Entwurf).</summary>
    property Run: IAtlasRuleDraftRun read FRun;
  end;

implementation

{ TAtlasRuleDraftProbe }

constructor TAtlasRuleDraftProbe.Create(const ANewRun: TAtlasRuleDraftNewRun; const ADraft: TFunc<TAtlasRuleDraft>;
  const AChanged: TProc);
begin
  inherited Create;
  FNewRun := ANewRun;
  FDraft := ADraft;
  FChanged := AChanged;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cDelayMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasRuleDraftProbe.Destroy;
begin
  Stop;
  FTimer.Free;
  inherited Destroy;
end;

procedure TAtlasRuleDraftProbe.TimerTick(Sender: TObject);
begin
  Start;
end;

procedure TAtlasRuleDraftProbe.Schedule;
begin
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

function TAtlasRuleDraftProbe.Pending: Boolean;
begin
  Result := FTimer.Enabled;
end;

procedure TAtlasRuleDraftProbe.Stop;
begin
  FTimer.Enabled := False;
  if FRun <> nil then
  begin
    FRun.OnChanged := nil;
    FRun.Cancel;
  end;
  FRun := nil;
end;

procedure TAtlasRuleDraftProbe.Start;
begin
  Stop;
  FRun := FNewRun(FDraft());
  if FRun <> nil then
  begin
    FRun.OnChanged := FChanged;
    FRun.Start;
  end;
  FChanged();
end;

end.
