unit Atlas.IDE.SelfTest.Scenarios.Runner;

// Ablauf der Szenarien (#3638) als Zustandsmaschine ohne eigene Schleife und ohne Zeitgeber: Der Aufrufer (das
// Fenster oder der Lauf ohne Hand) ruft Advance in kurzen Abständen im Hauptthread auf; jeder Aufruf macht so
// viele Schritte, wie ohne Warten gehen, und kehrt zurück, sobald auf eine Bedingung zu warten ist. Gewartet wird
// nur auf Bedingungen mit Höchstzeit, nie auf feste Pausen. Alles, was die IDE tut, geht über IAtlasScenarioHost;
// Tests führen den Ablauf mit einer Attrappe und einer Uhr, die sie selbst weiterstellen.
//
// Je Szenario: Ungültige und Handschritte bekommen sofort ihr Ergebnis. Sonst: warten, bis Atlas bereit ist (nach
// ReadyTimeoutMs scheitert das Szenario mit NotReady, die übrigen gleich mit), Datei öffnen und wieder auf
// „bereit“ warten (ein Projektwechsel lässt den Server neu indizieren), Stelle ansteuern, die Schritte ausführen
// (Befehl, Taste, Warten auf einen Prüfpunkt), dann die Erwartungen prüfen (gewartet wird höchstens bis zur
// Zeitgrenze des Szenarios; gilt eine Erwartung erst nach ihrer Höchstzeit, ist es TooSlow) und zuletzt das
// Protokoll auf Ausnahmen seit Beginn. Eine Ausnahme im Host bricht nur das Szenario ab (StepFailed).
// Ohne VCL.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract;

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
    /// <summary>So viele Protokollzeilen (die letzten) trägt das Ergebnis eines gescheiterten Szenarios.</summary>
    cMaxLogLines = 40;
  private type
{$SCOPEDENUMS ON}
    TPhase = (Gate, Open, Place, Steps, WaitStep, Expect, Finish);
{$SCOPEDENUMS OFF}
  private
    FHost: IAtlasScenarioHost;
    FScenarios: TArray<TAtlasScenario>;
    FResults: TArray<TAtlasScenarioResult>;
    FCurrent: TAtlasScenario;
    FState: TAtlasScenarioRunState;
    FIndex: Integer;
    FPhase: TPhase;
    FAfterGate: TPhase;
    FWaiting: Boolean;
    FWaitReason: string;
    FGateLost: Boolean;
    FReadyTimeoutMs: Integer;
    FGateStartMs: Int64;
    FStartMs: Int64;
    FLastStepMs: Int64;
    FWaitStartMs: Int64;
    FStepIndex: Integer;
    FExpectIndex: Integer;
    FLogMark: Int64;
    FText: string;
    FOnScenarioStarted: TProc<Integer>;
    FOnScenarioFinished: TProc<Integer>;
    FOnFinished: TProc;
    procedure Work;
    function Move: Boolean;
    function DoGate: Boolean;
    function DoOpen: Boolean;
    function DoPlace: Boolean;
    function DoSteps: Boolean;
    function DoWaitStep: Boolean;
    function DoExpect: Boolean;
    function DoFinish: Boolean;
    function PrepareScenario(AIndex: Integer): Boolean;
    procedure AdvanceToNext;
    procedure FinishRun;
    procedure EnterGate(ANext: TPhase);
    procedure Publish(AIndex: Integer);
    procedure Complete(AOutcome: TAtlasScenarioOutcome);
    procedure Fail(AKind: TAtlasScenarioFailureKind; const AMessage: string);
    procedure FailWith(const AFailure: TAtlasScenarioFailure);
    procedure FailCondition(const ACondition: TAtlasScenarioCondition; const AValue: TAtlasSelfTestValue;
      AStepNumber: Integer; AReferenceMs: Int64);
    procedure FailTooSlow(const AExpectation: TAtlasScenarioExpectation; const AValue: TAtlasSelfTestValue;
      AElapsedMs: Int64);
    procedure Describe(AStepIndex: Integer);
    procedure RunStep(const AStep: TAtlasScenarioStep);
    function LogTail: TArray<string>;
    function StepTimeout(const AStep: TAtlasScenarioStep): Int64;
    procedure ResetResults;
  public
    /// <summary>AScenarios sind die Szenarien dieses Laufs in ihrer Reihenfolge (die Auswahl trifft der Aufrufer).
    /// </summary>
    constructor Create(const AHost: IAtlasScenarioHost; const AScenarios: TArray<TAtlasScenario>);
    /// <summary>Lauf beginnen (oder von vorn, wenn er zu Ende war); ohne Wirkung, solange er läuft.</summary>
    procedure Start;
    /// <summary>So weit weitermachen, wie es ohne Warten geht. Gibt zurück, ob der Lauf noch läuft.</summary>
    function Advance: Boolean;
    /// <summary>Lauf abbrechen: Das laufende Szenario scheitert mit Aborted, die übrigen bleiben ohne Lauf.
    /// </summary>
    procedure Stop;
    /// <summary>Steht in der Protokollzeile eine Ausnahme (Fehlerzeile von Atlas oder eine bekannte
    /// Ausnahmeklasse)?</summary>
    class function IsLogException(const ALine: string): Boolean; static;
    /// <summary>Pfad des Projekts eines Szenarios: relativ zum Ordner der Szenariodatei; '' ohne Projekt.
    /// Trenner sind die der Plattform.</summary>
    class function ProjectPath(const AScenario: TAtlasScenario): string; static;
    /// <summary>Pfad der Datei eines Szenarios: relativ zum Ordner des Projekts (ohne Projekt zum Ordner der
    /// Szenariodatei); '' ohne Datei.</summary>
    class function FilePath(const AScenario: TAtlasScenario): string; static;
    property State: TAtlasScenarioRunState read FState;
    /// <summary>Ergebnisse in der Reihenfolge der Szenarien; noch nicht gelaufene stehen auf NotRun.</summary>
    property Results: TArray<TAtlasScenarioResult> read FResults;
    /// <summary>Index des laufenden Szenarios (-1 vor dem Start).</summary>
    property Index: Integer read FIndex;
    /// <summary>Wartet der Ablauf darauf, dass Atlas bereit wird? Der Grund steht in WaitReason.</summary>
    property Waiting: Boolean read FWaiting;
    property WaitReason: string read FWaitReason;
    property ReadyTimeoutMs: Integer read FReadyTimeoutMs write FReadyTimeoutMs;
    /// <summary>Ein Szenario beginnt (Index in der Liste).</summary>
    property OnScenarioStarted: TProc<Integer> read FOnScenarioStarted write FOnScenarioStarted;
    /// <summary>Ein Szenario hat sein Ergebnis (auch ungültige, Handschritte und Abbruch).</summary>
    property OnScenarioFinished: TProc<Integer> read FOnScenarioFinished write FOnScenarioFinished;
    /// <summary>Der Lauf ist zu Ende.</summary>
    property OnFinished: TProc read FOnFinished write FOnFinished;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Conditions,
  Atlas.IDE.SelfTest.Scenarios.Places;

