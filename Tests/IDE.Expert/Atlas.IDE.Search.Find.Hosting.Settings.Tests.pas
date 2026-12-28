unit Atlas.IDE.Search.Find.Hosting.Settings.Tests;

// Einstellungen der Suche in Dateien (search.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TFindSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Search.Find.Hosting.Settings;

{ TFindSettingsTests }

procedure TFindSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasFindValues>.Faults(TAtlasFindSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TFindSettingsTests);

end.
