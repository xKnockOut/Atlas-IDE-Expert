unit Atlas.IDE.Build.StartProfiles.Launch.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Build.StartProfiles.Launch;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartLaunchTests = class
  private
    FLaunch: TAtlasStartLaunch;
    FPlan: TAtlasStartPlan;
    FHasPlan: Boolean;
    FKnown: TArray<string>;
    FRefuse: string;
    FStarted: TArray<string>;
    FProceeded: TArray<string>;
    FSaid: TArray<string>;
    FRunning: TArray<Cardinal>;
    FClockMs: UInt64;
    function Run(const AName, ATrigger: string; AOutcome: TAtlasStartRunOutcome; AExitCode: Integer): TAtlasStartRunEnd;
    function Finish(const AName: string; AExitCode: Integer = 0): TAtlasStartRunEnd;
    function BeforeTrigger: string;
    procedure SetUpPlan(const ABefore, AAfter: string);
    procedure FillTaskHost(var AHost: TAtlasStartLaunchHost);
    procedure FillWatchHost(var AHost: TAtlasStartLaunchHost);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutPlanTheProgramStartsRightAway;
    [Test]
    procedure ProfileWithoutTasksStartsRightAway;
    [Test]
    procedure DebuggerFlagIsPassedOn;
    [Test]
    procedure BeforeRunsFirstAndHoldsTheStart;
    [Test]
    procedure BeforeTriggerNamesTheProfile;
    [Test]
    procedure CleanBeforeStartsTheProgram;
    [Test]
    procedure BeforeWithExitCodeBlocksTheStart;
    [Test]
    procedure BeforeTimedOutBlocksTheStart;
    [Test]
    procedure BeforeCancelledBlocksTheStart;
    [Test]
    procedure BeforeThatDidNotRunBlocksTheStartAndNamesTheReason;
    [Test]
    procedure MissingBeforeBlocksTheStart;
    [Test]
    procedure BeforeThatCannotStartBlocksTheStart;
    [Test]
    procedure SecondStartWhileWaitingOnlySays;
    [Test]
    procedure NoDebuggerStartIsKept;
    [Test]
    procedure RunOfTheSameTaskByHandIsNotOurs;
    [Test]
    procedure FinishedRunWithoutWaitingIsIgnored;
    [Test]
    procedure AfterWithoutBeforeStartsAtOnce;
    [Test]
    procedure AfterRunsOnceWhenTheProgramEnds;
    [Test]
    procedure AfterTriggerNamesTheProgram;
    [Test]
    procedure MissingAfterOnlySaysAndTheProgramStarts;
    [Test]
    procedure AfterThatFailsIsReportedOnce;
    [Test]
    procedure CleanAfterIsNotReported;
    [Test]
    procedure AfterThatCannotStartIsReported;
    [Test]
    procedure AfterWaitsForTheStartAfterBefore;
    [Test]
    procedure AfterWithDebuggerEndsWithTheDebuggerProcess;
    [Test]
    procedure ShortDebuggedProgramIsNotMissed;
    [Test]
    procedure AfterWithDebuggerIgnoresTheProcessList;
    [Test]
    procedure FastWatchingOnlyWithoutDebuggerUntilTheProgramRuns;
    [Test]
    procedure DiscardForgetsWaitingStart;
    [Test]
    procedure DiscardForgetsWatchedProgram;
    [Test]
    procedure NextStartIsPossibleAfterABlockedOne;
    [Test]
    procedure WithoutHostFunctionsNothingHappens;
    [Test]
    procedure ProgramOfPrefersTheHostOfTheProfile;
    [Test]
    procedure ProgramOfUsesTheTargetWithoutHost;
    [Test]
    procedure ProgramOfFallsBackToTheProjectName;
    [Test]
    procedure ProgramOfKnowsNothingWithoutData;
  end;

implementation

const
  cProject = 'C:\P\Kasse.dproj';
  cProfile = 'Kasse mit Testdaten';
  cProgram = 'Kasse.exe';
  cBefore = 'Testdatenbank zurücksetzen';
  cAfter = 'Protokolle einsammeln';

procedure TAtlasStartLaunchTests.SetUp;
var
  mHost: TAtlasStartLaunchHost;
