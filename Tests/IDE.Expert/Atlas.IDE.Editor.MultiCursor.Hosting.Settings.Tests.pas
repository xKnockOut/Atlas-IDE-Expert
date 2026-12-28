unit Atlas.IDE.Editor.MultiCursor.Hosting.Settings.Tests;

// Einstellungen der Mehrfachcursor, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TMultiCursorSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings;

{ TMultiCursorSettingsTests }

procedure TMultiCursorSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasMultiCursorValues>.Faults(TAtlasMultiCursorSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TMultiCursorSettingsTests);

end.
