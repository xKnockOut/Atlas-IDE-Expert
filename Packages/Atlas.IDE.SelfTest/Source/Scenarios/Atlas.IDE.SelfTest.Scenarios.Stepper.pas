/// <summary>Ein Szenario als Zustandsmaschine ohne eigene Schleife: Advance geht so weit, wie es ohne Warten
/// geht.</summary>
/// <remarks>
/// Ein Szenario als Zustandsmaschine (#3638), ohne eigene Schleife und ohne Zeitgeber: Advance macht so viele Schritte,
/// wie ohne Warten gehen, und kehrt zurück, sobald auf eine Bedingung zu warten ist (Waiting). Der Ablauf über mehrere
/// Szenarien (Atlas.IDE.SelfTest.Scenarios.Runner) ruft Advance in kurzen Abständen im Hauptthread auf. Alles, was die
/// IDE tut, geht über IAtlasScenarioHost.
///
/// Phasen: warten, bis Atlas bereit ist (nach ReadyTimeoutMs scheitert das Szenario mit NotReady, die übrigen des Laufs
/// gleich mit), Datei öffnen und wieder auf „bereit“ warten (ein Projektwechsel lässt den Server neu indizieren),
/// Stelle ansteuern, die Schritte ausführen (Befehl, Taste, Warten auf einen Prüfpunkt, eine Bedingung halten, Modul
/// ab- und anmelden, Störung), dann die Erwartungen prüfen (gewartet wird höchstens bis zur Zeitgrenze des Szenarios;
/// gilt eine Erwartung erst nach ihrer Höchstzeit, ist es TooSlow) und zuletzt das Protokoll auf Ausnahmen seit Beginn.
/// Eine Ausnahme im Host bricht nur das Szenario ab (StepFailed).
/// Hat ein Schritt die IDE gestört (#3926, #4013), stellt der Ablauf sie am Ende zurück, wie immer das Szenario endet:
/// vor dem Blick ins Protokoll, damit eine Ausnahme beim Wieder-Anmelden auffällt. Den Prüfpunkt hang.max beantwortet
/// er selbst aus seinem Takt. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Stepper;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.HangMeter;

