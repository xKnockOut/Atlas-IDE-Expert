unit Atlas.IDE.Analysis.UnitRelations.Hosting.Settings.Tests;

// Einstellungen der Unit-Beziehungen, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TUnitRelationsSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Settings;

{ TUnitRelationsSettingsTests }

procedure TUnitRelationsSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasUnitRelationsValues>.Faults(TAtlasUnitRelationsSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitRelationsSettingsTests);

end.
