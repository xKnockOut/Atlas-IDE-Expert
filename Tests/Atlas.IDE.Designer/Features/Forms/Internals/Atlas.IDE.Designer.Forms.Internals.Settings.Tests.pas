unit Atlas.IDE.Designer.Forms.Internals.Settings.Tests;

// Einstellungen zu den gemerkten Knöpfen der Designer-Leiste (#4415).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TDesignerButtonsSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Designer.Forms.Internals.Settings;

{ TDesignerButtonsSettingsTests }

procedure TDesignerButtonsSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasDesignerButtonsValues>.Faults(TAtlasDesignerButtonsSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TDesignerButtonsSettingsTests);

end.
