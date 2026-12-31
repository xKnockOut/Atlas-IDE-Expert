unit Atlas.IDE.SelfTest.Scenarios.Internals.Stepper.Tests;

// Tests für die Schritte, die die IDE stören (#3926, #4013): eine Bedingung halten, Module ab- und anmelden, Störungen
// auslösen, hang.max messen und die IDE am Ende im Ausgangszustand hinterlassen, auch nach Fehler und Abbruch. Den
// übrigen Ablauf prüfen die Tests des Runners.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Stepper,
  Atlas.IDE.SelfTest.Scenarios.TestHost;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioStepperTests = class
  private
    FFake: TAtlasScenarioTestHost;
    FHost: IAtlasScenarioHost;
    FStepper: TAtlasScenarioStepper;
    /// <summary>Beginnt ein Szenario aus ASteps und AExpectations (Zeitgrenze 1000 ms).</summary>
    procedure Start(const ASteps: TArray<TAtlasScenarioStep>; const AExpectations: TArray<TAtlasScenarioExpectation>);
    /// <summary>Treibt den Ablauf an, je Takt AStepMs, höchstens 200 Takte.</summary>
    procedure Pump(AStepMs: Integer);
    /// <summary>Das Szenario ist mit AOutcome zu Ende; sonst steht der Text des Fehlers in der Meldung.</summary>
    procedure AssertOutcome(AOutcome: TAtlasScenarioOutcome);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Gilt die Bedingung die ganze Zeit, geht es danach weiter; vorher nicht.</summary>
    [Test]
    procedure HoldLastsForItsTime;
    /// <summary>Sobald die Bedingung nicht mehr gilt, scheitert das Halten mit Wert und Zeit.</summary>
    [Test]
    procedure HoldFailsAtOnceWhenViolated;
    /// <summary>Ein Prüfpunkt, den es nicht gibt, hält nichts.</summary>
    [Test]
    procedure HoldNeedsAReadyProbe;
    /// <summary>Ab- und Anmelden erreichen die IDE; am Ende stellt der Ablauf den Ausgangszustand her.</summary>
    [Test]
    procedure UnloadAndLoadReachTheIde;
    /// <summary>Eine Taste verarbeitet die IDE erst nach dem Takt: Der nächste Schritt wartet auf den nächsten.
    /// </summary>
    [Test]
    procedure StepAfterAKeyWaitsForTheNextTick;
    /// <summary>Eine Störung kommt mit allen Angaben an.</summary>
    [Test]
    procedure FaultReachesTheIde;
    /// <summary>Ein gescheiterter Schritt nennt sich und den Grund, danach wird aufgeräumt.</summary>
    [Test]
    procedure FailedStepIsNamedAndCleanedUp;
    /// <summary>Ohne störenden Schritt wird nichts zurückgestellt.</summary>
    [Test]
    procedure PlainScenarioRestoresNothing;
    /// <summary>Auch eine unerfüllte Erwartung und ein Abbruch stellen den Ausgangszustand her, einmal.</summary>
    [Test]
    procedure FailureAndAbortRestoreOnce;
    /// <summary>Misslingt das Zurückstellen, scheitert ein sonst bestandenes Szenario.</summary>
    [Test]
    procedure FailedRestoreFailsTheScenario;
    /// <summary>Scheiterte es schon, bleibt der erste Grund und der zweite steht dahinter.</summary>
    [Test]
    procedure FailedRestoreIsAddedToTheReason;
    /// <summary>hang.max misst die Abstände zwischen den Takten seit den Schritten.</summary>
    [Test]
    procedure HangMaxComesFromTheTicks;
    /// <summary>„restart“ verwirft, was hang.max bis dahin gemessen hat, und misst danach weiter.</summary>
    [Test]
    procedure RestartForgetsEarlierHangs;
    /// <summary>Ein Szenario mit eigener Wartezeit auf „bereit“ wartet so lange, eins ohne wie der Ablauf.</summary>
    [Test]
    procedure ScenarioBringsItsOwnReadyTimeout;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract.Faults;

const
  cTickMs = 50;

/// <summary>Schritt der Art AKind mit dem Namen AName.</summary>
function Step(AKind: TAtlasScenarioStepKind; const AName: string): TAtlasScenarioStep;
begin
  Result := Default(TAtlasScenarioStep);
  Result.Kind := AKind;
  Result.Command := AName;
end;