type
  TAtlasScenarioStepper = class
  private type
{$SCOPEDENUMS ON}
    TPhase = (Gate, Open, Place, Steps, WaitStep, HoldStep, Expect, Finish, Done);
{$SCOPEDENUMS OFF}
  private
    FHost: IAtlasScenarioHost;
    FScenario: TAtlasScenario;
    FResult: TAtlasScenarioResult;
    FPhase: TPhase;
    FAfterGate: TPhase;
    FWaiting: Boolean;
    FWaitReason: string;
    FGateLost: Boolean;
    FReadyTimeoutMs: Integer;
    FHang: TAtlasScenarioHangMeter;
    /// <summary>Hat ein Schritt die IDE gestört, und sie ist noch nicht zurückgestellt?</summary>
    FDisrupted: Boolean;
    /// <summary>Beginn der Wartezeit der Phase Gate, WaitStep bzw. HoldStep (sie schließen einander aus).</summary>
    FPhaseStartMs: Int64;
    FStartMs: Int64;
    FLastStepMs: Int64;
    FStepIndex: Integer;
    FExpectIndex: Integer;
    FLogMark: Int64;
    FText: string;
    /// <summary>Einen Schritt in der aktuellen Phase; False, wenn auf eine Bedingung zu warten ist.</summary>
    function Move: Boolean;
    /// <summary>Phase Gate: wartet, bis Atlas bereit ist; nach der Höchstzeit (oder nach einer schon verlorenen
    /// Wartezeit) scheitert das Szenario mit NotReady.</summary>
    function DoGate: Boolean;
    /// <summary>Phase Open: Marke im Protokoll setzen, Projekt und Datei öffnen und danach auf Bereitschaft warten;
    /// scheitert, wenn das Öffnen misslingt.</summary>
    function DoOpen: Boolean;
    /// <summary>Phase Place: Zeitmessung beginnen und die Schreibmarke an die Stelle des Szenarios setzen; scheitert,
    /// wenn die Stelle fehlt.</summary>
    function DoPlace: Boolean;
    /// <summary>Phase Steps: nächsten Schritt ausführen oder in WaitStep bzw. HoldStep wechseln; nach dem letzten
    /// Schritt zu den Erwartungen.</summary>
    function DoSteps: Boolean;
    /// <summary>Phase WaitStep: Bedingung des Schritts prüfen; False, solange sie nicht gilt und die Höchstzeit nicht
    /// abgelaufen ist.</summary>
    function DoWaitStep: Boolean;
    /// <summary>Phase HoldStep: scheitert, sobald die Bedingung des Schritts nicht gilt; False, solange sie gilt und
    /// ihre Zeit nicht um ist.</summary>
    function DoHoldStep: Boolean;
    /// <summary>Wert des Prüfpunkts von ACondition; hang.max aus dem eigenen Takt, alle anderen aus der IDE.</summary>
    function ReadValue(const ACondition: TAtlasScenarioCondition): TAtlasSelfTestValue;
    /// <summary>Der wartende Schritt ist erledigt: weiter mit dem nächsten.</summary>
    procedure NextStep;
    /// <summary>Stellt die IDE zurück, wenn ein Schritt sie gestört hat (einmal je Szenario). Misslingt das, steht der
    /// Grund in AError.</summary>
    function RestoreOnce(out AError: string): Boolean;
    /// <summary>Phase Expect: nächste Erwartung prüfen; False, solange sie nicht gilt und die Zeit des Szenarios nicht
    /// abgelaufen ist.</summary>
    function DoExpect: Boolean;
    /// <summary>Phase Finish: IDE zurückstellen; misslingt das oder stehen Ausnahmen im Protokoll seit der Marke,
    /// scheitert das Szenario, sonst ist es bestanden.</summary>
    function DoFinish: Boolean;
    /// <summary>In die Phase Gate wechseln; danach geht es mit ANext weiter.</summary>
    procedure EnterGate(ANext: TPhase);
    /// <summary>Szenario mit AOutcome abschließen (Dauer ab Beginn, Warten beendet, Phase Done).</summary>
    procedure Complete(AOutcome: TAtlasScenarioOutcome);
    /// <summary>Szenario mit einem Fehlschlag der Art AKind und dem Text AMessage beim aktuellen Schritt
    /// abschließen.</summary>
    procedure Fail(AKind: TAtlasScenarioFailureKind; const AMessage: string);
    /// <summary>Szenario mit AFailure und dem Auszug aus dem Protokoll als fehlgeschlagen abschließen und die IDE
    /// zurückstellen.</summary>
    procedure FailWith(const AFailure: TAtlasScenarioFailure);
    /// <summary>Gibt AStep an die IDE; False und der Grund in AError, wenn er nicht gelingt.</summary>
    function Execute(const AStep: TAtlasScenarioStep; out AError: string): Boolean;
    /// <summary>Führt einen Schritt aus, auf den nicht zu warten ist; ein Fehler lässt das Szenario scheitern.
    /// </summary>
    procedure RunStep(const AStep: TAtlasScenarioStep);
    /// <summary>Lesefunktion von Done: Ist die Phase Done erreicht?</summary>
    function GetDone: Boolean;
  public
    /// <summary>AReadyTimeoutMs: So lange wartet das Szenario auf „Atlas ist bereit“.</summary>
    constructor Create(const AHost: IAtlasScenarioHost; AReadyTimeoutMs: Integer);
    /// <summary>AScenario beginnt (die Phase „bereit“ läuft zuerst); vorher gelaufene Ergebnisse gehen verloren.
    /// </summary>
    procedure Start(const AScenario: TAtlasScenario);
    /// <summary>So weit weitermachen, wie es ohne Warten geht. Gibt zurück, ob das Szenario noch läuft.</summary>
    function Advance: Boolean;
    /// <summary>Szenario abbrechen: Es scheitert mit Aborted; ohne Wirkung, wenn es zu Ende ist.</summary>
    procedure Abort;
    /// <summary>Ist das Szenario zu Ende (bestanden oder gescheitert)? Vor Start gilt es als zu Ende.</summary>
    property Done: Boolean read GetDone;
    /// <summary>Wartet das Szenario darauf, dass Atlas bereit wird? Der Grund steht in WaitReason.</summary>
    property Waiting: Boolean read FWaiting;
    /// <summary>Warum Atlas noch nicht bereit ist, in der Sprache der Oberfläche; '' ohne Warten.</summary>
    property WaitReason: string read FWaitReason;
    /// <summary>Ergebnis des Szenarios; bis zum Ende mit dem Stand des laufenden Schritts.</summary>
    property Result: TAtlasScenarioResult read FResult;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Conditions,
  Atlas.IDE.SelfTest.Scenarios.Failures,
  Atlas.IDE.SelfTest.Scenarios.Keys,
  Atlas.IDE.SelfTest.Scenarios.Paths,
  Atlas.IDE.SelfTest.Scenarios.Places;

