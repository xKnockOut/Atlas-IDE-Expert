unit Atlas.IDE.SelfTest.Scenarios.Internals.HangMeter.Tests;

// Tests für den Prüfpunkt hang.max (#4013): Der längste Abstand zwischen zwei Takten des Ablaufs zählt, auch der
// gerade laufende; ein neuer Beginn vergisst die alten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioHangMeterTests = class
  public
    /// <summary>Der längste Abstand zwischen zwei Takten bleibt stehen, auch wenn danach kurze kommen.</summary>
    [Test]
    procedure KeepsTheLongestGap;
    /// <summary>Was seit dem letzten Takt vergangen ist, zählt schon mit.</summary>
    [Test]
    procedure CountsTheGapInProgress;
    /// <summary>Start beginnt neu.</summary>
    [Test]
    procedure StartForgetsEarlierGaps;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Internals.HangMeter;

{ TAtlasScenarioHangMeterTests }

procedure TAtlasScenarioHangMeterTests.KeepsTheLongestGap;
var
  mMeter: TAtlasScenarioHangMeter;
begin
  mMeter.Start(1000);
  mMeter.Beat(1100);
  mMeter.Beat(1900);
  mMeter.Beat(2000);
  Assert.IsTrue(mMeter.Value(2000).Ready);
  Assert.AreEqual('800', mMeter.Value(2000).Text);
end;

procedure TAtlasScenarioHangMeterTests.CountsTheGapInProgress;
var
  mMeter: TAtlasScenarioHangMeter;
begin
  mMeter.Start(0);
  mMeter.Beat(100);
  Assert.AreEqual('100', mMeter.Value(150).Text);
  Assert.AreEqual('400', mMeter.Value(500).Text);
end;

procedure TAtlasScenarioHangMeterTests.StartForgetsEarlierGaps;
var
  mMeter: TAtlasScenarioHangMeter;
begin
  mMeter.Start(0);
  mMeter.Beat(5000);
  mMeter.Start(5000);
  Assert.AreEqual('0', mMeter.Value(5000).Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioHangMeterTests);

end.