/// <summary>Bedingung AProbe mit dem Vergleich ACompare und der Zahl ANumber.</summary>
function Condition(const AProbe: string; ACompare: TAtlasScenarioCompare; ANumber: Integer): TAtlasScenarioCondition;
begin
  Result := Default(TAtlasScenarioCondition);
  Result.Probe := AProbe;
  Result.Compare := ACompare;
  Result.Number := ANumber;
end;

/// <summary>Schritt „halten“: ACondition muss AForMs lang gelten.</summary>
function HoldStep(const ACondition: TAtlasScenarioCondition; AForMs: Integer): TAtlasScenarioStep;
begin
  Result := Step(TAtlasScenarioStepKind.Hold, '');
  Result.Condition := ACondition;
  Result.ForMs := AForMs;
end;

/// <summary>Erwartung, dass AProbe leer ist.</summary>
function ExpectEmpty(const AProbe: string): TArray<TAtlasScenarioExpectation>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Condition := Condition(AProbe, TAtlasScenarioCompare.IsEmpty, 0);
end;

{ TAtlasScenarioStepperTests }

procedure TAtlasScenarioStepperTests.Setup;
begin
  FFake := TAtlasScenarioTestHost.Create;
  FHost := FFake;
  FStepper := TAtlasScenarioStepper.Create(FHost, 1000);
end;

procedure TAtlasScenarioStepperTests.TearDown;
begin
  FreeAndNil(FStepper);
  FHost := nil;
  FFake := nil;
end;

procedure TAtlasScenarioStepperTests.Start(const ASteps: TArray<TAtlasScenarioStep>;
  const AExpectations: TArray<TAtlasScenarioExpectation>);
var
  mScenario: TAtlasScenario;
begin
  mScenario := Default(TAtlasScenario);
  mScenario.Id := 'x';
  mScenario.FileName := 'x.pas';
  mScenario.TimeoutMs := 1000;
  mScenario.NoLogException := True;
  mScenario.Steps := ASteps;
  mScenario.Expectations := AExpectations;
  FStepper.Start(mScenario);
end;

procedure TAtlasScenarioStepperTests.Pump(AStepMs: Integer);
var
  mTick: Integer;
begin
  mTick := 0;
  while FStepper.Advance and (mTick < 200) do
  begin
    FFake.Clock := FFake.Clock + AStepMs;
    Inc(mTick);
  end;
end;

procedure TAtlasScenarioStepperTests.AssertOutcome(AOutcome: TAtlasScenarioOutcome);
begin
  Assert.AreEqual(Ord(AOutcome), Ord(FStepper.Result.Outcome), FStepper.Result.Failure.Message);
end;

procedure TAtlasScenarioStepperTests.HoldLastsForItsTime;
begin
  FFake.SetProbe('module.lateCalls', TestList([]));
  Start([HoldStep(Condition('module.lateCalls', TAtlasScenarioCompare.IsEmpty, 0), 500),
    Step(TAtlasScenarioStepKind.Command, 'atlas.next')], nil);
  FStepper.Advance;
  FFake.Clock := 450;
  Assert.IsTrue(FStepper.Advance);
  Assert.AreEqual(0, Integer(FFake.Commands.Count), 'noch nicht lange genug');
  FFake.Clock := 500;
  FStepper.Advance;
  Assert.AreEqual(1, Integer(FFake.Commands.Count));
  AssertOutcome(TAtlasScenarioOutcome.Passed);
end;

procedure TAtlasScenarioStepperTests.HoldFailsAtOnceWhenViolated;
begin
  FFake.SetProbe('module.lateCalls', TestList([]));
  Start([HoldStep(Condition('module.lateCalls', TAtlasScenarioCompare.IsEmpty, 0), 5000)], nil);
  FStepper.Advance;
  FFake.Clock := 300;
  FFake.SetProbe('module.lateCalls', TestList(['timer TFeed.Refresh']));
  Assert.IsFalse(FStepper.Advance, 'scheitert sofort');
  AssertOutcome(TAtlasScenarioOutcome.Failed);
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.Mismatch), Ord(FStepper.Result.Failure.Kind));
  Assert.AreEqual('[timer TFeed.Refresh]', FStepper.Result.Failure.ActualText);
  Assert.AreEqual(300, FStepper.Result.Failure.ElapsedMs);
  Assert.AreEqual(1, FStepper.Result.Failure.StepNumber);
