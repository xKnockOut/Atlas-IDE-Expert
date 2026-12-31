unit Atlas.IDE.SelfTest.Scenarios.Internals.Actions.Tests;

// Tests für den Umgang des Ablaufs mit der IDE (#3926, #4013): Jede Art von Schritt kommt an der richtigen Stelle an,
// hang.max kommt aus dem Takt, und zurückgestellt wird nur nach einer Störung, dann einmal.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.SelfTest.Scenarios.Internals.Actions,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.TestHost;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioActionsTests = class
  private
    FFake: TAtlasScenarioTestHost;
    FHost: IAtlasScenarioHost;
    FActions: TAtlasScenarioActions;
    /// <summary>Führt einen Schritt der Art AKind mit ACommand aus; gibt den Grund zurück, '' bei Erfolg.</summary>
    function Run(AKind: TAtlasScenarioStepKind; const ACommand: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Befehl, Taste, Ab- und Anmelden erreichen je ihren Teil der IDE.</summary>
    [Test]
    procedure EveryKindReachesItsPart;
    /// <summary>Eine Taste, die es nicht gibt, scheitert mit Grund, ohne die IDE zu fragen.</summary>
    [Test]
    procedure UnknownKeyFails;
    /// <summary>hang.max zählt ab StartClock, alles andere beantwortet die IDE.</summary>
    [Test]
    procedure ReadsHangMaxFromTheTicks;
    /// <summary>Befehle und Tasten stören nicht, also gibt es nichts zurückzustellen.</summary>
    [Test]
    procedure PlainStepsNeedNoRestore;
    /// <summary>Auch ein gescheitertes Abmelden wird zurückgestellt, aber nur einmal.</summary>
    [Test]
    procedure FailedUnloadIsRestoredOnce;
    /// <summary>Misslingt das Zurückstellen, steht der Grund dabei.</summary>
    [Test]
    procedure FailedRestoreNamesTheReason;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasScenarioActionsTests }

procedure TAtlasScenarioActionsTests.Setup;
begin
  FFake := TAtlasScenarioTestHost.Create;
  FHost := FFake;
  FActions := TAtlasScenarioActions.Create(FHost);
end;

procedure TAtlasScenarioActionsTests.TearDown;
begin
  FActions := Default(TAtlasScenarioActions);
  FHost := nil;
  FFake := nil;
end;

function TAtlasScenarioActionsTests.Run(AKind: TAtlasScenarioStepKind; const ACommand: string): string;
var
  mStep: TAtlasScenarioStep;
begin
  mStep := Default(TAtlasScenarioStep);
  mStep.Kind := AKind;
  mStep.Command := ACommand;
  if FActions.Execute(mStep, Result) then
  begin
    Result := '';
  end;
end;

procedure TAtlasScenarioActionsTests.EveryKindReachesItsPart;
begin
  Assert.AreEqual('', Run(TAtlasScenarioStepKind.Command, 'Atlas.Notes'));
  Assert.AreEqual('', Run(TAtlasScenarioStepKind.Key, 'Ctrl+Space'));
  Assert.AreEqual('', Run(TAtlasScenarioStepKind.Unload, 'atlas.notes'));
  Assert.AreEqual('', Run(TAtlasScenarioStepKind.Load, 'atlas.notes'));
  Assert.AreEqual('Atlas.Notes', string.Join(', ', FFake.Commands.ToArray));
  Assert.AreEqual(1, Integer(FFake.Keys.Count));
  Assert.AreEqual('unload atlas.notes, load atlas.notes', FFake.Fake.CallText);
end;

procedure TAtlasScenarioActionsTests.UnknownKeyFails;
begin
  Assert.AreEqual('Unknown key combination', Run(TAtlasScenarioStepKind.Key, 'Ctrl+Nothing'));
  Assert.AreEqual(0, Integer(FFake.Keys.Count));
end;

procedure TAtlasScenarioActionsTests.ReadsHangMaxFromTheTicks;
var
  mCondition: TAtlasScenarioCondition;
begin
  FFake.Clock := 5000;
  FActions.StartClock;
  FFake.Clock := 5700;
  FActions.Beat;
  FFake.SetProbe('editor.word', TestText('Foo'));
  mCondition := TestContains('hang.max', '');
  Assert.AreEqual('700', FActions.Read(mCondition).Text);
  mCondition.Probe := 'editor.word';
  Assert.AreEqual('Foo', FActions.Read(mCondition).Text);
end;

procedure TAtlasScenarioActionsTests.PlainStepsNeedNoRestore;
var
  mError: string;
begin
  Run(TAtlasScenarioStepKind.Command, 'Atlas.Notes');
  Run(TAtlasScenarioStepKind.Key, 'Ctrl+Space');
  Assert.IsTrue(FActions.Restore(mError));
  Assert.AreEqual('', FFake.Fake.CallText);
end;

procedure TAtlasScenarioActionsTests.FailedUnloadIsRestoredOnce;
var
  mError: string;
begin
  FFake.Fake.StepError := 'no such module';
  Assert.AreEqual('no such module', Run(TAtlasScenarioStepKind.Unload, 'atlas.notes'));
  Assert.IsTrue(FActions.Restore(mError));
  Assert.IsTrue(FActions.Restore(mError));
  Assert.AreEqual('unload atlas.notes, restore', FFake.Fake.CallText);
end;

procedure TAtlasScenarioActionsTests.FailedRestoreNamesTheReason;
var
  mError: string;
begin
  FFake.Fake.RestoreError := 'atlas.notes did not come back';
  Run(TAtlasScenarioStepKind.Unload, 'atlas.notes');
  Assert.IsFalse(FActions.Restore(mError));
  Assert.AreEqual('The IDE is not back in its initial state: atlas.notes did not come back', mError);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioActionsTests);

end.