const
  cNotReady = 'Atlas is not ready: %s';
  cOpenFailed = 'Cannot open %s: %s';
  cPlaceNotFound = 'The place is not in the file';
  cGoToFailed = 'Cannot move the caret: %s';
  cStepFailed = 'Step %d (%s): %s';
  cUnknownProbe = 'No module offers the probe %s';
  cProbeNotReady = 'The probe %s is not ready';
  cHostException = '%s: %s';
  cRunStopped = 'Stopped by the user';
  cLogException = 'Exception in atlas.log: %s';
  cLogMarkers: array[0..5] of string = (' · Fehler in ', 'Exception:', 'EAccessViolation', 'EInvalidPointer',
    'EOutOfMemory', 'EStackOverflow');

/// <summary>Beginnt AText mit einem Laufwerk oder einem Trenner?</summary>
function IsRooted(const AText: string): Boolean;
begin
  Result := (AText <> '') and ((AText[1] = '/') or (AText[1] = '\'));
  if not Result then
  begin
    Result := (Length(AText) >= 2) and (AText[2] = ':');
  end;
end;

/// <summary>Die Trenner / und \ durch den der Plattform ersetzt.</summary>
function WithPlatformDelimiters(const AText: string): string;
begin
  Result := StringReplace(StringReplace(AText, '/', PathDelim, [rfReplaceAll]), '\', PathDelim, [rfReplaceAll]);
end;

/// <summary>ARelative unter ABase (einem Ordner oder ''); ein absoluter Pfad bleibt.</summary>
function Combine(const ABase, ARelative: string): string;
begin
  Result := WithPlatformDelimiters(ARelative);
  if (ARelative <> '') and (ABase <> '') and not IsRooted(ARelative) then
  begin
    Result := IncludeTrailingPathDelimiter(WithPlatformDelimiters(ABase)) + Result;
  end;
end;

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

procedure TAtlasScenarioRunner.Start;
begin
  if FState = TAtlasScenarioRunState.Running then
  begin
    Exit;
  end;
  ResetResults;
  FState := TAtlasScenarioRunState.Running;
  FIndex := -1;
  AdvanceToNext;
end;

function TAtlasScenarioRunner.Advance: Boolean;
begin
  if FState = TAtlasScenarioRunState.Running then
  begin
    try
      Work;
    except
      on E: Exception do
      begin
        // Ein Fehler des Hosts bricht nur das laufende Szenario ab, nie den Lauf.
        if (FState = TAtlasScenarioRunState.Running) and (FIndex < Length(FScenarios)) then
        begin
          Fail(TAtlasScenarioFailureKind.StepFailed, Format(cHostException, [E.ClassName, E.Message]));
        end;
      end;
    end;
  end;
  Result := FState = TAtlasScenarioRunState.Running;
end;

procedure TAtlasScenarioRunner.Work;
var
  mMoved: Boolean;
begin
  mMoved := True;
  while mMoved and (FState = TAtlasScenarioRunState.Running) do
  begin
    mMoved := Move;
  end;
end;

function TAtlasScenarioRunner.Move: Boolean;
begin
  case FPhase of
    TPhase.Gate: Result := DoGate;
    TPhase.Open: Result := DoOpen;
    TPhase.Place: Result := DoPlace;
    TPhase.Steps: Result := DoSteps;
    TPhase.WaitStep: Result := DoWaitStep;
    TPhase.Expect: Result := DoExpect;
  else
    Result := DoFinish;
  end;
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
    FResults[FIndex].Outcome := TAtlasScenarioOutcome.Failed;
    FResults[FIndex].Failure.Kind := TAtlasScenarioFailureKind.Aborted;
    FResults[FIndex].Failure.Message := cRunStopped;
    if FStartMs >= 0 then
    begin
      FResults[FIndex].DurationMs := Integer(FHost.NowMs - FStartMs);
    end;
    Publish(FIndex);
  end;
  FinishRun;
end;

{ Szenarien wechseln }

function TAtlasScenarioRunner.PrepareScenario(AIndex: Integer): Boolean;
begin
  FCurrent := FScenarios[AIndex];
  FWaiting := False;
  Result := (FCurrent.Invalid = '') and not FCurrent.Manual;
  if Result then
  begin
    FResults[AIndex].Outcome := TAtlasScenarioOutcome.Running;
    FStartMs := -1;
    FStepIndex := 0;
    FExpectIndex := 0;
    FText := '';
    EnterGate(TPhase.Open);
    if Assigned(FOnScenarioStarted) then
    begin
      FOnScenarioStarted(AIndex);
    end;
    Exit;
  end;
  if FCurrent.Invalid <> '' then
  begin
    FResults[AIndex].Outcome := TAtlasScenarioOutcome.Invalid;
    FResults[AIndex].Failure.Message := FCurrent.Invalid;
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
  FWaiting := False;
  if Assigned(FOnFinished) then
  begin
    FOnFinished();
  end;
end;

procedure TAtlasScenarioRunner.EnterGate(ANext: TPhase);
begin
  FAfterGate := ANext;
  FGateStartMs := FHost.NowMs;
  FPhase := TPhase.Gate;
end;

procedure TAtlasScenarioRunner.Publish(AIndex: Integer);
begin
  if Assigned(FOnScenarioFinished) then
  begin
    FOnScenarioFinished(AIndex);
  end;
end;

procedure TAtlasScenarioRunner.Complete(AOutcome: TAtlasScenarioOutcome);
begin
  FResults[FIndex].Outcome := AOutcome;
  if FStartMs >= 0 then
  begin
    FResults[FIndex].DurationMs := Integer(FHost.NowMs - FStartMs);
  end;
  Publish(FIndex);
  AdvanceToNext;
end;

{ Ergebnis eines gescheiterten Szenarios }

function TAtlasScenarioRunner.LogTail: TArray<string>;
var
  mLines: TArray<string>;
  mFrom, mIndex: Integer;
begin
  Result := nil;
  try
    mLines := FHost.LogLinesSince(FLogMark);
  except
    on E: Exception do
    begin
      mLines := TArray<string>.Create(Format(cHostException, [E.ClassName, E.Message]));
    end;
  end;
  mFrom := Length(mLines) - cMaxLogLines;
  if mFrom < 0 then
  begin
    mFrom := 0;
  end;
  SetLength(Result, Length(mLines) - mFrom);
  for mIndex := mFrom to High(mLines) do
  begin
    Result[mIndex - mFrom] := mLines[mIndex];
  end;
end;

procedure TAtlasScenarioRunner.FailWith(const AFailure: TAtlasScenarioFailure);
begin
  FResults[FIndex].Failure := AFailure;
  FResults[FIndex].LogExcerpt := LogTail;
  Complete(TAtlasScenarioOutcome.Failed);
end;

procedure TAtlasScenarioRunner.Fail(AKind: TAtlasScenarioFailureKind; const AMessage: string);
var
  mFailure: TAtlasScenarioFailure;
begin
  mFailure := Default(TAtlasScenarioFailure);
  mFailure.Kind := AKind;
  mFailure.Message := AMessage;
  mFailure.StepNumber := FResults[FIndex].StepNumber;
  FailWith(mFailure);
end;

procedure TAtlasScenarioRunner.FailCondition(const ACondition: TAtlasScenarioCondition;
  const AValue: TAtlasSelfTestValue; AStepNumber: Integer; AReferenceMs: Int64);
var
  mFailure: TAtlasScenarioFailure;
begin
  mFailure := Default(TAtlasScenarioFailure);
  mFailure.Probe := ACondition.Probe;
  mFailure.Compare := ACondition.Compare;
  mFailure.ExpectedText := TAtlasScenarioConditions.ExpectedText(ACondition);
  mFailure.ActualText := TAtlasScenarioConditions.ValueText(AValue);
  mFailure.ElapsedMs := Integer(FHost.NowMs - AReferenceMs);
  mFailure.StepNumber := AStepNumber;
  if AValue.Ready then
  begin
    mFailure.Kind := TAtlasScenarioFailureKind.Mismatch;
  end
  else
  begin
    mFailure.Kind := TAtlasScenarioFailureKind.NotReady;
    if FHost.HasProbe(ACondition.Probe) then
    begin
      mFailure.Message := Format(cProbeNotReady, [ACondition.Probe]);
    end
    else
    begin
      mFailure.Message := Format(cUnknownProbe, [ACondition.Probe]);
    end;
  end;
  FailWith(mFailure);
end;

procedure TAtlasScenarioRunner.FailTooSlow(const AExpectation: TAtlasScenarioExpectation;
  const AValue: TAtlasSelfTestValue; AElapsedMs: Int64);
var
  mFailure: TAtlasScenarioFailure;
begin
  mFailure := Default(TAtlasScenarioFailure);
  mFailure.Kind := TAtlasScenarioFailureKind.TooSlow;
  mFailure.Probe := AExpectation.Condition.Probe;
  mFailure.Compare := AExpectation.Condition.Compare;
  mFailure.ExpectedText := TAtlasScenarioConditions.ExpectedText(AExpectation.Condition);
  mFailure.ActualText := TAtlasScenarioConditions.ValueText(AValue);
  mFailure.ElapsedMs := Integer(AElapsedMs);
  mFailure.MaxMs := AExpectation.MaxMs;
  FailWith(mFailure);
end;

{ Phasen eines Szenarios }

function TAtlasScenarioRunner.DoGate: Boolean;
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
  if FGateLost or (FHost.NowMs - FGateStartMs >= FReadyTimeoutMs) then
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

function TAtlasScenarioRunner.DoOpen: Boolean;
var
  mError: string;
begin
  Result := True;
  FLogMark := FHost.LogMark;
  if FCurrent.FileName = '' then
  begin
    EnterGate(TPhase.Place);
  end
  else if FHost.OpenFile(ProjectPath(FCurrent), FilePath(FCurrent), FText, mError) then
  begin
    EnterGate(TPhase.Place);
  end
  else
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, Format(cOpenFailed, [FCurrent.FileName, mError]));
  end;
end;

function TAtlasScenarioRunner.DoPlace: Boolean;
var
  mLine, mCharacter: Integer;
  mError: string;
begin
  Result := True;
  FStartMs := FHost.NowMs;
  FLastStepMs := FStartMs;
  FPhase := TPhase.Steps;
  if FCurrent.Place.Kind = TAtlasScenarioPlaceKind.None then
  begin
    Exit;
  end;
  if not TAtlasScenarioPlaces.Resolve(FCurrent.Place, FText, mLine, mCharacter) then
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, cPlaceNotFound);
  end
  else if not FHost.MoveCaret(mLine, mCharacter, mError) then
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, Format(cGoToFailed, [mError]));
  end;
