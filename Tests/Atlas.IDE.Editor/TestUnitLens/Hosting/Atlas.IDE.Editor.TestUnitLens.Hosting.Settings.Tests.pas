unit Atlas.IDE.Editor.TestUnitLens.Hosting.Settings.Tests;

// Einstellungen der Anzeige der Testunit über einer Unit, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TTestUnitLensSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.TestUnitLens.Hosting.Settings;

{ TTestUnitLensSettingsTests }

procedure TTestUnitLensSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasTestUnitLensValues>.Faults(TAtlasTestUnitLensSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestUnitLensSettingsTests);

end.
