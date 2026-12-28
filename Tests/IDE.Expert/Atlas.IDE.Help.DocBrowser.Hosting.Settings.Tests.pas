unit Atlas.IDE.Help.DocBrowser.Hosting.Settings.Tests;

// Einstellungen des Dokumentationsfensters, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TDocBrowserSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Help.DocBrowser.Hosting.Settings;

{ TDocBrowserSettingsTests }

procedure TDocBrowserSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasDocBrowserValues>.Faults(TAtlasDocBrowserSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TDocBrowserSettingsTests);

end.