end;

procedure TAtlasScenarioStepperTests.HoldNeedsAReadyProbe;
begin
  Start([HoldStep(Condition('nobody.offers', TAtlasScenarioCompare.IsEmpty, 0), 500)], nil);
  Assert.IsFalse(FStepper.Advance);
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.NotReady), Ord(FStepper.Result.Failure.Kind));
end;

procedure TAtlasScenarioStepperTests.UnloadAndLoadReachTheIde;
var
  mPackage: TAtlasScenarioStep;
begin
  mPackage := Step(TAtlasScenarioStepKind.Unload, 'atlas.notes');
  mPackage.WholePackage := True;
  Start([Step(TAtlasScenarioStepKind.Unload, 'atlas.notes'), Step(TAtlasScenarioStepKind.Load, 'atlas.notes'),
    mPackage], nil);
  Pump(cTickMs);
  AssertOutcome(TAtlasScenarioOutcome.Passed);
  Assert.AreEqual('unload atlas.notes, load atlas.notes, unload package atlas.notes, restore', FFake.Fake.CallText);
end;

procedure TAtlasScenarioStepperTests.StepAfterAKeyWaitsForTheNextTick;
begin
  FFake.SetProbe('completion.items', TestList([]));
  Start([Step(TAtlasScenarioStepKind.Key, 'Ctrl+Space'), Step(TAtlasScenarioStepKind.Unload, 'atlas.notes'),
    Step(TAtlasScenarioStepKind.Key, 'Escape')], ExpectEmpty('completion.items'));
  Assert.IsTrue(FStepper.Advance);
  Assert.AreEqual(1, Integer(FFake.Keys.Count), 'die Taste');
  Assert.AreEqual('', FFake.Fake.CallText, 'erst im nächsten Takt');
  Assert.IsTrue(FStepper.Advance, 'auch die Erwartung wartet auf die letzte Taste');
  Assert.AreEqual('unload atlas.notes', FFake.Fake.CallText);
  Assert.AreEqual(2, Integer(FFake.Keys.Count));
  Assert.IsFalse(FStepper.Advance);
  AssertOutcome(TAtlasScenarioOutcome.Passed);
end;

procedure TAtlasScenarioStepperTests.FaultReachesTheIde;
var
  mFault: TAtlasScenarioStep;
begin
  mFault := Step(TAtlasScenarioStepKind.Fault, 'module.timerStall');
  mFault.Fault.Kind := TAtlasFaultKind.TimerStall;
  mFault.Fault.Name := 'DesignerBar';
  mFault.Fault.Ms := 2500;
  mFault.Fault.Count := 2;
  Start([mFault], nil);
  Pump(cTickMs);
  AssertOutcome(TAtlasScenarioOutcome.Passed);
  Assert.AreEqual(Format('fault %d DesignerBar 2500 2, restore', [Ord(TAtlasFaultKind.TimerStall)]),
    FFake.Fake.CallText);
  Assert.AreEqual('module.timerStall DesignerBar', FStepper.Result.StepText);
end;

procedure TAtlasScenarioStepperTests.FailedStepIsNamedAndCleanedUp;
begin
  FFake.Fake.StepError := 'there is no module atlas.nothing';
  Start([Step(TAtlasScenarioStepKind.Unload, 'atlas.nothing')], nil);
  Pump(cTickMs);
  AssertOutcome(TAtlasScenarioOutcome.Failed);
  Assert.AreEqual('Step 1 (unload atlas.nothing): there is no module atlas.nothing', FStepper.Result.Failure.Message);
  Assert.AreEqual('unload atlas.nothing, restore', FFake.Fake.CallText);
end;

procedure TAtlasScenarioStepperTests.PlainScenarioRestoresNothing;
begin
  Start([Step(TAtlasScenarioStepKind.Command, 'atlas.ok')], nil);
  Pump(cTickMs);
  AssertOutcome(TAtlasScenarioOutcome.Passed);
  Assert.AreEqual('', FFake.Fake.CallText);
end;

