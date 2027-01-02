unit Atlas.IDE.Search.Find.Internals.RoutineGroups.Tests;

// Tests für die Gruppierung der Treffer der Atlas-Suche nach Routine (#2286):
// Name und Kopfposition je Gruppe, verschachtelte und anonyme Routinen, Treffer
// außerhalb jeder Routine (Unit-Ebene), Anzahl der Routinen, kaputter Text.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchRoutineGroupsTests = class
  public
    [Test]
    procedure MethodsWithClassName;
    [Test]
    procedure ClassMethod;
    [Test]
    procedure NestedRoutines;
    [Test]
    procedure AnonymousMethodCountsToOuter;
    [Test]
    procedure HitsOutsideRoutinesGoToUnitLevel;
    [Test]
    procedure HeadPosition;
    [Test]
    procedure RoutineCountExcludesUnitLevel;
    [Test]
    procedure GroupLinesEqualsGroupOfJoinedText;
    [Test]
    procedure EmptyEntries;
    [Test]
    procedure BrokenTextDoesNotRaise;
    [Test]
    procedure HitsOnHeaderAndEndBelongToTheRoutine;
    [Test]
    procedure HitInVarSectionBelongsToTheRoutine;
    [Test]
    procedure HitInTypeDeclarationIsUnitLevel;
    [Test]
    procedure InnerRoutineInterruptsOuterHitsOnlyOneGroup;
    [Test]
    procedure TabsAreResolvedForHitsAndHead;
    [Test]
    [Category('Benchmark')]
    procedure ManyEntriesStayFast;
    /// <summary>Eine Routine namens Operator ist benannt; nur hinter class gehört das Wort zum Kopf (#4625).</summary>
    [Test]
    procedure RoutineNamedOperator;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Search.Find.Internals.Scopes,
  Atlas.IDE.Search.Find.Internals.Results,
  Atlas.IDE.Search.Find.Internals.RoutineGroups,
  Atlas.IDE.Search.Find.Contract;

/// <summary>Treffer an Zeile und Spalte, beide 1-basiert.</summary>
function Entry(ALine, AColumn: Integer): TAtlasSearchEntry;
begin
  Result := Default(TAtlasSearchEntry);
  Result.Line := ALine;
  Result.Column := AColumn;
  Result.Text := 'Foo';
end;

/// <summary>„Name@Kopfzeile:Kopfspalte[Anzahl]“ je Gruppe, durch „|“ getrennt.</summary>
function Describe(const AGroups: TArray<TAtlasSearchRoutineGroup>): string;
var
  mGroup: TAtlasSearchRoutineGroup;
begin
  Result := '';
  for mGroup in AGroups do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + Format('%s@%d:%d[%d]', [mGroup.Caption, mGroup.HeadLine, mGroup.HeadColumn,
      Length(mGroup.Entries)]);
  end;
end;

procedure TAtlasSearchRoutineGroupsTests.MethodsWithClassName;
const
  cText = 'implementation'#10 + // 1
    'procedure TFoo.A;'#10 + // 2
    'begin'#10 + // 3
    '  Foo;'#10 + // 4
    'end;'#10 + // 5
    'procedure TFoo.B;'#10 + // 6
    'begin'#10 + // 7
    '  Foo;'#10 + // 8
    'end;'#10 + // 9
    'procedure TFoo.C;'#10 + // 10
    'begin'#10 + // 11
    '  Foo;'#10 + // 12
    '  Foo;'#10 + // 13
    '  Foo;'#10 + // 14
    'end;'; // 15
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
begin
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(4, 3), Entry(8, 3), Entry(12, 3), Entry(13, 3),
    Entry(14, 3)], 4);
  Assert.AreEqual('TFoo.A@2:1[1]|TFoo.B@6:1[1]|TFoo.C@10:1[3]', Describe(mGroups));
  Assert.AreEqual(3, TAtlasSearchRoutineGroups.RoutineCount(mGroups));
  Assert.AreEqual(12, mGroups[2].Entries[0].Line);
  Assert.AreEqual(14, mGroups[2].Entries[2].Line);
