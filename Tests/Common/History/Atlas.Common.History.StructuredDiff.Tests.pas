unit Atlas.Common.History.StructuredDiff.Tests;

// Tests des Vergleichs nach Klassen und Methoden (#2055): gleich, verschoben, geändert, neu, entfernt,
// umbenannt, Überladungen über die Signatur, verschoben und zugleich geändert, nicht parsbarer Stand.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.StructuredDiff;

type
  [TestFixture]
  TStructuredDiffTests = class
  private
    FResult: TStructuredDiffResult;
    procedure Compare(const AOld, ANew: array of string);
    function EntryNamed(const AName: string): TStructuredEntry;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SameTextHasOnlySameEntries;
    [Test]
    procedure SwappedMethodsAreMovedNotChanged;
    [Test]
    procedure ChangedMethodCarriesOnlyItsOwnText;
    [Test]
    procedure AddedAndRemovedRoutines;
    [Test]
    procedure OverloadsAreKeptApartBySignature;
    [Test]
    procedure SimilarBodyUnderNewNameIsRenamed;
    [Test]
    procedure MovedAndChangedIsChangedAndRelocated;
    [Test]
    procedure UnparsableTextFallsBack;
    [Test]
    procedure TypeDeclarationIsAnEntry;
    [Test]
    procedure SameKeyTwiceKeepsBothEntries;
    /// <summary>Die Marke { TCalc } bleibt oben stehen, wenn eine andere Methode die erste wird.</summary>
    [Test]
    procedure ClassMarkBelongsToNoMethod;
    /// <summary>Andere Parameter unter demselben Namen: ein geänderter Eintrag, kein neuer und ein entfernter.
    /// </summary>
    [Test]
    procedure ChangedSignatureIsChanged;
    /// <summary>initialization und finalization heißen verschieden.</summary>
    [Test]
    procedure FinalizationHasItsOwnName;
    /// <summary>Eine neue Vorwärtsdeklaration ist ein eigener Eintrag, die Klasse bleibt gleich.</summary>
    [Test]
    procedure ForwardDeclarationIsItsOwnEntry;
    /// <summary>Attribut über und Kommentar hinter der Deklaration zählen zu ihrem Teil.</summary>
    [Test]
    procedure AttributeAndTrailingCommentCount;
    /// <summary>Aus der implementation in den interface-Teil gezogen: verschoben.</summary>
    [Test]
    procedure TypeMovedToInterfaceIsMoved;
    /// <summary>uses und Direktiven haben keinen Eintrag, aber das Ergebnis sagt, dass sie sich geändert haben.
    /// </summary>
    [Test]
    procedure ChangeOutsideOfPartsIsNoted;
    /// <summary>Ein Programm ist kein Fehler im Quelltext.</summary>
    [Test]
    procedure ProgramIsNoUnit;
    /// <summary>Ohne alten Stand ist alles neu.</summary>
    [Test]
    procedure EmptyOldTextHasOnlyNewParts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.DeclarationParts;

const
  cHead =
    'unit Probe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TCalc = class'#10 +
    '    function Add(A, B: Integer): Integer;'#10 +
    '    function Sub(A, B: Integer): Integer;'#10 +
    '    function Sum(const AValues: array of Integer): Integer;'#10 +
    '  end;'#10 +
    'implementation'#10;
  cAdd =
    'function TCalc.Add(A, B: Integer): Integer;'#10 +
    'begin'#10 +
    '  Result := A + B;'#10 +
    'end;'#10;
  cAddChanged =
    'function TCalc.Add(A, B: Integer): Integer;'#10 +
    'begin'#10 +
    '  Result := B + A;'#10 +
    'end;'#10;
  cSub =
    'function TCalc.Sub(A, B: Integer): Integer;'#10 +
    'begin'#10 +
    '  Result := A - B;'#10 +
    'end;'#10;
  cSum =
    'function TCalc.Sum(const AValues: array of Integer): Integer;'#10 +
    'var'#10 +
    '  mValue: Integer;'#10 +
    'begin'#10 +
    '  Result := 0;'#10 +
    '  for mValue in AValues do'#10 +
    '  begin'#10 +
    '    Result := Result + mValue;'#10 +
    '  end;'#10 +
    'end;'#10;
  cTotal =
    'function TCalc.Total(const AItems: array of Integer): Integer;'#10 +
    'var'#10 +
    '  mItem: Integer;'#10 +
    'begin'#10 +
    '  Result := 0;'#10 +
    '  for mItem in AItems do'#10 +
    '  begin'#10 +
    '    Result := Result + mItem;'#10 +
    '  end;'#10 +
    'end;'#10;
  cShowInt =
    'procedure Show(AValue: Integer); overload;'#10 +
    'begin'#10 +
    '  Writeln(AValue);'#10 +
    'end;'#10;
  cShowText =
    'procedure Show(const AValue: string); overload;'#10 +
    'begin'#10 +
    '  Writeln(AValue);'#10 +
    'end;'#10;
  cShowTextChanged =
    'procedure Show(const AValue: string); overload;'#10 +
    'begin'#10 +
    '  Writeln(''['' + AValue + '']'');'#10 +
    'end;'#10;
  cTail = 'end.'#10;

