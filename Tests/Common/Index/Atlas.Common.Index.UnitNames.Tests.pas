unit Atlas.Common.Index.UnitNames.Tests;

// Tests der Namenstabelle einer Unit im Index: gleiche Namen, unbekannte Namen, veraltete Tabelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIndexUnitNamesTests = class
  public
    /// <summary>Gleiche Namen ohne Groß-/Kleinschreibung, Stellen aufsteigend.</summary>
    [Test]
    procedure FindsAllPositionsAscending;
    /// <summary>Nach einer Änderung an Symbols gilt die alte Tabelle nicht mehr.</summary>
    [Test]
    procedure OutdatedTableIsIgnored;
  end;

implementation

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.UnitNames;

/// <summary>Unit mit je einem Symbol zu ANames.</summary>
function UnitWith(const ANames: array of string): TUnitIndex;
var
  mIndex: Integer;
begin
  Result := Default(TUnitIndex);
  SetLength(Result.Symbols, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result.Symbols[mIndex].Name := ANames[mIndex];
  end;
end;

{ TIndexUnitNamesTests }

procedure TIndexUnitNamesTests.FindsAllPositionsAscending;
var
  mUnit: TUnitIndex;
  mPositions: TArray<Integer>;
begin
  mUnit := UnitWith(['Foo', 'Bar', 'foo', 'FOO']);
  TUnitNames.Prepare(mUnit);
  Assert.IsNotNull(mUnit.NameTable);
  mPositions := mUnit.SymbolsNamed('fOO');
  Assert.AreEqual(3, Integer(Length(mPositions)));
  Assert.AreEqual(0, mPositions[0]);
  Assert.AreEqual(2, mPositions[1]);
  Assert.AreEqual(3, mPositions[2]);
  Assert.AreEqual(0, Integer(Length(mUnit.SymbolsNamed('Baz'))));
end;

procedure TIndexUnitNamesTests.OutdatedTableIsIgnored;
var
  mUnit: TUnitIndex;
  mPositions: TArray<Integer>;
begin
  mUnit := UnitWith(['Foo']);
  TUnitNames.Prepare(mUnit);
  mUnit.Symbols := UnitWith(['Bar', 'Foo']).Symbols;
  Assert.IsFalse(mUnit.NameTable.Positions(mUnit.Symbols, 'Foo', mPositions));
  Assert.AreEqual(1, Integer(Length(mUnit.SymbolsNamed('Foo'))));
  Assert.AreEqual(1, mUnit.SymbolsNamed('Foo')[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexUnitNamesTests);

end.