end;

procedure TAtlasSearchRoutineGroupsTests.GroupLinesEqualsGroupOfJoinedText;
var
  mLines: TArray<string>;
  mEntries: TArray<TAtlasSearchEntry>;
begin
  mLines := TArray<string>.Create('implementation', 'procedure TFoo.A;', 'begin', '  Foo;', 'end;');
  mEntries := TArray<TAtlasSearchEntry>.Create(Entry(4, 3));
  Assert.AreEqual('TFoo.A@2:1[1]', Describe(TAtlasSearchRoutineGroups.GroupLines(mLines, mEntries, 4)));
  Assert.AreEqual(0, Integer(Length(TAtlasSearchRoutineGroups.GroupLines(nil, nil, 4))));
end;

procedure TAtlasSearchRoutineGroupsTests.ClassMethod;
const
  cText = 'implementation'#10 + // 1
    'class function TFoo.Make(const A: Integer): TFoo;'#10 + // 2
    'begin'#10 + // 3
    '  Foo;'#10 + // 4
    'end;'; // 5
begin
  Assert.AreEqual('TFoo.Make@2:1[1]', Describe(TAtlasSearchRoutineGroups.Group(cText, [Entry(4, 3)], 4)));
end;

procedure TAtlasSearchRoutineGroupsTests.NestedRoutines;
const
  cText = 'implementation'#10 + // 1
    'procedure TFoo.Outer;'#10 + // 2
    'var'#10 + // 3
    '  Foo: Integer;'#10 + // 4
    '  procedure Inner;'#10 + // 5
    '  begin'#10 + // 6
    '    Foo := 1;'#10 + // 7
    '  end;'#10 + // 8
    'begin'#10 + // 9
    '  Foo := 2;'#10 + // 10
    'end;'; // 11
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
begin
  // Der Treffer in Inner unterbricht die Treffer von Outer: Outer bleibt eine Gruppe.
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(4, 3), Entry(7, 5), Entry(10, 3)], 4);
  Assert.AreEqual('TFoo.Outer@2:1[2]|TFoo.Outer › Inner@5:3[1]', Describe(mGroups));
  Assert.AreEqual(2, TAtlasSearchRoutineGroups.RoutineCount(mGroups));
end;

procedure TAtlasSearchRoutineGroupsTests.AnonymousMethodCountsToOuter;
const
  cText = 'implementation'#10 + // 1
    'procedure TFoo.Run;'#10 + // 2
    'begin'#10 + // 3
    '  Each(procedure'#10 + // 4
    '  begin'#10 + // 5
    '    Foo;'#10 + // 6
    '  end);'#10 + // 7
    '  Foo;'#10 + // 8
    'end;'; // 9
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
begin
  // Pairs meldet die anonyme Methode nicht als Routine; die Zuordnung zur äußeren folgt schon daraus.
  Assert.AreEqual(1, Integer(Length(TAtlasSearchScopes.Routines(cText))), 'nur die äußere Routine');
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(6, 5), Entry(8, 3)], 4);
  Assert.AreEqual('TFoo.Run@2:1[2]', Describe(mGroups));
end;

procedure TAtlasSearchRoutineGroupsTests.HitsOutsideRoutinesGoToUnitLevel;
const
  cText = 'unit U;'#10 + // 1
    'interface'#10 + // 2
    'const cX = Foo;'#10 + // 3
    'implementation'#10 + // 4
    'procedure A;'#10 + // 5
    'begin'#10 + // 6
    '  Foo;'#10 + // 7
    'end;'#10 + // 8
    'initialization'#10 + // 9
    '  Foo;'; // 10
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
begin
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(3, 11), Entry(7, 3), Entry(10, 3)], 4);
  Assert.AreEqual('@3:11[2]|A@5:1[1]', Describe(mGroups));
  Assert.AreEqual('', mGroups[0].Caption);
  Assert.AreEqual(3, mGroups[0].Entries[0].Line);
  Assert.AreEqual(10, mGroups[0].Entries[1].Line);
