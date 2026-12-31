unit Atlas.IDE.Build.StartProfiles.Internals.AfterWatch.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Build.StartProfiles.Contract.Launch,
  Atlas.IDE.Build.StartProfiles.Internals.AfterWatch;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasStartAfterWatchTests = class
  private
    FWatch: TAtlasStartAfterWatch;
    FRunning: TArray<Cardinal>;
    FBusy: Boolean;
    FClockMs: UInt64;
    FEnded: TArray<string>;
    procedure Arm(const ATask: string; const AProgram: string);
    procedure Run(const APids: TArray<Cardinal>);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NothingArmedNothingWaits;
    [Test]
    procedure ReportsOnceAfterTheProgramEnds;
    [Test]
    procedure KeepsWaitingWhileTheProgramRuns;
    [Test]
    procedure ProcessesRunningBeforeTheStartDoNotCount;
    [Test]
    procedure ProgramAlreadyRunningBeforeTheStartEndsOnlyWithTheNewOne;
    [Test]
    procedure SecondInstanceKeepsTheWaitOpen;
    [Test]
    procedure NoProcessGivesUpSilentlyAfterTheLimit;
    [Test]
    procedure CompilingDoesNotCountTowardsTheLimit;
    [Test]
    procedure LimitCountsFromTheEndOfCompiling;
    [Test]
    procedure SameTaskAndProgramWaitsOnlyOnce;
    [Test]
    procedure OtherProgramIsOwnEntry;
    [Test]
    procedure EmptyTaskOrProgramIsNotArmed;
    [Test]
    procedure ClearDiscardsEverything;
    [Test]
    procedure ReportsProjectProfileTaskAndProgram;
    [Test]
    procedure ClockGoingBackwardsKeepsWaiting;
    [Test]
    procedure WithoutHostFunctionsNothingHappens;
    [Test]
    procedure DebuggedProgramEndsWithItsProcess;
    [Test]
    procedure DebuggedProgramShorterThanOnePollIsNotMissed;
    [Test]
    procedure DebuggerEntryIgnoresTheProcessList;
    [Test]
    procedure ChildProcessOfTheDebuggedProgramKeepsTheWaitOpen;
    [Test]
    procedure DebuggerEntryGivesUpWhenNoProcessAppears;
    [Test]
    procedure DebuggerEventsWithoutDebuggerEntryAreIgnored;
    [Test]
    procedure FastPollingWhileTheProgramIsAwaited;
    [Test]
    procedure FastPollingEndsWithTheWindow;
    [Test]
    procedure FastPollingContinuesWhileCompiling;
    [Test]
    procedure FastPollingEndsOnceTheProgramRuns;
    [Test]
    procedure FastPollingNeverForAnEntryWithDebugger;
  end;

implementation

const
  cProject = 'C:\P\Kasse.dproj';
  cProfile = 'Kasse mit Testdaten';
  cTask = 'Protokolle einsammeln';
  cProgram = 'Kasse.exe';

procedure TAtlasStartAfterWatchTests.SetUp;
var
  mHost: TAtlasStartAfterHost;
begin
  FRunning := nil;
  FBusy := False;
  FClockMs := 1000;
  FEnded := nil;
  mHost.Pids :=
    function(const AProgram: string): TArray<Cardinal>
    begin
      Result := nil;
      if SameText(AProgram, cProgram) then
      begin
        Result := FRunning;
      end;
    end;
  mHost.Busy :=
    function: Boolean
    begin
      Result := FBusy;
    end;
  mHost.Clock :=
    function: UInt64
    begin
      Result := FClockMs;
    end;
  mHost.Ended :=
    procedure(const AProject, AProfile, ATask, AProgram: string)
    begin
      FEnded := FEnded + [AProject + '|' + AProfile + '|' + ATask + '|' + AProgram];
    end;
  FWatch := TAtlasStartAfterWatch.Create(mHost);
end;

procedure TAtlasStartAfterWatchTests.TearDown;
begin
  FreeAndNil(FWatch);
  FRunning := nil;
  FEnded := nil;
