unit Atlas.Common.Query.Engine.Grouping.Tests;

// Tests von group by (#3924): eine Zeile je Wert mit Anzahl und Beispiel aus der ersten Zeile der Gruppe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TQueryGroupingTests = class
  public
    [Test]
    procedure OneRowPerValueWithCountAndFirstExample;
    [Test]
    procedure ExampleColumnWinsOverName;
    [Test]
    procedure EmptyValuesFormOneGroup;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Engine.Grouping;

function Row(const AName, AUnit: string; ALine: Integer; const AValues: array of string): TQueryRow;
var
  mIndex: Integer;
begin
  Result := Default(TQueryRow);
  Result.Name := AName;
  Result.Container := 'TFoo';
  Result.UnitName := AUnit;
  Result.Path := AUnit + '.pas';
  Result.Range.StartPos.Line := ALine;
  SetLength(Result.Values, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    Result.Values[mIndex] := TQueryValue.OfText(AValues[mIndex]);
  end;
end;

{ TQueryGroupingTests }

procedure TQueryGroupingTests.OneRowPerValueWithCountAndFirstExample;
var
  mColumns: TArray<string>;
  mRows: TArray<TQueryRow>;
begin
  mRows := TQueryGrouping.Group(['name', 'unit'], [Row('A', 'U1', 3, ['A', 'U1']), Row('B', 'U2', 1, ['B', 'U2']),
    Row('C', 'u1', 9, ['C', 'u1'])], 'unit', mColumns);
  Assert.AreEqual('unit,count,example', string.Join(',', mColumns));
  Assert.AreEqual(2, Integer(Length(mRows)));
  // Gleiche Werte ohne Groß-/Kleinschreibung; die erste Zeile gibt Wert, Stelle und Beispiel.
  Assert.AreEqual('U1', mRows[0].Values[0].Text);
  Assert.AreEqual(Int64(2), mRows[0].Values[1].Number);
  Assert.AreEqual('TFoo.A', mRows[0].Values[2].Text);
  Assert.AreEqual('U1', mRows[0].UnitName);
  Assert.AreEqual(3, mRows[0].Range.StartPos.Line);
  Assert.AreEqual('U1', mRows[0].Name);
  Assert.AreEqual('', mRows[0].Container);
  Assert.AreEqual(Int64(1), mRows[1].Values[1].Number);
end;

procedure TQueryGroupingTests.ExampleColumnWinsOverName;
var
  mColumns: TArray<string>;
  mRows: TArray<TQueryRow>;
begin
  mRows := TQueryGrouping.Group(['name', 'kind', 'example'], [Row('A', 'U1', 3, ['A', 'call', 'A(1);']),
    Row('A', 'U1', 5, ['A', 'call', 'A(2);'])], 'KIND', mColumns);
  Assert.AreEqual('kind,count,example', string.Join(',', mColumns));
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('A(1);', mRows[0].Values[2].Text);
end;

procedure TQueryGroupingTests.EmptyValuesFormOneGroup;
var
  mColumns: TArray<string>;
  mRows: TArray<TQueryRow>;
begin
  mRows := TQueryGrouping.Group(['name', 'routine'], [Row('A', 'U1', 3, ['A', '']), Row('B', 'U1', 4, ['B', ''])],
    'routine', mColumns);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual(Int64(2), mRows[0].Values[1].Number);
  Assert.AreEqual(0, Integer(Length(TQueryGrouping.Group(['name'], nil, 'name', mColumns))));
end;

end.
