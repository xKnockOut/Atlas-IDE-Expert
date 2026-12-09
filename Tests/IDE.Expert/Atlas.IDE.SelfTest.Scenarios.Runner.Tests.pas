unit Atlas.IDE.SelfTest.Scenarios.Runner.Tests;

// Tests für den Ablauf der Szenarien (#3638) mit einer Attrappe der IDE und einer Uhr, die der Test weiterstellt:
// bestanden, Warten auf Prüfpunkte, nicht bereit, abweichender Wert, zu langsam, Ausnahme im Protokoll, ungültige
// und Handschritte, Ausnahme im Host, Warten auf Atlas, Abbruch, Stelle, Pfade, Meldungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioRunnerTests = class
  public
    /// <summary>Befehl, Erwartung gilt: bestanden, Befehl und Datei wurden an die IDE gereicht.</summary>
    [Test]
    procedure PassesWhenExpectationHolds;
    /// <summary>Ein Schritt „Warten auf Prüfpunkt“ wartet, bis der Prüfpunkt bereit ist, ohne feste Pause.</summary>
    [Test]
    procedure WaitForProbeWaitsUntilReady;
    /// <summary>Wird der Prüfpunkt nie bereit, scheitert das Szenario nach der Zeitgrenze mit NotReady.</summary>
    [Test]
    procedure ProbeNeverReadyFailsAsNotReady;
    /// <summary>Gibt es den Prüfpunkt gar nicht, sagt die Meldung das.</summary>
    [Test]
    procedure UnknownProbeIsNamed;
    /// <summary>Ein bereiter Wert, der nicht passt: Mismatch mit Erwartetem und Erhaltenem als Daten.</summary>
    [Test]
    procedure MismatchCarriesExpectedAndActual;
    /// <summary>Gilt die Erwartung erst nach ihrer Höchstzeit, ist das TooSlow mit gemessener Zeit.</summary>
    [Test]
    procedure TooSlowWhenHoldingAfterMaxMs;
    /// <summary>Gilt sie innerhalb der Höchstzeit, besteht das Szenario.</summary>
    [Test]
    procedure HoldsWithinMaxMsPasses;
    /// <summary>Eine Ausnahme im Protokoll seit Beginn lässt das Szenario scheitern; ohne noLogException nicht.</summary>
    [Test]
    procedure LogExceptionFailsUnlessAllowed;
    /// <summary>Ungültige und Handschritte bekommen ihr Ergebnis, ohne dass die IDE etwas tut.</summary>
    [Test]
    procedure InvalidAndManualDoNotTouchTheIde;
    /// <summary>Ein Befehl, der scheitert, nennt Schritt und Grund; die übrigen Szenarien laufen weiter.</summary>
    [Test]
    procedure FailingStepNamesStepAndContinues;
    /// <summary>Eine Ausnahme im Host bricht nur dieses Szenario ab.</summary>
    [Test]
    procedure HostExceptionAbortsOnlyThatScenario;
    /// <summary>Der Lauf wartet, bis Atlas bereit ist; die Wartezeit zählt nicht zur Dauer des Szenarios.</summary>
    [Test]
    procedure WaitsForAtlasAndExcludesWaitFromDuration;
    /// <summary>Wird Atlas nie bereit, scheitern alle Szenarien mit NotReady, die übrigen ohne eigene Wartezeit.
    /// </summary>
    [Test]
    procedure AtlasNeverReadyFailsAllWithoutWaitingAgain;
    /// <summary>Stop: das laufende Szenario bekommt Aborted, die übrigen bleiben ohne Lauf, der Lauf ist zu Ende.
    /// </summary>
    [Test]
    procedure StopAbortsRunningAndLeavesRest;
    /// <summary>Stelle „hinter Text“: Die Schreibmarke steht hinter dem Treffer (Zeile und Zeichen ab 0).</summary>
    [Test]
    procedure PlaceAfterTextMovesCaret;
    /// <summary>Findet sich die Stelle nicht, scheitert das Szenario mit Grund; Öffnen kann ebenfalls scheitern.</summary>
    [Test]
    procedure PlaceMissingAndOpenFailureFail;
    /// <summary>Meldungen an den Aufrufer: Beginn, Ergebnis je Szenario, Ende; ein zweiter Start läuft neu.</summary>
    [Test]
    procedure EventsFireInOrderAndRestartRunsAgain;
    /// <summary>Pfade: Projekt relativ zur Szenariodatei, Datei relativ zum Projekt.</summary>
    [Test]
    procedure PathsAreRelativeToTheirFolders;
    /// <summary>Welche Protokollzeilen als Ausnahme gelten.</summary>
    [Test]
    procedure RecognisesLogExceptions;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Runner,
  Atlas.IDE.SelfTest.Scenarios.TestHost;