{ TStructuredDiffTests }

procedure TStructuredDiffTests.TearDown;
begin
  FResult := Default(TStructuredDiffResult);
end;

procedure TStructuredDiffTests.Compare(const AOld, ANew: array of string);
begin
  FResult := TStructuredDiff.Compare(string.Join('', AOld), string.Join('', ANew));
end;

function TStructuredDiffTests.EntryNamed(const AName: string): TStructuredEntry;
var
  mEntry: TStructuredEntry;
begin
  for mEntry in FResult.Entries do
  begin
    if mEntry.Name = AName then
    begin
      Exit(mEntry);
    end;
  end;
  Assert.Fail('missing entry ' + AName);
  Result := Default(TStructuredEntry);
end;

procedure TStructuredDiffTests.SameTextHasOnlySameEntries;
begin
  Compare([cHead, cAdd, cSub, cTail], [cHead, cAdd, cSub, cTail]);
  Assert.IsTrue(FResult.Parsed);
  Assert.AreEqual(3, Integer(Length(FResult.Entries)), 'TCalc, Add, Sub');
  Assert.AreEqual(3, FResult.Count(TStructuredState.Same));
end;

procedure TStructuredDiffTests.SwappedMethodsAreMovedNotChanged;
begin
  Compare([cHead, cAdd, cSub, cSum, cTail], [cHead, cSum, cAdd, cSub, cTail]);
  Assert.AreEqual(0, FResult.Count(TStructuredState.Changed));
  Assert.AreEqual<TStructuredState>(TStructuredState.Moved, EntryNamed('TCalc.Sum').State);
  Assert.AreEqual<TStructuredState>(TStructuredState.Same, EntryNamed('TCalc.Add').State);
  Assert.AreEqual<TStructuredState>(TStructuredState.Same, EntryNamed('TCalc.Sub').State);
end;

procedure TStructuredDiffTests.ChangedMethodCarriesOnlyItsOwnText;
var
  mEntry: TStructuredEntry;
begin
  Compare([cHead, cAdd, cSub, cTail], [cHead, cAddChanged, cSub, cTail]);
  mEntry := EntryNamed('TCalc.Add');
  Assert.AreEqual<TStructuredState>(TStructuredState.Changed, mEntry.State);
  Assert.IsFalse(mEntry.Relocated);
  Assert.AreEqual('TCalc', mEntry.Owner);
  Assert.AreEqual<TDeclarationPartKind>(TDeclarationPartKind.Routine, mEntry.Kind);
  Assert.AreEqual(cAdd.TrimRight, mEntry.OldSide.Text.TrimRight);
  Assert.AreEqual(cAddChanged.TrimRight, mEntry.NewSide.Text.TrimRight);
  Assert.AreEqual(9, mEntry.OldSide.StartLine);
  Assert.AreEqual(12, mEntry.OldSide.EndLine);
  Assert.AreEqual(1, FResult.Count(TStructuredState.Changed));
end;

procedure TStructuredDiffTests.AddedAndRemovedRoutines;
var
  mRemoved: TStructuredEntry;
begin
  Compare([cHead, cAdd, cSub, cTail], [cHead, cAdd, cShowInt, cTail]);
  Assert.AreEqual<TStructuredState>(TStructuredState.Added, EntryNamed('Show').State);
  mRemoved := EntryNamed('TCalc.Sub');
  Assert.AreEqual<TStructuredState>(TStructuredState.Removed, mRemoved.State);
  Assert.IsTrue(mRemoved.HasOld);
  Assert.IsFalse(mRemoved.HasNew);
  Assert.AreEqual(1, FResult.Count(TStructuredState.Added));
  Assert.AreEqual(1, FResult.Count(TStructuredState.Removed));
