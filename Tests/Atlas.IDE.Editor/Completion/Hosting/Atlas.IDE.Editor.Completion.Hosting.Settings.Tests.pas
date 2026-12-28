unit Atlas.IDE.Editor.Completion.Hosting.Settings.Tests;

// Einstellungen der Vervollständigung (completion.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TCompletionListSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Completion.Hosting.Settings;

{ TCompletionListSettingsTests }

procedure TCompletionListSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasCompletionListValues>.Faults(TAtlasCompletionListSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TCompletionListSettingsTests);

end.
