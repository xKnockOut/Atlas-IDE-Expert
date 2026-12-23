unit Atlas.Common.History.StructuredChanges.Tests;

// Tests der Zeilen für den Strukturvergleich im Reiter „Verlauf“ (#3954): unveränderte Teile nur gezählt,
// geändert mit Zeilenzahlen, neu, entfernt, nur umbenannt (ein Bezeichner, Zahl der Stellen), in eine andere
// Unit desselben Commits verschoben (Rumpf gleich oder geändert), Klassen in Klassen, nicht parsbarer Stand.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.StructuredChanges,
  Atlas.Common.History.StructuredTargets;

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
    /// <summary>Ein ausgetauschter Bezeichner ohne umbenannte Deklaration ist eine Änderung.</summary>
    [Test]
    procedure ExchangedIdentifierIsChanged;
    /// <summary>Auch ein gelöschter oder geänderter Kommentar ist eine Änderung; nennt er nur den neuen Namen, nicht.
    /// </summary>
    [Test]
    procedure RenameWithOtherCommentIsChanged;
    /// <summary>Umbenannter Parameter: Die Deklaration steht im selben Teil.</summary>
    [Test]
    procedure RenamedParameterIsOneRow;
    /// <summary>Unit in drei aufgeteilt: Jede Klasse findet ihre eigenen Methoden, auch die gleich gebauten.</summary>
    [Test]
    procedure SplitIntoThreeUnitsKeepsClasses;
    /// <summary>Beim Umbenennen einer Klasse zählen auch die Stellen vor ihren Methoden.</summary>
    [Test]
    procedure ClassRenameCountsItsBodies;
    /// <summary>Eine zugleich verschobene und geänderte Methode sagt beides.</summary>
    [Test]
    procedure ChangedAndMovedSaysSo;
    /// <summary>Blöcke eines Eintrags und der, an dem man ihn liest.</summary>
    [Test]
    procedure LinesNameTheMainBlock;
    /// <summary>Eine private Routine steht in der anderen Unit auch im interface-Teil.</summary>
    [Test]
    procedure PrivateRoutineBecomesPublic;
    /// <summary>Ein gelöschter Konstruktor ist nicht in irgendeine neue Klasse verschoben.</summary>
    [Test]
    procedure DeletedConstructorStaysRemoved;
    /// <summary>Heißt die Methode wie ein Teil der Klasse, ist ihr Rumpf trotzdem gleich geblieben.</summary>
    [Test]
    procedure MovedMethodNamedLikeItsClass;
    /// <summary>Eine Konstante mit demselben Namen und anderem Wert ist keine verschobene.</summary>
    [Test]
    procedure MovedConstantKeepsItsValue;
    /// <summary>Andere große Units des Commits kosten nur Zeit, wenn etwas entfernt wurde.</summary>
    [Test]
    [Category('Benchmark')]
    procedure OtherUnitsAreReadOnlyForRemovedParts;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics;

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
  cHeadBuchen =
    'unit Kasse.Main;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '  private'#10 +
    '    FTimeout: Integer;'#10 +
    '  public'#10 +
    '    procedure Buchen(AValue: Integer);'#10 +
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
  Assert.AreEqual(5, FResult.Unchanged, 'TKasse, FTimeout, Buchen, ParseBon, Übriges');
end;

procedure TStructuredChangesTests.ChangedMethodCountsLines;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cBuchenChanged, cParseBon, cTail]);
  mChange := ChangeNamed('TKasse.Buchen(Integer)');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, mChange.Kind);
  Assert.AreEqual(2, mChange.AddedLines);
  Assert.AreEqual(0, mChange.RemovedLines);
  Assert.IsFalse(mChange.Relocated);
  Assert.AreEqual(4, FResult.Unchanged);
end;

procedure TStructuredChangesTests.AddedAndRemovedMethods;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadBuchen, cBuchen, cStorno, cTail]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Added, ChangeNamed('Storno').Kind);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Removed, ChangeNamed('TKasse.ParseBon(string)').Kind);
  Assert.AreEqual(4, ChangeNamed('Storno').AddedLines);
  Assert.AreEqual(5, ChangeNamed('TKasse.ParseBon(string)').RemovedLines, 'Deklaration und Rumpf');
end;

