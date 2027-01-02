unit Atlas.IDE.Build.Tasks.Internals.RunFlow.Tests;

// Tests für den Ablauf der Projektaufgaben gegen die Fälschung des Starters:
// einzelne Läufe, Reihen nacheinander und gleichzeitig, übersprungene
// Aufgaben, Entscheidung vor dem Build, Abbruch, verspätete Enden und ein
// Rückruf, der während des Endes neue Läufe startet, ein Starter, der
// beim Start wirft, und ausgelöste Läufe nach dem Speichern (#2299): Auslöser im
// Ergebnis, Abbrechen und einmaliger Neustart statt Stapeln, Reihen bleiben unberührt. Vor dem Build zählt auch das
// Ergebnis einer Aufgabe, die schon lief (#4569).

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.RunFlow,
  Atlas.Tests.TaskLauncherFake;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskFlowTests = class
  private
    FFake: TAtlasTaskLauncherFake;
    FLauncher: IAtlasTaskLauncher;
    FNotes: TList<TAtlasTaskFlowNote>;
    FFlow: TAtlasTaskFlow;
    /// <summary>Meldungen als „Art:Name“, durch Komma getrennt.</summary>
    function NoteText: string;
    function NotesOf(AKind: TAtlasTaskFlowNoteKind): TArray<TAtlasTaskFlowNote>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SingleRunLaunchesAndEnds;
    [Test]
    procedure SameTaskRunsOncePerProject;
    [Test]
    procedure OnlySingleRunsAreRemembered;
    [Test]
    procedure SequentialBatchStartsOneAfterAnother;
    [Test]
    procedure ParallelBatchStartsAll;
    [Test]
    procedure RefusedTaskIsSkippedWithReason;
    [Test]
    procedure PassedBlockAsksForRebuild;
    [Test]
    procedure FailedBlockStopsTheBuild;
    [Test]
    procedure WarnOnlyReportsAndNeverRebuilds;
    [Test]
    procedure CancelAllDropsWaitingAndRebuild;
    [Test]
    procedure UnknownOrRepeatedEndIsIgnored;
    [Test]
    procedure BatchStartedFromEndKeepsBothApart;
    [Test]
    procedure ThrowingLaunchEndsRunAsNotStarted;
    [Test]
    procedure ThrowingLaunchInBatchBlocksTheBuild;
    [Test]
    procedure TriggeredRunStartsAndNamesTheTrigger;
    [Test]
    procedure TriggeredRunIsNotTheLastTask;
    [Test]
    procedure TriggeredRunCancelsRunningAndRestartsOnce;
    [Test]
    procedure RepeatedTriggersWhileRestartingKeepTheLastOne;
    [Test]
    procedure TriggeredRunLeavesBatchRunsAlone;
    [Test]
    procedure TriggeredRunsOfOtherProjectsDoNotInterfere;
    [Test]
    procedure CancelAllDropsThePendingRestart;
    [Test]
    procedure ThrowingTriggeredLaunchNamesTheTrigger;
    [Test]
    procedure ManualRunAfterTriggerHasNoTrigger;
    /// <summary>Läuft die blockierende Aufgabe schon einzeln und scheitert sie, startet der Build nicht.</summary>
    [Test]
    procedure RunningBlockTaskStopsTheBuildWhenItFails;
    /// <summary>Besteht sie, wird erst nach ihrem Ende gebaut.</summary>
    [Test]
    procedure RunningBlockTaskLetsTheBuildPassAfterItsEnd;
    /// <summary>Nacheinander: Die nächste Aufgabe startet erst nach der, die schon lief.</summary>
    [Test]
    procedure SequentialBatchWaitsForTheRunningTask;
    /// <summary>Startet ein Speichern die laufende Aufgabe neu, zählt das Ergebnis des Neustarts.</summary>
    [Test]
    procedure RestartedTaskDecidesWithItsLastRun;
    /// <summary>Startet der Neustart nicht, gilt die Aufgabe als nicht bestanden.</summary>
    [Test]
    procedure RestartThatDoesNotStartStopsTheBuild;
    /// <summary>„Alle abbrechen“ beendet auch das Warten auf die laufende Aufgabe.</summary>
    [Test]
    procedure CancelAllEndsTheWaitForTheRunningTask;
    /// <summary>„Alle Prüfungen“ wartet nicht auf eine Aufgabe, die schon läuft.</summary>
    [Test]
    procedure BatchWithoutBuildSkipsTheRunningTask;
    /// <summary>#4601: Endet eine abgebrochene Reihe erst, wenn der nächste Build schon geprüft wird, entscheidet sie nicht
    /// über diesen.</summary>
    [Test]
    procedure AbandonedBatchLeavesTheNextBuildAlone;
    /// <summary>Nach „alle abbrechen“ zählt der abgebrochene Lauf nicht für den nächsten Build: Die Aufgabe startet neu.</summary>
    [Test]
    procedure CancelledTaskStartsAgainForTheNextBuild;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.Tasks.Internals.Runs,
  Atlas.IDE.Build.Tasks.Internals.PreBuild;

