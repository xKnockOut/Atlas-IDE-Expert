unit Atlas.IDE.Tracker.Issues.Internals.Settings.Tests;

// Einstellungen für Issues und Tracker (issues.*, welcomePage.tests.ci.*), die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TTrackerIssuesSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.Settings;

{ TTrackerIssuesSettingsTests }

procedure TTrackerIssuesSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasTrackerIssuesValues>.Faults(TAtlasTrackerIssuesSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TTrackerIssuesSettingsTests);

end.
