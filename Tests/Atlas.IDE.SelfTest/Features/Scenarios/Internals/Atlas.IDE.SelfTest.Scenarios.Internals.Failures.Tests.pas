unit Atlas.IDE.SelfTest.Scenarios.Internals.Failures.Tests;

// Tests für die Fehlerbilder eines Szenarios (#3638): Fehlschlag mit Text, nicht erfüllte Bedingung (abweichender
// Wert oder Prüfpunkt nicht bereit), zu langsame Erwartung, Ausnahmen im Protokoll und der Ausschnitt daraus.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioFailuresTests = class
  public
    /// <summary>Welche Protokollzeilen als Ausnahme gelten.</summary>
    [Test]
    procedure RecognisesLogExceptions;
    /// <summary>Eine Ausnahme, die der Selbsttest selbst ausgelöst hat (#4013), zählt nicht als Fehler im
    /// Protokoll.</summary>
    [Test]
    procedure InjectedFaultIsNoLogException;
    /// <summary>Art, Schritt und Text eines Fehlschlags stehen in den Daten.</summary>
    [Test]
    procedure MessageFailureCarriesKindStepAndText;
    /// <summary>Ein bereiter Wert, der nicht passt, ist ein Mismatch mit Vorgabe und Wert als Text.</summary>
    [Test]
    procedure ReadyValueThatDiffersIsMismatch;
    /// <summary>Ein Prüfpunkt, der nie bereit wird, ist NotReady; die Meldung sagt, ob ihn ein Modul kennt.</summary>
    [Test]
    procedure UnreadyProbeIsNotReadyAndNamesTheProbe;
    /// <summary>Eine Erwartung, die erst nach ihrer Höchstzeit gilt, trägt Zeit und Höchstzeit.</summary>
    [Test]
    procedure TooSlowCarriesElapsedAndLimit;
    /// <summary>Der Ausschnitt aus dem Protokoll hat höchstens cMaxLogLines, und zwar die letzten.</summary>
    [Test]
    procedure LogTailKeepsTheLastLines;
    /// <summary>Der Text eines Schritts: Befehl, Taste oder bei „warten“ der Prüfpunkt.</summary>
    [Test]
    procedure StepTextNamesCommandKeyOrProbe;
    /// <summary>Die Ausnahme in der Protokollzeile nennt die Zeile und den Schritt.</summary>
    [Test]
    procedure LogExceptionNamesLineAndStep;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Failures,
  Atlas.IDE.SelfTest.Scenarios.TestHost;

{ TAtlasScenarioFailuresTests }

procedure TAtlasScenarioFailuresTests.RecognisesLogExceptions;
begin
  Assert.IsTrue(TAtlasScenarioFailures.IsLogException('2026-12-08 10:00:00.000 Atlas 2.4.0 · Fehler in Hover: x'));
  Assert.IsTrue(TAtlasScenarioFailures.IsLogException('EAccessViolation at 0x0000'));
  Assert.IsTrue(TAtlasScenarioFailures.IsLogException('Unhandled Exception: boom'));
  Assert.IsTrue(TAtlasScenarioFailures.IsLogException(
    '2026-12-22 10:00:00.000 Module atlas.notes not unregistered cleanly: Notes: EInvalidOp: x'));
  Assert.IsFalse(TAtlasScenarioFailures.IsLogException('2026-12-08 10:00:00.000 Server started'));
  Assert.IsFalse(TAtlasScenarioFailures.IsLogException(''));
end;

procedure TAtlasScenarioFailuresTests.InjectedFaultIsNoLogException;
begin
  Assert.IsFalse(TAtlasScenarioFailures.IsLogException(
    '2026-12-22 10:00:00.000 Atlas 2.6.0 · Fehler in Hover: EAtlasInjectedFault: Injected by the self-test: Hover'));
end;

procedure TAtlasScenarioFailuresTests.MessageFailureCarriesKindStepAndText;
var
  mFailure: TAtlasScenarioFailure;
begin
  mFailure := TAtlasScenarioFailures.WithMessage(TAtlasScenarioFailureKind.StepFailed, 3, 'boom');
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.StepFailed), Ord(mFailure.Kind));
  Assert.AreEqual(3, mFailure.StepNumber);
  Assert.AreEqual('boom', mFailure.Message);
  Assert.AreEqual('', mFailure.Probe);
end;

procedure TAtlasScenarioFailuresTests.ReadyValueThatDiffersIsMismatch;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mFailure: TAtlasScenarioFailure;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFailure := TAtlasScenarioFailures.Condition(mHost, TestContains('hover.text', 'TFoo'), TestText('TBar'), 2,
    120);
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.Mismatch), Ord(mFailure.Kind));
  Assert.AreEqual('hover.text', mFailure.Probe);
  Assert.AreEqual('TFoo', mFailure.ExpectedText);
  Assert.AreEqual('TBar', mFailure.ActualText);
  Assert.AreEqual(120, mFailure.ElapsedMs);
  Assert.AreEqual(2, mFailure.StepNumber);
end;