const
  cNotReady = 'Atlas is not ready: %s';
  cOpenFailed = 'Cannot open %s: %s';
  cPlaceNotFound = 'The place is not in the file';
  cGoToFailed = 'Cannot move the caret: %s';
  cUnknownKey = 'Unknown key combination';
  cStepFailed = 'Step %d (%s): %s';
  cNotRestored = 'The IDE is not back in its initial state: %s';
  cTwoReasons = '%s. %s';
  /// <summary>Schritte, nach denen die IDE zurückzustellen ist.</summary>
  cDisrupting = [TAtlasScenarioStepKind.Unload, TAtlasScenarioStepKind.Load, TAtlasScenarioStepKind.Fault];

{ TAtlasScenarioStepper }

constructor TAtlasScenarioStepper.Create(const AHost: IAtlasScenarioHost; AReadyTimeoutMs: Integer);
begin
  inherited Create;
  FHost := AHost;
  FReadyTimeoutMs := AReadyTimeoutMs;
  FPhase := TPhase.Done;
  FStartMs := -1;
end;

function TAtlasScenarioStepper.GetDone: Boolean;
begin
  Result := FPhase = TPhase.Done;
end;

procedure TAtlasScenarioStepper.Start(const AScenario: TAtlasScenario);
begin
  FScenario := AScenario;
  FResult := Default(TAtlasScenarioResult);
  FResult.Id := AScenario.Id;
  FResult.StepCount := Length(AScenario.Steps);
  FResult.Outcome := TAtlasScenarioOutcome.Running;
  FWaiting := False;
  FDisrupted := False;
  FStartMs := -1;
  FStepIndex := 0;
  FExpectIndex := 0;
  FText := '';
  EnterGate(TPhase.Open);
end;

function TAtlasScenarioStepper.Advance: Boolean;
var
  mMoved: Boolean;
begin
  mMoved := True;
  FHang.Beat(FHost.NowMs);
  try
    while mMoved and (FPhase <> TPhase.Done) do
    begin
      mMoved := Move;
    end;
  except
    on E: Exception do
    begin
      // Ein Fehler des Hosts bricht nur dieses Szenario ab, nie den Lauf.
      if FPhase <> TPhase.Done then
      begin
        Fail(TAtlasScenarioFailureKind.StepFailed, TAtlasScenarioFailures.HostException(E));
      end;
    end;
  end;
  Result := FPhase <> TPhase.Done;
end;

function TAtlasScenarioStepper.Move: Boolean;
begin
  case FPhase of
    TPhase.Gate: Result := DoGate;
    TPhase.Open: Result := DoOpen;
    TPhase.Place: Result := DoPlace;
    TPhase.Steps: Result := DoSteps;
    TPhase.WaitStep: Result := DoWaitStep;
    TPhase.HoldStep: Result := DoHoldStep;
    TPhase.Expect: Result := DoExpect;
  else
    Result := DoFinish;
  end;
end;

procedure TAtlasScenarioStepper.Abort;
var
  mError: string;
begin
  if FPhase <> TPhase.Done then
  begin
    FResult.Failure.Kind := TAtlasScenarioFailureKind.Aborted;
    FResult.Failure.Message := TAtlasScenarioFailures.StoppedMessage;
    if not RestoreOnce(mError) then
    begin
      FResult.Failure.Message := Format(cTwoReasons, [FResult.Failure.Message, mError]);
    end;
    Complete(TAtlasScenarioOutcome.Failed);
  end;
end;

function TAtlasScenarioStepper.RestoreOnce(out AError: string): Boolean;
begin
  Result := True;
  AError := '';
  if FDisrupted then
  begin
    FDisrupted := False;
    Result := FHost.Disruption.Restore(AError);
    if not Result then
    begin
      AError := Format(cNotRestored, [AError]);
    end;
  end;
end;

function TAtlasScenarioStepper.ReadValue(const ACondition: TAtlasScenarioCondition): TAtlasSelfTestValue;
begin
  if ACondition.Probe = TAtlasScenarioHangMeter.cProbe then
  begin
    Result := FHang.Value(FHost.NowMs);
  end
  else
  begin
    Result := FHost.ReadProbe(ACondition.Probe, ACondition.Argument);
  end;
end;

procedure TAtlasScenarioStepper.EnterGate(ANext: TPhase);
begin
  FAfterGate := ANext;
  FPhaseStartMs := FHost.NowMs;
  FPhase := TPhase.Gate;
end;

procedure TAtlasScenarioStepper.Complete(AOutcome: TAtlasScenarioOutcome);
begin
  FResult.Outcome := AOutcome;
  if FStartMs >= 0 then
  begin
    FResult.DurationMs := Integer(FHost.NowMs - FStartMs);
  end;
  FWaiting := False;
  FPhase := TPhase.Done;
