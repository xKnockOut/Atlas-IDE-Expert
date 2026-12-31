/// <summary>Ablauf mehrerer Szenarien ohne eigene Schleife und ohne Zeitgeber: Advance in kurzen Abständen im
/// Hauptthread.</summary>
/// <remarks>
/// Ablauf der Szenarien (#3638) ohne eigene Schleife und ohne Zeitgeber: Der Aufrufer (das Fenster oder der Lauf ohne
/// Hand) ruft Advance in kurzen Abständen im Hauptthread auf; jeder Aufruf macht so viele Schritte, wie ohne Warten
/// gehen, und kehrt zurück, sobald auf eine Bedingung zu warten ist. Gewartet wird nur auf Bedingungen mit Höchstzeit,
/// nie auf feste Pausen. Alles, was die IDE tut, geht über IAtlasScenarioHost; Tests führen den Ablauf mit einer
/// Attrappe und einer Uhr, die sie selbst weiterstellen.
///
/// Je Szenario: Ungültige und Handschritte bekommen sofort ihr Ergebnis, die übrigen laufen über einen
/// TAtlasScenarioStepper (Atlas.IDE.SelfTest.Scenarios.Internals.Stepper). Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.Runner;

interface

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Stepper;

type
{$SCOPEDENUMS ON}
  /// <summary>Stand des Ablaufs: noch nicht gestartet, läuft, zu Ende (alle Szenarien haben ein Ergebnis oder
  /// Stop beendete ihn).</summary>
  TAtlasScenarioRunState = (Idle, Running, Finished);
{$SCOPEDENUMS OFF}

  TAtlasScenarioRunner = class
  public const
    /// <summary>So lange wartet der Ablauf auf „Atlas ist bereit“, bevor das Szenario mit NotReady scheitert.
    /// </summary>
    cDefaultReadyTimeoutMs = 180000;
  private
    FHost: IAtlasScenarioHost;
    FScenarios: TArray<TAtlasScenario>;
    FResults: TArray<TAtlasScenarioResult>;
    FStepper: TAtlasScenarioStepper;
    FState: TAtlasScenarioRunState;
    FIndex: Integer;
    FReadyTimeoutMs: Integer;
    FOnScenarioStarted: TProc<Integer>;
    FOnScenarioFinished: TProc<Integer>;
    FOnFinished: TProc;
    function PrepareScenario(AIndex: Integer): Boolean;
    /// <summary>Zum nächsten Szenario, das sich vorbereiten lässt; gibt es keins mehr, endet der Lauf.</summary>
    procedure AdvanceToNext;
    /// <summary>Lauf beenden: Zustand Finished und OnFinished melden.</summary>
    procedure FinishRun;
    /// <summary>Meldet über OnScenarioFinished, dass das Szenario AIndex sein Ergebnis hat.</summary>
    procedure Publish(AIndex: Integer);
    /// <summary>Ein leeres Ergebnis je Szenario (Kennung und Zahl der Schritte, Stand NotRun).</summary>
    procedure ResetResults;
    /// <summary>Lesefunktion von Waiting: Das laufende Szenario wartet darauf, dass Atlas bereit wird.</summary>
    function GetWaiting: Boolean;
    /// <summary>Lesefunktion von WaitReason: Grund des laufenden Szenarios; '' ohne Szenario.</summary>
    function GetWaitReason: string;
  public
    /// <summary>AScenarios sind die Szenarien dieses Laufs in ihrer Reihenfolge (die Auswahl trifft der Aufrufer).
    /// </summary>
    constructor Create(const AHost: IAtlasScenarioHost; const AScenarios: TArray<TAtlasScenario>);
    destructor Destroy; override;
    /// <summary>Lauf beginnen (oder von vorn, wenn er zu Ende war); ohne Wirkung, solange er läuft.</summary>
    procedure Start;
    /// <summary>So weit weitermachen, wie es ohne Warten geht. Gibt zurück, ob der Lauf noch läuft.</summary>
    function Advance: Boolean;
    /// <summary>Lauf abbrechen: Das laufende Szenario scheitert mit Aborted, die übrigen bleiben ohne Lauf.
    /// </summary>
    procedure Stop;
    /// <summary>Stand des Ablaufs (noch nicht begonnen, läuft, beendet).</summary>
    property State: TAtlasScenarioRunState read FState;
    /// <summary>Ergebnisse in der Reihenfolge der Szenarien; noch nicht gelaufene stehen auf NotRun.</summary>
    property Results: TArray<TAtlasScenarioResult> read FResults;
    /// <summary>Index des laufenden Szenarios (-1 vor dem Start).</summary>
    property Index: Integer read FIndex;
    /// <summary>Wartet der Ablauf darauf, dass Atlas bereit wird? Der Grund steht in WaitReason.</summary>
    property Waiting: Boolean read GetWaiting;
    /// <summary>Warum Atlas noch nicht bereit ist, in der Sprache der Oberfläche; '' ohne Warten.</summary>
    property WaitReason: string read GetWaitReason;
    /// <summary>Wartezeit auf „bereit“ für die Szenarien des nächsten Laufs (Vorgabe cDefaultReadyTimeoutMs).
    /// </summary>
    property ReadyTimeoutMs: Integer read FReadyTimeoutMs write FReadyTimeoutMs;
    /// <summary>Ein Szenario beginnt (Index in der Liste).</summary>
    property OnScenarioStarted: TProc<Integer> read FOnScenarioStarted write FOnScenarioStarted;
    /// <summary>Ein Szenario hat sein Ergebnis (auch ungültige, Handschritte und Abbruch).</summary>
    property OnScenarioFinished: TProc<Integer> read FOnScenarioFinished write FOnScenarioFinished;
    /// <summary>Der Lauf ist zu Ende.</summary>
    property OnFinished: TProc read FOnFinished write FOnFinished;
  end;

