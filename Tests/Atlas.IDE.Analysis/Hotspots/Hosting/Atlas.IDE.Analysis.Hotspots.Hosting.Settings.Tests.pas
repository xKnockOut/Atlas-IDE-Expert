unit Atlas.IDE.Analysis.Hotspots.Hosting.Settings.Tests;

// Einstellungen des Fensters „Hotspots“, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  THotspotsWindowSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Analysis.Hotspots.Hosting.Settings;

{ THotspotsWindowSettingsTests }

procedure THotspotsWindowSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasHotspotsWindowValues>.Faults(TAtlasHotspotsWindowSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(THotspotsWindowSettingsTests);

end.
