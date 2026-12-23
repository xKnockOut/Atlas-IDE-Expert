unit Atlas.Common.History.StructuredPairs.Tests;

// Feste Textpaare gegen beide Formen des Vergleichs nach Klassen und Methoden: den Baum (TStructuredTree, Fenster
// „Atlas-Vergleich“) und die daraus abgeleitete Liste (TStructuredChangeList, Fenster „Atlas (Struktur)“). Beide müssen
// zu demselben Paar dasselbe sagen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TStructuredPairsTests = class
  private
    /// <summary>Vergleicht AOld mit ANew: ATree nennt die Einträge des Baums außer gleichen, AList die Zeilen der
    /// Liste.</summary>
    procedure Check(const AOld, ANew: TArray<string>; const ATree, AList: string);
  public
    /// <summary>Unit ergänzt, entfernt, zwischen den Klauseln umgezogen.</summary>
    [Test]
    procedure UsesClauses;
    /// <summary>Direktive, Kopfkommentar, loser Kommentar und Name der Unit stehen im Übrigen.</summary>
    [Test]
    procedure LooseText;
    /// <summary>uses-Klausel, Klassenkopf und Methodenkopf in zwei Zweigen von $IFDEF sind kein Syntaxfehler.</summary>
    [Test]
    procedure SplitDeclarations;
    [Test]
    procedure FieldRenamed;
    [Test]
    procedure ShortMethodRenamed;
    [Test]
    procedure Reordered;
    [Test]
    procedure ChangedParameters;
    [Test]
    procedure Overloads;
    /// <summary>Deklaration und Rumpf einer neuen Routine sind ein Eintrag.</summary>
    [Test]
    procedure NewRoutine;
    [Test]
    procedure OtherVisibility;
    /// <summary>Eine private Routine steht jetzt auch im interface-Teil.</summary>
    [Test]
    procedure RoutineBecomesPublic;
    [Test]
    procedure NewClass;
    /// <summary>Zwei Typen, die sich nur in den Typparametern unterscheiden, behalten ihre Gegenstücke.</summary>
    [Test]
    procedure GenericTypes;
    /// <summary>finalization hat einen eigenen Namen, ein Attribut gehört zu seinem Feld.</summary>
    [Test]
    procedure SectionsAndAttributes;
    [Test]
    procedure ProgramText;
    [Test]
    procedure PackageText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.PartMatching,
  Atlas.Common.History.StructuredChanges,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.History.StructuredTree;

const
  cStates: array[TStructuredState] of string = ('same', 'moved', 'changed', 'added', 'removed', 'renamed');
  cMoves: array[TPartMove] of string = ('', ' up', ' down');
  cChanges: array[TStructuredChangeKind] of string = ('changed', 'added', 'removed', 'moved', 'movedToUnit',
    'renamed', 'identifierRenamed');
  cNotParsed = 'nicht lesbar';

/// <summary>Klasse TKasse mit den Mitgliedern AMembers und den Zeilen AUses hinter interface.</summary>
function UnitOf(const AUses, AMembers, ABodies: TArray<string>): TArray<string>;
begin
  Result := TArray<string>.Create('unit Kasse;', 'interface') + AUses + TArray<string>.Create('type',
    '  TKasse = class') + AMembers + TArray<string>.Create('  end;', 'implementation') + ABodies +
    TArray<string>.Create('end.', '');
end;

/// <summary>Methode TKasse.Buchen mit der Anweisung AStatement.</summary>
function Buchen(const AStatement: string): TArray<string>;
begin
  Result := TArray<string>.Create('procedure TKasse.Buchen;', 'begin', '  ' + AStatement, 'end;');
end;

/// <summary>Freie Routine AHeader mit der Anweisung AStatement.</summary>
function Routine(const AHeader, AStatement: string): TArray<string>;
begin
  Result := TArray<string>.Create(AHeader, 'begin', '  ' + AStatement, 'end;');
end;

