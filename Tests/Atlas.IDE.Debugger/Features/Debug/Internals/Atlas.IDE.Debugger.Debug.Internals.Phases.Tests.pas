unit Atlas.IDE.Debugger.Debug.Internals.Phases.Tests;

// Tests für die Phasen einer Debug-Sitzung (#517 und folgende): Prozess startet, hält, läuft weiter, endet,
// Thread wechselt; verzögert gemeldeter Halt, eigene Auswertungen, Filter, Zuhörer, Laufzeit vor einem Halt (#579). Der
// Debugger der IDE ist durch TAtlasDebugTargetFake ersetzt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Session,
  Atlas.IDE.Debugger.Debug.Internals.Phases,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.Tests.DebugTargetFake;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugPhasesTests = class
  private
    FTarget: TAtlasDebugTargetFake;
    FTargetRef: IAtlasDebugTarget;
    FPhases: TAtlasDebugPhases;
    FLog: TAtlasDebugListenerLog;
    FLogRef: IAtlasDebugListener;
    /// <summary>Stand der gefälschten Uhr in Mikrosekunden.</summary>
    FNow: Int64;
    procedure UseClock;
    /// <summary>Zuletzt gezählter Halt.</summary>
    function Current: TAtlasDebugStopId;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StartedOnlyForFirstProcess;
    [Test]
    procedure EndedAfterLastProcess;
    [Test]
    procedure StopReportedOnTick;
    [Test]
    procedure StopKindFollowsState;
    [Test]
    procedure ResumedOnlyAfterStop;
    [Test]
    procedure StopDroppedWhenRunningBeforeTick;
    [Test]
    procedure NewerStopReportedOnce;
    [Test]
    procedure StopWithoutThreadDropped;
    [Test]
    procedure ThreadSwitchKeepsStop;
    [Test]
    procedure StopInOtherThreadCountsAgain;
    [Test]
    procedure InternalChangesIgnored;
    [Test]
    procedure CallStopCaughtUp;
    [Test]
    procedure CallStopWaitsForLastInternal;
    [Test]
    procedure NothingToCatchUp;
    [Test]
    procedure FilterHandlesStop;
    [Test]
    procedure FilterDeclinesStop;
    [Test]
    procedure NamedFiltersAskedInTurn;
    [Test]
    procedure FailingListenerDoesNotStopOthers;
    [Test]
    procedure RemovedListenerNotCalled;
    [Test]
    procedure AttachTakesDebuggerState;
    [Test]
    procedure ResetForgetsListeners;
    [Test]
    procedure NewSessionRestartsStopCount;
    [Test]
    procedure SessionNumberChangesPerSession;
    [Test]
    procedure FirstStopsOfTwoSessionsDiffer;
    [Test]
    procedure RunTimeCountsOnlyRunning;
    [Test]
    procedure FilteredStopKeepsCounting;
    [Test]
    procedure InternalRunsDoNotCount;
    [Test]
    procedure RunTimeWithoutClockIsZero;
    /// <summary>Der erste Halt nach einem Schritt beendet ihn, der nächste nicht mehr; auch bei einem Schritt als
    /// Start.</summary>
    [Test]
    procedure StepEndsAtNextStop;
  end;

implementation

uses
  System.SysUtils;

type
  /// <summary>Zuhörer, dessen DebugStopped scheitert.</summary>
  TFailingListener = class(TAtlasDebugListenerLog)
  public
    procedure DebugStopped(AStop: TAtlasDebugStop); override;
  end;

  /// <summary>Zuhörer, der beim Start einen anderen abmeldet.</summary>
  TRemovingListener = class(TAtlasDebugListenerLog)
  private
    FPhases: TAtlasDebugPhases;
    FOther: IAtlasDebugListener;
  public
    constructor Create(APhases: TAtlasDebugPhases; const AOther: IAtlasDebugListener);
    destructor Destroy; override;
    procedure DebugStarted; override;
  end;

{ TFailingListener }

procedure TFailingListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  raise EAtlasDebugListenerFault.Create('Zuhörer scheitert');
end;

{ TRemovingListener }

constructor TRemovingListener.Create(APhases: TAtlasDebugPhases; const AOther: IAtlasDebugListener);
begin
  inherited Create;
  FPhases := APhases;
  FOther := AOther;
end;

destructor TRemovingListener.Destroy;
begin
  FOther := nil;
  inherited Destroy;
end;