end;

procedure TStructuredDiffTests.OverloadsAreKeptApartBySignature;
var
  mEntry: TStructuredEntry;
  mChanged: string;
begin
  Compare([cHead, cShowInt, cShowText, cTail], [cHead, cShowInt, cShowTextChanged, cTail]);
  Assert.AreEqual(1, FResult.Count(TStructuredState.Changed));
  mChanged := '';
  for mEntry in FResult.Entries do
  begin
    if mEntry.State = TStructuredState.Changed then
    begin
      mChanged := mEntry.Key;
    end;
  end;
  Assert.Contains(mChanged, 'string');
end;

procedure TStructuredDiffTests.SimilarBodyUnderNewNameIsRenamed;
var
  mEntry: TStructuredEntry;
begin
  Compare([cHead, cAdd, cSum, cTail], [cHead, cAdd, cTotal, cTail]);
  mEntry := EntryNamed('TCalc.Total');
  Assert.AreEqual<TStructuredState>(TStructuredState.Renamed, mEntry.State);
  Assert.AreEqual('TCalc.Sum', mEntry.OldSide.Name);
  Assert.IsTrue(mEntry.Similarity > 0.9);
  Assert.AreEqual(0, FResult.Count(TStructuredState.Added));
  Assert.AreEqual(0, FResult.Count(TStructuredState.Removed));
end;

procedure TStructuredDiffTests.MovedAndChangedIsChangedAndRelocated;
var
  mEntry: TStructuredEntry;
begin
  Compare([cHead, cAdd, cSub, cSum, cTail], [cHead, cSub, cSum, cAddChanged, cTail]);
  mEntry := EntryNamed('TCalc.Add');
  Assert.AreEqual<TStructuredState>(TStructuredState.Changed, mEntry.State);
  Assert.IsTrue(mEntry.Relocated);
  Assert.AreEqual<TStructuredState>(TStructuredState.Same, EntryNamed('TCalc.Sum').State);
end;

procedure TStructuredDiffTests.UnparsableTextFallsBack;
begin
  Compare([cHead, cAdd, cTail], [cHead, 'function TCalc.Add(A, B: Integer): Integer;'#10'begin'#10'  Result := (A + ;'#10,
    cTail]);
  Assert.IsFalse(FResult.Parsed);
  Assert.AreEqual(0, Integer(Length(FResult.Entries)));
end;

procedure TStructuredDiffTests.TypeDeclarationIsAnEntry;
var
  mEntry: TStructuredEntry;
