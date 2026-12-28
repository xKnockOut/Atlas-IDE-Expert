unit Atlas.IDE.VersionControl.LineChanges.Hosting.Settings.Tests;

// Einstellungen der Änderungen im Editor, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TLineChangesSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Settings;

{ TLineChangesSettingsTests }

procedure TLineChangesSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasLineChangesValues>.Faults(TAtlasLineChangesSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TLineChangesSettingsTests);

end.