end;

procedure TAtlasStartAfterWatchTests.Arm(const ATask: string; const AProgram: string);
begin
  FWatch.Arm(cProject, 'Kasse mit Testdaten', ATask, AProgram);
end;

procedure TAtlasStartAfterWatchTests.Run(const APids: TArray<Cardinal>);
begin
  FRunning := APids;
  FWatch.Poll;
end;

procedure TAtlasStartAfterWatchTests.NothingArmedNothingWaits;
begin
  Assert.IsFalse(FWatch.Waiting);
  FWatch.Poll;
  Assert.AreEqual(0, Integer(Length(FEnded)));
end;

procedure TAtlasStartAfterWatchTests.ReportsOnceAfterTheProgramEnds;
begin
  Arm('Protokolle einsammeln', cProgram);
  Run(TArray<Cardinal>.Create(100));
  Run(nil);
  Assert.AreEqual(1, Integer(Length(FEnded)));
  Run(nil);
  Run(TArray<Cardinal>.Create(100));
  Run(nil);
  Assert.AreEqual(1, Integer(Length(FEnded)), 'der Eintrag ist verbraucht');
  Assert.IsFalse(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.KeepsWaitingWhileTheProgramRuns;
begin
  Arm('Protokolle einsammeln', cProgram);
  Run(TArray<Cardinal>.Create(100));
  FClockMs := FClockMs + 10 * TAtlasStartAfterWatch.cAppearMs;
  Run(TArray<Cardinal>.Create(100));
  Assert.AreEqual(0, Integer(Length(FEnded)));
  Assert.IsTrue(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.ProcessesRunningBeforeTheStartDoNotCount;
begin
  FRunning := TArray<Cardinal>.Create(7);
  Arm('Protokolle einsammeln', cProgram);
  Run(TArray<Cardinal>.Create(7));
  FClockMs := FClockMs + TAtlasStartAfterWatch.cAppearMs + 1;
  Run(TArray<Cardinal>.Create(7));
  Assert.AreEqual(0, Integer(Length(FEnded)), 'nie ein neuer Prozess: kein Ende');
  Assert.IsFalse(FWatch.Waiting, 'aufgegeben');
end;

procedure TAtlasStartAfterWatchTests.ProgramAlreadyRunningBeforeTheStartEndsOnlyWithTheNewOne;
begin
  FRunning := TArray<Cardinal>.Create(7);
  Arm('Protokolle einsammeln', cProgram);
  Run(TArray<Cardinal>.Create(7, 8));
  Run(TArray<Cardinal>.Create(7));
  Assert.AreEqual(1, Integer(Length(FEnded)), 'der neue Prozess 8 ist weg, der alte 7 läuft weiter');
end;

procedure TAtlasStartAfterWatchTests.SecondInstanceKeepsTheWaitOpen;
begin
  Arm('Protokolle einsammeln', cProgram);
  Run(TArray<Cardinal>.Create(100));
  Run(TArray<Cardinal>.Create(100, 101));
  Run(TArray<Cardinal>.Create(101));
  Assert.AreEqual(0, Integer(Length(FEnded)));
  Run(nil);
  Assert.AreEqual(1, Integer(Length(FEnded)));
end;

procedure TAtlasStartAfterWatchTests.NoProcessGivesUpSilentlyAfterTheLimit;
begin
  Arm('Protokolle einsammeln', cProgram);
  FClockMs := FClockMs + TAtlasStartAfterWatch.cAppearMs;
  Run(nil);
  Assert.IsTrue(FWatch.Waiting, 'genau an der Grenze noch nicht');
  FClockMs := FClockMs + 1;
  Run(nil);
  Assert.IsFalse(FWatch.Waiting);
  Assert.AreEqual(0, Integer(Length(FEnded)));
end;

procedure TAtlasStartAfterWatchTests.CompilingDoesNotCountTowardsTheLimit;
begin
  Arm('Protokolle einsammeln', cProgram);
  FBusy := True;
  FClockMs := FClockMs + 10 * TAtlasStartAfterWatch.cAppearMs;
  Run(nil);
  Assert.IsTrue(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.LimitCountsFromTheEndOfCompiling;
begin
  Arm('Protokolle einsammeln', cProgram);
  FBusy := True;
  FClockMs := FClockMs + 10 * TAtlasStartAfterWatch.cAppearMs;
  Run(nil);
  FBusy := False;
  FClockMs := FClockMs + TAtlasStartAfterWatch.cAppearMs;
  Run(nil);
  Assert.IsTrue(FWatch.Waiting);
  FClockMs := FClockMs + 1;
  Run(nil);
  Assert.IsFalse(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.SameTaskAndProgramWaitsOnlyOnce;
begin
  Arm('Protokolle einsammeln', cProgram);
  Arm('protokolle einsammeln', 'kasse.exe');
  Run(TArray<Cardinal>.Create(100));
  Run(nil);
  Assert.AreEqual(1, Integer(Length(FEnded)));
end;

procedure TAtlasStartAfterWatchTests.OtherProgramIsOwnEntry;
begin
  Arm('Protokolle einsammeln', cProgram);
  Arm('Protokolle einsammeln', 'Server.exe');
  Assert.IsTrue(FWatch.Waiting);
  Run(TArray<Cardinal>.Create(100));
  Run(nil);
  Assert.AreEqual(1, Integer(Length(FEnded)));
  Assert.IsTrue(FWatch.Waiting, 'Server.exe wartet noch');
end;

procedure TAtlasStartAfterWatchTests.EmptyTaskOrProgramIsNotArmed;
begin
  Arm('', cProgram);
  Arm('Protokolle einsammeln', '');
  Assert.IsFalse(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.ClearDiscardsEverything;
begin
  Arm('Protokolle einsammeln', cProgram);
  Run(TArray<Cardinal>.Create(100));
  FWatch.Clear;
  Assert.IsFalse(FWatch.Waiting);
  Run(nil);
  Assert.AreEqual(0, Integer(Length(FEnded)));
end;

procedure TAtlasStartAfterWatchTests.ReportsProjectProfileTaskAndProgram;
begin
  Arm('Protokolle einsammeln', cProgram);
  Run(TArray<Cardinal>.Create(100));
  Run(nil);
  Assert.AreEqual('C:\P\Kasse.dproj|Kasse mit Testdaten|Protokolle einsammeln|Kasse.exe', FEnded[0]);
end;

procedure TAtlasStartAfterWatchTests.ClockGoingBackwardsKeepsWaiting;
begin
  Arm('Protokolle einsammeln', cProgram);
  FClockMs := 10;
  Run(nil);
  Assert.IsTrue(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.WithoutHostFunctionsNothingHappens;
var
  mWatch: TAtlasStartAfterWatch;
begin
  mWatch := TAtlasStartAfterWatch.Create(Default(TAtlasStartAfterHost));
  try
    mWatch.Arm(cProject, 'P', 'Aufgabe', cProgram);
    mWatch.Poll;
    Assert.IsTrue(mWatch.Waiting, 'ohne Prozessliste erscheint nie ein Prozess; ohne Uhr läuft die Zeit nicht');
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasStartAfterWatchTests.DebuggedProgramEndsWithItsProcess;
begin
  FWatch.ArmDebugger(cProject, cProfile, cTask, cProgram);
  FWatch.DebugStarted(100);
  FWatch.Poll;
  Assert.AreEqual(0, Integer(Length(FEnded)));
  FWatch.DebugEnded(100);
  FWatch.Poll;
  FWatch.Poll;
  Assert.AreEqual(1, Integer(Length(FEnded)));
  Assert.IsFalse(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.DebuggedProgramShorterThanOnePollIsNotMissed;
begin
  FWatch.ArmDebugger(cProject, cProfile, cTask, cProgram);
  FWatch.DebugStarted(100);
  FWatch.DebugEnded(100);
  FWatch.Poll;
  Assert.AreEqual(1, Integer(Length(FEnded)), 'Anfang und Ende zwischen zwei Takten');
end;

procedure TAtlasStartAfterWatchTests.DebuggerEntryIgnoresTheProcessList;
begin
  FWatch.ArmDebugger(cProject, cProfile, cTask, cProgram);
  Run(TArray<Cardinal>.Create(100));
  Run(nil);
  Assert.AreEqual(0, Integer(Length(FEnded)), 'nur die Prozesse des Debuggers zählen');
  Assert.IsTrue(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.ChildProcessOfTheDebuggedProgramKeepsTheWaitOpen;
begin
  FWatch.ArmDebugger(cProject, cProfile, cTask, cProgram);
  FWatch.DebugStarted(100);
  FWatch.DebugStarted(101);
  FWatch.DebugEnded(100);
  FWatch.Poll;
  Assert.AreEqual(0, Integer(Length(FEnded)));
  FWatch.DebugEnded(101);
  FWatch.Poll;
  Assert.AreEqual(1, Integer(Length(FEnded)));
end;

procedure TAtlasStartAfterWatchTests.DebuggerEntryGivesUpWhenNoProcessAppears;
begin
  FWatch.ArmDebugger(cProject, cProfile, cTask, cProgram);
  FClockMs := FClockMs + TAtlasStartAfterWatch.cAppearMs + 1;
  FWatch.Poll;
  Assert.IsFalse(FWatch.Waiting);
  Assert.AreEqual(0, Integer(Length(FEnded)));
end;

procedure TAtlasStartAfterWatchTests.DebuggerEventsWithoutDebuggerEntryAreIgnored;
begin
  FWatch.DebugStarted(100);
  FWatch.DebugEnded(100);
  FWatch.Poll;
  Assert.AreEqual(0, Integer(Length(FEnded)));
  Arm(cTask, cProgram);
  FWatch.DebugStarted(100);
  FWatch.DebugEnded(100);
  Run(nil);
  Assert.AreEqual(0, Integer(Length(FEnded)), 'der Eintrag ohne Debugger wartet auf die Prozessliste');
  Assert.IsTrue(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.FastPollingWhileTheProgramIsAwaited;
begin
  Assert.IsFalse(FWatch.FastPolling, 'ohne Eintrag kein schneller Takt');
  Arm(cTask, cProgram);
  Assert.IsTrue(FWatch.FastPolling);
end;

procedure TAtlasStartAfterWatchTests.FastPollingEndsWithTheWindow;
begin
  Arm(cTask, cProgram);
  FClockMs := FClockMs + TAtlasStartAfterWatch.cFastMs;
  Assert.IsTrue(FWatch.FastPolling, 'genau an der Grenze noch');
  FClockMs := FClockMs + 1;
  Assert.IsFalse(FWatch.FastPolling);
  Run(nil);
  Assert.IsTrue(FWatch.Waiting, 'der Grundtakt wartet weiter bis cAppearMs');
end;

procedure TAtlasStartAfterWatchTests.FastPollingContinuesWhileCompiling;
begin
  Arm(cTask, cProgram);
  FBusy := True;
  FClockMs := FClockMs + 10 * TAtlasStartAfterWatch.cFastMs;
  Assert.IsTrue(FWatch.FastPolling, 'beim Übersetzen bleibt der Takt schnell');
  Run(nil);
  FBusy := False;
  Assert.IsTrue(FWatch.FastPolling, 'die Zeit zählt ab dem Ende des Übersetzens');
end;

procedure TAtlasStartAfterWatchTests.FastPollingEndsOnceTheProgramRuns;
begin
  Arm(cTask, cProgram);
  Run(TArray<Cardinal>.Create(100));
  Assert.IsFalse(FWatch.FastPolling, 'ist das Programm da, genügt der Grundtakt');
  Assert.IsTrue(FWatch.Waiting);
end;

procedure TAtlasStartAfterWatchTests.FastPollingNeverForAnEntryWithDebugger;
begin
  FWatch.ArmDebugger(cProject, cProfile, cTask, cProgram);
  Assert.IsFalse(FWatch.FastPolling, 'der Debugger meldet selbst');
end;

end.
