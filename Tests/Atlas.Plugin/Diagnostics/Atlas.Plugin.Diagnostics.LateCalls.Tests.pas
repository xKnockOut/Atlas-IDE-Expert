unit Atlas.Plugin.Diagnostics.LateCalls.Tests;

// Späte Aufrufe eines abgemeldeten Moduls (#3926): gezählt je Weg und Methode, nur im beobachteten Package, mit den
// Stellen in TAtlasGuard, TAtlasMainThread und den Antworten an Module.

interface

uses
  System.SysUtils,
  System.Classes,
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.Contract.LateCalls;

type
  [TestFixture]
  TAtlasLateCallsTests = class
  private
    /// <summary>Package dieses Testprogramms.</summary>
    FModule: NativeUInt;
    FRuns: Integer;
    /// <summary>Eintrag, der FRuns erhöht.</summary>
    function Entry: TThreadProcedure;
    /// <summary>Ein anderer Eintrag; er wird nur gemeldet und darf nie laufen.</summary>
    function OtherEntry: TThreadProcedure;
    /// <summary>Wie Entry, für TAtlasGuard.Run.</summary>
    function GuardEntry: TProc;
    /// <summary>Der einzige späte Aufruf; der Test scheitert, wenn es keinen oder mehrere gibt.</summary>
    function Single: TAtlasLateCall;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NothingWatchedCountsNothing;
    [Test]
    procedure CallIntoWatchedModuleCounts;
    [Test]
    procedure SameRoutineIsOneLineWithItsCount;
    [Test]
    procedure RoutinesAndWaysAreSeparate;
    [Test]
    procedure OtherModuleDoesNotCount;
    [Test]
    procedure UnwatchReturnsTheCallsAndEnds;
    [Test]
    procedure WatchingAgainStartsAtZero;
    [Test]
    procedure ZeroHandleWatchesNothing;
    [Test]
    procedure EventIsTimerOnlyInsideTimerMessage;
    [Test]
    procedure GuardRunCounts;
    [Test]
    procedure QueueInMainThreadCounts;
    [Test]
    procedure QueuedEntryCountsWhenItRuns;
    /// <summary>Nach CloseModule nimmt die Schlange nichts mehr an: Das ist der gute Fall und zählt nicht.</summary>
    [Test]
    procedure RejectedEntryDoesNotCount;
    [Test]
    procedure WorkerThreadCountsToo;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Internals.CodeOwner,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.LateCalls,
  Atlas.Plugin.Diagnostics.MainThread;

const
  /// <summary>Erfundenes Package ohne Code.</summary>
  cOther = $5A5B0000;

{ TAtlasLateCallsTests }

procedure TAtlasLateCallsTests.Setup;
var
  mEntry: TThreadProcedure;
begin
  FRuns := 0;
  mEntry := Entry();
  FModule := TAtlasCodeOwner.ModuleOf(mEntry);
end;

procedure TAtlasLateCallsTests.TearDown;
begin
  TAtlasLateCalls.InTimer := nil;
  TAtlasLateCalls.Unwatch(FModule);
  TAtlasLateCalls.Unwatch(cOther);
end;

function TAtlasLateCallsTests.Entry: TThreadProcedure;
begin
  Result :=
    procedure
    begin
      Inc(FRuns);
    end;
end;

function TAtlasLateCallsTests.OtherEntry: TThreadProcedure;
begin
  Result :=
    procedure
    begin
      Assert.Fail('nur gemeldet, nicht zum Ausführen');
    end;
end;

function TAtlasLateCallsTests.GuardEntry: TProc;
var
  mEntry: TThreadProcedure;
begin
  mEntry := Entry();
  Result :=
    procedure
    begin
      mEntry();
    end;
end;

function TAtlasLateCallsTests.Single: TAtlasLateCall;
var
  mCalls: TArray<TAtlasLateCall>;
begin
  mCalls := TAtlasLateCalls.Calls(FModule);
  Assert.AreEqual(1, Integer(Length(mCalls)), 'genau ein später Aufruf');
  Result := mCalls[0];
end;

procedure TAtlasLateCallsTests.NothingWatchedCountsNothing;
var
  mEntry: TThreadProcedure;
begin
  mEntry := Entry();
  Assert.IsFalse(TAtlasLateCalls.Watching);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  Assert.AreEqual(0, Integer(Length(TAtlasLateCalls.Calls(FModule))));
end;

procedure TAtlasLateCallsTests.CallIntoWatchedModuleCounts;
var
  mEntry: TThreadProcedure;
  mCall: TAtlasLateCall;
begin
  mEntry := Entry();
  TAtlasLateCalls.Watch(FModule);
  Assert.IsTrue(TAtlasLateCalls.Watching);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Answer, mEntry);
  mCall := Single;
  Assert.AreEqual(Ord(TAtlasLateCallKind.Answer), Ord(mCall.Kind));
  Assert.AreEqual(1, mCall.Count);
  Assert.AreEqual(TAtlasCodeOwner.EntryName(mEntry), mCall.Routine);
end;

procedure TAtlasLateCallsTests.SameRoutineIsOneLineWithItsCount;
var
  mEntry: TThreadProcedure;
begin
  mEntry := Entry();
  TAtlasLateCalls.Watch(FModule);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  Assert.AreEqual(3, Single.Count);
end;

procedure TAtlasLateCallsTests.RoutinesAndWaysAreSeparate;
var
  mEntry, mOther: TThreadProcedure;
  mNames: TStringList;
