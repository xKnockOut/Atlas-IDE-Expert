unit Atlas.Plugin.Diagnostics.ModuleTime.Tests;

// Messpunkte der Hauptthread-Zeit je Modul (#3925): eigene Zeit bei
// verschachtelten Einträgen, Arbeit der IDE und modale Dialoge für niemanden,
// keine Zuordnung nach dem Abmelden, Ausschalten, Modul und Methode aus der
// Methodenreferenz, die Messpunkte in TAtlasGuard und TAtlasMainThread, das
// Aufräumen der gemeinsamen Uhr und die Kosten eines Eintrags. Die Uhr ist gefälscht, außer beim Benchmark.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.ModuleLoad,
  Atlas.Plugin.Diagnostics.ModuleTime;

type
  [TestFixture]
  TAtlasModuleClockTests = class
  private
    FNowUs: Int64;
    /// <summary>Wie oft die Uhr gelesen wurde.</summary>
    FReads: Integer;
    FClock: TAtlasModuleClock;
    FSpots: TObjectList<TAtlasModuleSpot>;
    /// <summary>Methode AEntry des Moduls mit dem Handle AHandle.</summary>
    function Spot(AHandle: NativeUInt; const AEntry: string): TAtlasModuleSpot;
    /// <summary>Eintrag AEntry von AHandle, in dem AInside läuft, davor und danach je AUs.</summary>
    procedure Enter(AHandle: NativeUInt; const AEntry: string; AUs: Int64; const AInside: TProc);
    /// <summary>Zeile zum Modul AHandle; leere Zeile ohne.</summary>
    function Row(AHandle: NativeUInt): TAtlasModuleLoadRow;
    /// <summary>Anzahl der Module mit Werten.</summary>
    function RowCount: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EntryCountsForItsModule;
    /// <summary>Die Uhr ist der teuerste Teil eines Eintrags: einmal am Anfang, einmal am Ende.</summary>
    [Test]
    procedure EntryReadsTheClockTwice;
    [Test]
    procedure NestedEntryOfOtherModuleIsTakenOff;
    [Test]
    procedure NestedEntryOfSameModuleIsNoNewEntry;
    [Test]
    procedure ModuleCalledBackThroughAnotherCountsOnce;
    [Test]
    procedure IdeWorkCountsForNobody;
    [Test]
    procedure EntryInsideIdeWorkCounts;
    [Test]
    procedure ModalDialogIsTakenOff;
    [Test]
    procedure EntryInsideModalDialogCounts;
    [Test]
    procedure ModalEndWithoutBeginDoesNothing;
    [Test]
    procedure ClosedModuleIsDropped;
    [Test]
    procedure ModuleClosedInsideItsEntryIsDropped;
    [Test]
    procedure ReopenedModuleCountsAgain;
    [Test]
    procedure UnloadedModuleIsForgottenButOpen;
    [Test]
    procedure ZeroHandleClosesNothing;
    [Test]
    procedure SwitchingOffDropsValuesAndBrackets;
    /// <summary>Aus und wieder an, während ein Eintrag läuft: Er zählt nicht und verfälscht den nächsten nicht.
    /// </summary>
    [Test]
    procedure SwitchingInsideAnEntryDropsIt;
    /// <summary>Reset beginnt neu, ohne die Messung auszuschalten.</summary>
    [Test]
    procedure ResetStartsAgain;
    [Test]
    procedure ReferenceNamesModuleAndRoutine;
    /// <summary>Wird das Package im laufenden Eintrag entladen, behält der Eintrag seinen Besitzer bis zum Stop.
    /// </summary>
    [Test]
    procedure RunningEntryKeepsItsOwnerWhenUnloaded;
  end;

  [TestFixture]
  TAtlasModuleTimeTests = class
  private
    FWasEnabled: Boolean;
    /// <summary>Aufrufe aller Module zusammen seit dem Einschalten.</summary>
    function Calls: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure GuardRunIsAnEntry;
    /// <summary>Am Zähler erkennt der Diagnosemodus neue Daten.</summary>
    [Test]
    procedure VersionRisesWithEveryChange;
    [Test]
    procedure FailingEntryIsClosed;
    [Test]
    procedure QueueInMainThreadIsAnEntry;
    [Test]
    procedure QueuedEntryIsAnEntry;
    [Test]
    procedure OtherThreadsAreNotMeasured;
    [Test]
    procedure SwitchedOffMeasuresNothing;
    /// <summary>Der Stand sagt, ob offene Kontextmenüs mitzählen (ohne den Hook des Diagnosemodus).</summary>
    [Test]
    procedure SnapshotTellsWhetherMenusCount;
    /// <summary>Kosten der Messung ohne die zwei Uhrabfragen; mit ihnen bleibt ein Eintrag unter Windows unter 1 µs.
    /// </summary>
    [Test]
    [Category('Benchmark')]
    procedure EntryAddsLessThanHalfAMicrosecondToTheClock;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  Atlas.Plugin.Diagnostics.Internals.CodeOwner,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Tests.Benchmark;

