unit Atlas.Plugin.Settings.Values.Editor.UnitSearch.Tests;

// Einstellungen von „Units suchen“ (unitSearch.*, #777): Vorgaben und Begrenzen der Auswahlwerte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasUnitSearchSettingsTests = class
  public
    [Test]
    procedure DefaultsAreOnWithKnownChoices;
    [Test]
    procedure NormalizeReplacesUnknownChoices;
    [Test]
    procedure NormalizeKeepsKnownChoices;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values.Editor.UnitSearch;

{ TAtlasUnitSearchSettingsTests }

procedure TAtlasUnitSearchSettingsTests.DefaultsAreOnWithKnownChoices;
var
  mSettings: TAtlasPluginUnitSearchSettings;
begin
  mSettings := TAtlasPluginUnitSearchSettings.Defaults;
  Assert.IsTrue(mSettings.UnitSearchEnabled);
  Assert.IsTrue(mSettings.UnitSearchReplaceIdeDialog);
  Assert.IsTrue(mSettings.UnitSearchActionsAddUses);
  Assert.AreEqual('relative', mSettings.UnitSearchPathStyle);
  Assert.AreEqual('project', mSettings.UnitSearchGroupBy);
  Assert.AreEqual('group', mSettings.UnitSearchDefaultScope);
end;

procedure TAtlasUnitSearchSettingsTests.NormalizeReplacesUnknownChoices;
var
  mSettings: TAtlasPluginUnitSearchSettings;
begin
  mSettings := TAtlasPluginUnitSearchSettings.Defaults;
  mSettings.UnitSearchPathStyle := 'tiny';
  mSettings.UnitSearchGroupBy := '';
  mSettings.UnitSearchDefaultScope := 'world';
  mSettings.Normalize;
  Assert.AreEqual('relative', mSettings.UnitSearchPathStyle);
  Assert.AreEqual('project', mSettings.UnitSearchGroupBy);
  Assert.AreEqual('group', mSettings.UnitSearchDefaultScope);
end;

procedure TAtlasUnitSearchSettingsTests.NormalizeKeepsKnownChoices;
var
  mSettings: TAtlasPluginUnitSearchSettings;
begin
  mSettings := TAtlasPluginUnitSearchSettings.Defaults;
  mSettings.UnitSearchPathStyle := 'absolute';
  mSettings.UnitSearchGroupBy := 'none';
  mSettings.UnitSearchDefaultScope := 'library';
  mSettings.Normalize;
  Assert.AreEqual('absolute', mSettings.UnitSearchPathStyle);
  Assert.AreEqual('none', mSettings.UnitSearchGroupBy);
  Assert.AreEqual('library', mSettings.UnitSearchDefaultScope);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSearchSettingsTests);

end.