const
  cProject = 'C:\p\A.dproj';
  cKey = 'c:\p\a.dproj';
  cKindNames: array[TAtlasTaskFlowNoteKind] of string = ('Started', 'Skipped', 'Ended', 'Blocked', 'Warned',
    'Passed');

function Task(const AName: string): TAtlasTaskDefinition;
begin
  Result := Default(TAtlasTaskDefinition);
  Result.Name := AName;
  Result.Command := 'tool.exe';
end;

function Tasks(const AFirst, ASecond, AThird: string): TAtlasTaskDefinitions;
begin
  Result := nil;
  SetLength(Result, 3);
  Result[0] := Task(AFirst);
  Result[1] := Task(ASecond);
  Result[2] := Task(AThird);
end;

function OneTask(const AName: string): TAtlasTaskDefinitions;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Task(AName);
end;

function Modes(AMode: TAtlasTaskBeforeBuild; ACount: Integer): TArray<TAtlasTaskBeforeBuild>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := AMode;
  end;
end;

function Ran(const AName: string; AExitCode: Integer): TAtlasTaskRun;
begin
  Result := Default(TAtlasTaskRun);
  Result.Name := AName;
  Result.Outcome := TAtlasTaskOutcome.Finished;
  Result.ExitCode := AExitCode;
end;

function Target: TAtlasTaskTarget;
begin
  Result := TAtlasTaskTarget.Create(cProject, cKey);
end;

function Compile: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProject;
  Result.Kind := TAtlasCompileKind.Build;
end;

/// <summary>Sammelt die Meldungen in AList; eigene Routine, damit die Referenz nur die Liste einfängt.</summary>
function Collect(AList: TList<TAtlasTaskFlowNote>): TAtlasTaskFlowNoted;
begin
  Result :=
    procedure(const ANote: TAtlasTaskFlowNote)
    begin
      AList.Add(ANote);
    end;
end;

/// <summary>Wie Collect, startet aber beim ersten Ende eine neue Reihe mit „Z“ im Ablauf von ATest.</summary>
function CollectAndStart(ATest: TAtlasTaskFlowTests): TAtlasTaskFlowNoted;
var
  mStarted: Boolean;
begin
  mStarted := False;
  Result :=
    procedure(const ANote: TAtlasTaskFlowNote)
    var
      mZ: TAtlasTaskDefinitions;
    begin
      ATest.FNotes.Add(ANote);
      if (ANote.Kind = TAtlasTaskFlowNoteKind.Ended) and not mStarted then
      begin
        mStarted := True;
        SetLength(mZ, 1);
        mZ[0] := Task('Z');
        ATest.FFlow.RunBatch(Target, mZ, Modes(TAtlasTaskBeforeBuild.Off, 1), False, False);
      end;
    end;
end;

{ TAtlasTaskFlowTests }

procedure TAtlasTaskFlowTests.Setup;
begin
  FFake := TAtlasTaskLauncherFake.Create;
  FLauncher := FFake;
  FNotes := TList<TAtlasTaskFlowNote>.Create;
  FFlow := TAtlasTaskFlow.Create(FLauncher, Collect(FNotes));
end;

procedure TAtlasTaskFlowTests.TearDown;
begin
  FreeAndNil(FFlow);
  FreeAndNil(FNotes);
  FFake := nil;
  FLauncher := nil;
end;

