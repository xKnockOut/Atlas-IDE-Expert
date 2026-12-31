unit Atlas.IDE.Build.Rebuild.Hosting.Ticker.Tests;

// Takt des sauberen Neubaus (#569): Jeder Takt ruft die Aktion einmal, das Anlegen allein ruft nichts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRebuildTickerTests = class
  public
    [Test]
    procedure EachTickCallsTheActionOnce;
  end;

implementation

uses
  Atlas.IDE.Build.Rebuild.Hosting.Ticker;

{ TAtlasRebuildTickerTests }

procedure TAtlasRebuildTickerTests.EachTickCallsTheActionOnce;
var
  mTicker: TAtlasIdeRebuildTicker;
  mCount: Integer;
begin
  mCount := 0;
  mTicker := TAtlasIdeRebuildTicker.Create(
    procedure
    begin
      Inc(mCount);
    end);
  try
    Assert.AreEqual(0, mCount, 'das Anlegen fragt noch nicht');
    mTicker.Tick(nil);
    mTicker.Tick(nil);
    Assert.AreEqual(2, mCount);
  finally
    mTicker.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRebuildTickerTests);

end.
