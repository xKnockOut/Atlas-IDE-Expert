unit Atlas.Common.Query.Engine.Grouping.Tests;

// Tests von group by (#3924): eine Zeile je Wert mit Anzahl und Beispiel aus der ersten Zeile der Gruppe bzw. der
// ersten mit dem höchsten Rang.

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
    [Test]
    procedure RankPicksBestExampleAndStopsAtBest;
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
    Row('C', 'u1', 9, ['C', 'u1'])], 'unit', mColumns, nil);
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
    Row('A', 'U1', 5, ['A', 'call', 'A(2);'])], 'KIND', mColumns, nil);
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
    'routine', mColumns, nil);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual(Int64(2), mRows[0].Values[1].Number);
  Assert.AreEqual(0, Integer(Length(TQueryGrouping.Group(['name'], nil, 'name', mColumns, nil))));
end;

procedure TQueryGroupingTests.RankPicksBestExampleAndStopsAtBest;
var
  mColumns, mRanked: TArray<string>;
  mRows: TArray<TQueryRow>;
  mRanks: TArray<Integer>;
begin
  // Rang je Zeile über die Zeilennummer: 3 → 1, 5 → 3 (bester), 7 → 2; nach dem besten wird nicht weiter gefragt.
  mRanks := [0, 0, 0, 1, 0, 3, 0, 2];
  mRanked := nil;
  mRows := TQueryGrouping.Group(['name', 'kind', 'example'], [Row('A', 'U1', 3, ['A', 'call', 'A(1);']),
    Row('A', 'U1', 5, ['A', 'call', 'A(2);']), Row('A', 'U1', 7, ['A', 'call', 'A(3);'])], 'kind', mColumns,
    function(const ARow: TQueryRow): Integer
    begin
      mRanked := mRanked + [ARow.Values[2].Text];
      Result := mRanks[ARow.Range.StartPos.Line];
    end);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual(Int64(3), mRows[0].Values[1].Number);
  Assert.AreEqual('A(2);', mRows[0].Values[2].Text);
  Assert.AreEqual(5, mRows[0].Range.StartPos.Line);
  Assert.AreEqual('A(1);,A(2);', string.Join(',', mRanked));
  // Ohne besten Rang gewinnt die erste Zeile mit dem höchsten.
  mRanks := [0, 0, 0, 1, 0, 2, 0, 2];
  mRows := TQueryGrouping.Group(['name', 'kind', 'example'], [Row('A', 'U1', 3, ['A', 'call', 'A(1);']),
    Row('A', 'U1', 5, ['A', 'call', 'A(2);']), Row('A', 'U1', 7, ['A', 'call', 'A(3);'])], 'kind', mColumns,
    function(const ARow: TQueryRow): Integer
    begin
      Result := mRanks[ARow.Range.StartPos.Line];
    end);
  Assert.AreEqual('A(2);', mRows[0].Values[2].Text);
end;

end.
