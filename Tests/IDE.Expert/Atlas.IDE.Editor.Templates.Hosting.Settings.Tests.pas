unit Atlas.IDE.Editor.Templates.Hosting.Settings.Tests;

// Einstellungen der Vorlagen, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TTemplatesSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Templates.Hosting.Settings;

{ TTemplatesSettingsTests }

procedure TTemplatesSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasTemplatesValues>.Faults(TAtlasTemplatesSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TTemplatesSettingsTests);

end.
