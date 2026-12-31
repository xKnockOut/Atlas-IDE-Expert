unit Atlas.IDE.Build.Tasks.Internals.Settings.Tests;

// Einstellungen der Aufgaben (tasks.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TTasksSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Build.Tasks.Internals.Settings;

{ TTasksSettingsTests }

procedure TTasksSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasTasksValues>.Faults(TAtlasTasksSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TTasksSettingsTests);

end.
