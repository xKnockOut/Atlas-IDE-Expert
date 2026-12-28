unit Atlas.IDE.BuildPipeline.Shell.Settings.Tests;

// Einstellungen zu Bau, Auslieferung und Release, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TPipelineShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.BuildPipeline.Shell.Settings;

{ TPipelineShellSettingsTests }

procedure TPipelineShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasPipelineShellValues>.Faults(TAtlasPipelineShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TPipelineShellSettingsTests);

end.