function TAtlasTaskFlowTests.NoteText: string;
var
  mNote: TAtlasTaskFlowNote;
begin
  Result := '';
  for mNote in FNotes do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + cKindNames[mNote.Kind] + ':' + mNote.Name;
  end;
end;

function TAtlasTaskFlowTests.NotesOf(AKind: TAtlasTaskFlowNoteKind): TArray<TAtlasTaskFlowNote>;
var
  mNote: TAtlasTaskFlowNote;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, FNotes.Count);
  mCount := 0;
  for mNote in FNotes do
  begin
    if mNote.Kind = AKind then
    begin
      Result[mCount] := mNote;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

procedure TAtlasTaskFlowTests.SingleRunLaunchesAndEnds;
var
  mEnded: TArray<TAtlasTaskFlowNote>;
begin
  Assert.IsTrue(FFlow.Run(Target, Task('Lint')));
  Assert.AreEqual('launch:1:Lint:' + cProject + ':show', FFake.CallText);
  Assert.IsTrue(FFlow.Busy);
  Assert.IsTrue(FFlow.IsRunning(cKey, 'lint'), 'Name ohne Groß-/Kleinschreibung');
  FFlow.Finished(1, Ran('Lint', 0));
  Assert.AreEqual('launch:1:Lint:' + cProject + ':show,release:1', FFake.CallText);
  Assert.AreEqual('Started:Lint,Ended:Lint', NoteText);
  mEnded := NotesOf(TAtlasTaskFlowNoteKind.Ended);
  Assert.AreEqual(1, mEnded[0].Id);
  Assert.AreEqual(cKey, mEnded[0].Key);
  Assert.IsFalse(FFlow.Busy);
  Assert.IsFalse(FFlow.IsRunning(cKey, 'Lint'));
end;

procedure TAtlasTaskFlowTests.SameTaskRunsOncePerProject;
begin
  Assert.IsTrue(FFlow.Run(Target, Task('Lint')));
  Assert.IsFalse(FFlow.Run(Target, Task('LINT')), 'läuft schon');
  Assert.IsTrue(FFlow.Run(TAtlasTaskTarget.Create('C:\p\B.dproj', 'c:\p\b.dproj'), Task('Lint')),
    'anderes Projekt');
  Assert.AreEqual(2, Integer(FFake.Calls.Count));
  FFlow.Finished(1, Ran('Lint', 0));
  Assert.IsTrue(FFlow.Run(Target, Task('Lint')), 'nach dem Ende wieder');
end;

procedure TAtlasTaskFlowTests.OnlySingleRunsAreRemembered;
begin
  Assert.AreEqual('', FFlow.LastName);
  FFlow.Run(Target, Task('Lint'));
  FFlow.RunBatch(TAtlasTaskTarget.Create('C:\p\B.dproj', 'c:\p\b.dproj'), Tasks('X', 'Y', 'W'),
    Modes(TAtlasTaskBeforeBuild.Off, 3), False, True);
  Assert.AreEqual('Lint', FFlow.LastName);
  Assert.AreEqual(cProject, FFlow.LastTarget.Project);
end;

procedure TAtlasTaskFlowTests.SequentialBatchStartsOneAfterAnother;
begin
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Off, 3), False, False);
  Assert.AreEqual('launch:2:A:' + cProject + ':show', FFake.CallText, 'Id 1 gehört der Reihe');
  FFlow.Finished(2, Ran('A', 1));
  Assert.AreEqual(3, Integer(FFake.Calls.Count));
  Assert.AreEqual('launch:3:B:' + cProject + ':show', FFake.Calls[2]);
  FFlow.Finished(3, Ran('B', 0));
  FFlow.Finished(4, Ran('C', 0));
  Assert.AreEqual('Started:A,Ended:A,Started:B,Ended:B,Started:C,Ended:C', NoteText);
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTaskFlowTests.ParallelBatchStartsAll;
begin
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Off, 3), False, True);
  Assert.AreEqual(3, Integer(FFake.Calls.Count));
  FFlow.Finished(3, Ran('B', 0));
  Assert.IsTrue(FFlow.IsRunning(cKey, 'A'));
  Assert.IsFalse(FFlow.IsRunning(cKey, 'B'));
  Assert.IsTrue(FFlow.IsRunning(cKey, 'C'));
  Assert.AreEqual(4, Integer(FFake.Calls.Count), 'nichts nachgestartet');
