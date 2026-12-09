unit Atlas.Common.Checks.OrderedRun.Tests;

// Tests für die Verteilung eines Prüflaufs auf Arbeitsthreads (#2952): Übernahme immer in Reihenfolge und im Thread
// des Aufrufers, wirklich gleichzeitige Arbeit, begrenzter Vorlauf, Ausnahmen erst nach den Einträgen davor, keine
// übrig gebliebenen Threads und die Wahl der Threadzahl.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TOrderedRunTests = class
  public
    [Test]
    procedure ThreadsForClampsToLimits;
    [Test]
    procedure ThreadsForAutomaticUsesAtLeastOne;
    [Test]
    procedure EmptyRunCallsNothing;
    [Test]
    procedure DeliversInOrderForAnyThreadCount;
    [Test]
    procedure DeliversInCallersThread;
    [Test]
    procedure WorkRunsConcurrentlyOnWorkerThreads;
    [Test]
    procedure WorkersDoNotRunFarAheadOfDelivery;
    [Test]
    procedure FailureComesAfterEarlierEntries;
    [Test]
    procedure FailureKeepsExceptionClass;
    [Test]
    procedure FailureInDeliveryEndsAllWorkers;
    [Test]
    procedure ManySmallEntriesAddUp;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Common.Checks.OrderedRun;

type
  /// <summary>Zähler, auf die mehrere Threads zugreifen (nur über TInterlocked).</summary>
  TRunProbe = class
  public
    Started: Integer;
    Finished: Integer;
    HighestStarted: Integer;
    procedure NoteStarted(AIndex: Integer);
  end;

procedure TRunProbe.NoteStarted(AIndex: Integer);
var
  mSeen: Integer;
begin
  TInterlocked.Increment(Started);
  repeat
    mSeen := TInterlocked.CompareExchange(HighestStarted, 0, 0);
  until (mSeen >= AIndex) or (TInterlocked.CompareExchange(HighestStarted, AIndex, mSeen) = mSeen);
end;

{ TOrderedRunTests }

procedure TOrderedRunTests.ThreadsForClampsToLimits;
begin
  Assert.AreEqual(1, TOrderedRun.ThreadsFor(1, 100));
  Assert.AreEqual(4, TOrderedRun.ThreadsFor(4, 100));
  Assert.AreEqual(TOrderedRun.cMaxThreads, TOrderedRun.ThreadsFor(64, 1000));
  Assert.AreEqual(TOrderedRun.cMaxThreads, TOrderedRun.ThreadsFor(500, 1000));
  Assert.AreEqual(3, TOrderedRun.ThreadsFor(8, 3), 'nie mehr Threads als Einträge');
  Assert.AreEqual(1, TOrderedRun.ThreadsFor(8, 0));
  Assert.AreEqual(1, TOrderedRun.ThreadsFor(8, 1));
end;

procedure TOrderedRunTests.ThreadsForAutomaticUsesAtLeastOne;
var
  mThreads: Integer;
begin
  mThreads := TOrderedRun.ThreadsFor(0, 1000);
  Assert.IsTrue(mThreads >= 1);
  Assert.IsTrue(mThreads <= TOrderedRun.cMaxThreads);
  Assert.AreEqual(1, TOrderedRun.ThreadsFor(0, 1));
  Assert.AreEqual(TOrderedRun.ThreadsFor(0, 1000), TOrderedRun.ThreadsFor(-3, 1000), 'negativ gilt wie automatisch');
end;

procedure TOrderedRunTests.EmptyRunCallsNothing;
var
  mCalls: Integer;
begin
  mCalls := 0;
  TOrderedRun.Execute(0, 4,
    procedure(AIndex: Integer)
    begin
      Inc(mCalls);
    end,
    procedure(AIndex: Integer)
    begin
      Inc(mCalls);
    end);
  Assert.AreEqual(0, mCalls);
end;

procedure TOrderedRunTests.DeliversInOrderForAnyThreadCount;
const
  cCount = 120;
  cThreads: array[0..3] of Integer = (1, 2, 4, 8);