begin
  FPlan := Default(TAtlasStartPlan);
  FHasPlan := False;
  FKnown := TArray<string>.Create(cBefore, cAfter);
  FRefuse := '';
  FStarted := nil;
  FProceeded := nil;
  FSaid := nil;
  FRunning := nil;
  FClockMs := 1000;
  mHost := Default(TAtlasStartLaunchHost);
  FillTaskHost(mHost);
  FillWatchHost(mHost);
  FLaunch := TAtlasStartLaunch.Create(mHost);
end;

procedure TAtlasStartLaunchTests.FillTaskHost(var AHost: TAtlasStartLaunchHost);
begin
  AHost.Plan :=
    function(out APlan: TAtlasStartPlan): Boolean
    begin
      APlan := FPlan;
      Result := FHasPlan;
    end;
  AHost.TaskExists :=
    function(const AProject, AName: string): Boolean
    var
      mName: string;
    begin
      Result := False;
      for mName in FKnown do
      begin
        Result := Result or SameText(mName, AName);
      end;
    end;
  AHost.RunTask :=
    function(const AProject, AName, ATrigger: string; out AReason: string): Boolean
    begin
      AReason := FRefuse;
      Result := FRefuse = '';
      if Result then
      begin
        FStarted := FStarted + [AName + '|' + ATrigger];
      end;
    end;
  AHost.Proceed :=
    procedure(ADebugger: Boolean)
    begin
      FProceeded := FProceeded + [BoolToStr(ADebugger, True)];
    end;
  AHost.Say :=
    procedure(AText: string)
    begin
      FSaid := FSaid + [AText];
    end;
end;

procedure TAtlasStartLaunchTests.FillWatchHost(var AHost: TAtlasStartLaunchHost);
begin
  AHost.Watch.Pids :=
    function(const AProgram: string): TArray<Cardinal>
    begin
      Result := nil;
      if SameText(AProgram, cProgram) then
      begin
        Result := FRunning;
      end;
    end;
  AHost.Watch.Clock :=
    function: UInt64
    begin
      Result := FClockMs;
    end;
end;

procedure TAtlasStartLaunchTests.TearDown;
begin
  FreeAndNil(FLaunch);
  FPlan := Default(TAtlasStartPlan);
  FRefuse := '';
  FKnown := nil;
  FStarted := nil;
  FProceeded := nil;
  FSaid := nil;
  FRunning := nil;
end;

procedure TAtlasStartLaunchTests.SetUpPlan(const ABefore, AAfter: string);
begin
  FHasPlan := True;
  FPlan.Project := cProject;
  FPlan.Profile := cProfile;
  FPlan.Before := ABefore;
  FPlan.After := AAfter;
  FPlan.ProgramName := cProgram;
end;

function TAtlasStartLaunchTests.Run(const AName, ATrigger: string; AOutcome: TAtlasStartRunOutcome;
  AExitCode: Integer): TAtlasStartRunEnd;
begin
  Result := Default(TAtlasStartRunEnd);
  Result.Name := AName;
  Result.Trigger := ATrigger;
  Result.Outcome := AOutcome;
  Result.ExitCode := AExitCode;
end;

function TAtlasStartLaunchTests.BeforeTrigger: string;
begin
  Result := Copy(FStarted[0], Pos('|', FStarted[0]) + 1, MaxInt);
end;

function TAtlasStartLaunchTests.Finish(const AName: string; AExitCode: Integer): TAtlasStartRunEnd;
begin
  Result := Run(AName, BeforeTrigger, TAtlasStartRunOutcome.Finished, AExitCode);
end;

procedure TAtlasStartLaunchTests.WithoutPlanTheProgramStartsRightAway;
begin
  FLaunch.Intercept(True);
  Assert.AreEqual(1, Integer(Length(FProceeded)));
  Assert.AreEqual(0, Integer(Length(FStarted)));
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

procedure TAtlasStartLaunchTests.ProfileWithoutTasksStartsRightAway;
begin
  SetUpPlan('', '');
  FLaunch.Intercept(True);
  Assert.AreEqual(1, Integer(Length(FProceeded)));
  Assert.AreEqual(0, Integer(Length(FStarted)));
  Assert.IsFalse(FLaunch.Watching);
end;