end;

procedure TAtlasSearchRoutineGroupsTests.HeadPosition;
const
  cText = 'implementation'#10 + // 1
    'procedure TFoo.Outer;'#10 + // 2
    '  procedure Inner;'#10 + // 3
    '  begin'#10 + // 4
    '    Foo;'#10 + // 5
    '  end;'#10 + // 6
    'begin'#10 + // 7
    'end;'; // 8
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
begin
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(5, 5)], 4);
  Assert.AreEqual(1, Integer(Length(mGroups)));
  Assert.AreEqual(3, mGroups[0].HeadLine);
  Assert.AreEqual(3, mGroups[0].HeadColumn);
end;

procedure TAtlasSearchRoutineGroupsTests.RoutineCountExcludesUnitLevel;
const
  cText = 'const cX = Foo;'#10 + // 1
    'procedure A;'#10 + // 2
    'begin'#10 + // 3
    '  Foo;'#10 + // 4
    'end;'; // 5
begin
  Assert.AreEqual(1, TAtlasSearchRoutineGroups.RoutineCount(
    TAtlasSearchRoutineGroups.Group(cText, [Entry(1, 11), Entry(4, 3)], 4)));
  Assert.AreEqual(0, TAtlasSearchRoutineGroups.RoutineCount(
    TAtlasSearchRoutineGroups.Group(cText, [Entry(1, 11)], 4)));
end;

procedure TAtlasSearchRoutineGroupsTests.EmptyEntries;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasSearchRoutineGroups.Group('procedure A; begin end;', nil, 4))));
  Assert.AreEqual(0, TAtlasSearchRoutineGroups.RoutineCount(nil));
end;

procedure TAtlasSearchRoutineGroupsTests.BrokenTextDoesNotRaise;
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
  mTotal: Integer;
  mGroup: TAtlasSearchRoutineGroup;
begin
  mGroups := TAtlasSearchRoutineGroups.Group('procedure begin end end ( ''x'#10'procedure X; begin'#10'  Foo',
    [Entry(1, 3), Entry(3, 3), Entry(40, 1)], 4);
  mTotal := 0;
  for mGroup in mGroups do
  begin
    mTotal := mTotal + Length(mGroup.Entries);
  end;
  Assert.AreEqual(3, mTotal, 'kein Treffer geht verloren');
end;

procedure TAtlasSearchRoutineGroupsTests.HitsOnHeaderAndEndBelongToTheRoutine;
const
  cText = 'implementation'#10 + // 1
    'procedure TFoo.A;'#10 + // 2
    'begin'#10 + // 3
    'end;'#10 + // 4
    'const cX = Foo;'; // 5
begin
  // Kopfzeile (Name), end (erste Spalte) und die Zeile danach (Unit-Ebene).
  Assert.AreEqual('TFoo.A@2:1[2]|@5:11[1]',
    Describe(TAtlasSearchRoutineGroups.Group(cText, [Entry(2, 11), Entry(4, 1), Entry(5, 11)], 4)));
end;

procedure TAtlasSearchRoutineGroupsTests.HitInVarSectionBelongsToTheRoutine;
const
  cText = 'implementation'#10 + // 1
    'procedure TFoo.A;'#10 + // 2
    'var'#10 + // 3
    '  Foo: Integer;'#10 + // 4
    'begin'#10 + // 5
    'end;'; // 6
begin
  Assert.AreEqual('TFoo.A@2:1[1]', Describe(TAtlasSearchRoutineGroups.Group(cText, [Entry(4, 3)], 4)));
end;

procedure TAtlasSearchRoutineGroupsTests.HitInTypeDeclarationIsUnitLevel;
const
  cText = 'type'#10 + // 1
    '  TFoo = class'#10 + // 2
    '    FFoo: Integer;'#10 + // 3
    '  end;'#10 + // 4
    'implementation'#10 + // 5
    'procedure TFoo.A;'#10 + // 6
    'begin'#10 + // 7
    'end;'; // 8
