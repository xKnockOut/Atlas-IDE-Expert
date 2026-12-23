unit Atlas.IDE.VersionControl.LocalHistory.Internals.Queue.Tests;

// Warteschlange des lokalen Verlaufs (#4005): feste Reihenfolge, gespeicherte Dateien gesammelt, Anhalten mit kurzer
// Grenze ohne Verlust einer angefangenen Arbeit.

interface

uses
  System.SyncObjs,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Queue;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryQueueTests = class
  private const
    /// <summary>Erfundenes Package: Der Test entlädt nichts und hält nichts im Speicher fest.</summary>
    cModule = $5A5C0000;
    /// <summary>So lange wartet ein Test höchstens auf den Hintergrund.</summary>
    cPatienceMs = 5000;
  private
    FQueue: TAtlasLocalHistoryQueue;
    FLock: TCriticalSection;
    /// <summary>Was lief, in der Reihenfolge.</summary>
    FRan: TList<string>;
    /// <summary>Hält die Arbeit von Block auf.</summary>
    FRelease: TEvent;
    /// <summary>Die Arbeit von Block läuft.</summary>
    FBlocked: TEvent;
    /// <summary>AText ist gelaufen.</summary>
    procedure Note(const AText: string);
    /// <summary>Reiht eine Aufzeichnung ein, die sich als AText meldet.</summary>
    function Add(const AText: string): Boolean;
    /// <summary>Reiht eine Arbeit ein, die bis FRelease wartet, und wartet auf ihren Beginn.</summary>
    procedure Block;
    /// <summary>Was bisher lief, mit Leerzeichen getrennt.</summary>
    function Ran: string;
    /// <summary>Hält an, wenn alles erledigt ist, und liefert, was lief.</summary>
    function RanUntilStop: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Alles läuft in der Reihenfolge des Einreihens.</summary>
    [Test]
    procedure WorkRunsInOrder;
    /// <summary>Anhalten erledigt wartende Aufzeichnungen sofort und verwirft Lesen.</summary>
    [Test]
    procedure StopRunsRecordsAndDropsReads;
    /// <summary>Nach dem Anhalten nimmt die Warteschlange nichts mehr an.</summary>
    [Test]
    procedure NothingIsAcceptedAfterStop;
    /// <summary>Über der Grenze: Die laufende Arbeit wird fertig, die nächste beginnt nicht mehr.</summary>
    [Test]
    procedure OverdueWorkFinishesAlone;
    /// <summary>Eine Ausnahme beendet nur ihre Arbeit und zählt für den lokalen Verlauf.</summary>
    [Test]
    procedure ExceptionEndsOnlyItsWork;
    /// <summary>Ohne eine einzige Arbeit gibt es nichts anzuhalten.</summary>
    [Test]
    procedure StopWithoutWork;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Tests.Wait,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.WorkerSlot;

{ TAtlasLocalHistoryQueueTests }

procedure TAtlasLocalHistoryQueueTests.Setup;
begin
  FLock := TCriticalSection.Create;
  FRan := TList<string>.Create;
  FRelease := TEvent.Create(nil, True, False, '');
  FBlocked := TEvent.Create(nil, True, False, '');
  FQueue := TAtlasLocalHistoryQueue.Create(cModule);
end;

procedure TAtlasLocalHistoryQueueTests.TearDown;
begin
  FRelease.SetEvent;
  FreeAndNil(FQueue);
  TAtlasOverdueThreads.Settle(cModule, cPatienceMs);
  TAtlasGuard.OnFailure := nil;
  TAtlasGuard.Fuse.ResetAll;
  FreeAndNil(FBlocked);
  FreeAndNil(FRelease);
  FreeAndNil(FRan);
  FreeAndNil(FLock);
end;

procedure TAtlasLocalHistoryQueueTests.Note(const AText: string);
begin
  FLock.Enter;
  try
    FRan.Add(AText);
  finally
    FLock.Leave;
  end;
end;

function TAtlasLocalHistoryQueueTests.Add(const AText: string): Boolean;
var
  mText: string;
begin
  mText := AText;
  Result := FQueue.Add(TAtlasLocalHistoryWorkKind.Keep,
    procedure
    begin
      Note(mText);
    end);
end;

procedure TAtlasLocalHistoryQueueTests.Block;
begin
  FQueue.Add(TAtlasLocalHistoryWorkKind.Keep,
    procedure
    begin
      FBlocked.SetEvent;
      FRelease.WaitFor(cPatienceMs);
      Note('fertig');
    end);
  Assert.AreEqual<TWaitResult>(wrSignaled, FBlocked.WaitFor(cPatienceMs), 'Arbeit läuft');
end;

function TAtlasLocalHistoryQueueTests.Ran: string;
begin
  FLock.Enter;
  try
    Result := string.Join(' ', FRan.ToArray);
  finally
    FLock.Leave;
  end;
end;

function TAtlasLocalHistoryQueueTests.RanUntilStop: string;
begin
  Assert.IsTrue(FQueue.Stop(cPatienceMs), 'angehalten');
  Result := Ran;
end;

procedure TAtlasLocalHistoryQueueTests.WorkRunsInOrder;
begin
  Add('1');
  Add('2');
  Add('3');
  Assert.AreEqual('1 2 3', RanUntilStop);
end;

procedure TAtlasLocalHistoryQueueTests.StopRunsRecordsAndDropsReads;
begin
  Block;
  FQueue.Add(TAtlasLocalHistoryWorkKind.Drop,
    procedure
    begin
      Note('gelesen');
    end);
  Add('A.pas');
  TThread.CreateAnonymousThread(
    procedure
    begin
      // Erst freigeben, wenn das Anhalten schon wartet.
      TThread.Sleep(50);
      FRelease.SetEvent;
    end).Start;
  Assert.AreEqual('fertig A.pas', RanUntilStop);
end;

procedure TAtlasLocalHistoryQueueTests.NothingIsAcceptedAfterStop;
begin
  Assert.IsTrue(Add('1'));
  Assert.AreEqual('1', RanUntilStop);
  Assert.IsFalse(Add('2'));
  Assert.AreEqual('1', RanUntilStop);
end;

procedure TAtlasLocalHistoryQueueTests.OverdueWorkFinishesAlone;
begin
  Block;
  Add('nie');
  Assert.IsFalse(FQueue.Stop(20));
  Assert.AreEqual(1, TAtlasOverdueThreads.Pending(cModule));
  FRelease.SetEvent;
  Assert.IsTrue(TAtlasOverdueThreads.Settle(cModule, cPatienceMs));
  Assert.AreEqual('fertig', Ran);
end;

procedure TAtlasLocalHistoryQueueTests.ExceptionEndsOnlyItsWork;
var
  mFeature: TAtlasFeature;
begin
  mFeature := TAtlasFeature.Server;
  TAtlasGuard.OnFailure :=
    procedure(AFeature: TAtlasFeature)
    begin
      mFeature := AFeature;
    end;
  FQueue.Add(TAtlasLocalHistoryWorkKind.Keep,
    procedure
    begin
      raise EInvalidOpException.Create('Test');
    end);
  Add('danach');
  Assert.AreEqual('danach', RanUntilStop);
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.LocalHistory, mFeature);
end;

procedure TAtlasLocalHistoryQueueTests.StopWithoutWork;
begin
  Assert.AreEqual('', RanUntilStop);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryQueueTests);

end.
