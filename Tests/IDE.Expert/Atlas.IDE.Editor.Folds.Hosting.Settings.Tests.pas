unit Atlas.IDE.Editor.Folds.Hosting.Settings.Tests;

// Einstellungen der Faltung von Regionen, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TFoldsSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Folds.Hosting.Settings;

{ TFoldsSettingsTests }

procedure TFoldsSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasFoldsValues>.Faults(TAtlasFoldsSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TFoldsSettingsTests);

end.
