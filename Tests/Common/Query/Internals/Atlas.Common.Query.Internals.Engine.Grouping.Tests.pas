unit Atlas.Common.Query.Internals.Engine.Grouping.Tests;

// Tests von group by (#3924): eine Zeile je Wert mit Anzahl und Beispiel aus der ersten Zeile der Gruppe bzw. der
// ersten bevorzugten und geeigneten.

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
    procedure PreferredCleanRowBecomesTheExample;
    /// <summary>Geeignet wird nur bis zur ersten passenden Zeile gefragt, bevorzugte zuerst.</summary>
    [Test]
    procedure CleanIsAskedOnlyUntilTheFirstHit;
    /// <summary>Nur die ersten Zeilen einer großen Gruppe kommen als Beispiel in Frage.</summary>
    [Test]
    procedure ExampleComesFromTheFirstCandidates;
    /// <summary>Mit Members trägt die Gruppenzeile ihre Stellen bis zur Grenze, ohne Members keine.</summary>
    [Test]
    procedure MembersListTheRowsUpToTheLimit;
    /// <summary>Viele große Gruppen: je Gruppe weniger Stellen, bis alle zusammen unter der Obergrenze bleiben.
    /// </summary>
    [Test]
    procedure MembersOfAllGroupsStayUnderTheTotal;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Internals.Engine.Grouping;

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

/// <summary>Gruppen wie in der Auswertung: alle Zeilen mit AOptions ergänzt.</summary>
function Grouped(const AColumns: TArray<string>; const ARows: TArray<TQueryRow>; const AField: string;
  out AGroupColumns: TArray<string>; const AOptions: TQueryGroupOptions): TArray<TQueryRow>;
var
  mGroups: TQueryGroups;
  mIndex: Integer;
begin
  mGroups := TQueryGroups.Create(AColumns, ARows, AField);
  try
    AGroupColumns := mGroups.Columns;
    Result := mGroups.Rows;
    for mIndex := 0 to High(Result) do
    begin
      mGroups.Complete(Result[mIndex], AOptions);
    end;
  finally
    mGroups.Free;
  end;
end;

/// <summary>Eigenschaft aus der Liste ALines der Zeilennummern; ausgewertete Zeilen kommen in AAsked.</summary>
function LineIn(const ALines: TArray<Integer>; const AAsked: TProc<Integer>): TQueryGroupTest;
var
  mLines: TArray<Integer>;
begin
  mLines := ALines;
  Result :=
    function(const ARow: TQueryRow): Boolean
    var
      mLine: Integer;
    begin
      if Assigned(AAsked) then
      begin
        AAsked(ARow.Range.StartPos.Line);
      end;
      Result := False;
      for mLine in mLines do
      begin
        Result := Result or (mLine = ARow.Range.StartPos.Line);
      end;
    end;
end;

/// <summary>Beispielzeile der einzigen Gruppe aus drei Zeilen 3, 5 und 7.</summary>
function ExampleLine(const APreferred, AClean: TArray<Integer>; const AAsked: TProc<Integer>): Integer;
var
  mColumns: TArray<string>;
  mRows: TArray<TQueryRow>;
  mOptions: TQueryGroupOptions;
begin
  mOptions := Default(TQueryGroupOptions);
  mOptions.Preferred := LineIn(APreferred, nil);
  mOptions.Clean := LineIn(AClean, AAsked);
  mRows := Grouped(['name', 'kind', 'example'], [Row('A', 'U1', 3, ['A', 'call', 'A(3);']),
    Row('A', 'U1', 5, ['A', 'call', 'A(5);']), Row('A', 'U1', 7, ['A', 'call', 'A(7);'])], 'kind', mColumns, mOptions);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual(Int64(3), mRows[0].Values[1].Number);
  Result := mRows[0].Range.StartPos.Line;
  Assert.AreEqual(Format('A(%d);', [Result]), mRows[0].Values[2].Text);
end;

{ TQueryGroupingTests }

procedure TQueryGroupingTests.OneRowPerValueWithCountAndFirstExample;
var
  mColumns: TArray<string>;
  mRows: TArray<TQueryRow>;
begin
  mRows := Grouped(['name', 'unit'], [Row('A', 'U1', 3, ['A', 'U1']), Row('B', 'U2', 1, ['B', 'U2']),
    Row('C', 'u1', 9, ['C', 'u1'])], 'unit', mColumns, Default(TQueryGroupOptions));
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
  mRows := Grouped(['name', 'kind', 'example'], [Row('A', 'U1', 3, ['A', 'call', 'A(1);']),
    Row('A', 'U1', 5, ['A', 'call', 'A(2);'])], 'KIND', mColumns, Default(TQueryGroupOptions));
  Assert.AreEqual('kind,count,example', string.Join(',', mColumns));
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('A(1);', mRows[0].Values[2].Text);
end;

procedure TQueryGroupingTests.EmptyValuesFormOneGroup;
var
  mColumns: TArray<string>;
  mRows: TArray<TQueryRow>;
begin
  mRows := Grouped(['name', 'routine'], [Row('A', 'U1', 3, ['A', '']), Row('B', 'U1', 4, ['B', ''])],
    'routine', mColumns, Default(TQueryGroupOptions));
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual(Int64(2), mRows[0].Values[1].Number);
  Assert.AreEqual(0, Integer(Length(Grouped(['name'], nil, 'name', mColumns, Default(TQueryGroupOptions)))));