procedure TRemovingListener.DebugStarted;
begin
  inherited DebugStarted;
  FPhases.RemoveListener(FOther);
end;

{ TAtlasDebugPhasesTests }

procedure TAtlasDebugPhasesTests.Setup;
begin
  FTarget := TAtlasDebugTargetFake.Create;
  FTargetRef := FTarget;
  FPhases := TAtlasDebugPhases.Create(FTargetRef);
  FTarget.Connect(FPhases);
  FLog := TAtlasDebugListenerLog.Create;
  FLogRef := FLog;
  FPhases.AddListener(FLogRef);
end;

procedure TAtlasDebugPhasesTests.TearDown;
begin
  FTarget.Connect(nil);
  FPhases.Clock := nil;
  FreeAndNil(FPhases);
  FLogRef := nil;
  FLog := nil;
  FTargetRef := nil;
  FTarget := nil;
end;

procedure TAtlasDebugPhasesTests.StartedOnlyForFirstProcess;
begin
  FTarget.Launch;
  FTarget.Launch;
  Assert.AreEqual('Started', FLog.Text);
  Assert.IsTrue(FPhases.Active);
end;

procedure TAtlasDebugPhasesTests.EndedAfterLastProcess;
begin
  FTarget.Launch;
  FTarget.Launch;
  FTarget.Terminate;
  Assert.AreEqual('Started', FLog.Text);
  Assert.IsTrue(FPhases.Active);
  FTarget.Terminate;
  Assert.AreEqual('Started,Ended', FLog.Text);
  Assert.IsFalse(FPhases.Active);
end;

procedure TAtlasDebugPhasesTests.StopReportedOnTick;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  // Im Notifier selbst wird nichts gemeldet, erst beim Tick danach.
  Assert.AreEqual('Started', FLog.Text);
  Assert.AreEqual(1, FTarget.TickRequests);
  Assert.AreEqual(1, FPhases.StopCount);
  Assert.IsTrue(FPhases.Stopped);
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused', FLog.Text);
end;

procedure TAtlasDebugPhasesTests.StopKindFollowsState;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Exception, 7);
  FTarget.Tick;
  FTarget.Proceed;
  FTarget.Stop(TAtlasDebugProcessState.Fault, 7);
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Exception,Resumed,Stopped:Fault', FLog.Text);
  Assert.AreEqual(2, FPhases.StopCount);
end;

procedure TAtlasDebugPhasesTests.ResumedOnlyAfterStop;
begin
  FTarget.Launch;
  FTarget.Proceed;
  Assert.AreEqual('Started', FLog.Text);
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  FTarget.Proceed;
  FTarget.Proceed;
  Assert.AreEqual('Started,Stopped:Paused,Resumed', FLog.Text);
  Assert.IsFalse(FPhases.Stopped);
end;

procedure TAtlasDebugPhasesTests.StopDroppedWhenRunningBeforeTick;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Proceed;
  FTarget.Tick;
  // Der Halt ist beim Tick vorbei: kein Halt, nur das Weiterlaufen.
  Assert.AreEqual('Started,Resumed', FLog.Text);
end;

procedure TAtlasDebugPhasesTests.NewerStopReportedOnce;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Stop(TAtlasDebugProcessState.Exception, 7);
  Assert.AreEqual(2, FTarget.TickRequests);
  FTarget.Tick;
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Exception', FLog.Text);
  Assert.AreEqual(2, FPhases.StopCount);
end;

procedure TAtlasDebugPhasesTests.StopWithoutThreadDropped;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 0);
  FTarget.Tick;
  Assert.AreEqual('Started', FLog.Text);
  Assert.IsTrue(FPhases.Stopped);
end;

procedure TAtlasDebugPhasesTests.ThreadSwitchKeepsStop;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  // Anderer Thread im selben Halt (Fenster Threads der IDE): derselbe Halt, keine neue Nummer.
  FTarget.SelectThread(9);
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused', FLog.Text);
  Assert.AreEqual(1, FPhases.StopCount);
end;

procedure TAtlasDebugPhasesTests.StopInOtherThreadCountsAgain;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  FTarget.Proceed;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 9);
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused,Resumed,Stopped:Paused', FLog.Text);
  Assert.AreEqual(2, FPhases.StopCount);
end;