begin
  Assert.AreEqual('@3:5[1]', Describe(TAtlasSearchRoutineGroups.Group(cText, [Entry(3, 5)], 4)));
end;

procedure TAtlasSearchRoutineGroupsTests.InnerRoutineInterruptsOuterHitsOnlyOneGroup;
const
  cText = 'implementation'#10 + // 1
    'procedure TFoo.Outer;'#10 + // 2
    '  procedure Inner;'#10 + // 3
    '  begin'#10 + // 4
    '    Foo;'#10 + // 5
    '  end;'#10 + // 6
    'begin'#10 + // 7
    '  Foo;'#10 + // 8
    '  Foo;'#10 + // 9
    'end;'; // 10
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
begin
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(5, 5), Entry(8, 3), Entry(9, 3)], 4);
  Assert.AreEqual('TFoo.Outer › Inner@3:3[1]|TFoo.Outer@2:1[2]', Describe(mGroups));
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(8, 3), Entry(5, 5), Entry(9, 3)], 4);
  Assert.AreEqual('TFoo.Outer@2:1[2]|TFoo.Outer › Inner@3:3[1]', Describe(mGroups));
end;

procedure TAtlasSearchRoutineGroupsTests.TabsAreResolvedForHitsAndHead;
const
  cText = 'implementation'#10 + // 1
    'procedure TFoo.Outer;'#10 + // 2
    #9'procedure Inner;'#10 + // 3
    #9'begin'#10 + // 4
    #9#9'Foo;'#10 + // 5
    #9'end;'#10 + // 6
    'begin'#10 + // 7
    'end;'; // 8
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
begin
  // Das end von Inner steht bei Tabbreite 4 in Editorspalte 5; als Zeichenindex 4 läge es schon hinter dem end.
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(5, 9), Entry(6, 5)], 4);
  Assert.AreEqual('TFoo.Outer › Inner@3:5[2]', Describe(mGroups));
  // Tabbreite 8: Das Wort steht erst in Spalte 9.
  mGroups := TAtlasSearchRoutineGroups.Group(cText, [Entry(6, 9)], 8);
  Assert.AreEqual('TFoo.Outer › Inner@3:9[1]', Describe(mGroups));
end;

procedure TAtlasSearchRoutineGroupsTests.ManyEntriesStayFast;
var
  mText: string;
  mEntries: TArray<TAtlasSearchEntry>;
  mGroups: TArray<TAtlasSearchRoutineGroup>;
  mWatch: TStopwatch;
  I: Integer;
begin
  mText := '';
  SetLength(mEntries, 200);
  for I := 0 to 99 do
  begin
    mText := mText + Format('procedure T%d;'#10'begin'#10'  Foo;'#10'  Foo;'#10'end;'#10, [I]);
    mEntries[I * 2] := Entry(I * 5 + 3, 3);
    mEntries[I * 2 + 1] := Entry(I * 5 + 4, 3);
  end;
  mWatch := TStopwatch.StartNew;
  mGroups := TAtlasSearchRoutineGroups.Group(mText, mEntries, 4);
  mWatch.Stop;
  Assert.AreEqual(100, TAtlasSearchRoutineGroups.RoutineCount(mGroups));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 2000, 'Gruppieren dauert zu lange');
end;

procedure TAtlasSearchRoutineGroupsTests.RoutineNamedOperator;
const
  cText = 'implementation'#10 + // 1
    'function Operator: string;'#10 + // 2
    'begin'#10 + // 3
    '  Foo;'#10 + // 4
    'end;'#10 + // 5
    'end.'#10;
begin
  Assert.AreEqual('Operator@2:1[1]', Describe(TAtlasSearchRoutineGroups.Group(cText, [Entry(4, 3)], 4)));
end;

end.
