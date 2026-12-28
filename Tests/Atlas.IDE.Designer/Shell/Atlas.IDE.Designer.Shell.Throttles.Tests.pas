/// <summary>Bremsen des Moduls Designer (#4009): normale und gebremste Takte, Ende mit dem Modul.</summary>
unit Atlas.IDE.Designer.Shell.Throttles.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Designer.Forms.Contract.Throttles,
  Atlas.Tests.ThrottleBench;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerThrottlesTests = class
  private
    FBench: TThrottleBench;
    FThrottles: TAtlasDesignerThrottles;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NormalPaceOfEachFeature;
    [Test]
    procedure HangsSlowOnlyTheirFeature;
    [Test]
    procedure ThirdHangSwitchesOffAndEndsTheBrake;
    [Test]
    procedure ThrottlesLeaveWithTheModule;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Shell.Throttles;

{ TAtlasDesignerThrottlesTests }

procedure TAtlasDesignerThrottlesTests.Setup;
begin
  FBench := TThrottleBench.Create;
  FThrottles := ProvideDesignerThrottles(FBench.Scope);
end;

procedure TAtlasDesignerThrottlesTests.TearDown;
begin
  FThrottles := Default(TAtlasDesignerThrottles);
  FBench.Free;
end;

procedure TAtlasDesignerThrottlesTests.NormalPaceOfEachFeature;
begin
  Assert.AreEqual(200, FThrottles.Bar.TickMs);
  Assert.AreEqual(300, FThrottles.Structure.TickMs);
  Assert.AreEqual(1000, FThrottles.EventMap.TickMs);
end;

procedure TAtlasDesignerThrottlesTests.HangsSlowOnlyTheirFeature;
begin
  FBench.Hang(TAtlasFeature.DesignerBar);
  Assert.AreEqual(400, FThrottles.Bar.TickMs, 'erster Hänger der Leiste');
  FBench.Hang(TAtlasFeature.DesignerBar);
  Assert.AreEqual(800, FThrottles.Bar.TickMs, 'zweiter Hänger der Leiste');
  Assert.AreEqual(300, FThrottles.Structure.TickMs);
  FBench.Hang(TAtlasFeature.FormStructure);
  Assert.AreEqual(600, FThrottles.Structure.TickMs);
  Assert.AreEqual(6000, FThrottles.Structure.Stretched(3000), 'weitere Abstände der Struktur');
  FBench.Hang(TAtlasFeature.EventMap);
  Assert.AreEqual(2000, FThrottles.EventMap.TickMs);
end;

procedure TAtlasDesignerThrottlesTests.ThirdHangSwitchesOffAndEndsTheBrake;
begin
  FBench.Hang(TAtlasFeature.FormStructure);
  FBench.Hang(TAtlasFeature.FormStructure);
  FBench.Hang(TAtlasFeature.FormStructure);
  Assert.IsTrue(TAtlasGuard.Disabled(TAtlasFeature.FormStructure));
  Assert.IsFalse(TAtlasGuard.Disabled(TAtlasFeature.DesignerBar));
  Assert.AreEqual(300, FThrottles.Structure.TickMs);
end;

procedure TAtlasDesignerThrottlesTests.ThrottlesLeaveWithTheModule;
begin
  Assert.AreEqual(200, FBench.TickMs(TAtlasFeature.DesignerBar));
  FBench.UnregisterModule;
  Assert.AreEqual(0, FBench.TickMs(TAtlasFeature.DesignerBar));
  Assert.AreEqual(0, FBench.TickMs(TAtlasFeature.EventMap));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerThrottlesTests);

end.