end;

procedure TAtlasScenarioRunner.Describe(AStepIndex: Integer);
begin
  FResults[FIndex].StepNumber := AStepIndex + 1;
  if FCurrent.Steps[AStepIndex].Kind = TAtlasScenarioStepKind.WaitFor then
  begin
    FResults[FIndex].StepText := FCurrent.Steps[AStepIndex].Condition.Probe;
  end
  else
  begin
    FResults[FIndex].StepText := FCurrent.Steps[AStepIndex].Command;
  end;
end;

procedure TAtlasScenarioRunner.RunStep(const AStep: TAtlasScenarioStep);
var
  mDone: Boolean;
  mError: string;
begin
  if AStep.Kind = TAtlasScenarioStepKind.Command then
  begin
    mDone := FHost.RunCommand(AStep.Command, mError);
  end
  else
  begin
    mDone := FHost.PressKey(AStep.Command, mError);
  end;
  if mDone then
  begin
    Inc(FStepIndex);
    FLastStepMs := FHost.NowMs;
  end
  else
  begin
    Fail(TAtlasScenarioFailureKind.StepFailed, Format(cStepFailed, [FStepIndex + 1, AStep.Command, mError]));
  end;
end;

function TAtlasScenarioRunner.DoSteps: Boolean;
begin
  Result := True;
  if FStepIndex > High(FCurrent.Steps) then
  begin
    FExpectIndex := 0;
    FPhase := TPhase.Expect;
    Exit;
  end;
  Describe(FStepIndex);
  if FCurrent.Steps[FStepIndex].Kind = TAtlasScenarioStepKind.WaitFor then
  begin
    FWaitStartMs := FHost.NowMs;
    FPhase := TPhase.WaitStep;
  end
  else
  begin
    RunStep(FCurrent.Steps[FStepIndex]);
  end;
