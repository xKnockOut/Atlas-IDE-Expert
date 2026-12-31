unit Atlas.IDE.Editor.Outline.Hosting.Settings.Tests;

// Einstellungen der Gliederung (outline.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TOutlineSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Outline.Hosting.Settings;

{ TOutlineSettingsTests }

procedure TOutlineSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasOutlineValues>.Faults(TAtlasOutlineSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TOutlineSettingsTests);

end.