end;

procedure TAtlasTaskFlowTests.RefusedTaskIsSkippedWithReason;
var
  mSkipped: TArray<TAtlasTaskFlowNote>;
begin
  FFake.Refused.Add('B');
  FFlow.RunBatch(Target, Tasks('B', 'A', 'C'), Modes(TAtlasTaskBeforeBuild.Off, 3), False, False);
  Assert.AreEqual('launch:2:A:' + cProject + ':show', FFake.CallText);
  mSkipped := NotesOf(TAtlasTaskFlowNoteKind.Skipped);
  Assert.AreEqual(1, Integer(Length(mSkipped)));
  Assert.AreEqual('B fehlt', mSkipped[0].Text);
  Assert.IsTrue(mSkipped[0].Loud, 'eigene Reihe: auffallen');
  FNotes.Clear;
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, Tasks('B', 'D', 'E'), Modes(TAtlasTaskBeforeBuild.Block, 3), True, True);
  mSkipped := NotesOf(TAtlasTaskFlowNoteKind.Skipped);
  Assert.IsFalse(mSkipped[0].Loud, 'vor dem Build: leise');
end;

procedure TAtlasTaskFlowTests.PassedBlockAsksForRebuild;
var
  mPassed: TArray<TAtlasTaskFlowNote>;
begin
  Assert.AreEqual<TAtlasTaskPreBuildAction>(TAtlasTaskPreBuildAction.StartAndCancel,
    FFlow.PreBuild.Decide(Compile, True, False, 0));
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Block, 3), True, True);
  Assert.AreEqual('launch:2:A:' + cProject, FFake.Calls[0], 'vor dem Build ohne Ausgabe');
  FFlow.Finished(2, Ran('A', 0));
  FFlow.Finished(3, Ran('B', 0));
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))), 'C läuft noch');
  FFlow.Finished(4, Ran('C', 0));
  mPassed := NotesOf(TAtlasTaskFlowNoteKind.Passed);
  Assert.AreEqual(1, Integer(Length(mPassed)));
  Assert.AreEqual(cProject, mPassed[0].Compile.FileName);
  Assert.IsFalse(FFlow.PreBuild.Running);
end;

procedure TAtlasTaskFlowTests.FailedBlockStopsTheBuild;
var
  mBlocked: TArray<TAtlasTaskFlowNote>;
begin
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Block, 3), True, False);
  FFlow.Finished(2, Ran('A', 0));
  FFlow.Finished(3, Ran('B', 2));
  FFlow.Finished(4, Ran('C', 0));
  mBlocked := NotesOf(TAtlasTaskFlowNoteKind.Blocked);
  Assert.AreEqual(1, Integer(Length(mBlocked)));
  Assert.AreEqual('B', mBlocked[0].Run.Name);
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))));
  Assert.IsFalse(FFlow.PreBuild.Running);
end;

procedure TAtlasTaskFlowTests.WarnOnlyReportsAndNeverRebuilds;
var
  mWarned: TArray<TAtlasTaskFlowNote>;
begin
  Assert.AreEqual<TAtlasTaskPreBuildAction>(TAtlasTaskPreBuildAction.StartWarn,
    FFlow.PreBuild.Decide(Compile, False, True, 0));
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Warn, 3), True, True);
  FFlow.Finished(2, Ran('A', 1));
  FFlow.Finished(3, Ran('B', 0));
  FFlow.Finished(4, Ran('C', 0));
  mWarned := NotesOf(TAtlasTaskFlowNoteKind.Warned);
  Assert.AreEqual(1, Integer(Length(mWarned)));
  Assert.AreEqual('A', mWarned[0].Run.Name);
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Blocked))));
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))));
  Assert.IsFalse(FFlow.PreBuild.Running);
end;