end;

procedure TAtlasScenarioStepper.FailWith(const AFailure: TAtlasScenarioFailure);
var
  mError: string;
begin
  FResult.Failure := AFailure;
  if not RestoreOnce(mError) then
  begin
    if AFailure.Message <> '' then
    begin
      mError := Format(cTwoReasons, [AFailure.Message, mError]);
    end;
    FResult.Failure.Message := mError;
  end;
  FResult.LogExcerpt := TAtlasScenarioFailures.LogTail(FHost, FLogMark);
  Complete(TAtlasScenarioOutcome.Failed);
end;

procedure TAtlasScenarioStepper.Fail(AKind: TAtlasScenarioFailureKind; const AMessage: string);
begin
  FailWith(TAtlasScenarioFailures.WithMessage(AKind, FResult.StepNumber, AMessage));
end;

{ Phasen }

function TAtlasScenarioStepper.DoGate: Boolean;
var
  mReason: string;
begin
  Result := True;
  if FHost.IsReady(mReason) then
  begin
    FWaiting := False;
    FWaitReason := '';
    FGateLost := False;
    FPhase := FAfterGate;
    Exit;
  end;
  FWaiting := True;
  FWaitReason := mReason;
  if FGateLost or (FHost.NowMs - FPhaseStartMs >= FReadyTimeoutMs) then
  begin
    // Nach der ersten verlorenen Wartezeit scheitern die übrigen Szenarien sofort, statt je so lange zu warten.
    FGateLost := True;
    Fail(TAtlasScenarioFailureKind.NotReady, Format(cNotReady, [mReason]));
  end
  else
  begin
    Result := False;
  end;
end;

function TAtlasScenarioStepper.DoOpen: Boolean;
var
  mError: string;
begin
  Result := True;
  FLogMark := FHost.LogMark;
  if FScenario.FileName = '' then
  begin
    EnterGate(TPhase.Place);
  end
  else if FHost.OpenFile(TAtlasScenarioPaths.ProjectPath(FScenario), TAtlasScenarioPaths.FilePath(FScenario), FText,
    mError) then
  begin
    EnterGate(TPhase.Place);
  end
  else
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, Format(cOpenFailed, [FScenario.FileName, mError]));
  end;
end;

function TAtlasScenarioStepper.DoPlace: Boolean;
var
  mLine, mCharacter: Integer;
  mError: string;
begin
  Result := True;
  FStartMs := FHost.NowMs;
  FLastStepMs := FStartMs;
  FHang.Start(FStartMs);
  FPhase := TPhase.Steps;
  if FScenario.Place.Kind = TAtlasScenarioPlaceKind.None then
  begin
    Exit;
  end;
  if not TAtlasScenarioPlaces.Resolve(FScenario.Place, FText, mLine, mCharacter) then
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, cPlaceNotFound);
  end
  else if not FHost.MoveCaret(mLine, mCharacter, mError) then
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, Format(cGoToFailed, [mError]));
  end;
end;

function TAtlasScenarioStepper.Execute(const AStep: TAtlasScenarioStep; out AError: string): Boolean;
var
  mKey: TAtlasScenarioKey;
begin
  AError := '';
  // Vor dem Aufruf: Auch ein gescheiterter Schritt kann die Hälfte getan haben.
  FDisrupted := FDisrupted or (AStep.Kind in cDisrupting);
  case AStep.Kind of
    TAtlasScenarioStepKind.Command:
      Result := FHost.RunCommand(AStep.Command, AError);
    TAtlasScenarioStepKind.Unload:
      Result := FHost.Disruption.UnloadModule(AStep.Command, AStep.WholePackage, AError);
    TAtlasScenarioStepKind.Load:
      Result := FHost.Disruption.LoadModule(AStep.Command, AError);
    TAtlasScenarioStepKind.Fault:
      Result := FHost.Disruption.InjectFault(AStep.Fault, AError);
  else
    Result := TAtlasScenarioKeys.Parse(AStep.Command, mKey);
    if Result then
    begin
      Result := FHost.PressKey(mKey, AError);
    end
    else
    begin
      AError := cUnknownKey;
    end;
  end;
end;

procedure TAtlasScenarioStepper.RunStep(const AStep: TAtlasScenarioStep);
var
  mError: string;
begin
  if Execute(AStep, mError) then
  begin
    NextStep;
  end
  else
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, Format(cStepFailed, [FStepIndex + 1, FResult.StepText, mError]));
  end;
end;

procedure TAtlasScenarioStepper.NextStep;
begin
  FLastStepMs := FHost.NowMs;
  Inc(FStepIndex);
  FPhase := TPhase.Steps;
