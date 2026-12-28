unit Atlas.IDE.Search.Shell.Settings.Tests;

// Einstellungen der Suche nach Werten und Bedeutung, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TSearchShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Search.Shell.Settings;

{ TSearchShellSettingsTests }

procedure TSearchShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasSearchShellValues>.Faults(TAtlasSearchShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TSearchShellSettingsTests);

end.
