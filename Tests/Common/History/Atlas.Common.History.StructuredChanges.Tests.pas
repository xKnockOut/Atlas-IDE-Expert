unit Atlas.Common.History.StructuredChanges.Tests;

// Tests der Zeilen für den Strukturvergleich im Reiter „Verlauf“ (#3954): unveränderte Teile nur gezählt,
// geändert mit Zeilenzahlen, neu, entfernt, nur umbenannt (ein Bezeichner, Zahl der Stellen), in eine andere
// Unit desselben Commits verschoben (Rumpf gleich oder geändert), Klassen in Klassen, nicht parsbarer Stand.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.StructuredChanges;

type
  [TestFixture]
  TStructuredChangesTests = class
  private
    FResult: TStructuredChanges;
    procedure Build(const AOld, ANew: array of string); overload;
    procedure Build(const AOld, ANew: array of string; const AUnits: TArray<TStructuredUnitText>); overload;
    function ChangeNamed(const AName: string): TStructuredChange;
    function UnitText(const AFileName, AOldText, ANewText: string): TStructuredUnitText;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnchangedPartsAreCountedNotListed;
    [Test]
    procedure ChangedMethodCountsLines;
    [Test]
    procedure AddedAndRemovedMethods;
    [Test]
    procedure FieldRenameIsOneRowWithPlaces;
    [Test]
    procedure RenameWithFurtherChangeStaysChanged;
    [Test]
    procedure MethodRenameIsOneRowWithPlaces;
    [Test]
    procedure RenamedMethodWithChangedBody;
    [Test]
    procedure MethodMovedToNewUnitOfCommit;
    [Test]
    procedure MethodMovedToChangedUnitWithChangedBody;
    [Test]
    procedure MethodInUnchangedTargetStaysRemoved;
    [Test]
    procedure ReorderedMethodIsMovedWithinFile;
    [Test]
    procedure NestedClassMethodIsChanged;
    [Test]
    procedure UnparsableTextFallsBack;
  end;

implementation

uses
  System.SysUtils;

const
  cHead =
    'unit Kasse.Main;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '  private'#10 +
    '    FTimeout: Integer;'#10 +
    '  public'#10 +
    '    procedure Buchen(AValue: Integer);'#10 +
    '    function ParseBon(const AText: string): Integer;'#10 +
    '  end;'#10 +
    'implementation'#10;
  cHeadRenamed =
    'unit Kasse.Main;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '  private'#10 +
    '    FTimeoutMs: Integer;'#10 +
    '  public'#10 +
    '    procedure Buchen(AValue: Integer);'#10 +
    '    function ParseBon(const AText: string): Integer;'#10 +
    '  end;'#10 +
    'implementation'#10;
  cBuchen =
    'procedure TKasse.Buchen(AValue: Integer);'#10 +
    'begin'#10 +
    '  if AValue > FTimeout then'#10 +
    '    FTimeout := AValue;'#10 +
    'end;'#10;
  cBuchenRenamed =
    'procedure TKasse.Buchen(AValue: Integer);'#10 +
    'begin'#10 +
    '  if AValue > FTimeoutMs then'#10 +
    '    FTimeoutMs := AValue;'#10 +
    'end;'#10;
  cBuchenRenamedAndChanged =
    'procedure TKasse.Buchen(AValue: Integer);'#10 +
    'begin'#10 +
    '  if AValue >= FTimeoutMs then'#10 +
    '    FTimeoutMs := AValue;'#10 +
    'end;'#10;
  cBuchenChanged =
    'procedure TKasse.Buchen(AValue: Integer);'#10 +
    'begin'#10 +
    '  if AValue > FTimeout then'#10 +
    '  begin'#10 +
    '    FTimeout := AValue;'#10 +
    '  end;'#10 +
    'end;'#10;
  cParseBon =
    'function TKasse.ParseBon(const AText: string): Integer;'#10 +
    'begin'#10 +
    '  Result := StrToIntDef(Trim(AText), 0);'#10 +
    'end;'#10;
  cStorno =
    'procedure Storno;'#10 +
    'begin'#10 +
    '  Writeln(''Storno'');'#10 +
    'end;'#10;
  cHeadReadBon =
    'unit Kasse.Main;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '  private'#10 +
    '    FTimeout: Integer;'#10 +
    '  public'#10 +
    '    procedure Buchen(AValue: Integer);'#10 +
    '    function ReadBon(const AText: string): Integer;'#10 +
    '  end;'#10 +
    'implementation'#10;
  cReadBon =
    'function TKasse.ReadBon(const AText: string): Integer;'#10 +
    'begin'#10 +
    '  Result := StrToIntDef(Trim(AText), 0);'#10 +
    'end;'#10;
  cReadBonChanged =
    'function TKasse.ReadBon(const AText: string): Integer;'#10 +
    'begin'#10 +
    '  Result := StrToIntDef(Trim(AText), 1);'#10 +
    'end;'#10;
  cTail = 'end.'#10;
  cBonUnit =
    'unit Kasse.Bon;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBon = class'#10 +
    '    function ParseBon(const AText: string): Integer;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'uses System.SysUtils;'#10 +
    'function TBon.ParseBon(const AText: string): Integer;'#10 +
    'begin'#10 +
    '  Result := StrToIntDef(Trim(AText), 0);'#10 +
    'end;'#10 +
    'end.'#10;
  cBonUnitOld =
    'unit Kasse.Bon;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBon = class'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.'#10;
  cBonUnitChanged =
    'unit Kasse.Bon;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBon = class'#10 +
    '    function ParseBon(const AText: string): Integer;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'uses System.SysUtils;'#10 +
    'function TBon.ParseBon(const AText: string): Integer;'#10 +
    'begin'#10 +
    '  Result := StrToIntDef(AText.Trim, -1);'#10 +
    'end;'#10 +
    'end.'#10;
  cNestedHead =
    'unit Nested;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TOuter = class'#10 +
    '  type'#10 +
    '    TInner = class'#10 +
    '      procedure Run;'#10 +
    '    end;'#10 +
    '  end;'#10 +
    'implementation'#10;
  cInnerRun =
    'procedure TOuter.TInner.Run;'#10 +
    'begin'#10 +
    '  Writeln(1);'#10 +
    'end;'#10;
  cInnerRunChanged =
    'procedure TOuter.TInner.Run;'#10 +
    'begin'#10 +
    '  Writeln(2);'#10 +
    'end;'#10;