const
  cMs = 1000;
  /// <summary>Zwei Module mit erfundenen Handles.</summary>
  cEditor = 16;
  cSearch = 32;

/// <summary>Anonyme Methode, die den Zähler ACount^ erhöht.</summary>
function Counting(ACount: PInteger): TProc;
begin
  Result :=
    procedure
    begin
      Inc(ACount^);
    end;
end;

/// <summary>Wie Counting als Prozedur für den Hauptthread.</summary>
function CountingThreadProc(ACount: PInteger): TThreadProcedure;
begin
  Result :=
    procedure
    begin
      Inc(ACount^);
    end;
end;

{ TAtlasModuleClockTests }

procedure TAtlasModuleClockTests.Setup;
begin
  FNowUs := cMs;
  FReads := 0;
  FSpots := TObjectList<TAtlasModuleSpot>.Create;
  FClock := TAtlasModuleClock.Create(
    function: Int64
    begin
      Inc(FReads);
      Result := FNowUs;
    end,
    function(AHandle: NativeUInt): string
    begin
      Result := 'M' + UIntToStr(AHandle);
    end);
end;

procedure TAtlasModuleClockTests.TearDown;
begin
  FreeAndNil(FClock);
  FreeAndNil(FSpots);
end;

function TAtlasModuleClockTests.Spot(AHandle: NativeUInt; const AEntry: string): TAtlasModuleSpot;
begin
  Result := TAtlasModuleSpot.Create(AHandle, 'M' + UIntToStr(AHandle), AEntry);
  FSpots.Add(Result);
end;

procedure TAtlasModuleClockTests.Enter(AHandle: NativeUInt; const AEntry: string; AUs: Int64; const AInside: TProc);
var
  mTick: TAtlasModuleTick;
begin
  FClock.StartSpot(Spot(AHandle, AEntry), mTick);
  Inc(FNowUs, AUs);
  if Assigned(AInside) then
  begin
    AInside();
  end;
  Inc(FNowUs, AUs);
  FClock.Stop(mTick);
end;

function TAtlasModuleClockTests.Row(AHandle: NativeUInt): TAtlasModuleLoadRow;
var
  mRow: TAtlasModuleLoadRow;
begin
  Result := Default(TAtlasModuleLoadRow);
  for mRow in FClock.Snapshot.Rows do
  begin
    if mRow.Module = 'M' + UIntToStr(AHandle) then
    begin
      Result := mRow;
    end;
  end;
end;

function TAtlasModuleClockTests.RowCount: Integer;
begin
  Result := Length(FClock.Snapshot.Rows);
end;

procedure TAtlasModuleClockTests.EntryCountsForItsModule;
begin
  Enter(cEditor, 'Tick', 2 * cMs, nil);
  Enter(cEditor, 'Paint', 30 * cMs, nil);
  Assert.AreEqual(1, RowCount);
  Assert.AreEqual(Int64(64 * cMs), Row(cEditor).Window.TotalUs);
  Assert.AreEqual(2, Row(cEditor).Window.Calls);
  Assert.AreEqual(1, Row(cEditor).Window.Slow, 'ab 50 ms');
  Assert.AreEqual('Paint', Row(cEditor).Costly.Name);
end;

procedure TAtlasModuleClockTests.EntryReadsTheClockTwice;
begin
  Enter(cEditor, 'Tick', cMs, nil);
  Assert.AreEqual(2, FReads);
  Enter(cEditor, 'Tick', cMs,
    procedure
    begin
      Enter(cEditor, 'Paint', cMs, nil);
    end);
  Assert.AreEqual(4, FReads, 'im Eintrag desselben Moduls keine weitere Abfrage');
