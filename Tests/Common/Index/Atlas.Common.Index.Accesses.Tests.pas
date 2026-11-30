unit Atlas.Common.Index.Accesses.Tests;

// Tests für die Art einer Verwendung aus dem Syntaxbaum (#2994): je Art ein Fall, Übergaben an var-Parameter
// mit sicherer und unsicherer Signatur, Property-Angaben, asm und die Verfeinerung nach der Art des Ziels.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TIndexAccessesTests = class
  private
    /// <summary>Art des ANth-ten Vorkommens (ab 1) des Bezeichners AName im Rumpf ABody einer Routine.</summary>
    function AccessIn(const ABody, AName: string; ANth: Integer): TIndexAccess;
    /// <summary>Wie oben in der ganzen Unit AText.</summary>
    function AccessInUnit(const AText, AName: string; ANth: Integer): TIndexAccess;
    procedure Check(AExpected, AActual: TIndexAccess; const AWhat: string);
  public
    [Test]
    procedure AssignTargetWrites;
    [Test]
    procedure AssignValueReads;
    [Test]
    procedure MemberAssignWritesOnlyMember;
    [Test]
    procedure IndexedAssignWritesArray;
    [Test]
    procedure IncAndIncludeWrite;
    [Test]
    procedure ForLoopVariableWrites;
    [Test]
    procedure ForInLoopVariableWrites;
    [Test]
    procedure AddressOfIsAddress;
    [Test]
    procedure VarArgumentOfKnownRoutineIsAddress;
    [Test]
    procedure ArgumentOfUnknownRoutineIsUnknown;
    [Test]
    procedure ValueArgumentOfKnownRoutineReads;
    [Test]
    procedure CallsWithAndWithoutParens;
    [Test]
    procedure MethodCallOnObject;
    [Test]
    procedure TypeInDeclarationIsTypeRef;
    [Test]
    procedure IsAndAsAreTypeRef;
    [Test]
    procedure PropertyReadAndWriteSpecifiers;
    [Test]
    procedure AsmIsUnknown;
    [Test]
    procedure RefinedByTargetKind;
    [Test]
    procedure NamesRoundTrip;
    /// <summary>Der Index trägt die Art je Stelle, der Cache liest sie samt Spalte zurück.</summary>
    [Test]
    procedure IndexKeepsAccessesThroughCache;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Index.Accesses,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.Cache;

const
  cNames: array[TIndexAccess] of string = ('Unknown', 'Read', 'Write', 'Call', 'Address', 'TypeRef');

function RoutineUnit(const ABody: string): string;
begin
  Result := 'unit U;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure Fill(var AValue: Integer; ACount: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    'procedure Lauf;'#13#10'var'#13#10'  X, Y, I: Integer;'#13#10'begin'#13#10 + ABody + #13#10'end;'#13#10 +
    'end.';
end;

function TIndexAccessesTests.AccessInUnit(const AText, AName: string; ANth: Integer): TIndexAccess;
var
  mTree: TSyntaxTree;
  mIndex, mSeen: Integer;
