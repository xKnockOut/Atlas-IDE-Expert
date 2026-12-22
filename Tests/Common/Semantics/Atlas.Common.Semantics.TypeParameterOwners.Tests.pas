unit Atlas.Common.Semantics.TypeParameterOwners.Tests;

// Tests von TTypeParameterOwners (#3959): Vergeber von Typparametern je Typ, Methode und Rumpfkopf; der innerste
// gilt; Deklaration und Rumpf sind derselbe Vergeber, auch bei verschachtelten Typen; Typargumente einer
// Methodenzuordnung sind keine Typparameter.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.TypeParameterOwners;

type
  [TestFixture]
  TTypeParameterOwnersTests = class
  private
    FText: string;
    FTree: TSyntaxTree;
    FOwners: TTypeParameterOwners;
    /// <summary>Liest die Vergeber der Unit mit den Deklarationen ATypes und den Rümpfen ABodies.</summary>
    procedure Load(const ATypes, ABodies: string);
    /// <summary>Schlüssel des Vergebers von AName, der am AOccurrence-ten Vorkommen von AMarker gilt; '' ohne.
    /// </summary>
    function KeyAt(const AName, AMarker: string; AOccurrence: Integer): string;
    /// <summary>Position des AOccurrence-ten Vorkommens von AMarker ab 0.</summary>
    function OffsetOf(const AMarker: string; AOccurrence: Integer): Integer;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Typparameter eines Typs gilt in seiner Deklaration und im Rumpf seiner Methoden.</summary>
    [Test]
    procedure TypeOwnerCoversDeclarationAndBodies;
    /// <summary>Typparameter einer Methode verdeckt den gleichnamigen ihres Typs, auch im Rumpf.</summary>
    [Test]
    procedure MethodHidesType;
    /// <summary>Typparameter in der Einschränkung eines anderen ist keine Deklaration.</summary>
    [Test]
    procedure ConstraintIsNoDeclaration;
    /// <summary>Der verschachtelte Typ hat denselben Schlüssel in Deklaration und Rumpf.</summary>
    [Test]
    procedure NestedTypeHasSameKeyInBody;
    /// <summary>Methodenzuordnung: IFoo&lt;Integer&gt; vergibt keinen Typparameter Integer.</summary>
    [Test]
    procedure MethodResolutionOwnsNothing;
    /// <summary>Ohne Typparameter leer.</summary>
    [Test]
    procedure EmptyWithoutTypeParameters;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.TreeCache;

procedure TTypeParameterOwnersTests.Load(const ATypes, ABodies: string);
begin
  FText := 'unit U;'#10'interface'#10'type'#10 + ATypes + 'implementation'#10 + ABodies + 'end.';
  FTree := TSyntaxTreeCache.Parse(FText);
  FOwners := TTypeParameterOwners.Create(FTree);
end;

procedure TTypeParameterOwnersTests.TearDown;
begin
  FreeAndNil(FOwners);
  FreeAndNil(FTree);
  FText := '';
end;

