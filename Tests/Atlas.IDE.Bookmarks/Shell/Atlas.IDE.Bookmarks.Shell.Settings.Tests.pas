unit Atlas.IDE.Bookmarks.Shell.Settings.Tests;

// Einstellungen für Touren und Aufgabenliste, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TBookmarksShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Bookmarks.Shell.Settings;

{ TBookmarksShellSettingsTests }

procedure TBookmarksShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasBookmarksShellValues>.Faults(TAtlasBookmarksShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TBookmarksShellSettingsTests);

end.
