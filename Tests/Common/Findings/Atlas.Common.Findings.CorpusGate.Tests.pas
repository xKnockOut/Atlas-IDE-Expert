unit Atlas.Common.Findings.CorpusGate.Tests;

// Tests der Obergrenze für parallele Korpusläufe (#3857): Anzahl und geschätzter Speicher.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCorpusGateTests = class
  public
    /// <summary>Höchstens AParallel Läufe; der Speicher zählt erst ab dem zweiten Lauf.</summary>
    [Test]
    procedure CanStartRespectsCountAndMemory;
    /// <summary>Ein Projekt über der Obergrenze läuft allein statt nie.</summary>
    [Test]
    procedure LargeProjectRunsAlone;
    /// <summary>Acquire wartet, bis Release Platz schafft.</summary>
    [Test]
    procedure AcquireWaitsForRelease;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Common.Findings.CorpusGate;

{ TCorpusGateTests }

procedure TCorpusGateTests.CanStartRespectsCountAndMemory;
var
  mGate: TCorpusMemoryGate;
begin
  mGate := TCorpusMemoryGate.Create(2, 3000);
  try
    Assert.IsTrue(mGate.CanStart(2000));
    mGate.Acquire(2000);
    Assert.IsFalse(mGate.CanStart(2000), 'Speicher reicht nicht');
    Assert.IsTrue(mGate.CanStart(1000));
    mGate.Acquire(1000);
    Assert.IsFalse(mGate.CanStart(1), 'zwei laufen schon');
    mGate.Release(2000);
    Assert.IsTrue(mGate.CanStart(2000));
    Assert.AreEqual(1, mGate.Running);
    Assert.AreEqual(1000, mGate.UsedMb);
  finally
    mGate.Free;
  end;
end;

procedure TCorpusGateTests.LargeProjectRunsAlone;
var
  mGate: TCorpusMemoryGate;
begin
  mGate := TCorpusMemoryGate.Create(4, 1000);
  try
    Assert.IsTrue(mGate.CanStart(5000));
    mGate.Acquire(5000);
    Assert.IsFalse(mGate.CanStart(10));
  finally
    mGate.Free;
  end;
end;

procedure TCorpusGateTests.AcquireWaitsForRelease;
var
  mGate: TCorpusMemoryGate;
  mDone: TEvent;
  mThread: TThread;
begin
  mGate := TCorpusMemoryGate.Create(1, 1000);
  mDone := TEvent.Create(nil, True, False, '');
  try
    mGate.Acquire(100);
    mThread := TThread.CreateAnonymousThread(
      procedure
      begin
        mGate.Acquire(100);
        mDone.SetEvent;
      end);
    mThread.FreeOnTerminate := False;
    try
      mThread.Start;
      Assert.IsTrue(mDone.WaitFor(200) = TWaitResult.wrTimeout, 'wartet');
      mGate.Release(100);
      Assert.IsTrue(mDone.WaitFor(5000) = TWaitResult.wrSignaled, 'läuft nach Release');
      mThread.WaitFor;
    finally
      mThread.Free;
    end;
  finally
    mDone.Free;
    mGate.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCorpusGateTests);

end.
