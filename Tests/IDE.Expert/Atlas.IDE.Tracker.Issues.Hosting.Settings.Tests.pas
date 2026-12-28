unit Atlas.IDE.Tracker.Issues.Hosting.Settings.Tests;

// Einstellungen für Issue-Verweise im Editor, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TIssueLinksSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.Settings;

{ TIssueLinksSettingsTests }

procedure TIssueLinksSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasIssueLinksValues>.Faults(TAtlasIssueLinksSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TIssueLinksSettingsTests);

end.
