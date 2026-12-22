unit Atlas.Common.Semantics.TypeParameterRenames.Tests;

// Tests für den Geltungsbereich von Typparametern beim Umbenennen (#2424):
// Typ samt Rümpfen, Methode samt Rumpf, verdeckende innere Typparameter,
// qualifizierte Namen und Prüfung auf gleichnamige Bezeichner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTypeParameterRenamesTests = class
  public
    [Test]
    procedure TypeParameterCoversTypeAndBodies;
    [Test]
    procedure InnerTypeParameterHidesOuter;
    [Test]
    procedure MethodTypeParameterCoversHeaderAndBody;
    /// <summary>Verschachtelter generischer Typ: Deklaration und Rümpfe hinter dem äußeren Typ.</summary>
    [Test]
    procedure NestedTypeCoversBodies;
    [Test]
    procedure QualifiedNameIsNoTypeParameter;
    [Test]
    procedure OrdinaryNameIsNoTypeParameter;
    [Test]
    procedure CollidesWithNameInScope;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.TypeParameterRenames,
  Atlas.Text.Lines;

const
  cProbe =
    'unit Probe;'#10 +                                                    // 0
    'interface'#10 +                                                      // 1
    'type'#10 +                                                           // 2
    '  /// <typeparam name="T">Element.</typeparam>'#10 +                 // 3
    '  TListe<T> = class'#10 +                                            // 4
    '    FWert: T;'#10 +                                                  // 5
    '    /// <typeparam name="T">Eigenes.</typeparam>'#10 +               // 6
    '    function Wandle<T>(const A: T): T;'#10 +                         // 7
    '    function Suche<U>(const A: U): T;'#10 +                          // 8
    '  end;'#10 +                                                         // 9
    'implementation'#10 +                                                 // 10
    'function TListe<T>.Suche<U>(const A: U): T;'#10 +                    // 11
    'var'#10 +                                                            // 12
    '  mWert: T;'#10 +                                                    // 13
    'begin'#10 +                                                          // 14
    '  Result := System.T;'#10 +                                          // 15
    'end;'#10 +                                                           // 16
    'function TListe<T>.Wandle<T>(const A: T): T;'#10 +                   // 17
    'begin'#10 +                                                          // 18
    '  Result := A;'#10 +                                                 // 19
    'end;'#10 +                                                           // 20
    'end.';

/// <summary>Spalte des AOccurrence-ten ganzen Worts AName in Zeile ALine.</summary>
function SpotOf(ALine: Integer; const AName: string; AOccurrence: Integer = 1): TTextPosition;
var
  mText: string;
  mIndex, mFound: Integer;
