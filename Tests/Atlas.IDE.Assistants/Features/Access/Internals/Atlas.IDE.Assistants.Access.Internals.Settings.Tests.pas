unit Atlas.IDE.Assistants.Access.Internals.Settings.Tests;

// Einstellungen zum Zugang der Assistenten, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAssistantsAccessSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Assistants.Access.Internals.Settings;

{ TAssistantsAccessSettingsTests }

procedure TAssistantsAccessSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasAssistantsAccessValues>.Faults(TAtlasAssistantsAccessSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TAssistantsAccessSettingsTests);

end.