/// <summary>Einträge des Baums außer gleichen: „changed TKasse.Buchen (alter Name, alter Ort) down“; das Übrige heißt
/// „*“.</summary>
function TreeOf(const AOld, ANew: string): string;
var
  mTree: TStructuredTreeResult;
  mNode: TStructuredNode;
  mName: string;
  mLines: TArray<string>;
begin
  mTree := TStructuredTree.Compare(AOld, ANew);
  if not mTree.Parsed then
  begin
    Exit(cNotParsed);
  end;
  mLines := nil;
  for mNode in mTree.Nodes do
  begin
    if mNode.State <> TStructuredState.Same then
    begin
      mName := (mNode.Owner + '.' + mNode.Name).Trim(['.']);
      if mName = '' then
      begin
        mName := '*';
      end;
      if mNode.OldName + mNode.OldPlace <> '' then
      begin
        mName := mName + ' (' + Trim(mNode.OldName + ' ' + mNode.OldPlace) + ')';
      end;
      mLines := mLines + [cStates[mNode.State] + ' ' + mName + cMoves[mNode.Move]];
    end;
  end;
  Result := string.Join('; ', mLines);
end;

/// <summary>Zeilen der Liste: „changed TKasse.Buchen private&gt;public verschoben“; das Übrige heißt „*“.</summary>
function ListOf(const AOld, ANew: string): string;
var
  mFound: TStructuredChanges;
  mChange: TStructuredChange;
  mLine: string;
  mLines: TArray<string>;
begin
  mFound := TStructuredChangeList.Build(AOld, ANew, nil);
  if not mFound.Parsed then
  begin
    Exit(cNotParsed);
  end;
  mLines := nil;
  for mChange in mFound.Changes do
  begin
    mLine := cChanges[mChange.Kind] + ' ' + mChange.Name;
    if mChange.Part = TStructuredPartKind.Rest then
    begin
      mLine := mLine + '*';
    end;
    if mChange.Kind = TStructuredChangeKind.IdentifierRenamed then
    begin
      mLine := mLine + '>' + mChange.NewName + ' ' + mChange.Places.ToString;
    end;
    if mChange.OldPlace <> '' then
    begin
      mLine := mLine + ' ' + mChange.OldPlace + '>' + mChange.Place;
    end;
    if mChange.Relocated then
    begin
      mLine := mLine + ' verschoben';
    end;
    mLines := mLines + [mLine];
  end;
  Result := string.Join('; ', mLines);
end;

{ TStructuredPairsTests }

procedure TStructuredPairsTests.Check(const AOld, ANew: TArray<string>; const ATree, AList: string);
var
  mOld, mNew: string;
