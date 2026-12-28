unit Atlas.IDE.Rules.RuleEditor.Hosting.Settings.Tests;

// Einstellungen des Regeleditors, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TRuleEditorSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Rules.RuleEditor.Hosting.Settings;

{ TRuleEditorSettingsTests }

procedure TRuleEditorSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasRuleEditorValues>.Faults(TAtlasRuleEditorSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleEditorSettingsTests);

end.
