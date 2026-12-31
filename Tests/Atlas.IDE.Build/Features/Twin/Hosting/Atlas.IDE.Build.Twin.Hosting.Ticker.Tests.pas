unit Atlas.IDE.Build.Twin.Hosting.Ticker.Tests;

// Zeitgeber des Bau-Zwillings (#2303). Die Takte ruft der Test selbst, eine Nachrichtenschleife läuft nicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinTickerTests = class
  public
    [Test]
    procedure RunsOnlyWhenEnabled;
    [Test]
    procedure TickCallsTheAction;
  end;

implementation

uses
  Atlas.IDE.Build.Twin.Hosting.Ticker;

{ TAtlasTwinTickerTests }

procedure TAtlasTwinTickerTests.RunsOnlyWhenEnabled;
var
  mTicker: TAtlasTwinTicker;
begin
  mTicker := TAtlasTwinTicker.Create(1000,
    procedure
    begin
    end);
  try
    Assert.IsFalse(mTicker.Enabled, 'anfangs steht er');
    mTicker.Enabled := True;
    Assert.IsTrue(mTicker.Enabled);
    mTicker.Enabled := False;
    Assert.IsFalse(mTicker.Enabled);
  finally
    mTicker.Free;
  end;
end;

procedure TAtlasTwinTickerTests.TickCallsTheAction;
var
  mTicker: TAtlasTwinTicker;
  mCalls: Integer;
begin
  mCalls := 0;
  mTicker := TAtlasTwinTicker.Create(1000,
    procedure
    begin
      Inc(mCalls);
    end);
  try
    mTicker.Tick;
    mTicker.Tick;
    Assert.AreEqual(2, mCalls);
  finally
    mTicker.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinTickerTests);

end.
