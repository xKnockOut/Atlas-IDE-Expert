unit Atlas.IDE.Tests.Shell.Settings.Tests;

// Einstellungen der Tests, gelesen in der Shell, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TTestsShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Tests.Shell.Settings;

{ TTestsShellSettingsTests }

procedure TTestsShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasTestsShellValues>.Faults(TAtlasTestsShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestsShellSettingsTests);

end.
