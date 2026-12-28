unit Atlas.IDE.VersionControl.Branching.Hosting.Settings.Tests;

// Einstellungen zum Anlegen von Branches, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TBranchingSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.VersionControl.Branching.Hosting.Settings;

{ TBranchingSettingsTests }

procedure TBranchingSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasBranchingValues>.Faults(TAtlasBranchingSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TBranchingSettingsTests);

end.
