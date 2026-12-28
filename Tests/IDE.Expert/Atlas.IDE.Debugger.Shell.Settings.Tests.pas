unit Atlas.IDE.Debugger.Shell.Settings.Tests;

// Einstellungen des Debuggers, gelesen in der Shell, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TDebuggerShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Debugger.Shell.Settings;

{ TDebuggerShellSettingsTests }

procedure TDebuggerShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasDebuggerShellValues>.Faults(TAtlasDebuggerShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TDebuggerShellSettingsTests);

end.
