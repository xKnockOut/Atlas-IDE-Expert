unit Atlas.IDE.Help.Shell.Settings.Tests;

// Einstellungen der Hilfe, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  THelpShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Help.Shell.Settings;

{ THelpShellSettingsTests }

procedure THelpShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasHelpShellValues>.Faults(TAtlasHelpShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(THelpShellSettingsTests);

end.
