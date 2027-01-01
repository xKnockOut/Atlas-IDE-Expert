/// <summary>Werte der Shell des Moduls Versionsverwaltung.</summary>
unit Atlas.IDE.VersionControl.Shell.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVersionControlShellSettingsTests = class
  public
    /// <summary>Jedes Feld von TAtlasVersionControlShellValues hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.VersionControl.Shell.Settings;

{ TAtlasVersionControlShellSettingsTests }

procedure TAtlasVersionControlShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasVersionControlShellValues>.Faults(
    TAtlasVersionControlShellSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVersionControlShellSettingsTests);

end.
