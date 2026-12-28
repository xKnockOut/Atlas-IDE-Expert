unit Atlas.IDE.Search.UnitSearch.Hosting.Settings.Tests;

// Einstellungen der Unit-Suche, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TUnitSearchSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
    /// <summary>Unbekannte Wörter fallen auf das erste erlaubte.</summary>
    [Test]
    procedure NormalizeReplacesUnknownChoices;
    /// <summary>Erlaubte Wörter bleiben stehen.</summary>
    [Test]
    procedure NormalizeKeepsKnownChoices;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings;

{ TUnitSearchSettingsTests }

procedure TUnitSearchSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasUnitSearchValues>.Faults(TAtlasUnitSearchSettings.Create));
end;

procedure TUnitSearchSettingsTests.NormalizeReplacesUnknownChoices;
var
  mValues: TAtlasUnitSearchValues;
begin
  mValues := TAtlasUnitSearchSettings.Defaults;
  mValues.UnitSearchPathStyle := 'tiny';
  mValues.UnitSearchGroupBy := '';
  mValues.UnitSearchDefaultScope := 'world';
  TAtlasUnitSearchSettings.Normalize(mValues);
  Assert.AreEqual('relative', mValues.UnitSearchPathStyle);
  Assert.AreEqual('project', mValues.UnitSearchGroupBy);
  Assert.AreEqual('group', mValues.UnitSearchDefaultScope);
end;

procedure TUnitSearchSettingsTests.NormalizeKeepsKnownChoices;
var
  mValues: TAtlasUnitSearchValues;
begin
  mValues := TAtlasUnitSearchSettings.Defaults;
  mValues.UnitSearchPathStyle := 'absolute';
  mValues.UnitSearchGroupBy := 'none';
  mValues.UnitSearchDefaultScope := 'library';
  TAtlasUnitSearchSettings.Normalize(mValues);
  Assert.AreEqual('absolute', mValues.UnitSearchPathStyle);
  Assert.AreEqual('none', mValues.UnitSearchGroupBy);
  Assert.AreEqual('library', mValues.UnitSearchDefaultScope);
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSearchSettingsTests);

end.
