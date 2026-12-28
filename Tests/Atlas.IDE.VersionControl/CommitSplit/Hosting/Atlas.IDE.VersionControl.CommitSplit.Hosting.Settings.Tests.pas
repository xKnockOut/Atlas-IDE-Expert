unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Settings.Tests;

// Einstellungen zum Aufteilen von Commits, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TCommitSplitSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Settings;

{ TCommitSplitSettingsTests }

procedure TCommitSplitSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasCommitSplitValues>.Faults(TAtlasCommitSplitSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitSplitSettingsTests);

end.
