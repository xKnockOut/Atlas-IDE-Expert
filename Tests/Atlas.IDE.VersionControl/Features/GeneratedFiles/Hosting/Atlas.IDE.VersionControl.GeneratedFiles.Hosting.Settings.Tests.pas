unit Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Settings.Tests;

// Einstellungen zu erzeugten Dateien, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TGeneratedFilesSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Settings;

{ TGeneratedFilesSettingsTests }

procedure TGeneratedFilesSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasGeneratedFilesValues>.Faults(TAtlasGeneratedFilesSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TGeneratedFilesSettingsTests);

end.