procedure TAtlasStartLaunchTests.DebuggerFlagIsPassedOn;
begin
  FLaunch.Intercept(True);
  FLaunch.Intercept(False);
  Assert.AreEqual('True', FProceeded[0]);
  Assert.AreEqual('False', FProceeded[1]);
end;

procedure TAtlasStartLaunchTests.BeforeRunsFirstAndHoldsTheStart;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  Assert.AreEqual(1, Integer(Length(FStarted)));
  Assert.IsTrue(Pos(cBefore + '|', FStarted[0]) = 1);
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.IsTrue(FLaunch.Waiting);
end;

procedure TAtlasStartLaunchTests.BeforeTriggerNamesTheProfile;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  Assert.IsTrue(Pos(cProfile, BeforeTrigger) > 0);
end;

procedure TAtlasStartLaunchTests.CleanBeforeStartsTheProgram;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  FLaunch.TaskFinished(Finish(cBefore));
  Assert.AreEqual(1, Integer(Length(FProceeded)));
  Assert.AreEqual('True', FProceeded[0]);
  Assert.IsFalse(FLaunch.Waiting);
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

procedure TAtlasStartLaunchTests.BeforeWithExitCodeBlocksTheStart;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  FLaunch.TaskFinished(Finish(cBefore, 3));
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.IsFalse(FLaunch.Waiting);
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.IsTrue(Pos(cBefore, FSaid[0]) > 0);
  Assert.IsTrue(Pos('3', FSaid[0]) > 0);
end;

procedure TAtlasStartLaunchTests.BeforeTimedOutBlocksTheStart;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  FLaunch.TaskFinished(Run(cBefore, BeforeTrigger, TAtlasStartRunOutcome.TimedOut, 0));
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.AreEqual(1, Integer(Length(FSaid)));
end;

procedure TAtlasStartLaunchTests.BeforeCancelledBlocksTheStart;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  FLaunch.TaskFinished(Run(cBefore, BeforeTrigger, TAtlasStartRunOutcome.Cancelled, 0));
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.IsFalse(FLaunch.Waiting);
end;

procedure TAtlasStartLaunchTests.BeforeThatDidNotRunBlocksTheStartAndNamesTheReason;
var
  mRun: TAtlasStartRunEnd;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  mRun := Run(cBefore, BeforeTrigger, TAtlasStartRunOutcome.NotRun, 0);
  mRun.Error := 'reset.cmd';
  FLaunch.TaskFinished(mRun);
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.IsTrue(Pos('reset.cmd', FSaid[0]) > 0);
end;

procedure TAtlasStartLaunchTests.MissingBeforeBlocksTheStart;
begin
  SetUpPlan('Gibt es nicht', '');
  FLaunch.Intercept(True);
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.AreEqual(0, Integer(Length(FStarted)));
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.IsTrue(Pos('Gibt es nicht', FSaid[0]) > 0);
  Assert.IsFalse(FLaunch.Waiting);
end;

procedure TAtlasStartLaunchTests.BeforeThatCannotStartBlocksTheStart;
begin
  SetUpPlan(cBefore, '');
  FRefuse := 'Programm fehlt';
  FLaunch.Intercept(True);
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.IsFalse(FLaunch.Waiting);
  Assert.IsTrue(Pos('Programm fehlt', FSaid[0]) > 0);
end;

procedure TAtlasStartLaunchTests.SecondStartWhileWaitingOnlySays;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  FLaunch.Intercept(True);
  Assert.AreEqual(1, Integer(Length(FStarted)), 'die Aufgabe läuft nicht doppelt');
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.IsTrue(FLaunch.Waiting);
end;

procedure TAtlasStartLaunchTests.NoDebuggerStartIsKept;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(False);
  FLaunch.TaskFinished(Finish(cBefore));
  Assert.AreEqual('False', FProceeded[0]);
end;

procedure TAtlasStartLaunchTests.RunOfTheSameTaskByHandIsNotOurs;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  FLaunch.TaskFinished(Run(cBefore, '', TAtlasStartRunOutcome.Finished, 0));
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.IsTrue(FLaunch.Waiting);
end;

procedure TAtlasStartLaunchTests.FinishedRunWithoutWaitingIsIgnored;
begin
  FLaunch.TaskFinished(Run(cBefore, 'irgendwas', TAtlasStartRunOutcome.Finished, 5));
  Assert.AreEqual(0, Integer(Length(FProceeded)));
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