procedure TAtlasDebugPhasesTests.InternalChangesIgnored;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  // Eine Auswertung lässt den Prozess kurz laufen und hält wieder an.
  FPhases.BeginInternal;
  FTarget.Proceed;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FPhases.EndInternal;
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused', FLog.Text);
  Assert.AreEqual(1, FPhases.StopCount);
  Assert.AreEqual(1, FTarget.TickRequests);
  // Ein EndInternal zu viel schadet nicht.
  FPhases.EndInternal;
  FTarget.Proceed;
  Assert.AreEqual('Started,Stopped:Paused,Resumed', FLog.Text);
end;

procedure TAtlasDebugPhasesTests.CallStopCaughtUp;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  // Der Aufruf einer Auswertung löst eine Exception aus: Das Programm steht jetzt dort.
  FPhases.BeginInternal;
  FTarget.Proceed;
  FTarget.Stop(TAtlasDebugProcessState.Exception, 7);
  FPhases.EndInternal;
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused', FLog.Text);
  FPhases.CatchUpStop;
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused,Stopped:Exception', FLog.Text);
  Assert.AreEqual(2, FPhases.StopCount);
  // Nur einmal.
  FPhases.CatchUpStop;
  FTarget.Tick;
  Assert.AreEqual(2, FPhases.StopCount);
end;

procedure TAtlasDebugPhasesTests.CallStopWaitsForLastInternal;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  FPhases.BeginInternal;
  FPhases.BeginInternal;
  FTarget.Proceed;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FPhases.EndInternal;
  FPhases.CatchUpStop;
  Assert.AreEqual(1, FPhases.StopCount);
  FPhases.EndInternal;
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused,Stopped:Paused', FLog.Text);
  Assert.AreEqual(2, FPhases.StopCount);
end;

procedure TAtlasDebugPhasesTests.NothingToCatchUp;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  // Ohne Zustandswechsel.
  FPhases.BeginInternal;
  FPhases.EndInternal;
  FPhases.CatchUpStop;
  Assert.AreEqual(1, FPhases.StopCount);
  // Der Aufruf läuft noch: Sein Halt meldet sich selbst.
  FPhases.BeginInternal;
  FTarget.Proceed;
  FPhases.EndInternal;
  FPhases.CatchUpStop;
  Assert.AreEqual(1, FPhases.StopCount);
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.AreEqual(2, FPhases.StopCount);
  // Verdeckt, danach läuft das Programm weiter: Der Halt ist vorbei.
  FPhases.BeginInternal;
  FTarget.Proceed;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FPhases.EndInternal;
  FTarget.Proceed;
  FPhases.CatchUpStop;
  Assert.AreEqual(2, FPhases.StopCount);
end;

procedure TAtlasDebugPhasesTests.FilterHandlesStop;
var
  mTarget: TAtlasDebugTargetFake;
  mSeen: TAtlasDebugStop;
begin
  mTarget := FTarget;
  mSeen := TAtlasDebugStop.Fault;
  FPhases.SetStopFilter(
    function(AStop: TAtlasDebugStop): Boolean
    begin
      mSeen := AStop;
      mTarget.Proceed;
      Result := True;
    end);
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  // Erledigt: weder der Halt noch das Weiterlaufen erreichen die Zuhörer.
  Assert.AreEqual('Started', FLog.Text);
  Assert.AreEqual<TAtlasDebugStop>(TAtlasDebugStop.Paused, mSeen);
  Assert.IsFalse(FPhases.Stopped);
  FPhases.SetStopFilter(nil);
end;

procedure TAtlasDebugPhasesTests.FilterDeclinesStop;
begin
  FPhases.SetStopFilter(
    function(AStop: TAtlasDebugStop): Boolean
    begin
      Result := False;
    end);
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Exception, 7);
  FTarget.Tick;
  FTarget.Proceed;
  Assert.AreEqual('Started,Stopped:Exception,Resumed', FLog.Text);
  FPhases.SetStopFilter(nil);
end;

procedure TAtlasDebugPhasesTests.NamedFiltersAskedInTurn;
var
  mTarget: TAtlasDebugTargetFake;
  mAsked: string;
