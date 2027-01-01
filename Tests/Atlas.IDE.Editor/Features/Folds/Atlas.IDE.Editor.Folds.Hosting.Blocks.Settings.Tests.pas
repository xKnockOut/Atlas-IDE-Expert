unit Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings.Tests;

// Einstellungen der Faltung von Blöcken, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TBlockFoldsSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings;

{ TBlockFoldsSettingsTests }

procedure TBlockFoldsSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasBlockFoldsValues>.Faults(TAtlasBlockFoldsSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TBlockFoldsSettingsTests);

end.