procedure TAtlasTaskFlowTests.CancelAllDropsWaitingAndRebuild;
begin
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Block, 3), True, False);
  FFlow.Run(Target, Task('Lint'));
  Assert.AreEqual(2, FFlow.CancelAll);
  Assert.IsTrue(FFake.Calls.IndexOf('cancel:2') >= 0);
  Assert.IsTrue(FFake.Calls.IndexOf('cancel:3') >= 0);
  Assert.IsFalse(FFlow.PreBuild.Running, 'aufgegeben');
  FFlow.Finished(2, Ran('A', 0));
  FFlow.Finished(3, Ran('Lint', 0));
  Assert.AreEqual(-1, FFake.Calls.IndexOf('launch:4:B:' + cProject), 'B startet nicht mehr');
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))), 'kein Neubau');
  Assert.IsFalse(FFlow.Busy);
  Assert.AreEqual(0, FFlow.CancelAll, 'nichts mehr zu tun');
end;

procedure TAtlasTaskFlowTests.UnknownOrRepeatedEndIsIgnored;
begin
  FFlow.Finished(99, Ran('X', 0));
  Assert.AreEqual(0, Integer(FNotes.Count));
  Assert.AreEqual(0, Integer(FFake.Calls.Count));
  FFlow.Run(Target, Task('Lint'));
  FFlow.Finished(1, Ran('Lint', 0));
  FFlow.Finished(1, Ran('Lint', 0));
  Assert.AreEqual('Started:Lint,Ended:Lint', NoteText);
  Assert.AreEqual(2, Integer(FFake.Calls.Count), 'einmal freigegeben');
end;

procedure TAtlasTaskFlowTests.BatchStartedFromEndKeepsBothApart;
begin
  FreeAndNil(FFlow);
  FFlow := TAtlasTaskFlow.Create(FLauncher, CollectAndStart(Self));
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Off, 3), False, False);
  FFlow.Finished(2, Ran('A', 0));
  Assert.AreEqual('launch:2:A:' + cProject + ':show,release:2,launch:4:Z:' + cProject + ':show,launch:5:B:' +
    cProject + ':show', FFake.CallText, 'neue Reihe im Rückruf, dann weiter mit B');
  FFlow.Finished(4, Ran('Z', 0));
  Assert.IsTrue(FFlow.IsRunning(cKey, 'B'));
  Assert.AreEqual(-1, FFake.Calls.IndexOf('launch:6:C:' + cProject + ':show'), 'Ende von Z startet nicht C');
  FFlow.Finished(5, Ran('B', 0));
  Assert.IsTrue(FFake.Calls.IndexOf('launch:6:C:' + cProject + ':show') >= 0);
end;

procedure TAtlasTaskFlowTests.ThrowingLaunchEndsRunAsNotStarted;
var
  mEnded: TArray<TAtlasTaskFlowNote>;
begin
  FFake.Throwing.Add('Lint');
  Assert.IsTrue(FFlow.Run(Target, Task('Lint')), 'nicht „läuft schon“');
  Assert.AreEqual('launch:1:Lint:' + cProject + ':show,release:1', FFake.CallText);
  Assert.AreEqual('Ended:Lint', NoteText, 'ohne Started');
  mEnded := NotesOf(TAtlasTaskFlowNoteKind.Ended);
  Assert.AreEqual(1, mEnded[0].Id);
  Assert.AreEqual(cKey, mEnded[0].Key);
  Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.StartFailed, mEnded[0].Run.Outcome);
  Assert.AreEqual('Lint startet nicht', mEnded[0].Run.Error);
  Assert.AreEqual('tool.exe', mEnded[0].Run.CommandLine);
  Assert.IsFalse(FFlow.Busy);
  Assert.IsFalse(FFlow.IsRunning(cKey, 'Lint'));
  Assert.AreEqual('Lint', FFlow.LastName, 'wiederholen bleibt möglich');
  FFake.Throwing.Clear;
  Assert.IsTrue(FFlow.Run(Target, Task('Lint')), 'startet wieder');
  Assert.IsTrue(FFlow.IsRunning(cKey, 'Lint'));
end;

procedure TAtlasTaskFlowTests.ThrowingLaunchInBatchBlocksTheBuild;
var
  mBlocked: TArray<TAtlasTaskFlowNote>;
