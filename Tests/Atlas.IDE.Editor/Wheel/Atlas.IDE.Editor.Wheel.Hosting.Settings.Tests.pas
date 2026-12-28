unit Atlas.IDE.Editor.Wheel.Hosting.Settings.Tests;

// Einstellungen des Mausrads, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TWheelSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Wheel.Hosting.Settings;

{ TWheelSettingsTests }

procedure TWheelSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasWheelValues>.Faults(TAtlasWheelSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TWheelSettingsTests);

end.