end;

procedure TAtlasModuleClockTests.NestedEntryOfOtherModuleIsTakenOff;
begin
  Enter(cEditor, 'Tick', 3 * cMs,
    procedure
    begin
      Enter(cSearch, 'Find', 2 * cMs, nil);
    end);
  Assert.AreEqual(Int64(6 * cMs), Row(cEditor).Total.TotalUs, 'nur die eigene Zeit');
  Assert.AreEqual(Int64(4 * cMs), Row(cSearch).Total.TotalUs);
end;

procedure TAtlasModuleClockTests.NestedEntryOfSameModuleIsNoNewEntry;
begin
  Enter(cEditor, 'Tick', 3 * cMs,
    procedure
    begin
      Enter(cEditor, 'Paint', 2 * cMs, nil);
    end);
  Assert.AreEqual(Int64(10 * cMs), Row(cEditor).Total.TotalUs);
  Assert.AreEqual(1, Row(cEditor).Total.Calls);
  Assert.AreEqual('Tick', Row(cEditor).Costly.Name);
end;

procedure TAtlasModuleClockTests.ModuleCalledBackThroughAnotherCountsOnce;
begin
  Enter(cEditor, 'Tick', cMs,
    procedure
    begin
      Enter(cSearch, 'Find', cMs,
        procedure
        begin
          Enter(cEditor, 'Paint', cMs, nil);
        end);
    end);
  // Zwei Einträge des Editors, ihre Zeit zusammen aber nur einmal.
  Assert.AreEqual(2, Row(cEditor).Total.Calls);
  Assert.AreEqual(Int64(4 * cMs), Row(cEditor).Total.TotalUs);
  Assert.AreEqual(Int64(2 * cMs), Row(cSearch).Total.TotalUs);
end;

procedure TAtlasModuleClockTests.IdeWorkCountsForNobody;
begin
  Enter(cEditor, 'Tick', cMs,
    procedure
    var
      mTick: TAtlasModuleTick;
    begin
      FClock.StartSpot(nil, mTick);
      Inc(FNowUs, 40 * cMs);
      FClock.Stop(mTick);
    end);
  Assert.AreEqual(1, RowCount);
  Assert.AreEqual(Int64(2 * cMs), Row(cEditor).Total.TotalUs);
end;

procedure TAtlasModuleClockTests.EntryInsideIdeWorkCounts;
begin
  Enter(cEditor, 'Tick', cMs,
    procedure
    var
      mTick: TAtlasModuleTick;
    begin
      FClock.StartSpot(nil, mTick);
      Inc(FNowUs, 40 * cMs);
      Enter(cEditor, 'Paint', 3 * cMs, nil);
      FClock.Stop(mTick);
    end);
  Assert.AreEqual(2, Row(cEditor).Total.Calls);
  Assert.AreEqual(Int64(8 * cMs), Row(cEditor).Total.TotalUs);
end;

procedure TAtlasModuleClockTests.ModalDialogIsTakenOff;
begin
  Enter(cEditor, 'ShowDialog', cMs,
    procedure
    begin
      FClock.ModalBegin;
      Inc(FNowUs, 9000 * cMs);
      FClock.ModalEnd;
    end);
  Assert.AreEqual(Int64(2 * cMs), Row(cEditor).Total.TotalUs);
  Assert.AreEqual(0, Row(cEditor).Total.Slow);
end;

procedure TAtlasModuleClockTests.EntryInsideModalDialogCounts;
begin
  Enter(cEditor, 'ShowDialog', cMs,
    procedure
    begin
      FClock.ModalBegin;
      Inc(FNowUs, 9000 * cMs);
      Enter(cEditor, 'Tick', 2 * cMs, nil);
      FClock.ModalEnd;
    end);
  Assert.AreEqual(2, Row(cEditor).Total.Calls);
  Assert.AreEqual(Int64(6 * cMs), Row(cEditor).Total.TotalUs);
end;