const
  cStepMs = 50;
  cMaxTicks = 2000;

function Contains(const AProbe, AText: string): TAtlasScenarioCondition;
begin
  Result := Default(TAtlasScenarioCondition);
  Result.Probe := AProbe;
  Result.Compare := TAtlasScenarioCompare.Contains;
  Result.Text := AText;
end;

function CommandStep(const AId: string): TAtlasScenarioStep;
begin
  Result := Default(TAtlasScenarioStep);
  Result.Kind := TAtlasScenarioStepKind.Command;
  Result.Command := AId;
end;

function WaitStep(const ACondition: TAtlasScenarioCondition; ATimeoutMs: Integer): TAtlasScenarioStep;
begin
  Result := Default(TAtlasScenarioStep);
  Result.Kind := TAtlasScenarioStepKind.WaitFor;
  Result.Condition := ACondition;
  Result.TimeoutMs := ATimeoutMs;
end;

function Expect(const ACondition: TAtlasScenarioCondition; AMaxMs: Integer): TAtlasScenarioExpectation;
begin
  Result := Default(TAtlasScenarioExpectation);
  Result.Condition := ACondition;
  Result.MaxMs := AMaxMs;
end;

/// <summary>Ein Szenario mit Datei x.pas, ohne Stelle, Zeitgrenze 1000 ms und Prüfung des Protokolls.</summary>
function Basic(const AId: string): TAtlasScenario;
begin
  Result := Default(TAtlasScenario);
  Result.Id := AId;
  Result.Title := AId;
  Result.Area := 'Area';
  Result.FileName := 'x.pas';
  Result.TimeoutMs := 1000;
  Result.NoLogException := True;
  Result.SourceFile := 'Sets/smoke.json';
end;

function WithSteps(const AScenario: TAtlasScenario; const ASteps: TArray<TAtlasScenarioStep>;
  const AExpectations: TArray<TAtlasScenarioExpectation>): TAtlasScenario;
begin
  Result := AScenario;
  Result.Steps := ASteps;
  Result.Expectations := AExpectations;
end;

function One(const AScenario: TAtlasScenario): TArray<TAtlasScenario>;
begin
  Result := TArray<TAtlasScenario>.Create(AScenario);
end;

function Two(const AFirst, ASecond: TAtlasScenario): TArray<TAtlasScenario>;
begin
  Result := TArray<TAtlasScenario>.Create(AFirst, ASecond);
end;

{ TAtlasScenarioRunnerTests }