begin
  FFake.Throwing.Add('B');
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Block, 3), True, False);
  FFlow.Finished(2, Ran('A', 0));
  Assert.AreEqual('launch:2:A:' + cProject + ',release:2,launch:3:B:' + cProject + ',release:3,launch:4:C:' +
    cProject, FFake.CallText, 'nach B geht die Reihe weiter');
  Assert.IsTrue(FFlow.PreBuild.Running, 'C läuft noch');
  FFlow.Finished(4, Ran('C', 0));
  mBlocked := NotesOf(TAtlasTaskFlowNoteKind.Blocked);
  Assert.AreEqual(1, Integer(Length(mBlocked)));
  Assert.AreEqual('B', mBlocked[0].Run.Name);
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))));
  Assert.IsFalse(FFlow.PreBuild.Running);
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTaskFlowTests.TriggeredRunStartsAndNamesTheTrigger;
var
  mEnded: TArray<TAtlasTaskFlowNote>;
begin
  Assert.AreEqual<TAtlasTaskTriggered>(TAtlasTaskTriggered.Started,
    FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas'));
  Assert.AreEqual('launch:1:Lint:' + cProject + ':show', FFake.CallText);
  FFlow.Finished(1, Ran('Lint', 1));
  mEnded := NotesOf(TAtlasTaskFlowNoteKind.Ended);
  Assert.AreEqual('nach Speichern von A.pas', mEnded[0].Run.Trigger);
  Assert.AreEqual(1, mEnded[0].Run.ExitCode);
end;

procedure TAtlasTaskFlowTests.TriggeredRunIsNotTheLastTask;
begin
  FFlow.Run(Target, Task('Manual'));
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  Assert.AreEqual('Manual', FFlow.LastName, 'wiederholen meint die eigene Wahl');
  FFlow.Finished(2, Ran('Lint', 0));
  Assert.AreEqual('Manual', FFlow.LastName);
end;

procedure TAtlasTaskFlowTests.TriggeredRunCancelsRunningAndRestartsOnce;
var
  mEnded: TArray<TAtlasTaskFlowNote>;
begin
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  Assert.AreEqual<TAtlasTaskTriggered>(TAtlasTaskTriggered.Restarting,
    FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von B.pas'));
  Assert.AreEqual('launch:1:Lint:' + cProject + ':show,cancel:1', FFake.CallText, 'abgebrochen, noch nicht neu');
  Assert.IsTrue(FFlow.IsRunning(cKey, 'Lint'), 'der alte Lauf endet erst noch');
  FFlow.Finished(1, Ran('Lint', -1));
  Assert.AreEqual('launch:1:Lint:' + cProject + ':show,cancel:1,release:1,launch:2:Lint:' + cProject + ':show',
    FFake.CallText, 'genau ein Neustart');
  FFlow.Finished(2, Ran('Lint', 0));
  mEnded := NotesOf(TAtlasTaskFlowNoteKind.Ended);
  Assert.AreEqual(2, Integer(Length(mEnded)));
  Assert.AreEqual('nach Speichern von A.pas', mEnded[0].Run.Trigger);
  Assert.AreEqual('nach Speichern von B.pas', mEnded[1].Run.Trigger);
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTaskFlowTests.RepeatedTriggersWhileRestartingKeepTheLastOne;
var
  mEnded: TArray<TAtlasTaskFlowNote>;
begin
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von B.pas');
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von C.pas');
  Assert.AreEqual('launch:1:Lint:' + cProject + ':show,cancel:1', FFake.CallText, 'nur einmal abgebrochen');
  FFlow.Finished(1, Ran('Lint', -1));
  FFlow.Finished(2, Ran('Lint', 0));
  mEnded := NotesOf(TAtlasTaskFlowNoteKind.Ended);
  Assert.AreEqual(2, Integer(Length(mEnded)), 'ein Neustart, kein Stapel');
  Assert.AreEqual('nach Speichern von C.pas', mEnded[1].Run.Trigger);
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTaskFlowTests.TriggeredRunLeavesBatchRunsAlone;
begin
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Off, 3), False, False);
  Assert.AreEqual<TAtlasTaskTriggered>(TAtlasTaskTriggered.Kept,
    FFlow.RunTriggered(Target, Task('A'), 'nach Speichern von X.pas'));
  Assert.AreEqual('launch:2:A:' + cProject + ':show', FFake.CallText, 'weder abgebrochen noch neu gestartet');
  FFlow.Finished(2, Ran('A', 0));
  Assert.AreEqual('launch:3:B:' + cProject + ':show', FFake.Calls[2], 'die Reihe geht weiter');
