unit Atlas.Plugin.Settings.Contract.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsContractTests = class
  public
    [Test]
    procedure ReassignedNamesTakeContractTargets;
    [Test]
    procedure ReassignedStyleFromContract;
  end;

implementation

uses
  Atlas.Plugin.Settings.Contract,
  Atlas.Plugin.Settings.Reassigned;

{ TAtlasSettingsContractTests }

procedure TAtlasSettingsContractTests.ReassignedNamesTakeContractTargets;
var
  mTargets: Atlas.Plugin.Settings.Contract.TAtlasReassignedTargets;
begin
  mTargets := [Atlas.Plugin.Settings.Contract.TAtlasReassignedTarget.Fields,
    Atlas.Plugin.Settings.Contract.TAtlasReassignedTarget.Locals];
  Assert.AreEqual('locals,fields', TAtlasReassignedNames.TargetsText(mTargets));
end;

procedure TAtlasSettingsContractTests.ReassignedStyleFromContract;
begin
  Assert.IsTrue(TAtlasReassignedNames.StyleOf('wavy') = Atlas.Plugin.Settings.Contract.TAtlasReassignedStyle.Wavy);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsContractTests);

end.
