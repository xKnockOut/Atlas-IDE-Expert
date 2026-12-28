unit Atlas.IDE.Editor.Hover.Hosting.Settings.Tests;

// Einstellungen des Hovers (hover.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  THoverSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Hover.Hosting.Settings;

{ THoverSettingsTests }

procedure THoverSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasHoverValues>.Faults(TAtlasHoverSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(THoverSettingsTests);

end.