procedure TAtlasScenarioStepperTests.FailureAndAbortRestoreOnce;
begin
  FFake.SetProbe('module.state', TestList(['missing part Notes']));
  Start([Step(TAtlasScenarioStepKind.Unload, 'atlas.notes')], ExpectEmpty('module.state'));
  Pump(cTickMs);
  AssertOutcome(TAtlasScenarioOutcome.Failed);
  Assert.AreEqual('unload atlas.notes, restore', FFake.Fake.CallText);
  FFake.Fake.Calls.Clear;
  Start([Step(TAtlasScenarioStepKind.Unload, 'atlas.notes')], ExpectEmpty('module.state'));
  FStepper.Advance;
  Assert.AreEqual('unload atlas.notes', FFake.Fake.CallText);
  FStepper.Abort;
  FStepper.Abort;
  Assert.AreEqual('unload atlas.notes, restore', FFake.Fake.CallText);
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.Aborted), Ord(FStepper.Result.Failure.Kind));
end;

procedure TAtlasScenarioStepperTests.FailedRestoreFailsTheScenario;
begin
  FFake.Fake.RestoreError := 'atlas.notes did not come back';
  Start([Step(TAtlasScenarioStepKind.Unload, 'atlas.notes')], nil);
  Pump(cTickMs);
  AssertOutcome(TAtlasScenarioOutcome.Failed);
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.StepFailed), Ord(FStepper.Result.Failure.Kind));
  Assert.AreEqual('The IDE is not back in its initial state: atlas.notes did not come back',
    FStepper.Result.Failure.Message);
end;

procedure TAtlasScenarioStepperTests.FailedRestoreIsAddedToTheReason;
begin
  FFake.Fake.RestoreError := 'atlas.notes did not come back';
  Start([Step(TAtlasScenarioStepKind.Unload, 'atlas.notes'), Step(TAtlasScenarioStepKind.Key, 'Ctrl+Foo')], nil);
  Pump(cTickMs);
  AssertOutcome(TAtlasScenarioOutcome.Failed);
  Assert.AreEqual('Step 2 (Ctrl+Foo): Unknown key combination. ' +
    'The IDE is not back in its initial state: atlas.notes did not come back', FStepper.Result.Failure.Message);
end;

procedure TAtlasScenarioStepperTests.ScenarioBringsItsOwnReadyTimeout;
var
  mScenario: TAtlasScenario;
begin
  mScenario := Default(TAtlasScenario);
  mScenario.Id := 'x';
  mScenario.FileName := 'x.pas';
  mScenario.TimeoutMs := 1000;
  mScenario.ReadyTimeoutMs := 3000;
  FFake.ReadyAtMs := 2000;
  FStepper.Start(mScenario);
  Pump(100);
  AssertOutcome(TAtlasScenarioOutcome.Passed);
  mScenario.ReadyTimeoutMs := 0;
  FFake.ReadyAtMs := FFake.Clock + 2000;
  FStepper.Start(mScenario);
  Pump(100);
  AssertOutcome(TAtlasScenarioOutcome.Failed);
end;

procedure TAtlasScenarioStepperTests.RestartForgetsEarlierHangs;
var
  mSteps: TArray<TAtlasScenarioStep>;
begin
  mSteps := [Step(TAtlasScenarioStepKind.Key, 'Escape'), Step(TAtlasScenarioStepKind.Restart, 'hang.max'),
    HoldStep(Condition('hang.max', TAtlasScenarioCompare.Below, 500), 1000)];
  Start(mSteps, nil);
  FStepper.Advance;
  FFake.Clock := 3000;
  Assert.IsTrue(FStepper.Advance, 'die Taste brauchte 3 s, gemessen wird erst danach');
  FFake.Clock := 3700;
  Assert.IsFalse(FStepper.Advance);
  Assert.AreEqual('700', FStepper.Result.Failure.ActualText);
end;

procedure TAtlasScenarioStepperTests.HangMaxComesFromTheTicks;
begin
  Start([HoldStep(Condition('hang.max', TAtlasScenarioCompare.Below, 500), 2000)], nil);
  FStepper.Advance;
  FFake.Clock := 400;
  Assert.IsTrue(FStepper.Advance, '400 ms sind erlaubt');
  FFake.Clock := 1100;
  Assert.IsFalse(FStepper.Advance);
  Assert.AreEqual('700', FStepper.Result.Failure.ActualText);
  Assert.AreEqual('500', FStepper.Result.Failure.ExpectedText);
  // Ein neues Szenario beginnt neu.
  Start([HoldStep(Condition('hang.max', TAtlasScenarioCompare.Below, 500), 100)], nil);
  Pump(cTickMs);
  AssertOutcome(TAtlasScenarioOutcome.Passed);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioStepperTests);

end.
