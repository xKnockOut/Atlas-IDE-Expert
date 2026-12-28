unit Atlas.IDE.Editor.ExpressionType.Hosting.Settings.Tests;

// Einstellungen der Anzeige des Ausdruckstyps, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TExpressionTypeSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.ExpressionType.Hosting.Settings;

{ TExpressionTypeSettingsTests }

procedure TExpressionTypeSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasExpressionTypeValues>.Faults(TAtlasExpressionTypeSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TExpressionTypeSettingsTests);

end.