end;

procedure TAtlasTaskFlowTests.TriggeredRunsOfOtherProjectsDoNotInterfere;
var
  mOther: TAtlasTaskTarget;
begin
  mOther := TAtlasTaskTarget.Create('C:\p\B.dproj', 'c:\p.dproj');
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  Assert.AreEqual<TAtlasTaskTriggered>(TAtlasTaskTriggered.Started,
    FFlow.RunTriggered(mOther, Task('Lint'), 'nach Speichern von B.pas'));
  Assert.AreEqual(2, Integer(FFake.Calls.Count));
  Assert.AreEqual('launch:2:Lint:C:\p\B.dproj:show', FFake.Calls[1]);
end;

procedure TAtlasTaskFlowTests.CancelAllDropsThePendingRestart;
begin
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von B.pas');
  Assert.AreEqual(1, FFlow.CancelAll);
  FFlow.Finished(1, Ran('Lint', -1));
  Assert.AreEqual('launch:1:Lint:' + cProject + ':show,cancel:1,cancel:1,release:1', FFake.CallText,
    'kein Neustart nach „alle abbrechen“');
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTaskFlowTests.ThrowingTriggeredLaunchNamesTheTrigger;
var
  mEnded: TArray<TAtlasTaskFlowNote>;
begin
  FFake.Throwing.Add('Lint');
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  mEnded := NotesOf(TAtlasTaskFlowNoteKind.Ended);
  Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.StartFailed, mEnded[0].Run.Outcome);
  Assert.AreEqual('nach Speichern von A.pas', mEnded[0].Run.Trigger);
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTaskFlowTests.ManualRunAfterTriggerHasNoTrigger;
var
  mEnded: TArray<TAtlasTaskFlowNote>;
begin
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  FFlow.Finished(1, Ran('Lint', 0));
  FFlow.Run(Target, Task('Lint'));
  FFlow.Finished(2, Ran('Lint', 0));
  mEnded := NotesOf(TAtlasTaskFlowNoteKind.Ended);
  Assert.AreEqual('', mEnded[1].Run.Trigger);
end;

procedure TAtlasTaskFlowTests.RunningBlockTaskStopsTheBuildWhenItFails;
var
  mBlocked: TArray<TAtlasTaskFlowNote>;
begin
  FFlow.Run(Target, Task('Lint'));
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, OneTask('Lint'), Modes(TAtlasTaskBeforeBuild.Block, 1), True, True);
  Assert.AreEqual(1, Integer(FFake.Calls.Count), 'kein zweiter Lauf');
  Assert.IsTrue(FFlow.PreBuild.Running, 'wartet auf den laufenden');
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))), 'noch nicht bauen');
  FFlow.Finished(1, Ran('Lint', 2));
  mBlocked := NotesOf(TAtlasTaskFlowNoteKind.Blocked);
  Assert.AreEqual(1, Integer(Length(mBlocked)));
  Assert.AreEqual('Lint', mBlocked[0].Run.Name);
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))));
  Assert.IsFalse(FFlow.PreBuild.Running);
end;

procedure TAtlasTaskFlowTests.RunningBlockTaskLetsTheBuildPassAfterItsEnd;
begin
  FFlow.Run(Target, Task('B'));
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Block, 3), True, True);
  FFlow.Finished(3, Ran('A', 0));
  FFlow.Finished(4, Ran('C', 0));
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))), 'B läuft noch');
  FFlow.Finished(1, Ran('B', 0));
  Assert.AreEqual(1, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))));
  Assert.IsFalse(FFlow.PreBuild.Running);
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTaskFlowTests.SequentialBatchWaitsForTheRunningTask;
begin
  FFlow.Run(Target, Task('A'));
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Block, 3), True, False);
  Assert.IsFalse(FFlow.IsRunning(cKey, 'B'), 'B wartet auf A');
  FFlow.Finished(1, Ran('A', 0));
  Assert.IsTrue(FFlow.IsRunning(cKey, 'B'));
  Assert.IsFalse(FFlow.IsRunning(cKey, 'C'));
end;

procedure TAtlasTaskFlowTests.RestartedTaskDecidesWithItsLastRun;
var
  mCancelled: TAtlasTaskRun;