procedure TAtlasModuleClockTests.ModalEndWithoutBeginDoesNothing;
begin
  Enter(cEditor, 'Tick', cMs,
    procedure
    begin
      FClock.ModalEnd;
    end);
  Assert.AreEqual(Int64(2 * cMs), Row(cEditor).Total.TotalUs);
end;

procedure TAtlasModuleClockTests.ClosedModuleIsDropped;
begin
  Enter(cEditor, 'Tick', cMs, nil);
  Enter(cSearch, 'Find', cMs, nil);
  FClock.CloseModule(cEditor);
  Enter(cEditor, 'Tick', cMs, nil);
  Assert.AreEqual(1, RowCount);
  Assert.AreEqual(1, Row(cSearch).Total.Calls);
end;

procedure TAtlasModuleClockTests.ModuleClosedInsideItsEntryIsDropped;
begin
  Enter(cEditor, 'Unregister', cMs,
    procedure
    begin
      FClock.CloseModule(cEditor);
    end);
  Assert.AreEqual(0, RowCount);
end;

procedure TAtlasModuleClockTests.ReopenedModuleCountsAgain;
begin
  Enter(cEditor, 'Tick', cMs, nil);
  FClock.CloseModule(cEditor);
  FClock.OpenModule(cEditor);
  Enter(cEditor, 'Tick', 2 * cMs, nil);
  Assert.AreEqual(1, Row(cEditor).Total.Calls);
  Assert.AreEqual(Int64(4 * cMs), Row(cEditor).Total.TotalUs);
end;

procedure TAtlasModuleClockTests.UnloadedModuleIsForgottenButOpen;
begin
  Enter(cEditor, 'Tick', cMs, nil);
  FClock.CloseModule(cEditor);
  FClock.ModuleUnloaded(cEditor);
  Assert.AreEqual(0, RowCount);
  Enter(cEditor, 'Tick', cMs, nil);
  Assert.AreEqual(1, Row(cEditor).Total.Calls);
end;

procedure TAtlasModuleClockTests.ZeroHandleClosesNothing;
begin
  Enter(0, 'Tick', cMs, nil);
  FClock.CloseModule(0);
  FClock.OpenModule(0);
  Assert.AreEqual(1, RowCount);
end;

procedure TAtlasModuleClockTests.SwitchingOffDropsValuesAndBrackets;
begin
  Enter(cEditor, 'Tick', cMs, nil);
  FClock.ModalBegin;
  FClock.Enabled := False;
  Assert.AreEqual(0, RowCount);
  FClock.Enabled := True;
  FClock.ModalEnd;
  Enter(cEditor, 'Tick', cMs, nil);
  Assert.AreEqual(1, Row(cEditor).Total.Calls);
  Assert.AreEqual(Int64(2 * cMs), Row(cEditor).Total.TotalUs);
end;

procedure TAtlasModuleClockTests.SwitchingInsideAnEntryDropsIt;
var
  mOuter: TAtlasModuleTick;
begin
  FClock.StartSpot(Spot(cSearch, 'Find'), mOuter);
  Enter(cEditor, 'Tick', cMs,
    procedure
    begin
      FClock.Enabled := False;
      FClock.Enabled := True;
    end);
  Assert.AreEqual(0, RowCount, 'begann vor dem Einschalten');
  // Der verworfene Eintrag darf Search nicht wieder als laufend eintragen, sonst zählte dieser hier nicht.
  Enter(cSearch, 'Find', cMs, nil);
  Assert.AreEqual(1, Row(cSearch).Total.Calls);
  FClock.Stop(mOuter);
  Assert.AreEqual(1, Row(cSearch).Total.Calls);
end;

procedure TAtlasModuleClockTests.ResetStartsAgain;
begin
  Enter(cEditor, 'Tick', cMs, nil);
  FClock.Reset;
  Assert.IsTrue(FClock.Enabled);
  Assert.AreEqual(0, RowCount);
  Enter(cEditor, 'Tick', cMs, nil);
  Assert.AreEqual(1, Row(cEditor).Total.Calls);
end;

procedure TAtlasModuleClockTests.ReferenceNamesModuleAndRoutine;
var
  mCount: Integer;
  mReference: TProc;
  mTick: TAtlasModuleTick;
