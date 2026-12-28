unit Atlas.IDE.Build.CompilerSwitches.Hosting.Settings.Tests;

// Einstellungen der Compilerschalter, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TCompilerSwitchesSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Build.CompilerSwitches.Hosting.Settings;

{ TCompilerSwitchesSettingsTests }

procedure TCompilerSwitchesSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasCompilerSwitchesValues>.Faults(TAtlasCompilerSwitchesSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TCompilerSwitchesSettingsTests);

end.