end;

function TAtlasScenarioStepper.DoSteps: Boolean;
begin
  Result := True;
  if FStepIndex > High(FScenario.Steps) then
  begin
    FExpectIndex := 0;
    FPhase := TPhase.Expect;
    Exit;
  end;
  FResult.StepNumber := FStepIndex + 1;
  FResult.StepText := TAtlasScenarioFailures.StepText(FScenario.Steps[FStepIndex]);
  FPhaseStartMs := FHost.NowMs;
  case FScenario.Steps[FStepIndex].Kind of
    TAtlasScenarioStepKind.WaitFor:
      FPhase := TPhase.WaitStep;
    TAtlasScenarioStepKind.Hold:
      FPhase := TPhase.HoldStep;
  else
    // Eine Taste verarbeitet die IDE erst in ihrer Nachrichtenschleife: Der nächste Schritt wartet auf den nächsten Takt.
    Result := FScenario.Steps[FStepIndex].Kind <> TAtlasScenarioStepKind.Key;
    RunStep(FScenario.Steps[FStepIndex]);
  end;
end;

function TAtlasScenarioStepper.DoWaitStep: Boolean;
var
  mStep: TAtlasScenarioStep;
  mValue: TAtlasSelfTestValue;
begin
  Result := True;
  mStep := FScenario.Steps[FStepIndex];
  mValue := ReadValue(mStep.Condition);
  if TAtlasScenarioConditions.Holds(mStep.Condition, mValue) then
  begin
    NextStep;
  end
  else if FHost.NowMs - FPhaseStartMs >= TAtlasScenarioConditions.StepTimeout(mStep, FScenario) then
  begin
    FailWith(TAtlasScenarioFailures.Condition(FHost, mStep.Condition, mValue, FStepIndex + 1,
      FHost.NowMs - FPhaseStartMs));
  end
  else
  begin
    Result := False;
  end;
end;

function TAtlasScenarioStepper.DoHoldStep: Boolean;
var
  mStep: TAtlasScenarioStep;
  mValue: TAtlasSelfTestValue;
  mElapsed: Int64;
begin
  mStep := FScenario.Steps[FStepIndex];
  mValue := ReadValue(mStep.Condition);
  mElapsed := FHost.NowMs - FPhaseStartMs;
  Result := mElapsed >= mStep.ForMs;
  // Erst die Bedingung, dann die Zeit: Was während eines Hängers geschah, zählt noch.
  if not TAtlasScenarioConditions.Holds(mStep.Condition, mValue) then
  begin
    Result := True;
    FailWith(TAtlasScenarioFailures.Condition(FHost, mStep.Condition, mValue, FStepIndex + 1, mElapsed));
  end
  else if Result then
  begin
    NextStep;
  end;
end;

function TAtlasScenarioStepper.DoExpect: Boolean;
var
  mExpectation: TAtlasScenarioExpectation;
  mValue: TAtlasSelfTestValue;
  mElapsed: Int64;
begin
  Result := True;
  if FExpectIndex > High(FScenario.Expectations) then
  begin
    FPhase := TPhase.Finish;
    Exit;
  end;
  mExpectation := FScenario.Expectations[FExpectIndex];
  mValue := ReadValue(mExpectation.Condition);
  mElapsed := FHost.NowMs - FLastStepMs;
  if TAtlasScenarioConditions.Holds(mExpectation.Condition, mValue) then
  begin
    if (mExpectation.MaxMs > 0) and (mElapsed > mExpectation.MaxMs) then
    begin
      FailWith(TAtlasScenarioFailures.TooSlow(mExpectation, mValue, mElapsed));
    end
    else
    begin
      Inc(FExpectIndex);
    end;
  end
  else if mElapsed >= FScenario.TimeoutMs then
  begin
    FailWith(TAtlasScenarioFailures.Condition(FHost, mExpectation.Condition, mValue, 0, mElapsed));
  end
  else
  begin
    Result := False;
  end;
end;

function TAtlasScenarioStepper.DoFinish: Boolean;
var
  mLine, mError: string;
begin
  Result := True;
  if not RestoreOnce(mError) then
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, mError);
    Exit;
  end;
  if FScenario.NoLogException then
  begin
    for mLine in FHost.LogLinesSince(FLogMark) do
    begin
      if TAtlasScenarioFailures.IsLogException(mLine) then
      begin
        FailWith(TAtlasScenarioFailures.LogException(mLine, FResult.StepNumber));
        Exit;
      end;
    end;
  end;
  Complete(TAtlasScenarioOutcome.Passed);
end;

end.
