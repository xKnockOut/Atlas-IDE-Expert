unit Atlas.IDE.VersionControl.Conflicts.Hosting.Settings.Tests;

// Einstellungen zu Merge-Konflikten (vcs.conflicts.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TConflictsSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Settings;

{ TConflictsSettingsTests }

procedure TConflictsSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasConflictsValues>.Faults(TAtlasConflictsSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TConflictsSettingsTests);

end.