{ TStructuredChangesTests }

procedure TStructuredChangesTests.TearDown;
begin
  FResult := Default(TStructuredChanges);
end;

procedure TStructuredChangesTests.Build(const AOld, ANew: array of string);
begin
  Build(AOld, ANew, nil);
end;

procedure TStructuredChangesTests.Build(const AOld, ANew: array of string;
  const AUnits: TArray<TStructuredUnitText>);
begin
  FResult := TStructuredChangeList.Build(string.Join('', AOld), string.Join('', ANew), AUnits);
end;

/// <summary>Zeile ALine von AText, ab 0.</summary>
function UnitLine(const AText: string; ALine: Integer): string;
begin
  Result := AText.Replace(#13#10, #10).Split([#10])[ALine];
end;

function TStructuredChangesTests.UnitText(const AFileName, AOldText, ANewText: string): TStructuredUnitText;
begin
  Result.FileName := AFileName;
  Result.OldText := AOldText;
  Result.NewText := ANewText;
end;

function TStructuredChangesTests.ChangeNamed(const AName: string): TStructuredChange;
var
  mChange: TStructuredChange;
begin
  for mChange in FResult.Changes do
  begin
    if mChange.Name = AName then
    begin
      Exit(mChange);
    end;
  end;
  Assert.Fail('missing change ' + AName);
  Result := Default(TStructuredChange);
end;

procedure TStructuredChangesTests.UnchangedPartsAreCountedNotListed;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cBuchen, cParseBon, cTail]);
  Assert.IsTrue(FResult.Parsed);
  Assert.AreEqual(0, Integer(Length(FResult.Changes)));
  Assert.AreEqual(3, FResult.Unchanged, 'TKasse, Buchen, ParseBon');
end;

procedure TStructuredChangesTests.ChangedMethodCountsLines;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cBuchenChanged, cParseBon, cTail]);
  mChange := ChangeNamed('TKasse.Buchen');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, mChange.Kind);
  Assert.AreEqual(2, mChange.AddedLines);
  Assert.AreEqual(0, mChange.RemovedLines);
  Assert.IsTrue(mChange.EntryIndex >= 0);
  Assert.AreEqual('TKasse.Buchen', FResult.Diff.Entries[mChange.EntryIndex].Name);
  Assert.AreEqual(2, FResult.Unchanged);
end;

procedure TStructuredChangesTests.AddedAndRemovedMethods;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cBuchen, cStorno, cTail]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Added, ChangeNamed('Storno').Kind);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Removed, ChangeNamed('TKasse.ParseBon').Kind);
  Assert.AreEqual(4, ChangeNamed('Storno').AddedLines);
  Assert.AreEqual(4, ChangeNamed('TKasse.ParseBon').RemovedLines);
end;

