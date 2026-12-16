unit Atlas.Linux.Process.ParentWatcher.Tests;

// Tests für TParentWatcher unter Linux (#3990): Ein schon beendeter Prozess meldet sich sofort, ein laufender, sobald
// er endet, und zwar genau einmal; Freigeben beendet das Beobachten ohne Meldung. Die Tests laufen im FPC-Lauf
// (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxParentWatcherTests = class
  public
    /// <summary>Die Nummer des eigenen Prozesses, wie /proc/self sie nennt.</summary>
    [Test]
    procedure CurrentProcessIdIsOwnPid;
    /// <summary>Ein Prozess, den es nicht gibt, meldet sich noch im Konstruktor.</summary>
    [Test]
    procedure EndedProcessReportsAtOnce;
    /// <summary>Endet das Kind, kommt die Meldung binnen weniger Takte, und nur einmal.</summary>
    [Test]
    procedure ChildEndReportedOnce;
    /// <summary>Freigeben, solange der Prozess läuft: keine Meldung, kein Warten auf ihn.</summary>
    [Test]
    procedure FreeWhileRunningStaysSilent;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  BaseUnix,
  System.SysUtils,
  System.SyncObjs,
  System.Diagnostics,
  Atlas.Linux.Process.ParentWatcher;

/// <summary>Startet /bin/sleep 60 als Kind; der Aufrufer beendet und holt es ab.</summary>
function StartSleepingChild: TPid;
var
  mArgs: array[0..2] of PAnsiChar;
begin
  mArgs[0] := '/bin/sleep';
  mArgs[1] := '60';
  mArgs[2] := nil;
  Result := FpFork;
  if Result = 0 then
  begin
    FpExecve(mArgs[0], @mArgs[0], nil);
    FpExit(127);
  end;
end;

procedure EndChild(AChild: TPid);
var
  mStatus: cint;
begin
  FpKill(AChild, SIGKILL);
  FpWaitPid(AChild, @mStatus, 0);
end;

{ TLinuxParentWatcherTests }

procedure TLinuxParentWatcherTests.CurrentProcessIdIsOwnPid;
begin
  Assert.AreEqual(string(FpReadLink('/proc/self')), IntToStr(TParentWatcher.CurrentProcessId));
end;

procedure TLinuxParentWatcherTests.EndedProcessReportsAtOnce;
var
  mCalls: Integer;
  mWatcher: TParentWatcher;
begin
  mCalls := 0;
  mWatcher := TParentWatcher.Create(0,
    procedure
    begin
      Inc(mCalls);
    end);
  try
    Assert.AreEqual(1, mCalls);
  finally
    mWatcher.Free;
  end;
  Assert.AreEqual(1, mCalls);
end;

procedure TLinuxParentWatcherTests.ChildEndReportedOnce;
var
  mChild: TPid;
  mCalls: Integer;
  mExited: TEvent;
  mWatcher: TParentWatcher;
begin
  mChild := StartSleepingChild;
  Assert.IsTrue(mChild > 0);
  mCalls := 0;
  mExited := TEvent.Create(nil, True, False, '');
  try
    mWatcher := TParentWatcher.Create(Cardinal(mChild),
      procedure
      begin
        TInterlocked.Increment(mCalls);
        mExited.SetEvent;
      end);
    try
      Assert.AreEqual(0, TInterlocked.CompareExchange(mCalls, 0, 0), 'reported while running');
      EndChild(mChild);
      Assert.AreEqual<TWaitResult>(wrSignaled, mExited.WaitFor(10 * TParentWatcher.cPollMs));
      // lsp-ignore: dunitx-fixed-sleep -- eine zweite Meldung dürfte nach einem weiteren Takt kommen
      Sleep(2 * TParentWatcher.cPollMs);
    finally
      mWatcher.Free;
    end;
  finally
    mExited.Free;
  end;
  Assert.AreEqual(1, mCalls);
end;

procedure TLinuxParentWatcherTests.FreeWhileRunningStaysSilent;
var
  mCalls: Integer;
  mWatcher: TParentWatcher;
  mWatch: TStopwatch;
begin
  mCalls := 0;
  mWatcher := TParentWatcher.Create(TParentWatcher.CurrentProcessId,
    procedure
    begin
      Inc(mCalls);
    end);
  mWatch := TStopwatch.StartNew;
  mWatcher.Free;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 4 * TParentWatcher.cPollMs, IntToStr(mWatch.ElapsedMilliseconds));
  Assert.AreEqual(0, mCalls);
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxParentWatcherTests);
{$ENDIF}

end.