begin
  mEntry := Entry();
  mOther := OtherEntry();
  TAtlasLateCalls.Watch(FModule);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Answer, mEntry);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mOther);
  // Eine Zeile je Weg, dazu eine je Methode; FPC gibt beiden anonymen Methoden denselben Klassennamen.
  mNames := TStringList.Create;
  try
    mNames.Sorted := True;
    mNames.Duplicates := TDuplicates.dupIgnore;
    mNames.Add(TAtlasCodeOwner.EntryName(mEntry));
    mNames.Add(TAtlasCodeOwner.EntryName(mOther));
    Assert.AreEqual(1 + mNames.Count, Integer(Length(TAtlasLateCalls.Calls(FModule))));
  finally
    mNames.Free;
  end;
end;

procedure TAtlasLateCallsTests.OtherModuleDoesNotCount;
var
  mEntry: TThreadProcedure;
begin
  mEntry := Entry();
  TAtlasLateCalls.Watch(cOther);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  Assert.AreEqual(0, Integer(Length(TAtlasLateCalls.Calls(FModule))));
  Assert.AreEqual(0, Integer(Length(TAtlasLateCalls.Calls(cOther))));
end;

procedure TAtlasLateCallsTests.UnwatchReturnsTheCallsAndEnds;
var
  mEntry: TThreadProcedure;
begin
  mEntry := Entry();
  TAtlasLateCalls.Watch(FModule);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  Assert.AreEqual(1, Integer(Length(TAtlasLateCalls.Unwatch(FModule))));
  Assert.IsFalse(TAtlasLateCalls.Watching);
  Assert.AreEqual(0, Integer(Length(TAtlasLateCalls.Calls(FModule))), 'vergessen');
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  Assert.AreEqual(0, Integer(Length(TAtlasLateCalls.Unwatch(FModule))), 'nicht mehr beobachtet');
end;

procedure TAtlasLateCallsTests.WatchingAgainStartsAtZero;
var
  mEntry: TThreadProcedure;
begin
  mEntry := Entry();
  TAtlasLateCalls.Watch(FModule);
  TAtlasLateCalls.Note(TAtlasLateCallKind.Queued, mEntry);
  TAtlasLateCalls.Watch(FModule);
  Assert.AreEqual(0, Integer(Length(TAtlasLateCalls.Calls(FModule))));
  TAtlasLateCalls.Unwatch(FModule);
  Assert.IsFalse(TAtlasLateCalls.Watching, 'zweimal Watch ist eine Beobachtung');
end;

procedure TAtlasLateCallsTests.ZeroHandleWatchesNothing;
begin
  TAtlasLateCalls.Watch(0);
  Assert.IsFalse(TAtlasLateCalls.Watching);
end;

procedure TAtlasLateCallsTests.EventIsTimerOnlyInsideTimerMessage;
var
  mEntry: TThreadProcedure;
  mInTimer: Boolean;
begin
  mEntry := Entry();
  TAtlasLateCalls.Watch(FModule);
  TAtlasLateCalls.NoteEvent(mEntry);
  Assert.AreEqual(Ord(TAtlasLateCallKind.Notifier), Ord(Single.Kind), 'ohne Abfrage');
  mInTimer := True;
  TAtlasLateCalls.InTimer :=
    function: Boolean
    begin
      Result := mInTimer;
    end;
  TAtlasLateCalls.Watch(FModule);
  TAtlasLateCalls.NoteEvent(mEntry);
  Assert.AreEqual(Ord(TAtlasLateCallKind.Timer), Ord(Single.Kind), 'im Zeitgeber');
  mInTimer := False;
  TAtlasLateCalls.Watch(FModule);
  TAtlasLateCalls.NoteEvent(mEntry);
  Assert.AreEqual(Ord(TAtlasLateCallKind.Notifier), Ord(Single.Kind), 'außerhalb');
end;

procedure TAtlasLateCallsTests.GuardRunCounts;
begin
  TAtlasLateCalls.Watch(FModule);
  TAtlasGuard.Run(TAtlasFeature.Minimap, GuardEntry());
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual(Ord(TAtlasLateCallKind.Notifier), Ord(Single.Kind));
end;

procedure TAtlasLateCallsTests.QueueInMainThreadCounts;
begin
  TAtlasLateCalls.Watch(FModule);
  TAtlasMainThread.Queue(TAtlasFeature.Minimap, Entry());
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual(Ord(TAtlasLateCallKind.Queued), Ord(Single.Kind));
end;

procedure TAtlasLateCallsTests.QueuedEntryCountsWhenItRuns;
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.Minimap, Entry());
  TAtlasLateCalls.Watch(FModule);
  Assert.AreEqual(0, Integer(Length(TAtlasLateCalls.Calls(FModule))), 'wartet nur');
  CheckSynchronize;
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual(1, Single.Count);
end;

procedure TAtlasLateCallsTests.RejectedEntryDoesNotCount;
begin
  TAtlasMainThread.CloseModule(FModule);
  try
    TAtlasLateCalls.Watch(FModule);
    TAtlasMainThread.ForceQueue(TAtlasFeature.Minimap, Entry());
    CheckSynchronize;
  finally
    TAtlasMainThread.OpenModule(FModule);
  end;
  Assert.AreEqual(0, FRuns);
  Assert.AreEqual(0, Integer(Length(TAtlasLateCalls.Calls(FModule))));
end;

procedure TAtlasLateCallsTests.WorkerThreadCountsToo;
var
  mThread: TThread;
  mEntry: TProc;
begin
  mEntry := GuardEntry();
  TAtlasLateCalls.Watch(FModule);
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Minimap, mEntry);
    end);
  mThread.FreeOnTerminate := False;
  try
    mThread.Start;
    mThread.WaitFor;
  finally
    mThread.Free;
  end;
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual(1, Single.Count);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLateCallsTests);

end.