begin
  mTarget := FTarget;
  mAsked := '';
  FPhases.SetStopFilter(
    function(AStop: TAtlasDebugStop): Boolean
    begin
      mAsked := mAsked + 'A';
      Result := False;
    end);
  FPhases.SetNamedStopFilter('Werte',
    function(AStop: TAtlasDebugStop): Boolean
    begin
      mAsked := mAsked + 'B';
      mTarget.Proceed;
      Result := True;
    end);
  Assert.AreEqual(2, FPhases.StopFilterCount);
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  // Der erste lehnt ab, der zweite erledigt den Halt: Die Zuhörer erfahren nichts.
  Assert.AreEqual('AB', mAsked);
  Assert.AreEqual('Started', FLog.Text);
  // Ohne den zweiten erreicht der nächste Halt die Zuhörer.
  FPhases.SetNamedStopFilter('Werte', nil);
  Assert.AreEqual(1, FPhases.StopFilterCount);
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused', FLog.Text);
  FPhases.SetStopFilter(nil);
  Assert.AreEqual(0, FPhases.StopFilterCount);
  mAsked := '';
end;

procedure TAtlasDebugPhasesTests.FailingListenerDoesNotStopOthers;
var
  mFailing: IAtlasDebugListener;
  mLast: TAtlasDebugListenerLog;
  mLastRef: IAtlasDebugListener;
begin
  mFailing := TFailingListener.Create;
  mLast := TAtlasDebugListenerLog.Create;
  mLastRef := mLast;
  FPhases.RemoveListener(FLogRef);
  FPhases.AddListener(mFailing);
  FPhases.AddListener(mLastRef);
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.AreEqual('Started,Stopped:Paused', mLast.Text);
  Assert.AreEqual(1, FTarget.Errors);
end;

procedure TAtlasDebugPhasesTests.RemovedListenerNotCalled;
var
  mRemoving: IAtlasDebugListener;
begin
  FPhases.RemoveListener(FLogRef);
  mRemoving := TRemovingListener.Create(FPhases, FLogRef);
  FPhases.AddListener(mRemoving);
  FPhases.AddListener(FLogRef);
  Assert.AreEqual(2, FPhases.ListenerCount);
  FTarget.Launch;
  Assert.AreEqual('', FLog.Text);
  Assert.AreEqual(1, FPhases.ListenerCount);
end;

procedure TAtlasDebugPhasesTests.AttachTakesDebuggerState;
begin
  // Notifier erst angemeldet, während schon ein Prozess angehalten ist.
  FTarget.Preset(1, TAtlasDebugProcessState.Stopped, 7);
  FPhases.Attach;
  Assert.IsTrue(FPhases.Active);
  Assert.IsTrue(FPhases.Stopped);
  FTarget.Proceed;
  FTarget.Terminate;
  Assert.AreEqual('Resumed,Ended', FLog.Text);
end;

procedure TAtlasDebugPhasesTests.ResetForgetsListeners;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  FPhases.Reset;
  Assert.AreEqual(0, FPhases.ListenerCount);
  Assert.IsFalse(FPhases.Active);
  Assert.IsFalse(FPhases.Stopped);
  Assert.AreEqual(1, FPhases.StopCount);
  FTarget.Proceed;
  Assert.AreEqual('Started,Stopped:Paused', FLog.Text);
end;

procedure TAtlasDebugPhasesTests.NewSessionRestartsStopCount;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  FTarget.Terminate;
  FTarget.Launch;
  Assert.AreEqual(0, FPhases.StopCount);
  Assert.IsFalse(FPhases.Stopped);
  Assert.AreEqual('Started,Stopped:Paused,Ended,Started', FLog.Text);
end;

procedure TAtlasDebugPhasesTests.UseClock;
begin
  FNow := 1000;
  FPhases.Clock :=
    function: Int64
    begin
      Result := FNow;
    end;
end;

procedure TAtlasDebugPhasesTests.SessionNumberChangesPerSession;
var
  mFirst: Integer;
begin
  FTarget.Launch;
  mFirst := FPhases.SessionNumber;
  Assert.AreNotEqual(0, mFirst, '0 nur vor der ersten Sitzung');
  FTarget.Launch;
  FTarget.Terminate;
  Assert.AreEqual(mFirst, FPhases.SessionNumber, 'weiterer Prozess derselben Sitzung');
  FTarget.Terminate;
  FTarget.Launch;
  Assert.AreNotEqual(mFirst, FPhases.SessionNumber, 'neue Sitzung');
  mFirst := FPhases.SessionNumber;
  FPhases.Attach;
  Assert.AreNotEqual(mFirst, FPhases.SessionNumber, 'Notifier neu angemeldet: Sitzungen können fehlen');
end;

procedure TAtlasDebugPhasesTests.FirstStopsOfTwoSessionsDiffer;
var
  mException, mNow: TAtlasDebugStopId;
