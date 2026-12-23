unit Core.DocBrowser.TreeJob.Tests;

// Baum des Doku-Fensters im Hintergrund (#2430): erst Pending, dann Fresh; neuer Schlüssel liefert den alten Baum
// als Stale und rechnet neu, ein anderer Umfang (anderes Projekt) nicht; ein Fehler kommt einmal; Freigeben bricht
// die laufende Rechnung ab.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocTreeJobTests = class
  public
    /// <summary>Ohne Ergebnis: Pending und Rechnung im Hintergrund; danach Fresh ohne neue Rechnung.</summary>
    [Test]
    procedure PendingThenFresh;
    /// <summary>Anderer Schlüssel: alter Baum als Stale, neue Rechnung; danach Fresh.</summary>
    [Test]
    procedure NewKeyGivesStaleAndRecomputes;
    /// <summary>Anderer Umfang (anderes Projekt geöffnet): kein alter Baum, sondern Pending; danach Fresh.</summary>
    [Test]
    procedure OtherScopeGivesPending;
    /// <summary>Gescheiterte Rechnung: einmal EDocTreeJob, danach wird neu gerechnet.</summary>
    [Test]
    procedure ErrorComesOnce;
    /// <summary>Freigeben während der Rechnung: ACancelled meldet True, Free wartet auf den Arbeiter.</summary>
    [Test]
    procedure FreeCancelsRunningJob;
    /// <summary>Stop bricht die Rechnung ab und wartet; Take danach liefert Pending, ohne zu rechnen.</summary>
    [Test]
    procedure StopEndsJobAndStartsNone;
    /// <summary>Peek liefert dasselbe wie Take, startet aber nie eine Rechnung.</summary>
    [Test]
    procedure PeekNeverStarts;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  Core.DocBrowser.TreeJob;

/// <summary>Rechnung, die AJson liefert.</summary>
function Fixed(const AJson: string): TDocTreeCompute;
var
  mJson: string;
begin
  mJson := AJson;
  Result :=
    function(const ACancelled: TFunc<Boolean>): string
    begin
      Result := mJson;
    end;
end;

function Failing: TDocTreeCompute;
begin
  Result :=
    function(const ACancelled: TFunc<Boolean>): string
    begin
      raise Exception.Create('kaputt');
    end;
end;

/// <summary>Rechnung, die AStarted setzt und wartet, bis sie abgebrochen wird; ASeen merkt den Abbruch.</summary>
function UntilCancelled(AStarted: TEvent; ASeen: PBoolean): TDocTreeCompute;
begin
  Result :=
    function(const ACancelled: TFunc<Boolean>): string
    begin
      AStarted.SetEvent;
      while not ACancelled() do
      begin
        Sleep(1);
      end;
      ASeen^ := True;
      Result := '{}';
    end;
end;

procedure TDocTreeJobTests.PeekNeverStarts;
var
  mJob: TDocTreeJob;
  mOutcome: TDocTreeOutcome;
begin
  mJob := TDocTreeJob.Create;
  try
    Assert.AreEqual(Ord(TDocTreeState.Pending), Ord(mJob.Peek('s', 'a').State));
    Assert.AreEqual(0, mJob.Jobs);
    mJob.Take('s', 'a', Fixed('{"alt":1}'));
    mJob.WaitIdle;
    mOutcome := mJob.Peek('s', 'a');
    Assert.AreEqual(Ord(TDocTreeState.Fresh), Ord(mOutcome.State));
    Assert.AreEqual('{"alt":1}', mOutcome.Json);
    mOutcome := mJob.Peek('s', 'b');
    Assert.AreEqual(Ord(TDocTreeState.Stale), Ord(mOutcome.State));
    Assert.AreEqual('{"alt":1}', mOutcome.Json);
    Assert.AreEqual(Ord(TDocTreeState.Pending), Ord(mJob.Peek('t', 'b').State), 'anderer Umfang');
    Assert.AreEqual(1, mJob.Jobs);
  finally
    mJob.Free;
  end;
end;

procedure TDocTreeJobTests.PendingThenFresh;
var
  mJob: TDocTreeJob;
  mOutcome: TDocTreeOutcome;
begin
  mJob := TDocTreeJob.Create;
  try
    mOutcome := mJob.Take('s', 'a', Fixed('{"units":[]}'));
    Assert.AreEqual(Ord(TDocTreeState.Pending), Ord(mOutcome.State));
    Assert.AreEqual('', mOutcome.Json);
    mJob.WaitIdle;
    mOutcome := mJob.Take('s', 'a', Fixed('{"anders":1}'));
    Assert.AreEqual(Ord(TDocTreeState.Fresh), Ord(mOutcome.State));
    Assert.AreEqual('{"units":[]}', mOutcome.Json);
    Assert.AreEqual(1, mJob.Jobs);
  finally
    mJob.Free;
  end;