begin
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, OneTask('Lint'), Modes(TAtlasTaskBeforeBuild.Block, 1), True, True);
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von B.pas');
  mCancelled := Ran('Lint', -1);
  mCancelled.Outcome := TAtlasTaskOutcome.Cancelled;
  FFlow.Finished(1, mCancelled);
  Assert.IsTrue(FFlow.IsRunning(cKey, 'Lint'), 'neu gestartet');
  Assert.IsTrue(FFlow.PreBuild.Running, 'der abgebrochene Lauf entscheidet nicht');
  FFlow.Finished(3, Ran('Lint', 0));
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Blocked))));
  Assert.AreEqual(1, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))));
end;

procedure TAtlasTaskFlowTests.RestartThatDoesNotStartStopsTheBuild;
var
  mBlocked: TArray<TAtlasTaskFlowNote>;
begin
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von A.pas');
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, OneTask('Lint'), Modes(TAtlasTaskBeforeBuild.Block, 1), True, True);
  FFlow.RunTriggered(Target, Task('Lint'), 'nach Speichern von B.pas');
  FFake.Throwing.Add('Lint');
  FFlow.Finished(1, Ran('Lint', 0));
  mBlocked := NotesOf(TAtlasTaskFlowNoteKind.Blocked);
  Assert.AreEqual(1, Integer(Length(mBlocked)));
  Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.StartFailed, mBlocked[0].Run.Outcome);
  Assert.IsFalse(FFlow.PreBuild.Running);
end;

procedure TAtlasTaskFlowTests.CancelAllEndsTheWaitForTheRunningTask;
begin
  FFlow.Run(Target, Task('Lint'));
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, OneTask('Lint'), Modes(TAtlasTaskBeforeBuild.Block, 1), True, True);
  Assert.IsTrue(FFlow.PreBuild.Running);
  Assert.AreEqual(1, FFlow.CancelAll);
  FFlow.Finished(1, Ran('Lint', 0));
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))), 'kein Neubau');
  Assert.IsFalse(FFlow.PreBuild.Running);
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTaskFlowTests.BatchWithoutBuildSkipsTheRunningTask;
begin
  FFlow.Run(Target, Task('A'));
  FFlow.RunBatch(Target, Tasks('A', 'B', 'C'), Modes(TAtlasTaskBeforeBuild.Off, 3), False, False);
  Assert.IsTrue(FFlow.IsRunning(cKey, 'B'), 'gleich weiter mit B');
end;

procedure TAtlasTaskFlowTests.AbandonedBatchLeavesTheNextBuildAlone;
begin
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, OneTask('A'), Modes(TAtlasTaskBeforeBuild.Block, 1), True, False);
  FFlow.CancelAll;
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, OneTask('B'), Modes(TAtlasTaskBeforeBuild.Block, 1), True, False);
  FFlow.Finished(2, Ran('A', 0));
  Assert.IsTrue(FFlow.PreBuild.Running, 'B prüft noch');
  Assert.AreEqual(0, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))), 'kein Neubau durch die alte Reihe');
  FFlow.Finished(4, Ran('B', 0));
  Assert.AreEqual(1, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))));
  Assert.IsFalse(FFlow.PreBuild.Running);
end;

procedure TAtlasTaskFlowTests.CancelledTaskStartsAgainForTheNextBuild;
begin
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, OneTask('A'), Modes(TAtlasTaskBeforeBuild.Block, 1), True, False);
  FFlow.CancelAll;
  FFlow.PreBuild.Decide(Compile, True, False, 0);
  FFlow.RunBatch(Target, OneTask('A'), Modes(TAtlasTaskBeforeBuild.Block, 1), True, False);
  FFlow.Finished(2, Ran('A', -1));
  Assert.AreEqual(1, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Blocked))), 'nur die alte Reihe meldet');
  Assert.IsTrue(FFlow.PreBuild.Running, 'der neue Build wartet auf den neuen Lauf');
  FFlow.Finished(4, Ran('A', 0));
  Assert.AreEqual(1, Integer(Length(NotesOf(TAtlasTaskFlowNoteKind.Passed))));
  Assert.IsFalse(FFlow.PreBuild.Running);
end;

end.
