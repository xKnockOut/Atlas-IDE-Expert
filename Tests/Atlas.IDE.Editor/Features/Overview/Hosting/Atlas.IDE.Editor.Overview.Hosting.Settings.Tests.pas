unit Atlas.IDE.Editor.Overview.Hosting.Settings.Tests;

// Einstellungen von Übersichtsleiste und Minimap, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TOverviewSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Overview.Hosting.Settings;

{ TOverviewSettingsTests }

procedure TOverviewSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasOverviewValues>.Faults(TAtlasOverviewSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TOverviewSettingsTests);

end.