begin
  Result := Default(TTextPosition);
  mText := TTextLines.SplitLines(cProbe)[ALine];
  mFound := 0;
  for mIndex := 1 to Length(mText) - Length(AName) + 1 do
  begin
    if (Copy(mText, mIndex, Length(AName)) = AName) and ((mIndex = 1) or
      not CharInSet(mText[mIndex - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_'])) and
      ((mIndex + Length(AName) > Length(mText)) or
      not CharInSet(mText[mIndex + Length(AName)], ['A'..'Z', 'a'..'z', '0'..'9', '_'])) then
    begin
      Inc(mFound);
      if mFound = AOccurrence then
      begin
        Exit(TTextPosition.Create(ALine, mIndex - 1));
      end;
    end;
  end;
  Assert.Fail(Format('"%s" fehlt in Zeile %d', [AName, ALine]));
end;

/// <summary>Stellen des Typparameters an APosition in AText als "Zeile:Spalte" mit Komma; '' ohne.</summary>
function SpotsIn(const AText: string; const APosition: TTextPosition; out AScope: TTypeParameterScope): string;
var
  mTree: TSyntaxTree;
  mRange: TTextRange;
begin
  Result := '';
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    if TTypeParameterRenames.Find(mTree, APosition, AScope) then
    begin
      for mRange in AScope.Ranges do
      begin
        if Result <> '' then
        begin
          Result := Result + ',';
        end;
        Result := Result + Format('%d:%d', [mRange.StartPos.Line, mRange.StartPos.Character]);
      end;
    end;
  finally
    mTree.Free;
  end;
end;

/// <summary>Wie SpotsIn für cProbe.</summary>
function SpotsAt(const APosition: TTextPosition; out AScope: TTypeParameterScope): string;
begin
  Result := SpotsIn(cProbe, APosition, AScope);
end;

function Spot(ALine: Integer; const AName: string; AOccurrence: Integer = 1): string;
var
  mPosition: TTextPosition;
begin
  mPosition := SpotOf(ALine, AName, AOccurrence);
  Result := Format('%d:%d', [mPosition.Line, mPosition.Character]);
end;

{ TTypeParameterRenamesTests }

procedure TTypeParameterRenamesTests.TypeParameterCoversTypeAndBodies;
var
  mScope: TTypeParameterScope;
begin
  Assert.AreEqual(string.Join(',', TArray<string>.Create(Spot(4, 'T'), Spot(5, 'T'), Spot(8, 'T'), Spot(11, 'T'),
    Spot(11, 'T', 2), Spot(13, 'T'), Spot(17, 'T'))), SpotsAt(SpotOf(5, 'T'), mScope));
  Assert.AreEqual('TListe', mScope.Owner);
end;

procedure TTypeParameterRenamesTests.InnerTypeParameterHidesOuter;
var
  mScope: TTypeParameterScope;
begin
  // Wandle<T> vergibt T neu: Kopf in der Klasse und Rumpf, ohne den T des Typs im Rumpfkopf.
  Assert.AreEqual(string.Join(',', TArray<string>.Create(Spot(7, 'T'), Spot(7, 'T', 2), Spot(7, 'T', 3),
    Spot(17, 'T', 2), Spot(17, 'T', 3), Spot(17, 'T', 4))), SpotsAt(SpotOf(7, 'T'), mScope));
  Assert.AreEqual('TListe.Wandle', mScope.Owner);
end;

procedure TTypeParameterRenamesTests.MethodTypeParameterCoversHeaderAndBody;
var
  mScope: TTypeParameterScope;
begin
  Assert.AreEqual(string.Join(',', TArray<string>.Create(Spot(8, 'U'), Spot(8, 'U', 2), Spot(11, 'U'),
    Spot(11, 'U', 2))), SpotsAt(SpotOf(11, 'U', 2), mScope));
end;

procedure TTypeParameterRenamesTests.NestedTypeCoversBodies;
const
  cNested =
    'unit Probe;'#10 +                                          // 0
    'interface'#10 +                                            // 1
    'type'#10 +                                                 // 2
    '  TAussen<K> = class'#10 +                                 // 3
    '  public type'#10 +                                        // 4
    '    TInnen<T> = class'#10 +                                // 5
    '      procedure Lauf(const A: T);'#10 +                    // 6
    '    end;'#10 +                                             // 7
    '  end;'#10 +                                               // 8
    'implementation'#10 +                                       // 9
    'procedure TAussen<K>.TInnen<T>.Lauf(const A: T);'#10 +     // 10
    'begin'#10 +                                                // 11
    'end;'#10 +                                                 // 12
    'end.';
var
  mScope: TTypeParameterScope;
begin
  Assert.AreEqual('5:11,6:30,10:28,10:45', SpotsIn(cNested, TTextPosition.Create(6, 30), mScope));
  Assert.AreEqual('TAussen.TInnen', mScope.Owner);
  Assert.AreEqual('3:10,10:18', SpotsIn(cNested, TTextPosition.Create(3, 10), mScope));
end;

procedure TTypeParameterRenamesTests.QualifiedNameIsNoTypeParameter;
var
  mScope: TTypeParameterScope;
begin
  Assert.AreEqual('', SpotsAt(SpotOf(15, 'T'), mScope));
end;

procedure TTypeParameterRenamesTests.OrdinaryNameIsNoTypeParameter;
var
  mScope: TTypeParameterScope;
begin
  Assert.AreEqual('', SpotsAt(SpotOf(5, 'FWert'), mScope));
end;

procedure TTypeParameterRenamesTests.CollidesWithNameInScope;
var
  mScope: TTypeParameterScope;
begin
  SpotsAt(SpotOf(4, 'T'), mScope);
  Assert.IsTrue(TTypeParameterRenames.Collides(mScope, 'FWert'), 'Feld im Typ');
  Assert.IsTrue(TTypeParameterRenames.Collides(mScope, 'mwert'), 'lokale Variable im Rumpf');
  Assert.IsFalse(TTypeParameterRenames.Collides(mScope, 'TElement'));
  Assert.IsFalse(TTypeParameterRenames.Collides(mScope, 't'), 'nur die Schreibweise');
end;

initialization
  TDUnitX.RegisterTestFixture(TTypeParameterRenamesTests);

end.