end;

procedure TDocTreeJobTests.NewKeyGivesStaleAndRecomputes;
var
  mJob: TDocTreeJob;
  mOutcome: TDocTreeOutcome;
begin
  mJob := TDocTreeJob.Create;
  try
    mJob.Take('s', 'a', Fixed('{"alt":1}'));
    mJob.WaitIdle;
    mOutcome := mJob.Take('s', 'b', Fixed('{"neu":1}'));
    Assert.AreEqual(Ord(TDocTreeState.Stale), Ord(mOutcome.State));
    Assert.AreEqual('{"alt":1}', mOutcome.Json);
    mJob.WaitIdle;
    mOutcome := mJob.Take('s', 'b', Fixed('{"anders":1}'));
    Assert.AreEqual(Ord(TDocTreeState.Fresh), Ord(mOutcome.State));
    Assert.AreEqual('{"neu":1}', mOutcome.Json);
    Assert.AreEqual(2, mJob.Jobs);
  finally
    mJob.Free;
  end;
end;

procedure TDocTreeJobTests.OtherScopeGivesPending;
var
  mJob: TDocTreeJob;
  mOutcome: TDocTreeOutcome;
begin
  mJob := TDocTreeJob.Create;
  try
    mJob.Take('ProjA', 'ProjA|1', Fixed('{"alt":1}'));
    mJob.WaitIdle;
    mOutcome := mJob.Take('ProjB', 'ProjB|1', Fixed('{"neu":1}'));
    Assert.AreEqual(Ord(TDocTreeState.Pending), Ord(mOutcome.State));
    Assert.AreEqual('', mOutcome.Json);
    mJob.WaitIdle;
    mOutcome := mJob.Take('ProjB', 'ProjB|1', Fixed('{"anders":1}'));
    Assert.AreEqual(Ord(TDocTreeState.Fresh), Ord(mOutcome.State));
    Assert.AreEqual('{"neu":1}', mOutcome.Json);
  finally
    mJob.Free;
  end;
end;

procedure TDocTreeJobTests.ErrorComesOnce;
var
  mJob: TDocTreeJob;
  mRaised: Boolean;
  mOutcome: TDocTreeOutcome;
begin
  mJob := TDocTreeJob.Create;
  try
    mJob.Take('s', 'a', Failing());
    mJob.WaitIdle;
    mRaised := False;
    try
      mJob.Take('s', 'a', Failing());
    except
      on E: EDocTreeJob do
      begin
        mRaised := True;
        Assert.AreEqual('kaputt', E.Message);
      end;
    end;
    Assert.IsTrue(mRaised);
    mOutcome := mJob.Take('s', 'a', Fixed('{}'));
    Assert.AreEqual(Ord(TDocTreeState.Pending), Ord(mOutcome.State));
    mJob.WaitIdle;
    Assert.AreEqual(2, mJob.Jobs);
  finally
    mJob.Free;
  end;
end;

procedure TDocTreeJobTests.FreeCancelsRunningJob;
var
  mJob: TDocTreeJob;
  mStarted: TEvent;
  mSeen: Boolean;
begin
  mSeen := False;
  mStarted := TEvent.Create(nil, True, False, '');
  try
    mJob := TDocTreeJob.Create;
    mJob.Take('s', 'a', UntilCancelled(mStarted, @mSeen));
    Assert.AreEqual(Ord(wrSignaled), Ord(mStarted.WaitFor(5000)));
    mJob.Free;
    Assert.IsTrue(mSeen);
  finally
    mStarted.Free;
  end;
end;

procedure TDocTreeJobTests.StopEndsJobAndStartsNone;
var
  mJob: TDocTreeJob;
  mStarted: TEvent;
  mSeen: Boolean;
begin
  mSeen := False;
  mJob := nil;
  mStarted := TEvent.Create(nil, True, False, '');
  try
    mJob := TDocTreeJob.Create;
    mJob.Take('s', 'a', UntilCancelled(mStarted, @mSeen));
    Assert.AreEqual(Ord(wrSignaled), Ord(mStarted.WaitFor(5000)));
    mJob.Stop;
    Assert.IsTrue(mSeen, 'Stop wartet auf den Arbeiter');
    mStarted.ResetEvent;
    Assert.AreEqual(Ord(TDocTreeState.Pending), Ord(mJob.Take('s', 'b', UntilCancelled(mStarted, @mSeen)).State));
    Assert.AreEqual(Ord(wrTimeout), Ord(mStarted.WaitFor(50)), 'keine neue Rechnung');
  finally
    mJob.Free;
    mStarted.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDocTreeJobTests);

end.
