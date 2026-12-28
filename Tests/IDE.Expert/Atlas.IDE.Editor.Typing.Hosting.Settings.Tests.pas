unit Atlas.IDE.Editor.Typing.Hosting.Settings.Tests;

// Einstellungen der Tipphilfen, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TTypingSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Typing.Hosting.Settings;

{ TTypingSettingsTests }

procedure TTypingSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasTypingValues>.Faults(TAtlasTypingSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TTypingSettingsTests);

end.
