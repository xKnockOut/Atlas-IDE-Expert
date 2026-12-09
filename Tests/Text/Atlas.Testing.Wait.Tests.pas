unit Atlas.Testing.Wait.Tests;

// Test der mitgelieferten Unit Atlas.Testing.Wait (#2408): erfüllte Bedingung, Zeitgrenze mit Meldung,
// Bedingung, die erst ein Hintergrundthread erfüllt, und Hauptthread-Einträge, die während des Wartens laufen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasTestingWaitTests = class
  public
    [Test]
    procedure FulfilledConditionReturnsAtOnce;
    [Test]
    procedure TimeoutFailsWithTheDescription;
    [Test]
    procedure ConditionMetByAnotherThread;
    [Test]
    procedure MainThreadEntriesRunWhileWaiting;
    [Test]
    procedure ReachedReportsTheTimeout;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  DUnitX.Exceptions, // ETestFailure
  Atlas.Testing.Wait;

{ TAtlasTestingWaitTests }

procedure TAtlasTestingWaitTests.FulfilledConditionReturnsAtOnce;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  TWait.ForCondition(
    function: Boolean
    begin
      Result := True;
    end, 5000, 'sofort');
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 1000, 'Eine erfüllte Bedingung wartet nicht.');
end;

procedure TAtlasTestingWaitTests.TimeoutFailsWithTheDescription;
var
  mMessage: string;
begin
  mMessage := '';
  try
    TWait.ForCondition(
      function: Boolean
      begin
        Result := False;
      end, 50, 'Prüfung kommt zur Ruhe');
  except
    on E: ETestFailure do
    begin
      mMessage := E.Message;
    end;
  end;
  Assert.IsTrue(Pos('Prüfung kommt zur Ruhe', mMessage) > 0, mMessage);
  Assert.IsTrue(Pos('50 ms', mMessage) > 0, mMessage);
end;

procedure TAtlasTestingWaitTests.ConditionMetByAnotherThread;
var
  mDone: Boolean;
  mThread: TThread;
begin
  mDone := False;
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      TThread.Sleep(30);
      mDone := True;
    end);
  mThread.FreeOnTerminate := False;
  mThread.Start;
  try
    TWait.ForCondition(
      function: Boolean
      begin
        Result := mDone;
      end, 5000, 'Hilfsthread fertig');
    Assert.IsTrue(mDone);
  finally
    mThread.WaitFor;
    mThread.Free;
  end;
end;

procedure TAtlasTestingWaitTests.MainThreadEntriesRunWhileWaiting;
var
  mRan: Boolean;
  mThread: TThread;
begin
  mRan := False;
  // Der Hilfsthread reiht einen Aufruf in den Hauptthread ein; ohne CheckSynchronize käme er nie dran.
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      TThread.Synchronize(nil,
        procedure
        begin
          mRan := True;
        end);
    end);
  mThread.FreeOnTerminate := False;
  mThread.Start;
  try
    TWait.ForCondition(
      function: Boolean
      begin
        Result := mRan;
      end, 5000, 'Aufruf im Hauptthread');
    Assert.IsTrue(mRan);
  finally
    mThread.WaitFor;
    mThread.Free;
  end;
end;

procedure TAtlasTestingWaitTests.ReachedReportsTheTimeout;
begin
  Assert.IsFalse(TWait.Reached(
    function: Boolean
    begin
      Result := False;
    end, 30));
  Assert.IsTrue(TWait.Reached(
    function: Boolean
    begin
      Result := True;
    end, 30));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestingWaitTests);

end.
