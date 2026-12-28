unit Atlas.IDE.Build.Shell.Settings.Tests;

// Einstellungen zu Bau, Aufgaben und IDE-Dialogen, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TBuildShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Build.Shell.Settings;

{ TBuildShellSettingsTests }

procedure TBuildShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasBuildShellValues>.Faults(TAtlasBuildShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TBuildShellSettingsTests);

end.