procedure TAtlasScenarioFailuresTests.UnreadyProbeIsNotReadyAndNamesTheProbe;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mFailure: TAtlasScenarioFailure;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mFailure := TAtlasScenarioFailures.Condition(mHost, TestContains('hover.text', 'x'),
    Default(TAtlasSelfTestValue), 0, 5);
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.NotReady), Ord(mFailure.Kind));
  Assert.IsTrue(Pos('hover.text', mFailure.Message) > 0, 'unbekannter Prüfpunkt wird genannt');
  Assert.IsTrue(Pos('No module', mFailure.Message) > 0, 'kein Modul kennt ihn');
  mFake.SetProbe('hover.text', TestText(''), 1000000);
  mFailure := TAtlasScenarioFailures.Condition(mHost, TestContains('hover.text', 'x'),
    Default(TAtlasSelfTestValue), 0, 5);
  Assert.IsTrue(Pos('not ready', mFailure.Message) > 0, 'bekannter Prüfpunkt ist noch nicht bereit');
end;

procedure TAtlasScenarioFailuresTests.TooSlowCarriesElapsedAndLimit;
var
  mExpectation: TAtlasScenarioExpectation;
  mFailure: TAtlasScenarioFailure;
begin
  mExpectation := Default(TAtlasScenarioExpectation);
  mExpectation.Condition := TestContains('completion.items', 'Create');
  mExpectation.MaxMs := 200;
  mFailure := TAtlasScenarioFailures.TooSlow(mExpectation, TestList(['Create', 'Free']), 450);
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.TooSlow), Ord(mFailure.Kind));
  Assert.AreEqual(450, mFailure.ElapsedMs);
  Assert.AreEqual(200, mFailure.MaxMs);
  Assert.AreEqual('completion.items', mFailure.Probe);
end;

procedure TAtlasScenarioFailuresTests.LogTailKeepsTheLastLines;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mTail: TArray<string>;
  mIndex: Integer;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  for mIndex := 1 to TAtlasScenarioFailures.cMaxLogLines + 10 do
  begin
    mFake.Log.Add('line ' + IntToStr(mIndex));
  end;
  mTail := TAtlasScenarioFailures.LogTail(mHost, 0);
  Assert.AreEqual(TAtlasScenarioFailures.cMaxLogLines, Integer(Length(mTail)));
  Assert.AreEqual('line ' + IntToStr(TAtlasScenarioFailures.cMaxLogLines + 10), mTail[High(mTail)]);
  Assert.AreEqual('line 11', mTail[0]);
  mTail := TAtlasScenarioFailures.LogTail(mHost, mFake.Log.Count - 2);
  Assert.AreEqual(2, Integer(Length(mTail)));
end;

procedure TAtlasScenarioFailuresTests.StepTextNamesCommandKeyOrProbe;
var
  mStep: TAtlasScenarioStep;
begin
  mStep := Default(TAtlasScenarioStep);
  mStep.Kind := TAtlasScenarioStepKind.Command;
  mStep.Command := 'atlas.completion.invoke';
  Assert.AreEqual('atlas.completion.invoke', TAtlasScenarioFailures.StepText(mStep));
  mStep.Kind := TAtlasScenarioStepKind.Key;
  mStep.Command := 'Ctrl+Space';
  Assert.AreEqual('Ctrl+Space', TAtlasScenarioFailures.StepText(mStep));
  mStep.Kind := TAtlasScenarioStepKind.WaitFor;
  mStep.Condition := TestContains('hover.text', 'x');
  Assert.AreEqual('hover.text', TAtlasScenarioFailures.StepText(mStep));
  mStep.Kind := TAtlasScenarioStepKind.Hold;
  Assert.AreEqual('hover.text', TAtlasScenarioFailures.StepText(mStep));
  mStep.Command := 'atlas.notes';
  mStep.Kind := TAtlasScenarioStepKind.Unload;
  Assert.AreEqual('unload atlas.notes', TAtlasScenarioFailures.StepText(mStep));
  mStep.WholePackage := True;
  Assert.AreEqual('unload package atlas.notes', TAtlasScenarioFailures.StepText(mStep));
  mStep.Kind := TAtlasScenarioStepKind.Load;
  Assert.AreEqual('load atlas.notes', TAtlasScenarioFailures.StepText(mStep));
  mStep.Kind := TAtlasScenarioStepKind.Fault;
  mStep.Command := 'server.kill';
  Assert.AreEqual('server.kill', TAtlasScenarioFailures.StepText(mStep));
  mStep.Command := 'provider.throw';
  mStep.Fault.Name := 'Hover';
  Assert.AreEqual('provider.throw Hover', TAtlasScenarioFailures.StepText(mStep));
end;

procedure TAtlasScenarioFailuresTests.LogExceptionNamesLineAndStep;
var
  mFailure: TAtlasScenarioFailure;
begin
  mFailure := TAtlasScenarioFailures.LogException('EAccessViolation at 0x0000', 4);
  Assert.AreEqual(Ord(TAtlasScenarioFailureKind.LogException), Ord(mFailure.Kind));
  Assert.AreEqual(4, mFailure.StepNumber);
  Assert.IsTrue(Pos('EAccessViolation', mFailure.Message) > 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioFailuresTests);

end.
