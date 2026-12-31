unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Settings.Tests;

// Einstellungen der Branch-Übersicht, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TBranchOverviewSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Settings;

{ TBranchOverviewSettingsTests }

procedure TBranchOverviewSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasBranchOverviewValues>.Faults(TAtlasBranchOverviewSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TBranchOverviewSettingsTests);

end.