var
  mThreads: Integer;
  mResults: TArray<Integer>;
  mOrder: TArray<Integer>;
  mIndex: Integer;
begin
  for mThreads in cThreads do
  begin
    mResults := nil;
    SetLength(mResults, cCount);
    mOrder := nil;
    TOrderedRun.Execute(cCount, mThreads,
      procedure(AIndex: Integer)
      begin
        // Verschieden lange Arbeit: spätere Einträge werden oft vor früheren fertig.
        TThread.Sleep((cCount - AIndex) mod 4);
        mResults[AIndex] := AIndex * 3;
      end,
      procedure(AIndex: Integer)
      begin
        Assert.AreEqual(AIndex * 3, mResults[AIndex], 'Ergebnis liegt vor der Übernahme vor');
        mOrder := mOrder + [AIndex];
      end);
    Assert.AreEqual(cCount, Integer(Length(mOrder)), Format('%d Threads', [mThreads]));
    for mIndex := 0 to cCount - 1 do
    begin
      Assert.AreEqual(mIndex, mOrder[mIndex], Format('%d Threads, Platz %d', [mThreads, mIndex]));
    end;
  end;
end;

procedure TOrderedRunTests.DeliversInCallersThread;
var
  mCaller: TThreadID;
  mWrong: Integer;
begin
  mCaller := TThread.CurrentThread.ThreadID;
  mWrong := 0;
  TOrderedRun.Execute(40, 4,
    procedure(AIndex: Integer)
    begin
      if TThread.CurrentThread.ThreadID = mCaller then
      begin
        TInterlocked.Increment(mWrong);
      end;
    end,
    procedure(AIndex: Integer)
    begin
      if TThread.CurrentThread.ThreadID <> mCaller then
      begin
        TInterlocked.Increment(mWrong);
      end;
    end);
  Assert.AreEqual(0, mWrong, 'Arbeit nie im Thread des Aufrufers, Übernahme immer dort');
end;

procedure TOrderedRunTests.WorkRunsConcurrentlyOnWorkerThreads;
var
  mProbe: TRunProbe;
  mTimedOut: Integer;
begin
  mProbe := TRunProbe.Create;
  try
    mTimedOut := 0;
    // Die ersten vier Einträge warten, bis alle vier gleichzeitig begonnen haben: Das gelingt nur mit vier Threads.
    TOrderedRun.Execute(12, 4,
      procedure(AIndex: Integer)
      var
        mWaited: Integer;
      begin
        mProbe.NoteStarted(AIndex);
        if AIndex < 4 then
        begin
          mWaited := 0;
          while (TInterlocked.CompareExchange(mProbe.Started, 0, 0) < 4) and (mWaited < 10000) do
          begin
            TThread.Sleep(1);
            Inc(mWaited);
          end;
          if TInterlocked.CompareExchange(mProbe.Started, 0, 0) < 4 then
          begin
            TInterlocked.Increment(mTimedOut);
          end;
        end;
      end,
      procedure(AIndex: Integer)
      begin
      end);
    Assert.AreEqual(0, mTimedOut, 'vier Einträge liefen gleichzeitig');
    Assert.AreEqual(12, mProbe.Started);
  finally
    mProbe.Free;
  end;
end;

procedure TOrderedRunTests.WorkersDoNotRunFarAheadOfDelivery;
const
  cThreads = 2;
var
  mProbe: TRunProbe;
  mAhead: Integer;
begin
  mProbe := TRunProbe.Create;
  try
    mAhead := -1;
    // Eintrag 0 braucht lange; die anderen sind sofort fertig, dürfen aber nur das Fenster weit vorauslaufen.
    TOrderedRun.Execute(100, cThreads,
      procedure(AIndex: Integer)
      begin
        mProbe.NoteStarted(AIndex);
        if AIndex = 0 then
        begin
          TThread.Sleep(400);
          mAhead := TInterlocked.CompareExchange(mProbe.HighestStarted, 0, 0);
        end;
      end,
      procedure(AIndex: Integer)
      begin
      end);
    Assert.IsTrue(mAhead >= 1, 'andere Einträge liefen währenddessen');
    Assert.IsTrue(mAhead < cThreads * TOrderedRun.cAheadPerThread, Format('höchster begonnener Eintrag %d', [mAhead]));
    Assert.AreEqual(100, mProbe.Started);
  finally
    mProbe.Free;
  end;
