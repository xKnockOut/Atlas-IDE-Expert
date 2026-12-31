unit Atlas.IDE.Debugger.Debug.Internals.ThreadFreeze.Tests;

// Threads einfrieren (#852), geprüft an einem eigenen Thread, der zählt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasThreadFreezeTests = class
  public
    /// <summary>Eingefroren zählt der Thread nicht weiter, aufgetaut schon.</summary>
    [Test]
    procedure FrozenThreadStandsStill;
    /// <summary>Zweimal einfrieren zählt einmal; ThawAll taut alle auf.</summary>
    [Test]
    procedure FreezeTwiceCountsOnce;
    /// <summary>Die Freigabe taut auf, sonst stünde der Thread für immer.</summary>
    [Test]
    procedure ReleaseThaws;
    /// <summary>Einen unbekannten Thread friert Atlas nicht ein.</summary>
    [Test]
    procedure UnknownThreadFails;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Internals.ThreadFreeze;

const
  /// <summary>Längste Wartezeit, bis der Thread weiterzählt.</summary>
  cMoveTimeoutMs = 10000;
  /// <summary>So lange muss der Zähler stehen.</summary>
  cStandMs = 100;

type
  /// <summary>Zählt, bis er enden soll.</summary>
  TCounter = class(TThread)
  private
    FValue: Integer;
    /// <summary>Zählerstand.</summary>
    function Value: Integer;
  protected
    procedure Execute; override;
  public
    /// <summary>Startet gleich.</summary>
    constructor Create;
    /// <summary>Zählt der Thread innerhalb der Wartezeit weiter?</summary>
    function Moves: Boolean;
    /// <summary>Bleibt der Zähler stehen?</summary>
    function Stands: Boolean;
  end;

{ TCounter }

constructor TCounter.Create;
begin
  inherited Create(False);
end;

procedure TCounter.Execute;
begin
  while not Terminated do
  begin
    TInterlocked.Increment(FValue);
    Sleep(1);
  end;
end;

function TCounter.Value: Integer;
begin
  Result := TInterlocked.CompareExchange(FValue, 0, 0);
end;

function TCounter.Moves: Boolean;
var
  mStart: Integer;
  mWatch: TStopwatch;
begin
  mStart := Value;
  mWatch := TStopwatch.StartNew;
  while (Value = mStart) and (mWatch.ElapsedMilliseconds < cMoveTimeoutMs) do
  begin
    TThread.Sleep(1);
  end;
  Result := Value <> mStart;
end;

function TCounter.Stands: Boolean;
var
  mStart: Integer;
begin
  // SuspendThread wirkt verzögert: erst danach den Stand merken.
  TThread.Sleep(cStandMs);
  mStart := Value;
  TThread.Sleep(cStandMs);
  Result := Value = mStart;
end;

{ TAtlasThreadFreezeTests }

procedure TAtlasThreadFreezeTests.FrozenThreadStandsStill;
var
  mThread: TCounter;
  mFreeze: IAtlasDebugThreadFreeze;
begin
  mThread := TCounter.Create;
  try
    Assert.IsTrue(mThread.Moves, 'zählt');
    mFreeze := TAtlasDebugThreadFreeze.Create;
    Assert.IsTrue(mFreeze.Freeze(mThread.ThreadID));
    Assert.IsTrue(mFreeze.Frozen.Contains(mThread.ThreadID));
    Assert.IsTrue(mThread.Stands, 'eingefroren');
    Assert.IsTrue(mFreeze.Thaw(mThread.ThreadID));
    Assert.IsFalse(mFreeze.Thaw(mThread.ThreadID), 'schon aufgetaut');
    Assert.AreEqual(0, mFreeze.Count);
    Assert.IsTrue(mThread.Moves, 'aufgetaut');
  finally
    mFreeze := nil;
    mThread.Free;
  end;
end;

procedure TAtlasThreadFreezeTests.FreezeTwiceCountsOnce;
var
  mThread: TCounter;
  mFreeze: IAtlasDebugThreadFreeze;
begin
  mThread := TCounter.Create;
  try
    mFreeze := TAtlasDebugThreadFreeze.Create;
    Assert.IsTrue(mFreeze.Freeze(mThread.ThreadID));
    Assert.IsTrue(mFreeze.Freeze(mThread.ThreadID));
    Assert.AreEqual(1, mFreeze.Count);
    mFreeze.ThawAll;
    Assert.AreEqual(0, mFreeze.Count);
    Assert.IsTrue(mThread.Moves);
  finally
    mFreeze := nil;
    mThread.Free;
  end;
end;

procedure TAtlasThreadFreezeTests.ReleaseThaws;
var
  mThread: TCounter;
  mFreeze: IAtlasDebugThreadFreeze;
begin
  mThread := TCounter.Create;
  try
    mFreeze := TAtlasDebugThreadFreeze.Create;
    Assert.IsTrue(mFreeze.Freeze(mThread.ThreadID));
    mFreeze := nil;
    Assert.IsTrue(mThread.Moves);
  finally
    mFreeze := nil;
    mThread.Free;
  end;
end;

procedure TAtlasThreadFreezeTests.UnknownThreadFails;
var
  mFreeze: IAtlasDebugThreadFreeze;
begin
  mFreeze := TAtlasDebugThreadFreeze.Create;
  Assert.IsFalse(mFreeze.Freeze(0));
  Assert.AreEqual(0, mFreeze.Count);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasThreadFreezeTests);

end.
