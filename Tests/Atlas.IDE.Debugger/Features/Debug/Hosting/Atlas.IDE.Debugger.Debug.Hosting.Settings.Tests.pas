unit Atlas.IDE.Debugger.Debug.Hosting.Settings.Tests;

// Einstellungen des Debuggers (debug.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TDebuggerSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

{ TDebuggerSettingsTests }

procedure TDebuggerSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasDebuggerValues>.Faults(TAtlasDebuggerSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TDebuggerSettingsTests);

end.