begin
  mOld := string.Join(#13#10, AOld);
  mNew := string.Join(#13#10, ANew);
  Assert.AreEqual(ATree, TreeOf(mOld, mNew), 'Baum');
  Assert.AreEqual(AList, ListOf(mOld, mNew), 'Liste');
end;

procedure TStructuredPairsTests.UsesClauses;
begin
  Check(UnitOf(['uses A, B;'], ['    procedure Buchen;'], TArray<string>.Create('uses X;') + Buchen('Go;')),
    UnitOf(['uses A, C;'], ['    procedure Buchen;'], TArray<string>.Create('uses X, B;') + Buchen('Go;')),
    'added C; changed B (interface)', 'added C; changed B interface>implementation');
  Check(UnitOf(['uses A, B;'], [], []), UnitOf(['uses', '  A,', '  B;'], [], []), '', '');
end;

procedure TStructuredPairsTests.LooseText;
var
  mOld, mNew: TArray<string>;
begin
  mOld := UnitOf([], ['    procedure Buchen;'], TArray<string>.Create('{$R *.res}') + Buchen('Go;'));
  Check(mOld, TArray<string>.Create('// Kopf') + mOld, 'changed *', 'changed *');
  mNew := UnitOf([], ['    procedure Buchen;'], TArray<string>.Create('{$R Neu.res}') + Buchen('Go;'));
  Check(mOld, mNew, 'changed *', 'changed *');
  mNew := Copy(mOld);
  mNew[0] := 'unit Kasse2;';
  Check(mOld, mNew, 'changed *', 'changed *');
end;

procedure TStructuredPairsTests.SplitDeclarations;
const
  cUses = 'uses SysUtils, {$IFDEF FPC} Masks; {$ELSE} System.Masks; {$ENDIF}';
var
  mClass, mHead: TArray<string>;
begin
  Check(UnitOf([cUses], ['    procedure Buchen;'], Buchen('Go;')),
    UnitOf([cUses], ['    procedure Buchen;'], Buchen('Stop;')), 'changed TKasse.Buchen', 'changed TKasse.Buchen');
  mClass := TArray<string>.Create('type', '{$IFDEF NIE}', '  TBon = class(TObject, IBon)', '{$ELSE}',
    '  TBon = class(TInterfacedObject, IBon)', '{$ENDIF}', '    procedure Run;', '  end;');
  Check(UnitOf(mClass, [], Routine('procedure TBon.Run;', 'X;')),
    UnitOf(mClass, [], Routine('procedure TBon.Run;', 'Y;')), 'changed TBon.Run', 'changed TBon.Run');
  mHead := TArray<string>.Create('{$IFDEF NIE}', 'procedure Frei(A: Integer);', '{$ELSE}', 'procedure Frei(A: Int64);',
    '{$ENDIF}', 'begin');
  Check(UnitOf([], [], mHead + TArray<string>.Create('  X;', 'end;')),
    UnitOf([], [], mHead + TArray<string>.Create('  Y;', 'end;')), 'changed Frei(Integer)', 'changed Frei(Integer)');
end;

procedure TStructuredPairsTests.FieldRenamed;
begin
  Check(UnitOf([], ['    FTimeout: Integer;', '    procedure Buchen;'], Buchen('FTimeout := FTimeout + 1;')),
    UnitOf([], ['    FTimeoutMs: Integer;', '    procedure Buchen;'], Buchen('FTimeoutMs := FTimeoutMs + 1;')),
    'renamed TKasse.FTimeoutMs (FTimeout); changed TKasse.Buchen', 'identifierRenamed FTimeout>FTimeoutMs 3');
end;

procedure TStructuredPairsTests.ShortMethodRenamed;
begin
  Check(UnitOf([], ['    procedure Buchen;'], Buchen('Go;')),
    UnitOf([], ['    procedure Storno;'], Routine('procedure TKasse.Storno;', 'Go;')),
    'renamed TKasse.Storno (Buchen)', 'identifierRenamed Buchen>Storno 2');
end;

procedure TStructuredPairsTests.Reordered;
var
  mMembers, mA, mB, mC: TArray<string>;
begin
  mMembers := TArray<string>.Create('    procedure A;', '    procedure B;', '    procedure C;');
  mA := Routine('procedure TKasse.A;', 'X;');
  mB := Routine('procedure TKasse.B;', 'Y;');
  mC := Routine('procedure TKasse.C;', 'Z;');
  Check(UnitOf([], mMembers, mA + mB + mC), UnitOf([], mMembers, mB + mC + mA), 'moved TKasse.A down',
    'moved TKasse.A');
  Check(UnitOf([], mMembers, mA + mB + mC), UnitOf([], mMembers, mB + mC + Routine('procedure TKasse.A;', 'X2;')),
    'changed TKasse.A down', 'changed TKasse.A verschoben');
end;

procedure TStructuredPairsTests.ChangedParameters;
begin
  Check(UnitOf([], ['    procedure A(X: Integer);'], Routine('procedure TKasse.A(X: Integer);', 'Go;') +
    Routine('procedure Frei(A: Integer);', 'Go;')),
    UnitOf([], ['    procedure A(X: Integer; Y: string);'],
    Routine('procedure TKasse.A(X: Integer; Y: string);', 'Go;') +
    Routine('procedure Frei(A: Integer; B: string);', 'Go;')),
    'changed TKasse.A(Integer, string) (A(Integer)); changed Frei(Integer, string) (Frei(Integer))',
    'changed TKasse.A(Integer, string); changed Frei(Integer, string)');
end;

procedure TStructuredPairsTests.Overloads;
begin
  Check(UnitOf([], [], Routine('procedure A(X: Integer); overload;', 'One;')),
    UnitOf([], [], Routine('procedure A(X: string); overload;', 'Two;') +
    Routine('procedure A(X: Char); overload;', 'Three;')), 'added A(string); added A(Char); removed A(Integer)',
    'added A(string); added A(Char); removed A(Integer)');
end;

procedure TStructuredPairsTests.NewRoutine;
begin
  Check(UnitOf([], [], []), UnitOf(['procedure Frei(A: Integer);'], [], Routine('procedure Frei(A: Integer);', 'Go;')),
    'added Frei(Integer)', 'added Frei(Integer)');
end;

procedure TStructuredPairsTests.OtherVisibility;
begin
  Check(UnitOf([], ['  private', '    procedure Buchen;'], Buchen('Go;')),
    UnitOf([], ['  public', '    procedure Buchen;'], Buchen('Go;')), 'changed TKasse.Buchen (private)',
    'changed TKasse.Buchen private>public');
end;

procedure TStructuredPairsTests.RoutineBecomesPublic;
begin
  Check(UnitOf([], [], Routine('procedure Frei;', 'Go;')), UnitOf(['procedure Frei;'], [], Routine('procedure Frei;',
    'Go;')), 'changed Frei (implementation)', 'changed Frei implementation>interface');
end;

procedure TStructuredPairsTests.GenericTypes;
var
  mTypes: TArray<string>;
begin
  mTypes := TArray<string>.Create('type', '  TBon = class', '    procedure Run;', '  end;', '  TBon<T> = class',
    '    procedure Run;', '  end;');
  Check(UnitOf(mTypes, [], Routine('procedure TBon.Run;', 'X;') + Routine('procedure TBon<T>.Run;', 'X;')),
    UnitOf(mTypes, [], Routine('procedure TBon.Run;', 'X;') + Routine('procedure TBon<T>.Run;', 'Y;')),
    'changed TBon<T>.Run', 'changed TBon<T>.Run');
end;

procedure TStructuredPairsTests.NewClass;
var
  mOld, mNew: TArray<string>;
begin
  mOld := UnitOf([], ['    procedure Buchen;'], Buchen('Go;'));
  mNew := UnitOf(['type', '  TBon = class', '    FA: Integer;', '    procedure Run;', '  end;'],
    ['    procedure Buchen;'], Buchen('Go;') + Routine('procedure TBon.Run;', 'X;'));
  Check(mOld, mNew, 'added TBon', 'added TBon');
  Check(mNew, mOld, 'removed TBon', 'removed TBon');
end;

procedure TStructuredPairsTests.SectionsAndAttributes;
begin
  Check(UnitOf([], ['    [Alt]', '    FA: Integer;'], ['initialization', '  A;', 'finalization', '  B;']),
    UnitOf([], ['    [Neu]', '    FA: Integer;'], ['initialization', '  A;', 'finalization', '  C;']),
    'changed TKasse.FA; changed finalization', 'changed TKasse.FA; changed finalization');
end;

procedure TStructuredPairsTests.ProgramText;
begin
  Check(['program P;', 'uses A in ''A.pas'';', 'procedure Go;', 'begin', 'end;', 'begin', '  Go;', 'end.'],
    ['program P;', 'uses A in ''A.pas'', B in ''B.pas'';', 'procedure Go;', 'begin', 'end;', 'begin', '  Go(1);',
    'end.'],
    'added B; changed begin', 'added B; changed begin');
end;

procedure TStructuredPairsTests.PackageText;
begin
  Check(['package P;', '{$R *.res}', 'requires', '  rtl;', 'contains', '  A in ''A.pas'';', 'end.'],
    ['package P;', '{$R *.res}', 'requires', '  rtl, vcl;', 'contains', '  A in ''A.pas'',', '  B in ''B.pas'';',
    'end.'], 'added vcl; added B', 'added vcl; added B');
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredPairsTests);

end.