begin
  mReference := Counting(@mCount);
  FClock.Start(mReference, mTick);
  Inc(FNowUs, cMs);
  FClock.Stop(mTick);
  Assert.AreEqual(TAtlasCodeOwner.ModuleOf(mReference), mTick.Spot.Handle);
  Assert.AreEqual(TAtlasCodeOwner.EntryName(mReference), mTick.Spot.Entry);
  Assert.AreEqual(1, Row(mTick.Spot.Handle).Total.Calls);
  mReference := nil;
  FClock.Start(mReference, mTick);
  Assert.IsFalse(mTick.Measured, 'ohne Methode kein Eintrag');
end;

procedure TAtlasModuleClockTests.RunningEntryKeepsItsOwnerWhenUnloaded;
var
  mCount: Integer;
  mReference: TProc;
  mHandle: NativeUInt;
  mTick: TAtlasModuleTick;
begin
  mReference := Counting(@mCount);
  mHandle := TAtlasCodeOwner.ModuleOf(mReference);
  FClock.Start(mReference, mTick);
  FClock.ModuleUnloaded(mHandle);
  Assert.AreEqual(mHandle, mTick.Spot.Handle);
  Inc(FNowUs, cMs);
  FClock.Stop(mTick);
  Assert.AreEqual(1, Row(mHandle).Total.Calls);
  FClock.Start(mReference, mTick);
  FClock.CloseModule(mHandle);
  FClock.Stop(mTick);
  Assert.AreEqual(0, RowCount, 'abgemeldet');
end;

{ TAtlasModuleTimeTests }

procedure TAtlasModuleTimeTests.Setup;
begin
  FWasEnabled := TAtlasModuleTime.Enabled;
  TAtlasModuleTime.Enabled := False;
  TAtlasModuleTime.Enabled := True;
end;

procedure TAtlasModuleTimeTests.TearDown;
begin
  TAtlasModuleTime.Enabled := False;
  TAtlasModuleTime.Enabled := FWasEnabled;
end;

function TAtlasModuleTimeTests.Calls: Integer;
var
  mRow: TAtlasModuleLoadRow;
begin
  Result := 0;
  for mRow in TAtlasModuleTime.Snapshot.Rows do
  begin
    Inc(Result, mRow.Total.Calls);
  end;
end;

procedure TAtlasModuleTimeTests.SnapshotTellsWhetherMenusCount;
begin
  Assert.IsTrue(TAtlasModuleTime.Snapshot.MenusCounted);
  TAtlasModuleTime.MenusExcluded := True;
  try
    Assert.IsFalse(TAtlasModuleTime.Snapshot.MenusCounted);
  finally
    TAtlasModuleTime.MenusExcluded := False;
  end;
end;

/// <summary>Beginnt und beendet AEntries Einträge von AReference.</summary>
procedure RunEntries(const AReference: TProc; AEntries: Integer);
var
  mTick: TAtlasModuleTick;
  mIndex: Integer;
begin
  for mIndex := 1 to AEntries do
  begin
    TAtlasModuleTime.Start(AReference, mTick);
    TAtlasModuleTime.Stop(mTick);
  end;
end;

