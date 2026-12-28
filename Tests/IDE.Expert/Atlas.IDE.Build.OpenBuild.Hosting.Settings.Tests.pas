unit Atlas.IDE.Build.OpenBuild.Hosting.Settings.Tests;

// Einstellungen für den Bau beim Öffnen (build.onOpen.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TBuildOnOpenSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Build.OpenBuild.Hosting.Settings;

{ TBuildOnOpenSettingsTests }

procedure TBuildOnOpenSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasBuildOnOpenValues>.Faults(TAtlasBuildOnOpenSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TBuildOnOpenSettingsTests);

end.
