unit Atlas.IDE.Editor.Gutter.Hosting.Settings.Tests;

// Einstellungen der Atlas-Spalte in der Zeilenleiste, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TGutterColumnSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Gutter.Hosting.Settings;

{ TGutterColumnSettingsTests }

procedure TGutterColumnSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasGutterColumnValues>.Faults(TAtlasGutterColumnSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TGutterColumnSettingsTests);

end.