procedure TStructuredChangesTests.FieldRenameIsOneRowWithPlaces;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadRenamed, cBuchenRenamed, cParseBon, cTail]);
  Assert.AreEqual(1, Integer(Length(FResult.Changes)), 'nur die Zeile der Umbenennung');
  mChange := FResult.Changes[0];
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.IdentifierRenamed, mChange.Kind);
  Assert.AreEqual('FTimeout', mChange.OldName);
  Assert.AreEqual('FTimeoutMs', mChange.NewName);
  Assert.AreEqual(3, mChange.Places, 'Feld und zwei Stellen in Buchen');
  Assert.AreEqual(-1, mChange.NewMain);
  Assert.AreEqual(3, FResult.Unchanged);
end;

procedure TStructuredChangesTests.RenameWithFurtherChangeStaysChanged;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadRenamed, cBuchenRenamedAndChanged, cParseBon, cTail]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, ChangeNamed('TKasse.Buchen(Integer)').Kind);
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
  Assert.AreEqual('ReadBon', mChange.NewName);
  Assert.AreEqual(2, mChange.Places, 'Deklaration und Kopf des Rumpfs');
end;

procedure TStructuredChangesTests.RenamedMethodWithChangedBody;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadReadBon, cBuchen, cReadBonChanged, cTail]);
  mChange := ChangeNamed('TKasse.ReadBon(string)');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Renamed, mChange.Kind);
  Assert.AreEqual('TKasse.ParseBon(string)', mChange.OldName);
  Assert.AreEqual(3, mChange.AddedLines, 'Deklaration, Kopf und eine Zeile im Rumpf');
  Assert.AreEqual(3, mChange.RemovedLines);
end;

procedure TStructuredChangesTests.MethodMovedToNewUnitOfCommit;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadBuchen, cBuchen, cTail],
    [UnitText('Kasse.Bon.pas', '', cBonUnit)]);
  mChange := ChangeNamed('TKasse.ParseBon(string)');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.MovedToUnit, mChange.Kind);
  Assert.AreEqual('Kasse.Bon.pas', mChange.Target.FileName);
  Assert.AreEqual('TBon.ParseBon(string)', mChange.Target.Name);
  Assert.IsTrue(UnitLine(cBonUnit, mChange.Target.Line).StartsWith('function TBon.ParseBon'),
    UnitLine(cBonUnit, mChange.Target.Line));
  Assert.IsFalse(mChange.Target.BodyChanged);
end;

procedure TStructuredChangesTests.MethodMovedToChangedUnitWithChangedBody;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadBuchen, cBuchen, cTail],
    [UnitText('Kasse.Bon.pas', cBonUnitOld, cBonUnitChanged)]);
  mChange := ChangeNamed('TKasse.ParseBon(string)');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.MovedToUnit, mChange.Kind);
  Assert.IsTrue(mChange.Target.BodyChanged);
end;

procedure TStructuredChangesTests.MethodInUnchangedTargetStaysRemoved;
begin
  // Stand die Methode schon vorher in der Ziel-Unit, wurde sie nicht dorthin verschoben.
  Build([cHead, cBuchen, cParseBon, cTail], [cHeadBuchen, cBuchen, cTail],
    [UnitText('Kasse.Bon.pas', cBonUnit, cBonUnit)]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Removed, ChangeNamed('TKasse.ParseBon(string)').Kind);
end;

procedure TStructuredChangesTests.ReorderedMethodIsMovedWithinFile;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead, cParseBon, cBuchen, cTail]);
  Assert.AreEqual(1, Integer(Length(FResult.Changes)));
  mChange := FResult.Changes[0];
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Moved, mChange.Kind);
  Assert.AreEqual('', mChange.Target.FileName);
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

procedure TStructuredChangesTests.ExchangedIdentifierIsChanged;
const
  cOld = 'procedure Setze(ALeft, ARight: Integer);'#10'begin'#10'  Zeige(ALeft);'#10'  Merke(True);'#10'end;'#10;
begin
  Build([cHead, cOld, cTail], [cHead, cOld.Replace('Zeige(ALeft)', 'Zeige(ARight)'), cTail]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, ChangeNamed('Setze(Integer, Integer)').Kind);
  Build([cHead, cOld, cTail], [cHead, cOld.Replace('True', 'False'), cTail]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, ChangeNamed('Setze(Integer, Integer)').Kind);
  Assert.AreEqual(1, ChangeNamed('Setze(Integer, Integer)').AddedLines);
  Assert.AreEqual(1, ChangeNamed('Setze(Integer, Integer)').RemovedLines);
