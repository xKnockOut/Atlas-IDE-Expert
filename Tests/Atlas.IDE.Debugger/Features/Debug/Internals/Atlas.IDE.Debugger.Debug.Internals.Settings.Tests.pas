unit Atlas.IDE.Debugger.Debug.Internals.Settings.Tests;

// Einstellungen der Visualisierer, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TVisualizerCoreSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Debugger.Debug.Internals.Settings;

{ TVisualizerCoreSettingsTests }

procedure TVisualizerCoreSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasVisualizerCoreValues>.Faults(TAtlasVisualizerCoreSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TVisualizerCoreSettingsTests);

end.
