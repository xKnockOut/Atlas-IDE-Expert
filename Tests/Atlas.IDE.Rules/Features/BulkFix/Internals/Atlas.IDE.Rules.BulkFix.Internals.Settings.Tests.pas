unit Atlas.IDE.Rules.BulkFix.Internals.Settings.Tests;

// Einstellungen der Sammelkorrektur, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TBulkFixSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Rules.BulkFix.Internals.Settings;

{ TBulkFixSettingsTests }

procedure TBulkFixSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasBulkFixValues>.Faults(TAtlasBulkFixSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TBulkFixSettingsTests);

end.