/// <summary>Liest die Uhr des Systems so oft wie AEntries Einträge.</summary>
procedure ReadClock(AEntries: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 1 to AEntries do
  begin
    TStopwatch.GetTimeStamp;
    TStopwatch.GetTimeStamp;
  end;
end;

procedure TAtlasModuleTimeTests.EntryAddsLessThanHalfAMicrosecondToTheClock;
const
  cEntries = 1000;
  cClockRuns = 100;
  cMaxRuns = 500;
  // Eigener Anteil: 0,5 µs je Eintrag.
  cOwnBudgetMs = cEntries * 0.5 / cMs;
var
  mReference: TProc;
  mClock, mBench: TTestBenchmark;
  mBudgetMs: Double;
  mCount: Integer;
begin
  // Unter Windows liest die Stoppuhr in der Regel den Zähler des Prozessors ohne Systemaufruf, das kostet wenig. FPC
  // braucht unter Linux je Abfrage einen Systemaufruf, und der ist je nach Rechner verschieden teuer: Darum zählt die
  // Uhr mit dem, was sie auf diesem Rechner kostet.
  // Viele kurze Läufe, der schnellste zählt: Einen Lauf von einer Millisekunde unterbricht der Scheduler auch unter
  // Last selten.
  mClock := TTestBenchmark.Measure(0, cClockRuns,
    procedure
    begin
      ReadClock(cEntries);
    end);
  mBudgetMs := mClock.BestMs + cOwnBudgetMs;
  mReference := Counting(@mCount);
  mBench := TTestBenchmark.Measure(mBudgetMs, cMaxRuns,
    procedure
    begin
      RunEntries(mReference, cEntries);
    end);
  Assert.AreEqual(mBench.Runs * cEntries, Calls);
  Assert.IsTrue(mBench.Within(mBudgetMs), Format('%.3f µs je Eintrag, davon %.3f µs Uhr, schnellster von %d Läufen',
    [mBench.BestMs * cMs / cEntries, mClock.BestMs * cMs / cEntries, mBench.Runs]));
end;

procedure TAtlasModuleTimeTests.GuardRunIsAnEntry;
var
  mCount: Integer;
begin
  mCount := 0;
  TAtlasGuard.Run(TAtlasFeature.Minimap, Counting(@mCount));
  Assert.AreEqual(1, mCount);
  Assert.AreEqual(1, Calls);
end;

procedure TAtlasModuleTimeTests.VersionRisesWithEveryChange;
var
  mBefore, mCount: Integer;
begin
  mCount := 0;
  mBefore := TAtlasModuleTime.Version;
  TAtlasGuard.Run(TAtlasFeature.Minimap, Counting(@mCount));
  Assert.IsTrue(TAtlasModuleTime.Version > mBefore, 'neuer Eintrag');
  mBefore := TAtlasModuleTime.Version;
  Assert.AreEqual(mBefore, TAtlasModuleTime.Version, 'ohne Eintrag gleich');
  TAtlasModuleTime.Reset;
  Assert.IsTrue(TAtlasModuleTime.Version > mBefore, 'zurückgesetzt');
  TAtlasModuleTime.Enabled := False;
  Assert.AreEqual(0, TAtlasModuleTime.Version, 'ausgeschaltet');
end;

procedure TAtlasModuleTimeTests.FailingEntryIsClosed;
var
  mCount: Integer;
begin
  mCount := 0;
  TAtlasGuard.Run(TAtlasFeature.Minimap,
    procedure
    begin
      Abort;
    end);
  // Der nächste Eintrag desselben Moduls ist wieder ein eigener: Der abgebrochene wurde beendet.
  TAtlasGuard.Run(TAtlasFeature.Minimap, Counting(@mCount));
  Assert.AreEqual(2, Calls);
end;

procedure TAtlasModuleTimeTests.QueueInMainThreadIsAnEntry;
var
  mCount: Integer;
begin
  mCount := 0;
  TAtlasMainThread.Queue(TAtlasFeature.Minimap, CountingThreadProc(@mCount));
  Assert.AreEqual(1, mCount);
  Assert.AreEqual(1, Calls);
end;

procedure TAtlasModuleTimeTests.QueuedEntryIsAnEntry;
var
  mCount: Integer;
begin
  mCount := 0;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Minimap, CountingThreadProc(@mCount));
  Assert.AreEqual(0, Calls, 'Einreihen ist noch kein Eintrag');
  CheckSynchronize;
  Assert.AreEqual(1, mCount);
  Assert.AreEqual(1, Calls);
end;

procedure TAtlasModuleTimeTests.OtherThreadsAreNotMeasured;
var
  mThread: TThread;
  mCount: Integer;
begin
  mCount := 0;
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Minimap, Counting(@mCount));
    end);
  mThread.FreeOnTerminate := False;
  try
    mThread.Start;
    mThread.WaitFor;
  finally
    mThread.Free;
  end;
  Assert.AreEqual(1, mCount);
  Assert.AreEqual(0, Calls);
end;

procedure TAtlasModuleTimeTests.SwitchedOffMeasuresNothing;
var
  mCount: Integer;
begin
  mCount := 0;
  TAtlasModuleTime.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.Minimap, Counting(@mCount));
  Assert.AreEqual(1, mCount);
  Assert.AreEqual(0, Calls);
  TAtlasModuleTime.Enabled := True;
  Assert.AreEqual(0, Calls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasModuleClockTests);
  TDUnitX.RegisterTestFixture(TAtlasModuleTimeTests);

end.
