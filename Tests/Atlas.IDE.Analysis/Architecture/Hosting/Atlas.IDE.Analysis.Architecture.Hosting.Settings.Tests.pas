unit Atlas.IDE.Analysis.Architecture.Hosting.Settings.Tests;

// Einstellungen des Architekturfensters, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TArchitectureWindowSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Analysis.Architecture.Hosting.Settings;

{ TArchitectureWindowSettingsTests }

procedure TArchitectureWindowSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasArchitectureWindowValues>.Faults(
    TAtlasArchitectureWindowSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TArchitectureWindowSettingsTests);

end.