function TTypeParameterOwnersTests.OffsetOf(const AMarker: string; AOccurrence: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to AOccurrence do
  begin
    Result := PosEx(AMarker, FText, Result + 1);
    Assert.IsTrue(Result > 0, AMarker);
  end;
  Dec(Result);
end;

function TTypeParameterOwnersTests.KeyAt(const AName, AMarker: string; AOccurrence: Integer): string;
var
  mOwners: TTypeParameterOwnerList;
  mIndex: Integer;
begin
  mOwners := FOwners.OwnersOf(AName);
  mIndex := TTypeParameterOwners.IndexAt(mOwners, OffsetOf(AMarker, AOccurrence));
  Result := '';
  if mIndex >= 0 then
  begin
    Result := mOwners[mIndex].Key;
  end;
end;

procedure TTypeParameterOwnersTests.TypeOwnerCoversDeclarationAndBodies;
begin
  Load('  TListe<T> = class'#10'    FWert: T;'#10'    procedure Setze(const A: T);'#10'  end;'#10,
    'procedure TListe<T>.Setze(const A: T);'#10'var'#10'  X: T;'#10'begin'#10'end;'#10);
  Assert.AreEqual('TListe', KeyAt('T', 'T;', 1));
  Assert.AreEqual('TListe', KeyAt('t', 'T;'#10'begin', 1));
  Assert.AreEqual('', KeyAt('T', 'interface', 1), 'außerhalb');
  Assert.IsTrue(FOwners.OwnersOf('T')[0].SameOwner(FOwners.OwnersOf('T')[1]));
  Assert.IsTrue(FOwners.OwnersOf('T')[1].TypePart, 'Kopf des Rumpfs: Gruppe des Typs');
  Assert.AreEqual('TListe', FTree.Tokens[FOwners.OwnersOf('T')[0].NameToken].Text);
end;

procedure TTypeParameterOwnersTests.MethodHidesType;
begin
  Load('  TListe<T> = class'#10'    function Wandle<T>(const A: T): T;'#10'  end;'#10,
    'function TListe<T>.Wandle<T>(const A: T): T;'#10'begin'#10'  Result := Default(T);'#10'end;'#10);
  Assert.AreEqual('TListe.Wandle', KeyAt('T', 'T): T', 1));
  Assert.AreEqual('TListe.Wandle', KeyAt('T', 'T);'#10'end', 1));
  // In der Gruppe selbst entscheidet die Gruppe.
  Assert.AreEqual('TListe', KeyAt('T', 'T>.Wandle', 1));
end;

procedure TTypeParameterOwnersTests.ConstraintIsNoDeclaration;
var
  mOwner: TTypeParameterOwner;
begin
  Load('  TPaar<K; V: TListe<K>> = class'#10'  end;'#10, '');
  mOwner := FOwners.OwnersOf('K')[0];
  Assert.IsTrue(mOwner.DeclaresAt(OffsetOf('K;', 1)));
  Assert.IsTrue(mOwner.InGroup(OffsetOf('K>>', 1)));
  Assert.IsFalse(mOwner.DeclaresAt(OffsetOf('K>>', 1)));
end;

procedure TTypeParameterOwnersTests.NestedTypeHasSameKeyInBody;
begin
  Load('  TAussen<K> = class'#10'  public type'#10'    TInnen<T> = class'#10'      procedure Lauf(const A: T);'#10 +
    '    end;'#10'  end;'#10,
    'procedure TAussen<K>.TInnen<T>.Lauf(const A: T);'#10'begin'#10'end;'#10);
  Assert.AreEqual('TAussen.TInnen', KeyAt('T', 'T);', 1));
  Assert.AreEqual('TAussen.TInnen', KeyAt('T', 'T);', 2));
  Assert.AreEqual('TAussen', KeyAt('K', 'K>', 2));
end;

procedure TTypeParameterOwnersTests.MethodResolutionOwnsNothing;
begin
  Load('  TDienst = class(TInterfacedObject, IFoo<Integer>)'#10'    procedure IFoo<Integer>.Bar = Baz;'#10 +
    '    procedure Baz;'#10'  end;'#10, '');
  Assert.IsTrue(FOwners.IsEmpty);
end;

procedure TTypeParameterOwnersTests.EmptyWithoutTypeParameters;
begin
  Load('  TFoo = class'#10'    FX: TBar{Teil}.T;'#10'  end;'#10, '');
  Assert.IsTrue(FOwners.IsEmpty);
  Assert.AreEqual<Integer>(0, Length(FOwners.OwnersOf('T')));
  Assert.AreEqual(-1, TTypeParameterOwners.IndexAt(nil, 3));
end;

initialization
  TDUnitX.RegisterTestFixture(TTypeParameterOwnersTests);

end.
