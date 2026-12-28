/// <summary>Bremse der Unit-Beziehungen (#4009): normaler und gebremster Takt, Ende mit dem Modul.</summary>
unit Atlas.IDE.Analysis.Shell.Throttles.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.Tests.ThrottleBench;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasAnalysisThrottlesTests = class
  private
    FBench: TThrottleBench;
    FThrottle: IAtlasThrottle;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HangsSlowTheUnitRelations;
    [Test]
    procedure NormalPaceAfterRelease;
    [Test]
    procedure ThrottleLeavesWithTheModule;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Analysis.Shell.Throttles;

{ TAtlasAnalysisThrottlesTests }

procedure TAtlasAnalysisThrottlesTests.Setup;
begin
  FBench := TThrottleBench.Create;
  FThrottle := ProvideUnitRelationsThrottle(FBench.Scope);
end;

procedure TAtlasAnalysisThrottlesTests.TearDown;
begin
  FThrottle := nil;
  FBench.Free;
end;

procedure TAtlasAnalysisThrottlesTests.HangsSlowTheUnitRelations;
begin
  Assert.AreEqual(250, FThrottle.TickMs);
  FBench.Hang(TAtlasFeature.UnitRelations);
  Assert.AreEqual(500, FThrottle.TickMs);
  FBench.Hang(TAtlasFeature.UnitRelations);
  Assert.AreEqual(1000, FThrottle.TickMs);
end;

procedure TAtlasAnalysisThrottlesTests.NormalPaceAfterRelease;
begin
  FBench.Hang(TAtlasFeature.UnitRelations);
  FBench.Guard.Release(TAtlasFeature.UnitRelations);
  Assert.AreEqual(250, FThrottle.TickMs);
end;

procedure TAtlasAnalysisThrottlesTests.ThrottleLeavesWithTheModule;
begin
  FBench.UnregisterModule;
  Assert.AreEqual(0, FBench.TickMs(TAtlasFeature.UnitRelations));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAnalysisThrottlesTests);

end.