procedure TAtlasStartLaunchTests.AfterWithoutBeforeStartsAtOnce;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(True);
  Assert.AreEqual(1, Integer(Length(FProceeded)));
  Assert.AreEqual(0, Integer(Length(FStarted)), 'nach dem Ende, nicht beim Start');
  Assert.IsTrue(FLaunch.Watching);
end;

procedure TAtlasStartLaunchTests.AfterRunsOnceWhenTheProgramEnds;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(False);
  FRunning := TArray<Cardinal>.Create(100);
  FLaunch.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)));
  FRunning := nil;
  FLaunch.Poll;
  FLaunch.Poll;
  Assert.AreEqual(1, Integer(Length(FStarted)));
  Assert.IsTrue(Pos(cAfter + '|', FStarted[0]) = 1);
  Assert.IsFalse(FLaunch.Watching);
end;

procedure TAtlasStartLaunchTests.AfterWithDebuggerEndsWithTheDebuggerProcess;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(True);
  FLaunch.DebugProcessCreated(100);
  FLaunch.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)));
  FLaunch.DebugProcessDestroyed(100);
  FLaunch.Poll;
  Assert.AreEqual(1, Integer(Length(FStarted)));
  Assert.IsTrue(Pos(cAfter + '|', FStarted[0]) = 1);
  Assert.IsFalse(FLaunch.Watching);
end;

procedure TAtlasStartLaunchTests.ShortDebuggedProgramIsNotMissed;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(True);
  FLaunch.DebugProcessCreated(100);
  FLaunch.DebugProcessDestroyed(100);
  FLaunch.Poll;
  Assert.AreEqual(1, Integer(Length(FStarted)), 'Anfang und Ende zwischen zwei Takten');
end;

procedure TAtlasStartLaunchTests.AfterWithDebuggerIgnoresTheProcessList;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(True);
  FRunning := TArray<Cardinal>.Create(100);
  FLaunch.Poll;
  FRunning := nil;
  FLaunch.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)));
  Assert.IsTrue(FLaunch.Watching);
end;

procedure TAtlasStartLaunchTests.FastWatchingOnlyWithoutDebuggerUntilTheProgramRuns;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(True);
  Assert.IsFalse(FLaunch.FastWatching, 'mit Debugger meldet der Debugger');
  FLaunch.Discard;
  FLaunch.Intercept(False);
  Assert.IsTrue(FLaunch.FastWatching);
  FRunning := TArray<Cardinal>.Create(100);
  FLaunch.Poll;
  Assert.IsFalse(FLaunch.FastWatching, 'läuft das Programm, genügt der Grundtakt');
end;

procedure TAtlasStartLaunchTests.AfterTriggerNamesTheProgram;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(False);
  FRunning := TArray<Cardinal>.Create(100);
  FLaunch.Poll;
  FRunning := nil;
  FLaunch.Poll;
  Assert.IsTrue(Pos(cProgram, FStarted[0]) > 0);
end;

procedure TAtlasStartLaunchTests.MissingAfterOnlySaysAndTheProgramStarts;
begin
  SetUpPlan('', 'Gibt es nicht');
  FLaunch.Intercept(True);
  Assert.AreEqual(1, Integer(Length(FProceeded)));
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.IsFalse(FLaunch.Watching);
end;

procedure TAtlasStartLaunchTests.AfterThatFailsIsReportedOnce;
var
  mTrigger: string;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(False);
  FRunning := TArray<Cardinal>.Create(100);
  FLaunch.Poll;
  FRunning := nil;
  FLaunch.Poll;
  mTrigger := Copy(FStarted[0], Pos('|', FStarted[0]) + 1, MaxInt);
  FLaunch.TaskFinished(Run(cAfter, mTrigger, TAtlasStartRunOutcome.Finished, 2));
  FLaunch.TaskFinished(Run(cAfter, mTrigger, TAtlasStartRunOutcome.Finished, 2));
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.IsTrue(Pos(cAfter, FSaid[0]) > 0);
end;

