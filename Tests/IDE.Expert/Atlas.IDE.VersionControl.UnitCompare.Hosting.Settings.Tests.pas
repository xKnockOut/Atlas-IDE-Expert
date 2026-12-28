unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Settings.Tests;

// Einstellungen des Vergleichs nach Deklarationen, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TUnitCompareSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Settings;

{ TUnitCompareSettingsTests }

procedure TUnitCompareSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasUnitCompareValues>.Faults(TAtlasUnitCompareSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitCompareSettingsTests);

end.