end;

function TAtlasScenarioRunner.StepTimeout(const AStep: TAtlasScenarioStep): Int64;
begin
  Result := AStep.TimeoutMs;
  if Result <= 0 then
  begin
    Result := FCurrent.TimeoutMs;
  end;
end;

function TAtlasScenarioRunner.DoWaitStep: Boolean;
var
  mStep: TAtlasScenarioStep;
  mValue: TAtlasSelfTestValue;
begin
  Result := True;
  mStep := FCurrent.Steps[FStepIndex];
  mValue := FHost.ReadProbe(mStep.Condition.Probe, mStep.Condition.Argument);
  if TAtlasScenarioConditions.Holds(mStep.Condition, mValue) then
  begin
    FLastStepMs := FHost.NowMs;
    Inc(FStepIndex);
    FPhase := TPhase.Steps;
  end
  else if FHost.NowMs - FWaitStartMs >= StepTimeout(mStep) then
  begin
    FailCondition(mStep.Condition, mValue, FStepIndex + 1, FWaitStartMs);
  end
  else
  begin
    Result := False;
  end;
end;

function TAtlasScenarioRunner.DoExpect: Boolean;
var
  mExpectation: TAtlasScenarioExpectation;
  mValue: TAtlasSelfTestValue;
  mElapsed: Int64;