end;

procedure TStructuredChangesTests.RenameWithOtherCommentIsChanged;
var
  mOld: string;
begin
  mOld := cBuchen.Replace('begin'#10, 'begin'#10'  // FTimeout wächst nur'#10);
  Build([cHead, mOld, cTail], [cHeadRenamed, cBuchenRenamed, cTail]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, ChangeNamed('TKasse.Buchen(Integer)').Kind);
  Build([cHead, mOld, cTail], [cHeadRenamed, mOld.Replace('FTimeout', 'FTimeoutMs'), cTail]);
  Assert.AreEqual(1, Integer(Length(FResult.Changes)));
  Assert.AreEqual(3, ChangeNamed('FTimeout').Places, 'der Kommentar zählt nicht als Stelle');
end;

procedure TStructuredChangesTests.RenamedParameterIsOneRow;
begin
  Build([cHead, cBuchen, cTail], [cHead.Replace('AValue', 'AWert'), cBuchen.Replace('AValue', 'AWert'), cTail]);
  Assert.AreEqual(1, Integer(Length(FResult.Changes)));
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.IdentifierRenamed, ChangeNamed('AValue').Kind);
  Assert.AreEqual(4, ChangeNamed('AValue').Places);
end;

/// <summary>Rumpf von AName, in beiden Klassen gleich gebaut.</summary>
function ReadBody(const AName: string): string;
begin
  Result := string.Join(#10, ['', 'procedure ' + AName + ';', 'begin', '  FListe.Clear;', '  while not Ende do',
    '  begin', '    FListe.Add(Zeile);', '    Weiter;', '  end;', 'end;', '']);
end;

/// <summary>Unit AUnit mit den Klassen AClasses, je mit Lesen und Create.</summary>
function UnitWith(const AUnit: string; const AClasses: TArray<string>): string;
var
  mDecls, mBodies: string;
  mClass: string;
begin
  mDecls := '';
  mBodies := '';
  for mClass in AClasses do
  begin
    mDecls := string.Join(#10, [mDecls, '  ' + mClass + ' = class', '    constructor Create;', '    procedure Lesen;',
      '  end;']);
    mBodies := string.Join(#10, [mBodies, '{ ' + mClass + ' }', '', 'constructor ' + mClass + '.Create;', 'begin',
      '  F' + mClass + ' := 1;', 'end;', ReadBody(mClass + '.Lesen')]);
  end;
  Result := string.Join(#10, ['unit ' + AUnit + ';', 'interface', 'type', mDecls, 'implementation', mBodies, 'end.']);
end;

procedure TStructuredChangesTests.SplitIntoThreeUnitsKeepsClasses;
var
  mChange: TStructuredChange;
begin
  Build([UnitWith('Alles', ['TEins', 'TZwei', 'TDrei'])], [UnitWith('Alles', ['TEins'])],
    [UnitText('Drei.pas', '', UnitWith('Drei', ['TDrei'])), UnitText('Zwei.pas', '', UnitWith('Zwei', ['TZwei']))]);
  Assert.AreEqual(2, Integer(Length(FResult.Changes)), 'je Klasse eine Zeile');
  for mChange in FResult.Changes do
  begin
    Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.MovedToUnit, mChange.Kind, mChange.Name);
    Assert.AreEqual(mChange.Name, mChange.Target.Name);
    Assert.AreEqual(mChange.Name.StartsWith('TZwei'), mChange.Target.FileName = 'Zwei.pas', mChange.Name);
    Assert.IsFalse(mChange.Target.BodyChanged, mChange.Name);
  end;
end;

procedure TStructuredChangesTests.ClassRenameCountsItsBodies;
begin
  Build([cHead, cBuchen, cParseBon, cTail], [cHead.Replace('TKasse', 'TBuch'), cBuchen.Replace('TKasse', 'TBuch'),
    cParseBon.Replace('TKasse', 'TBuch'), cTail]);
  Assert.AreEqual(1, Integer(Length(FResult.Changes)));
  Assert.AreEqual('TBuch', ChangeNamed('TKasse').NewName);
  Assert.AreEqual(3, ChangeNamed('TKasse').Places, 'Deklaration, Buchen und ParseBon');
end;