begin
  Compare([cHead, cAdd, cTail], [cHead.Replace('    function Sum', '    // Sum'#10'    function Sum'), cAdd, cTail]);
  mEntry := EntryNamed('TCalc');
  Assert.AreEqual<TStructuredState>(TStructuredState.Changed, mEntry.State);
  Assert.AreEqual<TStructuredState>(TStructuredState.Same, EntryNamed('TCalc.Add').State);
end;

procedure TStructuredDiffTests.SameKeyTwiceKeepsBothEntries;
const
  // Generische Typen gleichen Namens mit verschieden vielen Typparametern haben denselben Namen ohne Parameter.
  cTwice =
    'unit Probe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TPair<T> = record'#10 +
    '    A: T;'#10 +
    '  end;'#10 +
    '  TPair<K, V> = record'#10 +
    '    A: K;'#10 +
    '    B: V;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.'#10;
begin
  Compare([cTwice], [cTwice.Replace('    B: V;', '    B: V;'#10'    C: V;')]);
  Assert.AreEqual(2, Integer(Length(FResult.Entries)));
  Assert.AreEqual(1, FResult.Count(TStructuredState.Changed));
  Assert.AreEqual(1, FResult.Count(TStructuredState.Same));
end;

procedure TStructuredDiffTests.ClassMarkBelongsToNoMethod;
begin
  Compare([cHead, '{ TCalc }'#10#10, cAdd, #10, cSub, cTail], [cHead, '{ TCalc }'#10#10, cSub, #10, cAdd, cTail]);
  Assert.AreEqual(0, FResult.Count(TStructuredState.Changed));
  Assert.AreEqual(1, FResult.Count(TStructuredState.Moved));
  Assert.IsFalse(FResult.OtherChanged);
end;

procedure TStructuredDiffTests.ChangedSignatureIsChanged;
begin
  Compare([cHead, cAdd, cSub, cTail], [cHead, cAdd.Replace('A, B: Integer', 'A, B, C: Integer'), cSub, cTail]);
  Assert.AreEqual<TStructuredState>(TStructuredState.Changed, EntryNamed('TCalc.Add').State);
  Assert.AreEqual(3, Integer(Length(FResult.Entries)));
end;

procedure TStructuredDiffTests.FinalizationHasItsOwnName;
begin
  Compare([cHead, 'initialization'#10'  A;'#10'finalization'#10'  B;'#10, cTail],
    [cHead, 'initialization'#10'  A;'#10'finalization'#10'  C;'#10, cTail]);
  Assert.AreEqual<TStructuredState>(TStructuredState.Same, EntryNamed('initialization').State);
  Assert.AreEqual<TStructuredState>(TStructuredState.Changed, EntryNamed('finalization').State);
end;

procedure TStructuredDiffTests.ForwardDeclarationIsItsOwnEntry;
begin
  Compare([cHead, cTail], [cHead.Replace('type'#10, 'type'#10'  TCalc = class;'#10), cTail]);
  Assert.AreEqual<TStructuredState>(TStructuredState.Same, EntryNamed('TCalc').State);
  Assert.AreEqual<TStructuredState>(TStructuredState.Added, EntryNamed('TCalc.forward').State);
end;

procedure TStructuredDiffTests.AttributeAndTrailingCommentCount;
begin
  Compare([cHead.Replace('  TCalc =', '  [Alt]'#10'  TCalc ='), cTail],
    [cHead.Replace('  TCalc =', '  [Neu]'#10'  TCalc ='), cTail]);
  Assert.AreEqual<TStructuredState>(TStructuredState.Changed, EntryNamed('TCalc').State);
  Assert.IsFalse(FResult.OtherChanged);
  Compare([cHead, 'const'#10'  cMax = 3; // Stück'#10, cTail], [cHead, 'const'#10'  cMax = 3; // Kisten'#10, cTail]);
  Assert.AreEqual<TStructuredState>(TStructuredState.Changed, EntryNamed('cMax').State);
  Assert.IsFalse(FResult.OtherChanged);
end;

procedure TStructuredDiffTests.TypeMovedToInterfaceIsMoved;
const
  cTypes = 'type'#10'  TSumme = record'#10'    A, B, C: Integer;'#10'    D: string;'#10'    E: TObject;'#10 +
    '    F: Boolean;'#10'    G: TArray<Integer>;'#10'  end;'#10;
begin
  Compare([cHead, cTypes, cTail], [cHead.Replace('implementation'#10, cTypes + 'implementation'#10), cTail]);
  Assert.AreEqual<TStructuredState>(TStructuredState.Moved, EntryNamed('TSumme').State);
end;

procedure TStructuredDiffTests.ChangeOutsideOfPartsIsNoted;
begin
  Compare([cHead, 'uses A;'#10, cAdd, cTail], [cHead, 'uses A, B;'#10, cAdd, cTail]);
  Assert.IsTrue(FResult.OtherChanged);
  Assert.AreEqual(2, FResult.Count(TStructuredState.Same));
  Compare([cHead, 'uses A;'#10, cAdd, cTail], [cHead, 'uses'#10'  A;'#10#10, cAdd, cTail]);
  Assert.IsFalse(FResult.OtherChanged, 'nur anders umbrochen');
end;

procedure TStructuredDiffTests.ProgramIsNoUnit;
begin
  Compare(['program P;'#10'begin'#10'end.'], ['program P;'#10'begin'#10'  A;'#10'end.']);
  Assert.IsFalse(FResult.Parsed);
  Assert.IsTrue(FResult.NoUnit);
  Compare([cHead, cTail], [cHead, 'procedure (;'#10, cTail]);
  Assert.IsFalse(FResult.NoUnit);
end;

procedure TStructuredDiffTests.EmptyOldTextHasOnlyNewParts;
begin
  Compare([''], [cHead, 'uses A;'#10, cAdd, cTail]);
  Assert.IsTrue(FResult.Parsed);
  Assert.AreEqual(2, FResult.Count(TStructuredState.Added));
  Assert.IsFalse(FResult.OtherChanged);
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredDiffTests);

end.