implementation

{ TAtlasScenarioRunner }

constructor TAtlasScenarioRunner.Create(const AHost: IAtlasScenarioHost; const AScenarios: TArray<TAtlasScenario>);
begin
  inherited Create;
  FHost := AHost;
  FScenarios := AScenarios;
  FReadyTimeoutMs := cDefaultReadyTimeoutMs;
  FIndex := -1;
  ResetResults;
end;

destructor TAtlasScenarioRunner.Destroy;
begin
  FreeAndNil(FStepper);
  inherited Destroy;
end;

procedure TAtlasScenarioRunner.ResetResults;
var
  mIndex: Integer;
begin
  SetLength(FResults, Length(FScenarios));
  for mIndex := 0 to High(FScenarios) do
  begin
    FResults[mIndex] := Default(TAtlasScenarioResult);
    FResults[mIndex].Id := FScenarios[mIndex].Id;
    FResults[mIndex].StepCount := Length(FScenarios[mIndex].Steps);
  end;
end;

function TAtlasScenarioRunner.GetWaiting: Boolean;
begin
  Result := (FState = TAtlasScenarioRunState.Running) and (FStepper <> nil) and FStepper.Waiting;
end;

function TAtlasScenarioRunner.GetWaitReason: string;
begin
  Result := '';
  if FStepper <> nil then
  begin
    Result := FStepper.WaitReason;
  end;
end;

procedure TAtlasScenarioRunner.Start;
begin
  if FState = TAtlasScenarioRunState.Running then
  begin
    Exit;
  end;
  ResetResults;
  FreeAndNil(FStepper);
  // Neuer Lauf, neue Zählung der verlorenen Wartezeiten.
  FStepper := TAtlasScenarioStepper.Create(FHost, FReadyTimeoutMs);
  FState := TAtlasScenarioRunState.Running;
  FIndex := -1;
  AdvanceToNext;
end;

function TAtlasScenarioRunner.Advance: Boolean;
begin
  while FState = TAtlasScenarioRunState.Running do
  begin
    FStepper.Advance;
    FResults[FIndex] := FStepper.Result;
    if not FStepper.Done then
    begin
      Break;
    end;
    Publish(FIndex);
    AdvanceToNext;
  end;
  Result := FState = TAtlasScenarioRunState.Running;
end;

procedure TAtlasScenarioRunner.Stop;
begin
  if FState <> TAtlasScenarioRunState.Running then
  begin
    Exit;
  end;
  if (FIndex >= 0) and (FIndex < Length(FScenarios)) and (FResults[FIndex].Outcome = TAtlasScenarioOutcome.Running)
  then
  begin
    FStepper.Abort;
    FResults[FIndex] := FStepper.Result;
    Publish(FIndex);
  end;
  FinishRun;
end;

{ Szenarien wechseln }

/// <summary>Das Szenario AIndex beginnt; False, wenn es ohne Lauf sein Ergebnis hat (ungültig oder von Hand).
/// </summary>
function TAtlasScenarioRunner.PrepareScenario(AIndex: Integer): Boolean;
begin
  Result := (FScenarios[AIndex].Invalid = '') and not FScenarios[AIndex].Manual;
  if Result then
  begin
    FStepper.Start(FScenarios[AIndex]);
    FResults[AIndex] := FStepper.Result;
    if Assigned(FOnScenarioStarted) then
    begin
      FOnScenarioStarted(AIndex);
    end;
    Exit;
  end;
  if FScenarios[AIndex].Invalid <> '' then
  begin
    FResults[AIndex].Outcome := TAtlasScenarioOutcome.Invalid;
    FResults[AIndex].Failure.Message := FScenarios[AIndex].Invalid;
  end
  else
  begin
    FResults[AIndex].Outcome := TAtlasScenarioOutcome.Manual;
  end;
  Publish(AIndex);
end;

procedure TAtlasScenarioRunner.AdvanceToNext;
begin
  Inc(FIndex);
  while (FIndex < Length(FScenarios)) and not PrepareScenario(FIndex) do
  begin
    Inc(FIndex);
  end;
  if FIndex >= Length(FScenarios) then
  begin
    FinishRun;
  end;
end;

procedure TAtlasScenarioRunner.FinishRun;
begin
  FState := TAtlasScenarioRunState.Finished;
  if Assigned(FOnFinished) then
  begin
    FOnFinished();
  end;
end;

procedure TAtlasScenarioRunner.Publish(AIndex: Integer);
begin
  if Assigned(FOnScenarioFinished) then
  begin
    FOnScenarioFinished(AIndex);
  end;
end;

end.