procedure TAtlasScenarioRunnerTests.PassesWhenExpectationHolds;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.SetProbe('completion.items', TestList(['Create', 'Destroy']));
  mRunner := TAtlasScenarioRunner.Create(mHost, One(WithSteps(Basic('A1'),
    TArray<TAtlasScenarioStep>.Create(CommandStep('atlas.complete')),
    TArray<TAtlasScenarioExpectation>.Create(Expect(Contains('completion.items', 'Create'), 0)))));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioRunState.Finished), Ord(mRunner.State));
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRunner.Results[0].Outcome));
    Assert.AreEqual(1, Integer(mFake.Commands.Count));
    Assert.AreEqual('atlas.complete', mFake.Commands[0]);
    Assert.AreEqual(1, Integer(mFake.Opened.Count));
    Assert.AreEqual(1, Integer(mRunner.Results[0].StepNumber));
    Assert.AreEqual('atlas.complete', mRunner.Results[0].StepText);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.WaitForProbeWaitsUntilReady;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.SetProbe('hover.text', TestText('TWarenkorb = class'), 300);
  mRunner := TAtlasScenarioRunner.Create(mHost, One(WithSteps(Basic('A2'),
    TArray<TAtlasScenarioStep>.Create(WaitStep(Contains('hover.text', 'TWarenkorb'), 0)), nil)));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRunner.Results[0].Outcome));
    Assert.IsTrue(mRunner.Results[0].DurationMs >= 300, 'wartet bis der Prüfpunkt bereit ist');
    Assert.IsTrue(mRunner.Results[0].DurationMs < 500, 'wartet nicht länger als nötig');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.ProbeNeverReadyFailsAsNotReady;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mResult: TAtlasScenarioResult;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.SetProbe('hover.text', TestText('x'), High(Integer));
  mRunner := TAtlasScenarioRunner.Create(mHost, One(WithSteps(Basic('A3'),
    TArray<TAtlasScenarioStep>.Create(WaitStep(Contains('hover.text', 'x'), 400)), nil)));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    mResult := mRunner.Results[0];
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(mResult.Outcome));
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.NotReady), Ord(mResult.Failure.Kind));
    Assert.AreEqual('hover.text', mResult.Failure.Probe);
    Assert.AreEqual(1, mResult.Failure.StepNumber);
    Assert.IsTrue(mResult.Failure.ElapsedMs >= 400);
    Assert.IsTrue(Pos('not ready', mResult.Failure.Message) > 0, mResult.Failure.Message);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.UnknownProbeIsNamed;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mRunner := TAtlasScenarioRunner.Create(mHost, One(WithSteps(Basic('A4'), nil,
    TArray<TAtlasScenarioExpectation>.Create(Expect(Contains('nobody.offers', 'x'), 0)))));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.NotReady), Ord(mRunner.Results[0].Failure.Kind));
    Assert.IsTrue(Pos('No module offers the probe nobody.offers', mRunner.Results[0].Failure.Message) > 0,
      mRunner.Results[0].Failure.Message);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.MismatchCarriesExpectedAndActual;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mFailure: TAtlasScenarioFailure;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.SetProbe('hover.text', TestText('TKunde = class'));
  mRunner := TAtlasScenarioRunner.Create(mHost, One(WithSteps(Basic('A5'), nil,
    TArray<TAtlasScenarioExpectation>.Create(Expect(Contains('hover.text', 'TWarenkorb'), 0)))));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    mFailure := mRunner.Results[0].Failure;
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.Mismatch), Ord(mFailure.Kind));
    Assert.AreEqual('hover.text', mFailure.Probe);
    Assert.AreEqual('TWarenkorb', mFailure.ExpectedText);
    Assert.AreEqual('TKunde = class', mFailure.ActualText);
    Assert.AreEqual(Ord(TAtlasScenarioCompare.Contains), Ord(mFailure.Compare));
    Assert.IsTrue(mFailure.ElapsedMs >= 1000, 'wartet bis zur Zeitgrenze des Szenarios');
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.TooSlowWhenHoldingAfterMaxMs;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mFailure: TAtlasScenarioFailure;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.SetProbe('completion.items', TestList(['Create']), 700);
  mRunner := TAtlasScenarioRunner.Create(mHost, One(WithSteps(Basic('A6'), nil,
    TArray<TAtlasScenarioExpectation>.Create(Expect(Contains('completion.items', 'Create'), 500)))));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    mFailure := mRunner.Results[0].Failure;
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.TooSlow), Ord(mFailure.Kind));
    Assert.AreEqual(500, mFailure.MaxMs);
    Assert.IsTrue(mFailure.ElapsedMs >= 700, 'nennt die gemessene Zeit');
    Assert.IsTrue(mFailure.ElapsedMs < 800);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.HoldsWithinMaxMsPasses;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.SetProbe('completion.items', TestList(['Create']), 200);
  mRunner := TAtlasScenarioRunner.Create(mHost, One(WithSteps(Basic('A7'), nil,
    TArray<TAtlasScenarioExpectation>.Create(Expect(Contains('completion.items', 'Create'), 500)))));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRunner.Results[0].Outcome));
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.LogExceptionFailsUnlessAllowed;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mScenario: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.LogOnCommand := 'Atlas 2.4.0 · Fehler in Hover: EAccessViolation: boom';
  mScenario := WithSteps(Basic('A8'), TArray<TAtlasScenarioStep>.Create(CommandStep('atlas.hover')), nil);
  mRunner := TAtlasScenarioRunner.Create(mHost, One(mScenario));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.LogException), Ord(mRunner.Results[0].Failure.Kind));
    Assert.IsTrue(Pos('EAccessViolation', mRunner.Results[0].Failure.Message) > 0);
    Assert.AreEqual(1, Integer(Length(mRunner.Results[0].LogExcerpt)));
  finally
    mRunner.Free;
  end;
  mScenario.NoLogException := False;
  mRunner := TAtlasScenarioRunner.Create(mHost, One(mScenario));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRunner.Results[0].Outcome));
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.InvalidAndManualDoNotTouchTheIde;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mInvalid, mManual: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mInvalid := Basic('A9');
  mInvalid.Invalid := 'Unknown key "stelle" in the scenario';
  mManual := Basic('A10');
  mManual.Manual := True;
  mManual.ManualText := 'Check the popup';
  mRunner := TAtlasScenarioRunner.Create(mHost, Two(mInvalid, mManual));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioRunState.Finished), Ord(mRunner.State));
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Invalid), Ord(mRunner.Results[0].Outcome));
    Assert.AreEqual('Unknown key "stelle" in the scenario', mRunner.Results[0].Failure.Message);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Manual), Ord(mRunner.Results[1].Outcome));
    Assert.AreEqual(0, Integer(mFake.Opened.Count));
    Assert.AreEqual(0, Integer(mFake.Commands.Count));
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.FailingStepNamesStepAndContinues;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mFirst, mSecond: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.FailCommand := 'atlas.missing';
  mFirst := WithSteps(Basic('B1'), TArray<TAtlasScenarioStep>.Create(CommandStep('atlas.ok'),
    CommandStep('atlas.missing')), nil);
  mSecond := WithSteps(Basic('B2'), TArray<TAtlasScenarioStep>.Create(CommandStep('atlas.ok')), nil);
  mRunner := TAtlasScenarioRunner.Create(mHost, Two(mFirst, mSecond));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.StepFailed), Ord(mRunner.Results[0].Failure.Kind));
    Assert.AreEqual(2, mRunner.Results[0].Failure.StepNumber);
    Assert.IsTrue(Pos('Step 2 (atlas.missing): no such command', mRunner.Results[0].Failure.Message) > 0,
      mRunner.Results[0].Failure.Message);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRunner.Results[1].Outcome));
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.HostExceptionAbortsOnlyThatScenario;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mFirst, mSecond: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.ThrowCommand := 'atlas.boom';
  mFirst := WithSteps(Basic('C1'), TArray<TAtlasScenarioStep>.Create(CommandStep('atlas.boom')), nil);
  mSecond := WithSteps(Basic('C2'), TArray<TAtlasScenarioStep>.Create(CommandStep('atlas.ok')), nil);
  mRunner := TAtlasScenarioRunner.Create(mHost, Two(mFirst, mSecond));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(mRunner.Results[0].Outcome));
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.StepFailed), Ord(mRunner.Results[0].Failure.Kind));
    Assert.IsTrue(Pos('EArgumentException: command exploded', mRunner.Results[0].Failure.Message) > 0,
      mRunner.Results[0].Failure.Message);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRunner.Results[1].Outcome));
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.WaitsForAtlasAndExcludesWaitFromDuration;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mSawWaiting: Boolean;
  mTicks: Integer;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.ReadyAtMs := 2000;
  mFake.ReadyReason := 'server is indexing (62 %)';
  mRunner := TAtlasScenarioRunner.Create(mHost, One(WithSteps(Basic('D1'),
    TArray<TAtlasScenarioStep>.Create(CommandStep('atlas.ok')), nil)));
  try
    mSawWaiting := False;
    mRunner.Start;
    mTicks := 0;
    while (mRunner.State = TAtlasScenarioRunState.Running) and (mTicks < cMaxTicks) do
    begin
      mRunner.Advance;
      if mRunner.Waiting then
      begin
        mSawWaiting := True;
        Assert.AreEqual('server is indexing (62 %)', mRunner.WaitReason);
      end;
      mFake.Clock := mFake.Clock + cStepMs;
      Inc(mTicks);
    end;
    Assert.IsTrue(mSawWaiting, 'der Lauf meldet, dass er auf Atlas wartet');
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRunner.Results[0].Outcome));
    Assert.IsTrue(mRunner.Results[0].DurationMs < 500, 'die Wartezeit zählt nicht zur Dauer');
    Assert.IsFalse(mRunner.Waiting);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.AtlasNeverReadyFailsAllWithoutWaitingAgain;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mFirst, mSecond: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.ReadyAtMs := High(Int64);
  mFirst := Basic('E1');
  mSecond := Basic('E2');
  mRunner := TAtlasScenarioRunner.Create(mHost, Two(mFirst, mSecond));
  try
    mRunner.ReadyTimeoutMs := 1000;
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.NotReady), Ord(mRunner.Results[0].Failure.Kind));
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.NotReady), Ord(mRunner.Results[1].Failure.Kind));
    Assert.IsTrue(Pos('server is indexing', mRunner.Results[1].Failure.Message) > 0);
    Assert.IsTrue(mFake.Clock < 1500, 'das zweite Szenario wartet nicht noch einmal');
    Assert.AreEqual(0, Integer(mFake.Opened.Count));
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.StopAbortsRunningAndLeavesRest;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mFirst, mSecond: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.SetProbe('hover.text', TestText('x'), High(Integer));
  mFirst := WithSteps(Basic('F1'), TArray<TAtlasScenarioStep>.Create(WaitStep(Contains('hover.text', 'x'), 0)), nil);
  mSecond := Basic('F2');
  mRunner := TAtlasScenarioRunner.Create(mHost, Two(mFirst, mSecond));
  try
    mRunner.Start;
    mRunner.Advance;
    mFake.Clock := 300;
    mRunner.Advance;
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Running), Ord(mRunner.Results[0].Outcome));
    mRunner.Stop;
    Assert.AreEqual(Ord(TAtlasScenarioRunState.Finished), Ord(mRunner.State));
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.Aborted), Ord(mRunner.Results[0].Failure.Kind));
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(mRunner.Results[0].Outcome));
    Assert.IsTrue(mRunner.Results[0].DurationMs >= 300);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.NotRun), Ord(mRunner.Results[1].Outcome));
    Assert.IsFalse(mRunner.Advance);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.PlaceAfterTextMovesCaret;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mScenario: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.FileText := 'unit X;' + #13#10 + 'uses' + #13#10 + '  System.';
  mScenario := Basic('G1');
  mScenario.Place.Kind := TAtlasScenarioPlaceKind.AfterText;
  mScenario.Place.Text := 'System.';
  mScenario.Place.Occurrence := 1;
  mRunner := TAtlasScenarioRunner.Create(mHost, One(mScenario));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mRunner.Results[0].Outcome));
    Assert.AreEqual(2, mFake.CaretLine);
    Assert.AreEqual(9, mFake.CaretCharacter);
    Assert.AreEqual(1, mFake.Moves);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.PlaceMissingAndOpenFailureFail;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mScenario: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFake.FileText := 'unit X;';
  mScenario := Basic('H1');
  mScenario.Place.Kind := TAtlasScenarioPlaceKind.AfterText;
  mScenario.Place.Text := 'nothing here';
  mScenario.Place.Occurrence := 1;
  mRunner := TAtlasScenarioRunner.Create(mHost, One(mScenario));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual(Ord(TAtlasScenarioFailureKind.StepFailed), Ord(mRunner.Results[0].Failure.Kind));
    Assert.IsTrue(Pos('place is not in the file', mRunner.Results[0].Failure.Message) > 0);
  finally
    mRunner.Free;
  end;
  mFake.OpenError := 'file not found';
  mRunner := TAtlasScenarioRunner.Create(mHost, One(Basic('H2')));
  try
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.IsTrue(Pos('Cannot open x.pas: file not found', mRunner.Results[0].Failure.Message) > 0,
      mRunner.Results[0].Failure.Message);
  finally
    mRunner.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.EventsFireInOrderAndRestartRunsAgain;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRunner: TAtlasScenarioRunner;
  mEvents: TList<string>;
  mManual: TAtlasScenario;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mEvents := TList<string>.Create;
  mManual := Basic('J2');
  mManual.Manual := True;
  mRunner := TAtlasScenarioRunner.Create(mHost, Two(Basic('J1'), mManual));
  try
    mRunner.OnScenarioStarted :=
      procedure(AIndex: Integer)
      begin
        mEvents.Add('start' + IntToStr(AIndex));
      end;
    mRunner.OnScenarioFinished :=
      procedure(AIndex: Integer)
      begin
        mEvents.Add('done' + IntToStr(AIndex));
      end;
    mRunner.OnFinished :=
      procedure
      begin
        mEvents.Add('end');
      end;
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual('start0,done0,done1,end', string.Join(',', mEvents.ToArray));
    mEvents.Clear;
    TAtlasScenarioPump.Run(mRunner, mFake, cStepMs, cMaxTicks);
    Assert.AreEqual('start0,done0,done1,end', string.Join(',', mEvents.ToArray));
    Assert.AreEqual(2, Integer(mFake.Opened.Count));
  finally
    mRunner.OnScenarioStarted := nil;
    mRunner.OnScenarioFinished := nil;
    mRunner.OnFinished := nil;
    mRunner.Free;
    mEvents.Free;
  end;
