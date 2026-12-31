/// <summary>Tests für das Signal „keine Arbeit an der Sitzung“ (#4560).</summary>
unit Atlas.IDE.Base.Core.Session.WorkSignal.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Zählen, Warten und der Wettlauf zwischen Ende und nächstem Anlauf.</summary>
  [TestFixture]
  TAtlasWorkSignalTests = class
  public
    /// <summary>Ohne laufende Arbeit wartet niemand.</summary>
    [Test]
    procedure IdleFromStart;
    /// <summary>Frei ist erst, wenn die letzte von mehreren Arbeiten endet.</summary>
    [Test]
    procedure IdleAfterLastEnd;
    /// <summary>TryBeginWork lehnt ab, solange etwas läuft.</summary>
    [Test]
    procedure TryBeginOnlyWhenIdle;
    /// <summary>Ein Ende in einem anderen Thread meldet nie „frei“, wenn die nächste Arbeit schon läuft.</summary>
    [Test]
    procedure NeverIdleWhileNextWorkRuns;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Base.Core.Session.WorkSignal;

{ TAtlasWorkSignalTests }

procedure TAtlasWorkSignalTests.IdleFromStart;
var
  mSignal: IAtlasWorkSignal;
begin
  mSignal := TAtlasWorkSignal.Create;
  Assert.IsTrue(mSignal.WaitIdle(0));
end;

procedure TAtlasWorkSignalTests.IdleAfterLastEnd;
var
  mSignal: IAtlasWorkSignal;
begin
  mSignal := TAtlasWorkSignal.Create;
  mSignal.BeginWork;
  mSignal.BeginWork;
  Assert.IsFalse(mSignal.WaitIdle(0), 'zwei laufen');
  mSignal.EndWork;
  Assert.IsFalse(mSignal.WaitIdle(0), 'eine läuft');
  mSignal.EndWork;
  Assert.IsTrue(mSignal.WaitIdle(0), 'keine läuft');
end;

procedure TAtlasWorkSignalTests.TryBeginOnlyWhenIdle;
var
  mSignal: IAtlasWorkSignal;
begin
  mSignal := TAtlasWorkSignal.Create;
  Assert.IsTrue(mSignal.TryBeginWork);
  Assert.IsFalse(mSignal.TryBeginWork, 'läuft schon');
  Assert.IsFalse(mSignal.WaitIdle(0));
  mSignal.EndWork;
  Assert.IsTrue(mSignal.WaitIdle(0), 'die Ablehnung zählt nicht');
  Assert.IsTrue(mSignal.TryBeginWork, 'wieder frei');
  mSignal.EndWork;
end;

procedure TAtlasWorkSignalTests.NeverIdleWhileNextWorkRuns;
const
  cRounds = 20000;
var
  mSignal: IAtlasWorkSignal;
  mWorker: TThread;
  mRequested, mDone, mRound, mWrong: Integer;
begin
  mSignal := TAtlasWorkSignal.Create;
  mRequested := 0;
  mDone := 0;
  mWrong := 0;
  // Der Thread beendet je Runde eine Arbeit, während der Test die nächste beginnt.
  mWorker := TThread.CreateAnonymousThread(
    procedure
    var
      mStep: Integer;
    begin
      for mStep := 1 to cRounds do
      begin
        while AtomicCmpExchange(mRequested, 0, 0) < mStep do
        begin
          TThread.Yield;
        end;
        mSignal.EndWork;
        AtomicIncrement(mDone);
      end;
    end);
  mWorker.FreeOnTerminate := False;
  try
    mWorker.Start;
    for mRound := 1 to cRounds do
    begin
      mSignal.BeginWork;
      AtomicIncrement(mRequested);
      while not mSignal.TryBeginWork do
      begin
        TThread.Yield;
      end;
      while AtomicCmpExchange(mDone, 0, 0) < mRound do
      begin
        TThread.Yield;
      end;
      if mSignal.WaitIdle(0) then
      begin
        Inc(mWrong);
      end;
      mSignal.EndWork;
    end;
    mWorker.WaitFor;
  finally
    mWorker.Free;
  end;
  Assert.AreEqual(0, mWrong, 'frei gemeldet, obwohl die nächste Arbeit läuft');
end;

end.
