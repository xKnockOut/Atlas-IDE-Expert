unit Atlas.IDE.Rules.Ownership.Hosting.Settings.Tests;

// Einstellungen der Besitzhinweise, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TOwnershipSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Rules.Ownership.Hosting.Settings;

{ TOwnershipSettingsTests }

procedure TOwnershipSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasOwnershipValues>.Faults(TAtlasOwnershipSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TOwnershipSettingsTests);

end.
