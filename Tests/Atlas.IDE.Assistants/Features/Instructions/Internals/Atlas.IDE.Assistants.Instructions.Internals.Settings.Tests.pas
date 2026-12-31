unit Atlas.IDE.Assistants.Instructions.Internals.Settings.Tests;

// Einstellungen zu Anweisungsdateien, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TInstructionsSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Assistants.Instructions.Internals.Settings;

{ TInstructionsSettingsTests }

procedure TInstructionsSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasInstructionsValues>.Faults(TAtlasInstructionsSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TInstructionsSettingsTests);

end.