end;

procedure TOrderedRunTests.FailureComesAfterEarlierEntries;
const
  cThreads: array[0..1] of Integer = (1, 8);
var
  mThreads: Integer;
  mOrder: TArray<Integer>;
  mMessage: string;
begin
  for mThreads in cThreads do
  begin
    mOrder := nil;
    mMessage := '';
    try
      TOrderedRun.Execute(50, mThreads,
        procedure(AIndex: Integer)
        begin
          if AIndex = 5 then
          begin
            raise EInvalidOperation.Create('Eintrag 5');
          end;
        end,
        procedure(AIndex: Integer)
        begin
          mOrder := mOrder + [AIndex];
        end);
    except
      on E: Exception do
      begin
        mMessage := E.Message;
      end;
    end;
    Assert.AreEqual('Eintrag 5', mMessage, Format('%d Threads', [mThreads]));
    Assert.AreEqual(5, Integer(Length(mOrder)), Format('%d Threads: nur die Einträge davor', [mThreads]));
  end;
end;

procedure TOrderedRunTests.FailureKeepsExceptionClass;
var
  mClass: string;
begin
  mClass := '';
  try
    TOrderedRun.Execute(10, 4,
      procedure(AIndex: Integer)
      begin
        if AIndex = 2 then
        begin
          raise EConvertError.Create('x');
        end;
      end,
      procedure(AIndex: Integer)
      begin
      end);
  except
    on E: Exception do
    begin
      mClass := E.ClassName;
    end;
  end;
  Assert.AreEqual('EConvertError', mClass, 'wie im Lauf mit einem Thread');
end;

procedure TOrderedRunTests.FailureInDeliveryEndsAllWorkers;
var
  mProbe: TRunProbe;
  mRaised: Boolean;
  mStartedAtEnd: Integer;
begin
  mProbe := TRunProbe.Create;
  try
    mRaised := False;
    try
      TOrderedRun.Execute(1000, 4,
        procedure(AIndex: Integer)
        begin
          mProbe.NoteStarted(AIndex);
          TThread.Sleep(1);
        end,
        procedure(AIndex: Integer)
        begin
          if AIndex = 3 then
          begin
            raise EInvalidOperation.Create('Übernahme');
          end;
        end);
    except
      on EInvalidOperation do
      begin
        mRaised := True;
      end;
    end;
    Assert.IsTrue(mRaised);
    mStartedAtEnd := TInterlocked.CompareExchange(mProbe.Started, 0, 0);
    // Nach der Rückkehr arbeitet kein Thread mehr: Der Zähler steht still, und es wurde nicht alles abgearbeitet.
    TThread.Sleep(100);
    Assert.AreEqual(mStartedAtEnd, TInterlocked.CompareExchange(mProbe.Started, 0, 0));
    Assert.IsTrue(mStartedAtEnd < 1000);
  finally
    mProbe.Free;
  end;
end;

procedure TOrderedRunTests.ManySmallEntriesAddUp;
const
  cCount = 5000;
var
  mSlots: TArray<string>;
  mTotal: Integer;
  mExpected: Integer;
  mIndex: Integer;
begin
  mSlots := nil;
  SetLength(mSlots, cCount);
  mTotal := 0;
  mExpected := 0;
  for mIndex := 0 to cCount - 1 do
  begin
    mExpected := mExpected + Length(IntToStr(mIndex)) + mIndex;
  end;
  TOrderedRun.Execute(cCount, 8,
    procedure(AIndex: Integer)
    begin
      mSlots[AIndex] := IntToStr(AIndex);
    end,
    procedure(AIndex: Integer)
    begin
      mTotal := mTotal + Length(mSlots[AIndex]) + StrToInt(mSlots[AIndex]);
      mSlots[AIndex] := '';
    end);
  Assert.AreEqual(mExpected, mTotal);
  mSlots := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TOrderedRunTests);

end.
