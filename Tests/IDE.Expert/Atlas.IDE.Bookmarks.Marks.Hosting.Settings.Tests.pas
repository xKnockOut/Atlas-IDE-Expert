unit Atlas.IDE.Bookmarks.Marks.Hosting.Settings.Tests;

// Einstellungen der Anzeige von Lesezeichen (bookmarks.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TMarksViewSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Bookmarks.Marks.Hosting.Settings;

{ TMarksViewSettingsTests }

procedure TMarksViewSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasMarksViewValues>.Faults(TAtlasMarksViewSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TMarksViewSettingsTests);

end.