end;

procedure TQueryGroupingTests.PreferredCleanRowBecomesTheExample;
begin
  Assert.AreEqual(5, ExampleLine([5, 7], [3, 5, 7], nil), 'die erste bevorzugte geeignete');
  Assert.AreEqual(7, ExampleLine([5, 7], [3, 7], nil), 'bevorzugt geht vor Reihenfolge');
  Assert.AreEqual(3, ExampleLine([5, 7], [3], nil), 'geeignet geht vor bevorzugt');
  Assert.AreEqual(5, ExampleLine([5, 7], nil, nil), 'sonst die erste bevorzugte');
  Assert.AreEqual(3, ExampleLine(nil, nil, nil), 'sonst die erste');
end;

procedure TQueryGroupingTests.CleanIsAskedOnlyUntilTheFirstHit;
var
  mAsked: string;
begin
  mAsked := '';
  ExampleLine([7], [3, 5],
    procedure(ALine: Integer)
    begin
      mAsked := mAsked + IntToStr(ALine) + ' ';
    end);
  Assert.AreEqual('7 3 ', mAsked);
end;

procedure TQueryGroupingTests.ExampleComesFromTheFirstCandidates;
var
  mInput: TArray<TQueryRow>;
  mColumns: TArray<string>;
  mOptions: TQueryGroupOptions;
  mLine: Integer;
begin
  mInput := nil;
  for mLine := 1 to TQueryGroups.cExampleCandidates + 1 do
  begin
    mInput := mInput + [Row('A', 'U1', mLine, ['A', 'call'])];
  end;
  mOptions := Default(TQueryGroupOptions);
  mOptions.Clean := LineIn([TQueryGroups.cExampleCandidates + 1], nil);
  Assert.AreEqual(1, Grouped(['name', 'kind'], mInput, 'kind', mColumns, mOptions)[0].Range.StartPos.Line);
  mOptions.Clean := LineIn([TQueryGroups.cExampleCandidates], nil);
  Assert.AreEqual(Integer(TQueryGroups.cExampleCandidates),
    Grouped(['name', 'kind'], mInput, 'kind', mColumns, mOptions)[0].Range.StartPos.Line);
end;

procedure TQueryGroupingTests.MembersListTheRowsUpToTheLimit;
var
  mColumns: TArray<string>;
  mRows, mInput: TArray<TQueryRow>;
  mOptions: TQueryGroupOptions;
begin
  mInput := [Row('A', 'U1', 3, ['A', 'call', 'A(1);']), Row('A', 'U2', 5, ['A', 'call', 'A(2);']),
    Row('A', 'U3', 7, ['A', 'call', 'A(3);']), Row('A', 'U3', 8, ['A', 'read', 'x := A;'])];
  mOptions := Default(TQueryGroupOptions);
  mOptions.Members := 2;
  mRows := Grouped(['name', 'kind', 'example'], mInput, 'kind', mColumns, mOptions);
  Assert.AreEqual(2, Integer(Length(mRows)));
  // Die Anzahl bleibt die der Gruppe, nur die mitgelieferten Stellen enden an der Grenze.
  Assert.AreEqual(Int64(3), mRows[0].Values[1].Number);
  Assert.AreEqual(2, Integer(Length(mRows[0].Members)));
  Assert.AreEqual('U1.pas', mRows[0].Members[0].Path);
  Assert.AreEqual(3, mRows[0].Members[0].Range.StartPos.Line);
  Assert.AreEqual('A(1);', mRows[0].Members[0].Text);
  Assert.AreEqual('A(2);', mRows[0].Members[1].Text);
  Assert.AreEqual('x := A;', mRows[1].Members[0].Text);
  // Ohne Spalte example der qualifizierte Name.
  mRows := Grouped(['name', 'unit'], [Row('A', 'U1', 3, ['A', 'U1'])], 'unit', mColumns, mOptions);
  Assert.AreEqual('TFoo.A', mRows[0].Members[0].Text);
  mRows := Grouped(['name', 'kind', 'example'], mInput, 'kind', mColumns, Default(TQueryGroupOptions));
  Assert.AreEqual(0, Integer(Length(mRows[0].Members)));
end;

procedure TQueryGroupingTests.MembersOfAllGroupsStayUnderTheTotal;
var
  mRows: TArray<TQueryRow>;
  mIndex: Integer;
begin
  SetLength(mRows, 100);
  for mIndex := 0 to High(mRows) do
  begin
    mRows[mIndex] := Default(TQueryRow);
    mRows[mIndex].Values := [TQueryValue.OfText('U'), TQueryValue.OfNumber(100), TQueryValue.OfText('')];
  end;
  // 100 Gruppen mit je 100 Zeilen füllen die Obergrenze genau.
  Assert.AreEqual(200, TQueryGroups.MembersPerGroup(mRows, 200));
  // Eine Zeile mehr: die halbe Grenze reicht (100 je Gruppe).
  mRows[0].Values[1] := TQueryValue.OfNumber(101);
  Assert.AreEqual(100, TQueryGroups.MembersPerGroup(mRows, 200));
  Assert.AreEqual(0, TQueryGroups.MembersPerGroup(mRows, 0), 'ohne Wunsch keine');
  Assert.AreEqual(200, TQueryGroups.MembersPerGroup(nil, 200));
end;

end.