end;

procedure TAtlasScenarioRunnerTests.PathsAreRelativeToTheirFolders;
var
  mScenario: TAtlasScenario;
  mDelimited: string;
begin
  mScenario := Basic('K1');
  mScenario.SourceFile := 'Tests/Ide/Scenarios/smoke.json';
  mScenario.Project := '../Demo/Demo.dproj';
  mScenario.FileName := 'Source/Main.pas';
  mDelimited := StringReplace(TAtlasScenarioRunner.ProjectPath(mScenario), PathDelim, '/', [rfReplaceAll]);
  Assert.AreEqual('Tests/Ide/Scenarios/../Demo/Demo.dproj', mDelimited);
  mDelimited := StringReplace(TAtlasScenarioRunner.FilePath(mScenario), PathDelim, '/', [rfReplaceAll]);
  Assert.AreEqual('Tests/Ide/Scenarios/../Demo/Source/Main.pas', mDelimited);
  mScenario.Project := '';
  mDelimited := StringReplace(TAtlasScenarioRunner.ProjectPath(mScenario), PathDelim, '/', [rfReplaceAll]);
  Assert.AreEqual('', mDelimited);
  mDelimited := StringReplace(TAtlasScenarioRunner.FilePath(mScenario), PathDelim, '/', [rfReplaceAll]);
  Assert.AreEqual('Tests/Ide/Scenarios/Source/Main.pas', mDelimited);
  mScenario.FileName := '/abs/Main.pas';
  mDelimited := StringReplace(TAtlasScenarioRunner.FilePath(mScenario), PathDelim, '/', [rfReplaceAll]);
  Assert.AreEqual('/abs/Main.pas', mDelimited);
  mScenario.FileName := '';
  Assert.AreEqual('', TAtlasScenarioRunner.FilePath(mScenario));
end;

procedure TAtlasScenarioRunnerTests.RecognisesLogExceptions;
begin
  Assert.IsTrue(TAtlasScenarioRunner.IsLogException('2026-12-08 10:00:00.000 Atlas 2.4.0 · Fehler in Hover: x'));
  Assert.IsTrue(TAtlasScenarioRunner.IsLogException('EAccessViolation at 0x0000'));
  Assert.IsTrue(TAtlasScenarioRunner.IsLogException('Unhandled Exception: boom'));
  Assert.IsFalse(TAtlasScenarioRunner.IsLogException('2026-12-08 10:00:00.000 Server started'));
  Assert.IsFalse(TAtlasScenarioRunner.IsLogException(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioRunnerTests);

end.
