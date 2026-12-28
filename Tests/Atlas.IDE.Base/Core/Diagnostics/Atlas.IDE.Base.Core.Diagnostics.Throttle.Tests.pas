/// <summary>Bremse einer Funktion mit eigenem Takt (#4009): Stufen, Rückkehr zum normalen Takt und Suche in der
/// Registry.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.Throttle.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.Throttle;

type
  [TestFixture]
  TAtlasTickThrottleTests = class
  private
    FThrottle: IAtlasThrottle;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RunsAtItsNormalPaceAtFirst;
    [Test]
    procedure FirstLevelDoublesThePace;
    [Test]
    procedure SecondLevelMakesItFourTimesSlower;
    /// <summary>Längere Arbeit einer Funktion (etwa das volle Neulesen alle 3 s) streckt sich im selben Maß.</summary>
    [Test]
    procedure OtherIntervalsStretchAlike;
    [Test]
    procedure NormalEndsTheBrake;
    /// <summary>Eine Stufe außerhalb von 1 bis cMaxLevel gilt als die nächste gültige; 0 ist der normale Takt.
    /// </summary>
    [Test]
    procedure LevelsAreLimited;
    [Test]
    procedure RegistryFindsTheThrottleOfAFeature;
    [Test]
    procedure WithoutContractNothingIsFound;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Diagnostics.Throttle;

const
  cNormalMs = 200;
  cFullMs = 3000;

{ TAtlasTickThrottleTests }

procedure TAtlasTickThrottleTests.Setup;
begin
  FThrottle := TAtlasTickThrottle.Create(TAtlasFeature.DesignerBar, cNormalMs);
end;

procedure TAtlasTickThrottleTests.TearDown;
begin
  FThrottle := nil;
end;

procedure TAtlasTickThrottleTests.RunsAtItsNormalPaceAtFirst;
begin
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.DesignerBar, FThrottle.Feature);
  Assert.AreEqual(200, FThrottle.NormalMs);
  Assert.AreEqual(200, FThrottle.TickMs);
  Assert.AreEqual(200, FThrottle.Stretched(cNormalMs));
end;

procedure TAtlasTickThrottleTests.FirstLevelDoublesThePace;
begin
  FThrottle.Slow(1);
  Assert.AreEqual(400, FThrottle.Stretched(cNormalMs));
  Assert.AreEqual(400, FThrottle.TickMs);
end;

procedure TAtlasTickThrottleTests.SecondLevelMakesItFourTimesSlower;
begin
  FThrottle.Slow(2);
  Assert.AreEqual(800, FThrottle.Stretched(cNormalMs));
  Assert.AreEqual(200, FThrottle.NormalMs, 'der normale Takt bleibt bekannt');
end;

procedure TAtlasTickThrottleTests.OtherIntervalsStretchAlike;
begin
  FThrottle.Slow(2);
  Assert.AreEqual(12000, FThrottle.Stretched(cFullMs));
end;

procedure TAtlasTickThrottleTests.NormalEndsTheBrake;
begin
  FThrottle.Slow(2);
  FThrottle.Normal;
  Assert.AreEqual(200, FThrottle.Stretched(cNormalMs));
end;

procedure TAtlasTickThrottleTests.LevelsAreLimited;
begin
  FThrottle.Slow(9);
  Assert.AreEqual(800, FThrottle.Stretched(cNormalMs));
  FThrottle.Slow(0);
  Assert.AreEqual(200, FThrottle.Stretched(cNormalMs));
  FThrottle.Slow(-1);
  Assert.AreEqual(200, FThrottle.Stretched(cNormalMs));
end;

procedure TAtlasTickThrottleTests.RegistryFindsTheThrottleOfAFeature;
var
  mRegistry: IAtlasModuleRegistry;
  mOther: IAtlasThrottle;
  mFirst, mSecond: IAtlasRegistration;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mOther := TAtlasTickThrottle.Create(TAtlasFeature.UnitRelations, cNormalMs);
  mFirst := mRegistry.Provide(IAtlasThrottle, mOther);
  mSecond := mRegistry.Provide(IAtlasThrottle, FThrottle);
  Assert.IsTrue(TAtlasTickThrottle.Find(mRegistry, TAtlasFeature.DesignerBar) = FThrottle);
  mSecond.Revoke;
  Assert.IsTrue(TAtlasTickThrottle.Find(mRegistry, TAtlasFeature.DesignerBar) = nil, 'nach dem Abmelden');
  mFirst.Revoke;
end;

procedure TAtlasTickThrottleTests.WithoutContractNothingIsFound;
var
  mRegistry: IAtlasModuleRegistry;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  Assert.IsTrue(TAtlasTickThrottle.Find(mRegistry, TAtlasFeature.DesignerBar) = nil);
  Assert.IsTrue(TAtlasTickThrottle.Find(nil, TAtlasFeature.DesignerBar) = nil, 'ohne Registry');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTickThrottleTests);

end.
