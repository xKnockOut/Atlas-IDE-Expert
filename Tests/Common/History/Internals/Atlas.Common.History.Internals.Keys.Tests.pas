unit Atlas.Common.History.Internals.Keys.Tests;

// Tests der Kennungen von Ereignis und Ende einer Suche im Verlauf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  THistoryInternalsKeysTests = class
  public
    /// <summary>Jedes Ereignis hat seine eigene Kennung.</summary>
    [Test]
    procedure EventKeys;
    /// <summary>Beide Suchen nennen dasselbe Ende gleich.</summary>
    [Test]
    procedure StopKeysAgree;
  end;

implementation

uses
  Atlas.Common.History.Contract,
  Atlas.Common.History.Internals.Keys;

{ THistoryInternalsKeysTests }

procedure THistoryInternalsKeysTests.EventKeys;
begin
  Assert.AreEqual('changed', TSymbolHistory.EventKey(TSymbolEventKind.Changed));
  Assert.AreEqual('introduced', TSymbolHistory.EventKey(TSymbolEventKind.Introduced));
  Assert.AreEqual('renamed', TSymbolHistory.EventKey(TSymbolEventKind.Renamed));
  Assert.AreEqual('moved', TSymbolHistory.EventKey(TSymbolEventKind.Moved));
end;

procedure THistoryInternalsKeysTests.StopKeysAgree;
begin
  Assert.AreEqual('', TSymbolHistory.StopKey(TSymbolHistoryStop.None));
  Assert.AreEqual('', TSymbolHistory.StopKey(TTextHistoryStop.None));
  Assert.AreEqual('timeLimit', TSymbolHistory.StopKey(TSymbolHistoryStop.TimeLimit));
  Assert.AreEqual('timeLimit', TSymbolHistory.StopKey(TTextHistoryStop.TimeLimit));
  Assert.AreEqual('noHistory', TSymbolHistory.StopKey(TSymbolHistoryStop.NoHistory));
end;

initialization
  TDUnitX.RegisterTestFixture(THistoryInternalsKeysTests);

end.
