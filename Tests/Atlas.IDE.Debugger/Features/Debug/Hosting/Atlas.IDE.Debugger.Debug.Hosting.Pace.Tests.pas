unit Atlas.IDE.Debugger.Debug.Hosting.Pace.Tests;

// Takt der Debugger-Helfer: anfangs aus, ruft bei jedem Takt seine Aufgabe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugPaceTests = class
  public
    /// <summary>Der Takt ist angelegt, aber aus.</summary>
    [Test]
    procedure StartsDisabled;
    /// <summary>Jeder Takt ruft die Aufgabe.</summary>
    [Test]
    procedure TickCallsTask;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Pace;

{ TAtlasDebugPaceTests }

procedure TAtlasDebugPaceTests.StartsDisabled;
var
  mPace: TAtlasIdeDebugPace;
begin
  mPace := TAtlasIdeDebugPace.Create(250, nil);
  try
    Assert.IsFalse(mPace.Timer.Enabled);
    Assert.AreEqual(Int64(250), Int64(mPace.Timer.Interval));
  finally
    mPace.Free;
  end;
end;

procedure TAtlasDebugPaceTests.TickCallsTask;
var
  mPace: TAtlasIdeDebugPace;
  mCalls: Integer;
begin
  mCalls := 0;
  mPace := TAtlasIdeDebugPace.Create(250,
    procedure
    begin
      Inc(mCalls);
    end);
  try
    Assert.AreEqual(0, mCalls);
    mPace.Timer.OnTimer(mPace.Timer);
    mPace.Timer.OnTimer(mPace.Timer);
    Assert.AreEqual(2, mCalls);
  finally
    mPace.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugPaceTests);

end.