begin
  Result := True;
  if FExpectIndex > High(FCurrent.Expectations) then
  begin
    FPhase := TPhase.Finish;
    Exit;
  end;
  mExpectation := FCurrent.Expectations[FExpectIndex];
  mValue := FHost.ReadProbe(mExpectation.Condition.Probe, mExpectation.Condition.Argument);
  mElapsed := FHost.NowMs - FLastStepMs;
  if TAtlasScenarioConditions.Holds(mExpectation.Condition, mValue) then
  begin
    if (mExpectation.MaxMs > 0) and (mElapsed > mExpectation.MaxMs) then
    begin
      FailTooSlow(mExpectation, mValue, mElapsed);
    end
    else
    begin
      Inc(FExpectIndex);
    end;
  end
  else if mElapsed >= FCurrent.TimeoutMs then
  begin
    FailCondition(mExpectation.Condition, mValue, 0, FLastStepMs);
  end
  else
  begin
    Result := False;
  end;
end;

function TAtlasScenarioRunner.DoFinish: Boolean;
var
  mLines: TArray<string>;
  mLine: string;
begin
  Result := True;
  if FCurrent.NoLogException then
  begin
    mLines := FHost.LogLinesSince(FLogMark);
    for mLine in mLines do
    begin
      if IsLogException(mLine) then
      begin
        Fail(TAtlasScenarioFailureKind.LogException, Format(cLogException, [mLine]));
        Exit;
      end;
    end;
  end;
  Complete(TAtlasScenarioOutcome.Passed);
end;

{ Hilfen für Aufrufer und Tests }

class function TAtlasScenarioRunner.IsLogException(const ALine: string): Boolean;
var
  mMarker: string;
begin
  Result := False;
  for mMarker in cLogMarkers do
  begin
    if Pos(mMarker, ALine) > 0 then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

class function TAtlasScenarioRunner.ProjectPath(const AScenario: TAtlasScenario): string;
begin
  Result := Combine(ExtractFilePath(WithPlatformDelimiters(AScenario.SourceFile)), AScenario.Project);
end;

class function TAtlasScenarioRunner.FilePath(const AScenario: TAtlasScenario): string;
var
  mBase: string;
begin
  if AScenario.Project <> '' then
  begin
    mBase := ExtractFilePath(ProjectPath(AScenario));
  end
  else
  begin
    mBase := ExtractFilePath(WithPlatformDelimiters(AScenario.SourceFile));
  end;
  Result := Combine(mBase, AScenario.FileName);
end;

end.
