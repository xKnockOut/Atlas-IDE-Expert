unit Atlas.Common.Semantics.Ancestry.Tests;

// Tests der gemeinsamen Hilfen der Vererbungsregeln: Sichtbarkeit für Nachfahren, indirekte Vorfahren.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TInheritanceAncestryTests = class
  public
    [Test]
    procedure VisibilityForDescendants;
    /// <summary>uC verwendet uB, uB verwendet uA: TBasis aus uA bleibt Vorfahr von uB.TPlus, auch wenn die von
    /// keiner verwendete Unit uD eine Klasse gleichen Namens hat.</summary>
    [Test]
    procedure IndirectAncestorIsSeenFromItsUnit;
    /// <summary>Hat uB selbst eine Klasse TBasis, gilt für ihre Nachfahren diese, nicht die gleichnamige aus einer von
    /// uB verwendeten Unit.</summary>
    [Test]
    procedure ClassOfOwnUnitWinsOverUsedUnit;
    /// <summary>TKnopf = class(uA.TKnopf) in uB: Die Klasse wird nicht ihr eigener Vorfahr.</summary>
    [Test]
    procedure ClassWithNameOfItsAncestorIsNotItsOwnAncestor;
    /// <summary>Ein Vorfahr, der nicht im Index steht, zählt mit seinem Namen; dahinter endet die Kette.</summary>
    [Test]
    procedure MissingAncestorCountsByName;
  end;

implementation

uses
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Contract;

/// <summary>Unit AName mit AUses (z. B. 'uses uA;') und den Klassen ATypes im interface.</summary>
function UnitOf(const AName, AUses, ATypes: string): TUnitIndex;
begin
  Result := TIndexExtractor.ExtractText('unit ' + AName + ';'#10'interface'#10 + AUses + #10 + ATypes +
    #10'implementation'#10'end.', AName + '.pas', nil);
end;

{ TInheritanceAncestryTests }

procedure TInheritanceAncestryTests.VisibilityForDescendants;
var
  mLocation: TSymbolLocation;
  mSymbol: TIndexSymbol;
begin
  mLocation := Default(TSymbolLocation);
  mSymbol := Default(TIndexSymbol);
  mSymbol.Visibility := TIndexVisibility.StrictPrivate;
  Assert.IsTrue(InvisibleToDescendant(mLocation, mSymbol));
  mSymbol.Visibility := TIndexVisibility.Private;
  Assert.IsFalse(InvisibleToDescendant(mLocation, mSymbol));
  mLocation.FileName := 'Andere.pas';
  Assert.IsTrue(InvisibleToDescendant(mLocation, mSymbol));
  mSymbol.Visibility := TIndexVisibility.Protected;
  Assert.IsFalse(InvisibleToDescendant(mLocation, mSymbol));
  mLocation := Default(TSymbolLocation);
  mSymbol := Default(TIndexSymbol);
end;

procedure TInheritanceAncestryTests.IndirectAncestorIsSeenFromItsUnit;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uA', '', 'type TBasis = class(TInterfacedObject) end;'));
  mIndex.AddUnit(UnitOf('uB', 'uses uA;', 'type TPlus = class(TBasis) end;'));
  mIndex.AddUnit(UnitOf('uD', '', 'type TBasis = class end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uB;', ''));
  try
    Assert.IsTrue(mAncestry.DescendsFrom('TPlus', 'TInterfacedObject'), 'Vorfahr');
    Assert.IsTrue(mAncestry.IsReferenceCounted('TPlus'), 'Referenzzählung');
  finally
    mAncestry.Free;
  end;
end;

procedure TInheritanceAncestryTests.ClassOfOwnUnitWinsOverUsedUnit;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uA', '', 'type TBasis = class(TPersistent) end;'));
  mIndex.AddUnit(UnitOf('uB', 'uses uA;', 'type TBasis = class(TInterfacedObject) end; TPlus = class(TBasis) end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uB;', ''));
  try
    Assert.IsTrue(mAncestry.DescendsFrom('TPlus', 'TInterfacedObject'), 'Klasse aus uB');
    Assert.IsFalse(mAncestry.DescendsFrom('TPlus', 'TPersistent'), 'Klasse aus uA');
    Assert.IsTrue(mAncestry.IsReferenceCounted('TPlus'), 'Referenzzählung');
  finally
    mAncestry.Free;
  end;
end;

procedure TInheritanceAncestryTests.ClassWithNameOfItsAncestorIsNotItsOwnAncestor;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
  mType: TSymbolLocation;
  mComplete, mObjectMissing: Boolean;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uA', '', 'type TKnopf = class(TPersistent) end;'));
  mIndex.AddUnit(UnitOf('uB', 'uses uA;', 'type TKnopf = class(uA.TKnopf) end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uB;', ''));
  try
    Assert.IsTrue(mAncestry.FindClass('TKnopf', mType));
    Assert.AreEqual('uB.pas', mType.FileName);
    Assert.AreEqual<NativeInt>(0, Length(mAncestry.Ancestors(mType, mComplete, mObjectMissing)), 'Kette endet');
    Assert.IsFalse(mComplete, 'Kette unvollständig');
    Assert.IsFalse(mAncestry.IsReferenceCounted('TKnopf'));
  finally
    mAncestry.Free;
  end;
end;

procedure TInheritanceAncestryTests.MissingAncestorCountsByName;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uB', '', 'type TPlus = class(Fremd.TFremd) end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uB;', ''));
  try
    Assert.IsTrue(mAncestry.DescendsFrom('TPlus', 'TFremd'), 'Name des fehlenden Vorfahren');
    Assert.IsFalse(mAncestry.DescendsFrom('TPlus', 'TObject'), 'dahinter unbekannt');
    Assert.IsFalse(mAncestry.DescendsFrom('TUnbekannt', 'TObject'), 'unbekannte Klasse');
    Assert.IsTrue(mAncestry.IsReferenceCounted('TInterfacedObject'), 'die Klasse selbst');
    Assert.IsFalse(mAncestry.IsReferenceCounted('TPlus'));
  finally
    mAncestry.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TInheritanceAncestryTests);

end.