procedure TStructuredChangesTests.ChangedAndMovedSaysSo;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cStorno, cBuchen, cParseBon, cTail], [cHead, cBuchen, cParseBon, cStorno.Replace('Writeln', 'Print'),
    cTail]);
  mChange := ChangeNamed('Storno');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Changed, mChange.Kind);
  Assert.IsTrue(mChange.Relocated);
end;

procedure TStructuredChangesTests.LinesNameTheMainBlock;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cBuchen, '{$R A.res}'#10, cTail], [cHead, cBuchenChanged, '{$R B.res}'#10, cTail]);
  mChange := ChangeNamed('TKasse.Buchen(Integer)');
  Assert.AreEqual(2, Integer(Length(mChange.NewLines)));
  Assert.AreEqual(11, mChange.NewLines[mChange.NewMain].First, 'der Rumpf');
  mChange := ChangeNamed('');
  Assert.AreEqual(18, mChange.NewLines[mChange.NewMain].First, 'die geänderte Direktive, nicht der Name der Unit');
  Assert.AreEqual(16, mChange.OldLines[mChange.OldMain].First);
end;

procedure TStructuredChangesTests.PrivateRoutineBecomesPublic;
var
  mChange: TStructuredChange;
begin
  Build([cHead, cStorno, cBuchen, cTail], [cHead, cBuchen, cTail], [UnitText('Storno.pas', '',
    'unit Storno;'#10'interface'#10'procedure Storno;'#10'implementation'#10 + cStorno + cTail)]);
  mChange := ChangeNamed('Storno');
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.MovedToUnit, mChange.Kind);
  Assert.IsFalse(mChange.Target.BodyChanged);
  Assert.AreEqual(4, mChange.Target.Line, 'der Rumpf, nicht die Deklaration');
end;

procedure TStructuredChangesTests.DeletedConstructorStaysRemoved;
const
  cCreate = 'constructor TKasse.Create;'#10'begin'#10'  FTimeout := 30;'#10'end;'#10;
begin
  Build([cHead, cCreate, cBuchen, cTail], [cHeadBuchen, cBuchen, cTail],
    [UnitText('Neu.pas', '', UnitWith('Neu', ['TNeu']))]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Removed, ChangeNamed('TKasse.Create').Kind);
end;

procedure TStructuredChangesTests.MovedMethodNamedLikeItsClass;
begin
  Build([cHead, ReadBody('TLesen.Lesen'), cTail], [cHead, cTail],
    [UnitText('Bon.pas', '', 'unit Bon;'#10'interface'#10'implementation'#10 + ReadBody('TBon.Lesen') + cTail)]);
  Assert.AreEqual('TBon.Lesen', ChangeNamed('TLesen.Lesen').Target.Name);
  Assert.IsFalse(ChangeNamed('TLesen.Lesen').Target.BodyChanged);
end;

procedure TStructuredChangesTests.MovedConstantKeepsItsValue;
const
  cValues = 'const'#10'  cMax = 3;'#10'  cMin = 1;'#10;
begin
  Build([cHead, cValues, cTail], [cHead, cTail], [UnitText('Werte.pas', '',
    'unit Werte;'#10'interface'#10'const'#10'  cMin = 0;'#10'  cMax = 3;'#10'implementation'#10 + cTail)]);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.MovedToUnit, ChangeNamed('cMax').Kind);
  Assert.AreEqual<TStructuredChangeKind>(TStructuredChangeKind.Removed, ChangeNamed('cMin').Kind);
end;

procedure TStructuredChangesTests.OtherUnitsAreReadOnlyForRemovedParts;
const
  cUnits = 50;
  cClasses = 100;
var
  mUnits: TArray<TStructuredUnitText>;
  mClasses: TArray<string>;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  SetLength(mClasses, cClasses);
  for mIndex := 0 to High(mClasses) do
  begin
    mClasses[mIndex] := 'TKlasse' + IntToStr(mIndex);
  end;
  SetLength(mUnits, cUnits);
  for mIndex := 0 to High(mUnits) do
  begin
    mUnits[mIndex] := UnitText('U' + IntToStr(mIndex), '', UnitWith('U' + IntToStr(mIndex), mClasses));
  end;
  mWatch := TStopwatch.StartNew;
  Build([cHead, cBuchen, cTail], [cHead, cBuchenChanged, cTail], mUnits);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 500, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredChangesTests);

end.
