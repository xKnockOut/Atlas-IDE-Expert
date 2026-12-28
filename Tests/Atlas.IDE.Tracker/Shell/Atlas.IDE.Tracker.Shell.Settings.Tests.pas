unit Atlas.IDE.Tracker.Shell.Settings.Tests;

// Einstellungen des Trackers, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TTrackerShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Tracker.Shell.Settings;

{ TTrackerShellSettingsTests }

procedure TTrackerShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasTrackerShellValues>.Faults(TAtlasTrackerShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TTrackerShellSettingsTests);

end.
