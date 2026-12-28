unit Atlas.IDE.Editor.Toolbar.Hosting.Settings.Tests;

// Einstellungen der Editorleiste (editorToolbar.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorToolbarSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings;

{ TEditorToolbarSettingsTests }

procedure TEditorToolbarSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasEditorToolbarValues>.Faults(TAtlasEditorToolbarSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TEditorToolbarSettingsTests);

end.