begin
  Result := TIndexAccess.Unknown;
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    mSeen := 0;
    for mIndex := 0 to High(mTree.Tokens) do
    begin
      if (mTree.Tokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(mTree.Tokens[mIndex].Text, AName) then
      begin
        Inc(mSeen);
        if mSeen = ANth then
        begin
          Exit(TIndexAccesses.At(mTree, mIndex, TFlowSignatures.FromTree(mTree.Root)));
        end;
      end;
    end;
    Assert.Fail(Format('%s Nr. %d fehlt', [AName, ANth]));
  finally
    mTree.Free;
  end;
end;

function TIndexAccessesTests.AccessIn(const ABody, AName: string; ANth: Integer): TIndexAccess;
begin
  Result := AccessInUnit(RoutineUnit(ABody), AName, ANth);
end;

procedure TIndexAccessesTests.Check(AExpected, AActual: TIndexAccess; const AWhat: string);
begin
  Assert.AreEqual(cNames[AExpected], cNames[AActual], AWhat);
end;

procedure TIndexAccessesTests.AssignTargetWrites;
begin
  // Nr. 1 ist die Deklaration im var-Abschnitt.
  Check(TIndexAccess.Write, AccessIn('  X := 1;', 'X', 2), 'X := 1');
end;

procedure TIndexAccessesTests.AssignValueReads;
begin
  Check(TIndexAccess.Read, AccessIn('  X := Y + 1;', 'Y', 2), 'Y rechts');
end;

procedure TIndexAccessesTests.MemberAssignWritesOnlyMember;
const
  cBody = '  AUnit.UsagesOffloaded := AUnit.Count > 0;';
begin
  Check(TIndexAccess.Write, AccessIn(cBody, 'UsagesOffloaded', 1), 'Mitglied links');
  Check(TIndexAccess.Read, AccessIn(cBody, 'AUnit', 1), 'Objekt links');
  Check(TIndexAccess.Read, AccessIn(cBody, 'Count', 1), 'Mitglied rechts');
end;

procedure TIndexAccessesTests.IndexedAssignWritesArray;
const
  cBody = '  FListe[I] := Y;';
begin
  Check(TIndexAccess.Write, AccessIn(cBody, 'FListe', 1), 'Array');
  Check(TIndexAccess.Read, AccessIn(cBody, 'I', 2), 'Index');
end;

procedure TIndexAccessesTests.IncAndIncludeWrite;
begin
  Check(TIndexAccess.Write, AccessIn('  Inc(X);', 'X', 2), 'Inc(X)');
  Check(TIndexAccess.Read, AccessIn('  Inc(X, Y);', 'Y', 2), 'Schrittweite');
  Check(TIndexAccess.Write, AccessIn('  Include(FMenge, Y);', 'FMenge', 1), 'Include');
  Check(TIndexAccess.Write, AccessIn('  Dec(FListe[I]);', 'FListe', 1), 'Dec über Index');
end;

procedure TIndexAccessesTests.ForLoopVariableWrites;
const
  cBody = '  for I := X to Y do'#13#10'    Lauf;';
begin
  Check(TIndexAccess.Write, AccessIn(cBody, 'I', 2), 'Laufvariable');
  Check(TIndexAccess.Read, AccessIn(cBody, 'X', 2), 'Startwert');
end;

procedure TIndexAccessesTests.ForInLoopVariableWrites;
begin
  Check(TIndexAccess.Write, AccessIn('  for I in FListe do'#13#10'    Lauf;', 'I', 2), 'for-in');
  Check(TIndexAccess.Read, AccessIn('  for I in FListe do'#13#10'    Lauf;', 'FListe', 1), 'Liste');
end;

procedure TIndexAccessesTests.AddressOfIsAddress;
begin
  Check(TIndexAccess.Address, AccessIn('  FZeiger := @X;', 'X', 2), '@X');
end;

procedure TIndexAccessesTests.VarArgumentOfKnownRoutineIsAddress;
begin
  // Fill steht in derselben Datei: var-Parameter sicher bekannt.
  Check(TIndexAccess.Address, AccessIn('  Fill(X, Y);', 'X', 2), 'var-Argument');
end;

procedure TIndexAccessesTests.ArgumentOfUnknownRoutineIsUnknown;
begin
  Check(TIndexAccess.Unknown, AccessIn('  Fremd(X);', 'X', 2), 'unbekannte Signatur');
end;

procedure TIndexAccessesTests.ValueArgumentOfKnownRoutineReads;
begin
  Check(TIndexAccess.Read, AccessIn('  Fill(X, Y);', 'Y', 2), 'Wertargument');
end;

procedure TIndexAccessesTests.CallsWithAndWithoutParens;
begin
  Check(TIndexAccess.Call, AccessIn('  Fill(X, Y);', 'Fill', 2), 'mit Klammern');
  Check(TIndexAccess.Call, AccessIn('  Lauf;', 'Lauf', 2), 'Anweisung ohne Klammern');
end;

procedure TIndexAccessesTests.MethodCallOnObject;
begin
  Check(TIndexAccess.Call, AccessIn('  FListe.Add(X);', 'Add', 1), 'Methode mit Klammern');
  Check(TIndexAccess.Call, AccessIn('  FListe.Clear;', 'Clear', 1), 'Methode ohne Klammern');
  Check(TIndexAccess.Read, AccessIn('  FListe.Clear;', 'FListe', 1), 'Objekt');
end;

procedure TIndexAccessesTests.TypeInDeclarationIsTypeRef;
const
  cText = 'unit U;'#13#10'interface'#13#10'type'#13#10'  TFoo = class(TBasis)'#13#10 +
    '    FWert: TWert;'#13#10'    function Lies(A: TWert): TWert;'#13#10'  end;'#13#10'implementation'#13#10'end.';
begin
  Check(TIndexAccess.TypeRef, AccessInUnit(cText, 'TWert', 1), 'Feldtyp');
  Check(TIndexAccess.TypeRef, AccessInUnit(cText, 'TWert', 2), 'Parametertyp');
  Check(TIndexAccess.TypeRef, AccessInUnit(cText, 'TWert', 3), 'Ergebnistyp');
end;

procedure TIndexAccessesTests.IsAndAsAreTypeRef;
const
  cBody = '  if FObjekt is TFoo then'#13#10'    (FObjekt as TBar).Lauf;';
begin
  Check(TIndexAccess.TypeRef, AccessIn(cBody, 'TFoo', 1), 'is');
  Check(TIndexAccess.TypeRef, AccessIn(cBody, 'TBar', 1), 'as');
  Check(TIndexAccess.Read, AccessIn(cBody, 'FObjekt', 1), 'linke Seite');
end;

procedure TIndexAccessesTests.PropertyReadAndWriteSpecifiers;
const
  cText = 'unit U;'#13#10'interface'#13#10'type'#13#10'  TFoo = class'#13#10'    FWert: Integer;'#13#10 +
    '    procedure SetWert(A: Integer);'#13#10'    property Wert: Integer read FWert write SetWert;'#13#10 +
    '    property Roh: Integer read FWert write FWert;'#13#10'  end;'#13#10'implementation'#13#10'end.';
begin
  Check(TIndexAccess.Read, AccessInUnit(cText, 'FWert', 2), 'read FWert');
  Check(TIndexAccess.Write, AccessInUnit(cText, 'SetWert', 2), 'write SetWert');
  Check(TIndexAccess.Write, AccessInUnit(cText, 'FWert', 4), 'write FWert');
end;

procedure TIndexAccessesTests.AsmIsUnknown;
const
  cText = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'var'#13#10'  X: Integer;'#13#10 +
    'procedure Lauf;'#13#10'asm'#13#10'  MOV EAX, X'#13#10'end;'#13#10'end.';
begin
  Check(TIndexAccess.Unknown, AccessInUnit(cText, 'X', 2), 'asm');
end;

procedure TIndexAccessesTests.RefinedByTargetKind;
begin
  Check(TIndexAccess.TypeRef, TIndexAccesses.Refined(TIndexAccess.Call, TIndexSymbolKind.ClassType), 'TFoo(X)');
  Check(TIndexAccess.TypeRef, TIndexAccesses.Refined(TIndexAccess.Read, TIndexSymbolKind.RecordType),
    'TFoo.Create');
  Check(TIndexAccess.Call, TIndexAccesses.Refined(TIndexAccess.Read, TIndexSymbolKind.Method),
    'Funktion ohne Klammern');
  Check(TIndexAccess.Write, TIndexAccesses.Refined(TIndexAccess.Write, TIndexSymbolKind.Routine),
    'Ergebnis über den Funktionsnamen');
  Check(TIndexAccess.Read, TIndexAccesses.Refined(TIndexAccess.Read, TIndexSymbolKind.Field), 'Feld');
  Check(TIndexAccess.Address, TIndexAccesses.Refined(TIndexAccess.Address, TIndexSymbolKind.ClassType),
    '@ bleibt');
end;

procedure TIndexAccessesTests.NamesRoundTrip;
var
  mAccess, mParsed: TIndexAccess;
begin
  for mAccess := Low(TIndexAccess) to High(TIndexAccess) do
  begin
    Assert.IsTrue(TIndexAccesses.TryParse(UpperCase(TIndexAccesses.Name(mAccess)), mParsed),
      TIndexAccesses.Name(mAccess));
    Check(mAccess, mParsed, TIndexAccesses.Name(mAccess));
  end;
  Assert.IsFalse(TIndexAccesses.TryParse('schreiben', mParsed), 'unbekannter Name');
end;

/// <summary>Verwendung AName in AUsages; Assert.Fail ohne.</summary>
function UsageNamed(const AUsages: TArray<TIndexUsage>; const AName: string): TIndexUsage;
var
  mUsage: TIndexUsage;
begin
  for mUsage in AUsages do
  begin
    if SameText(mUsage.Name, AName) then
    begin
      Exit(mUsage);
    end;
  end;
  Assert.Fail(AName + ' fehlt');
  Result := Default(TIndexUsage);
end;

procedure TIndexAccessesTests.IndexKeepsAccessesThroughCache;
var
  mUnit, mRead: TUnitIndex;
  mEntries: TArray<TIndexCacheEntry>;
  mUsages: TArray<TIndexUsage>;
  mX: TIndexUsage;
begin
  // Lokale Variablen sind keine Symbole des Index: Ihre Deklaration (Unknown) zählt mit, dann die drei Stellen.
  mUnit := TIndexExtractor.ExtractText(RoutineUnit('  X := 1;'#13#10'  Y := X;'#13#10'  Inc(X);'), 'U.pas', nil,
    nil, True);
  mX := UsageNamed(mUnit.Usages, 'X');
  Assert.AreEqual(4, Integer(Length(mX.Positions)));
  Check(TIndexAccess.Unknown, mX.AccessAt(0), 'Deklaration');
  Check(TIndexAccess.Write, mX.AccessAt(1), 'X := 1');
  Check(TIndexAccess.Read, mX.AccessAt(2), 'Y := X');
  Check(TIndexAccess.Write, mX.AccessAt(3), 'Inc(X)');
  mEntries := TIndexCache.ReadEntries(TIndexCache.Serialize([mUnit]));
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.IsTrue(TIndexCache.Expand(mEntries[0], mRead, False));
  Assert.IsTrue(TIndexCache.ExpandUsages(mEntries[0], mUsages));
  mX := UsageNamed(mUsages, 'X');
  Assert.AreEqual(4, Integer(Length(mX.Accesses)));
  Check(TIndexAccess.Write, mX.AccessAt(1), 'X := 1 aus dem Cache');
  Check(TIndexAccess.Read, mX.AccessAt(2), 'Y := X aus dem Cache');
  Check(TIndexAccess.Write, mX.AccessAt(3), 'Inc(X) aus dem Cache');
  // Die Spalte kommt unverändert zurück (bis Format 40 las der Cache sie als Zahl mit Vorzeichen).
  Assert.AreEqual(UsageNamed(mUnit.Usages, 'X').Positions[2].Character, mX.Positions[2].Character);
  Assert.AreEqual(UsageNamed(mUnit.Usages, 'X').Positions[3].Character, mX.Positions[3].Character);
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexAccessesTests);

end.
