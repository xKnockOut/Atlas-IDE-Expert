unit Atlas.IDE.Rules.Shell.Settings.Tests;

// Einstellungen zu Regeln und Ausgangsbestand, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TRulesShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Rules.Shell.Settings;

{ TRulesShellSettingsTests }

procedure TRulesShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasRulesShellValues>.Faults(TAtlasRulesShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TRulesShellSettingsTests);

end.
