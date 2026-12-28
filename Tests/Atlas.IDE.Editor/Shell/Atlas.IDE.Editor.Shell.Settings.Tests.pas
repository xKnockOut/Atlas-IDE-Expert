unit Atlas.IDE.Editor.Shell.Settings.Tests;

// Einstellungen der Faltung von Blöcken, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Shell.Settings;

{ TEditorShellSettingsTests }

procedure TEditorShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasEditorShellValues>.Faults(TAtlasEditorShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TEditorShellSettingsTests);

end.
