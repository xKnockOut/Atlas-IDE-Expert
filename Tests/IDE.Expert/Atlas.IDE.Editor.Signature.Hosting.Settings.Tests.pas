unit Atlas.IDE.Editor.Signature.Hosting.Settings.Tests;

// Einstellungen der Parameterhilfe, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TSignatureSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema.</summary>
    [Test]
    procedure FieldsMatchCatalog;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Editor.Signature.Hosting.Settings;

{ TSignatureSettingsTests }

procedure TSignatureSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasSignatureHelpValues>.Faults(TAtlasSignatureSettings.Create));
end;

initialization
  TDUnitX.RegisterTestFixture(TSignatureSettingsTests);

end.
