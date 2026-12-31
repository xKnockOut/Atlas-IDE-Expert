unit Atlas.IDE.Tests.Testing.Internals.Settings.Tests;

// Einstellungen der Tests (tests.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TTestingSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Tests.Testing.Internals.Settings;

{ TTestingSettingsTests }

procedure TTestingSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasTestingValues>.Faults(TAtlasTestingSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestingSettingsTests);

end.
