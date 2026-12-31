unit Atlas.IDE.Editor.Typing.Hosting.Suggestions.Settings.Tests;

// Einstellungen der Vorschläge beim Tippen (suggestions.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TSuggestionsSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Typing.Contract.Suggestions,
  Atlas.IDE.Editor.Typing.Hosting.Suggestions.Settings;

{ TSuggestionsSettingsTests }

procedure TSuggestionsSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasSuggestionsValues>.Faults(TAtlasSuggestionsSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TSuggestionsSettingsTests);

end.
