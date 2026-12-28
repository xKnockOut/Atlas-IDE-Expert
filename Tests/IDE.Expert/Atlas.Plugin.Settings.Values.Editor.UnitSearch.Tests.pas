unit Atlas.Plugin.Settings.Values.Editor.UnitSearch.Tests;

// Schalter von „Units suchen“ (unitSearch.*, #777), die auch Base liest: Vorgaben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasUnitSearchSettingsTests = class
  public
    [Test]
    procedure DefaultsAreOn;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values.Editor.UnitSearch;

{ TAtlasUnitSearchSettingsTests }

procedure TAtlasUnitSearchSettingsTests.DefaultsAreOn;
var
  mSettings: TAtlasPluginUnitSearchSettings;
begin
  mSettings := TAtlasPluginUnitSearchSettings.Defaults;
  Assert.IsTrue(mSettings.UnitSearchEnabled);
  Assert.IsTrue(mSettings.UnitSearchReplaceIdeDialog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSearchSettingsTests);

end.
