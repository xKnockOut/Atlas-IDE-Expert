unit Atlas.IDE.Editor.Structure.Internals.Settings.Tests;

// Einstellungen der angehefteten Zeilen (stickyScroll.*): welche Blöcke, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TStickyLinesSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Structure.Internals.Settings;

{ TStickyLinesSettingsTests }

procedure TStickyLinesSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasStickyLinesValues>.Faults(TAtlasStickyLinesSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TStickyLinesSettingsTests);

end.