procedure TAtlasStartLaunchTests.CleanAfterIsNotReported;
var
  mTrigger: string;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(False);
  FRunning := TArray<Cardinal>.Create(100);
  FLaunch.Poll;
  FRunning := nil;
  FLaunch.Poll;
  mTrigger := Copy(FStarted[0], Pos('|', FStarted[0]) + 1, MaxInt);
  FLaunch.TaskFinished(Run(cAfter, mTrigger, TAtlasStartRunOutcome.Finished, 0));
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

procedure TAtlasStartLaunchTests.AfterThatCannotStartIsReported;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(False);
  FRunning := TArray<Cardinal>.Create(100);
  FLaunch.Poll;
  FRunning := nil;
  FRefuse := 'läuft schon';
  FLaunch.Poll;
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.IsTrue(Pos('läuft schon', FSaid[0]) > 0);
end;

procedure TAtlasStartLaunchTests.AfterWaitsForTheStartAfterBefore;
begin
  SetUpPlan(cBefore, cAfter);
  FLaunch.Intercept(True);
  Assert.IsFalse(FLaunch.Watching, 'erst nach dem before');
  FLaunch.TaskFinished(Finish(cBefore));
  Assert.IsTrue(FLaunch.Watching);
  Assert.AreEqual(1, Integer(Length(FProceeded)));
end;

procedure TAtlasStartLaunchTests.DiscardForgetsWaitingStart;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  FLaunch.Discard;
  Assert.IsFalse(FLaunch.Waiting);
  FLaunch.TaskFinished(Finish(cBefore));
  Assert.AreEqual(0, Integer(Length(FProceeded)));
end;

procedure TAtlasStartLaunchTests.DiscardForgetsWatchedProgram;
begin
  SetUpPlan('', cAfter);
  FLaunch.Intercept(False);
  FRunning := TArray<Cardinal>.Create(100);
  FLaunch.Poll;
  FLaunch.Discard;
  FRunning := nil;
  FLaunch.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)));
  Assert.IsFalse(FLaunch.Watching);
end;

procedure TAtlasStartLaunchTests.NextStartIsPossibleAfterABlockedOne;
begin
  SetUpPlan(cBefore, '');
  FLaunch.Intercept(True);
  FLaunch.TaskFinished(Finish(cBefore, 1));
  FLaunch.Intercept(True);
  Assert.AreEqual(2, Integer(Length(FStarted)));
  Assert.IsTrue(FLaunch.Waiting);
end;

procedure TAtlasStartLaunchTests.ProgramOfPrefersTheHostOfTheProfile;
begin
  Assert.AreEqual('bds.exe', TAtlasStartLaunch.ProgramOf('$(BDS)\bin\bds.exe', 'C:\P\Win64\Kasse.exe', cProject));
  Assert.AreEqual('host.exe', TAtlasStartLaunch.ProgramOf('..\Host/host.exe', 'C:\P\Kasse.exe', cProject));
end;

procedure TAtlasStartLaunchTests.ProgramOfUsesTheTargetWithoutHost;
begin
  Assert.AreEqual('Kasse.exe', TAtlasStartLaunch.ProgramOf('', 'C:\P\Win64\Debug\Kasse.exe', cProject));
  Assert.AreEqual('Kasse.exe', TAtlasStartLaunch.ProgramOf('  ', 'Kasse.exe', ''));
end;

procedure TAtlasStartLaunchTests.ProgramOfFallsBackToTheProjectName;
begin
  Assert.AreEqual('Kasse.exe', TAtlasStartLaunch.ProgramOf('', '', cProject));
end;

procedure TAtlasStartLaunchTests.ProgramOfKnowsNothingWithoutData;
begin
  Assert.AreEqual('', TAtlasStartLaunch.ProgramOf('', '', ''));
end;

procedure TAtlasStartLaunchTests.WithoutHostFunctionsNothingHappens;
var
  mLaunch: TAtlasStartLaunch;
begin
  mLaunch := TAtlasStartLaunch.Create(Default(TAtlasStartLaunchHost));
  try
    mLaunch.Intercept(True);
    mLaunch.TaskFinished(Default(TAtlasStartRunEnd));
    mLaunch.Poll;
    mLaunch.Discard;
    Assert.IsFalse(mLaunch.Waiting);
  finally
    mLaunch.Free;
  end;
end;

end.
