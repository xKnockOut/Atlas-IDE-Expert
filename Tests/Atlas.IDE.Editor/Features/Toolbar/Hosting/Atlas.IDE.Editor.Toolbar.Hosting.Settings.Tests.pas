unit Atlas.IDE.Editor.Toolbar.Hosting.Settings.Tests;

// Einstellungen der Editorleiste (editor.toolbar und editor.toolbar.*), die nur dieses Modul liest.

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
    /// <summary>„Standard wiederherstellen“ nimmt die Vorgaben: Standardknöpfe, ohne Beschriftungen, erste Lage.
    /// </summary>
    [Test]
    procedure DefaultsAreTheStandardBar;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings;

{ TEditorToolbarSettingsTests }

procedure TEditorToolbarSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasEditorToolbarValues>.Faults(TAtlasEditorToolbarSettings.Create));
end;

procedure TEditorToolbarSettingsTests.DefaultsAreTheStandardBar;
var
  mDefaults: TAtlasEditorToolbarValues;
begin
  mDefaults := TAtlasEditorToolbarSettings.Defaults;
  Assert.AreEqual(TAtlasToolbarItems.DefaultText, mDefaults.EditorToolbarItems);
  Assert.IsFalse(mDefaults.EditorToolbarLabels);
  Assert.AreEqual(cAtlasToolbarPositions[0], mDefaults.EditorToolbarPosition);
end;

initialization
  TDUnitX.RegisterTestFixture(TEditorToolbarSettingsTests);

end.
