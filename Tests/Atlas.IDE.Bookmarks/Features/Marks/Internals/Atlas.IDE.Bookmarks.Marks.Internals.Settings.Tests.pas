unit Atlas.IDE.Bookmarks.Marks.Internals.Settings.Tests;

// Einstellungen der Lesezeichen und Notizen (bookmarks.*, notes.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TMarksSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings;

{ TMarksSettingsTests }

procedure TMarksSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasMarksValues>.Faults(TAtlasMarksSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TMarksSettingsTests);

end.