begin
  // Sitzung A hält zuerst wegen einer Exception, Sitzung B zuerst an einem Haltepunkt: beide Halt Nummer 1.
  mException := Default(TAtlasDebugStopId);
  Assert.IsFalse(mException.Same(mException), 'noch kein Halt gemerkt');
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Exception, 7);
  FTarget.Tick;
  mException := TAtlasDebugStopId.Create(FPhases.SessionNumber, FPhases.StopCount);
  mNow := TAtlasDebugStopId.Create(FPhases.SessionNumber, FPhases.StopCount);
  Assert.IsTrue(mException.Same(mNow), 'derselbe Halt');
  FTarget.Terminate;
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  mNow := TAtlasDebugStopId.Create(FPhases.SessionNumber, FPhases.StopCount);
  Assert.AreEqual(mException.Stop, mNow.Stop, 'gleiche Nummer');
  Assert.IsFalse(mException.Same(mNow), 'andere Sitzung');
end;

procedure TAtlasDebugPhasesTests.RunTimeCountsOnlyRunning;
begin
  UseClock;
  FTarget.Launch;
  FNow := FNow + 200000;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  // Zeit bis zum Tick zählt nicht mehr: Der Prozess steht schon.
  FNow := FNow + 15000;
  FTarget.Tick;
  Assert.AreEqual<Int64>(200000, FPhases.RunTimeBeforeStop);
  // Angehalten verbrachte Zeit zählt nicht.
  FNow := FNow + 5000000;
  FTarget.Proceed;
  FNow := FNow + 1500;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.AreEqual<Int64>(1500, FPhases.RunTimeBeforeStop);
end;

procedure TAtlasDebugPhasesTests.FilteredStopKeepsCounting;
var
  mTarget: TAtlasDebugTargetFake;
  mHandle: Boolean;
begin
  UseClock;
  mTarget := FTarget;
  mHandle := True;
  FPhases.SetStopFilter(
    function(AStop: TAtlasDebugStop): Boolean
    begin
      Result := mHandle;
      if Result then
      begin
        mTarget.Proceed;
      end;
    end);
  FTarget.Launch;
  FNow := FNow + 300;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  // Der Filter setzt erst nach einer Weile fort; diese Zeit zählt nicht.
  FNow := FNow + 900;
  FTarget.Tick;
  FNow := FNow + 400;
  mHandle := False;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.AreEqual<Int64>(700, FPhases.RunTimeBeforeStop);
  FPhases.SetStopFilter(nil);
end;

procedure TAtlasDebugPhasesTests.InternalRunsDoNotCount;
begin
  UseClock;
  FTarget.Launch;
  FNow := FNow + 100;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  // Eine Auswertung lässt den Prozess kurz laufen.
  FPhases.BeginInternal;
  FTarget.Proceed;
  FNow := FNow + 70000;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FPhases.EndInternal;
  FTarget.Proceed;
  FNow := FNow + 250;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.AreEqual<Int64>(250, FPhases.RunTimeBeforeStop);
end;

procedure TAtlasDebugPhasesTests.RunTimeWithoutClockIsZero;
begin
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.AreEqual<Int64>(0, FPhases.RunTimeBeforeStop);
end;

function TAtlasDebugPhasesTests.Current: TAtlasDebugStopId;
begin
  Result := TAtlasDebugStopId.Create(FPhases.SessionNumber, FPhases.StopCount);
end;

procedure TAtlasDebugPhasesTests.StepEndsAtNextStop;
var
  mStep: TAtlasDebugStopId;
begin
  // „Bis zum Cursor“ startet das Programm.
  mStep := Current.StepEnd(FPhases.Active);
  Assert.IsFalse(Current.Same(mStep), 'noch kein Halt');
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.IsTrue(Current.Same(mStep), 'erster Halt der neuen Sitzung');
  FTarget.Proceed;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.IsFalse(Current.Same(mStep), 'mit Weiter hierher');
  mStep := Current.StepEnd(FPhases.Active);
  Assert.IsFalse(Current.Same(mStep), 'der Schritt läuft erst los');
  FTarget.Proceed;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.IsTrue(Current.Same(mStep));
  mStep := Current.StepEnd(FPhases.Active);
  FTarget.Terminate;
  FTarget.Launch;
  FTarget.Stop(TAtlasDebugProcessState.Stopped, 7);
  FTarget.Tick;
  Assert.IsFalse(Current.Same(mStep), 'der Schritt gehörte zur vorigen Sitzung');
end;

end.