procedure TStructuredChangesTests.FieldRenameIsOneRowWithPlaces;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadRenamed, cBuchenRenamed, cParseBon, cTail]);
  Assert.AreEqual(1, Integer(Length(FResult.Changes)), 'nur die Zeile der Umbenennung');
  mChange := FResult.Changes[0];
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.IdentifierRenamed, mChange.Kind);
  Assert.AreEqual('FTimeout', mChange.OldIdentifier);
  Assert.AreEqual('FTimeoutMs', mChange.NewIdentifier);
  Assert.AreEqual(3, mChange.Places, 'Feld und zwei Stellen in Buchen');
  Assert.AreEqual(-1, mChange.EntryIndex);
  Assert.AreEqual(1, FResult.Unchanged);
end;

procedure TStructuredChangesTests.RenameWithFurtherChangeStaysChanged;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadRenamed, cBuchenRenamedAndChanged, cParseBon, cTail]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, ChangeNamed('TKasse.Buchen').Kind);
  Assert.AreEqual(1, ChangeNamed('FTimeout').Places, 'nur das Feld in TKasse');
end;

procedure TStructuredChangesTests.MethodRenameIsOneRowWithPlaces;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadReadBon, cBuchen, cReadBon, cTail]);
  Assert.AreEqual(1, Integer(Length(FResult.Changes)));
  mChange := ChangeNamed('ParseBon');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.IdentifierRenamed, mChange.Kind);
  Assert.AreEqual('ReadBon', mChange.NewIdentifier);
  Assert.AreEqual(2, mChange.Places, 'Deklaration und Kopf des Rumpfs');
end;

procedure TStructuredChangesTests.RenamedMethodWithChangedBody;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cBuchen, cReadBonChanged, cTail]);
  mChange := ChangeNamed('TKasse.ReadBon');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Renamed, mChange.Kind);
  Assert.AreEqual('TKasse.ParseBon', FResult.Diff.Entries[mChange.EntryIndex].OldSide.Name);
  Assert.AreEqual(2, mChange.AddedLines, 'Kopf und eine Zeile im Rumpf');
  Assert.AreEqual(2, mChange.RemovedLines);
end;

procedure TStructuredChangesTests.MethodMovedToNewUnitOfCommit;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cBuchen, cTail],
    [UnitText('Kasse.Bon.pas', '', cBonUnit)]);
  mChange := ChangeNamed('TKasse.ParseBon');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.MovedToUnit, mChange.Kind);
  Assert.AreEqual('Kasse.Bon.pas', mChange.TargetUnit);
  Assert.AreEqual('TBon.ParseBon', mChange.TargetName);
  Assert.IsTrue(UnitLine(cBonUnit, mChange.TargetLine).StartsWith('function TBon.ParseBon'),
    UnitLine(cBonUnit, mChange.TargetLine));
  Assert.IsFalse(mChange.BodyChanged);
end;

procedure TStructuredChangesTests.MethodMovedToChangedUnitWithChangedBody;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cBuchen, cTail],
    [UnitText('Kasse.Bon.pas', cBonUnitOld, cBonUnitChanged)]);
  mChange := ChangeNamed('TKasse.ParseBon');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.MovedToUnit, mChange.Kind);
  Assert.IsTrue(mChange.BodyChanged);
end;

procedure TStructuredChangesTests.MethodInUnchangedTargetStaysRemoved;
begin
  // Stand die Methode schon vorher in der Ziel-Unit, wurde sie nicht dorthin verschoben.
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cBuchen, cTail],
    [UnitText('Kasse.Bon.pas', cBonUnit, cBonUnit)]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Removed, ChangeNamed('TKasse.ParseBon').Kind);
end;

procedure TStructuredChangesTests.ReorderedMethodIsMovedWithinFile;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cParseBon, cBuchen, cTail]);
  Assert.AreEqual(1, Integer(Length(FResult.Changes)));
  mChange := FResult.Changes[0];
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Moved, mChange.Kind);
  Assert.AreEqual('', mChange.TargetUnit);
end;

procedure TStructuredChangesTests.NestedClassMethodIsChanged;
var
  mChange: TStructuredChange;
begin
  Build([cNestedHead, cInnerRun, cTail], [cNestedHead, cInnerRunChanged, cTail]);
  mChange := ChangeNamed('TOuter.TInner.Run');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, mChange.Kind);
  Assert.AreEqual(1, mChange.AddedLines);
  Assert.AreEqual(1, mChange.RemovedLines);
end;

procedure TStructuredChangesTests.UnparsableTextFallsBack;
begin
  Build([cHead, cBuchen, cTail], [cHead, 'procedure TKasse.Buchen(;'#10, cTail]);
  Assert.IsFalse(FResult.Parsed);
  Assert.AreEqual(0, Integer(Length(FResult.Changes)));
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredChangesTests);

end.
