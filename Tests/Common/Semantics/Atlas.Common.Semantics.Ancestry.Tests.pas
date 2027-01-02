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
    /// <summary>#4338: Auch FindMember sucht das Feld am Vorfahren, den uB meint, nicht an der gleichnamigen Klasse aus
    /// uD.</summary>
    [Test]
    procedure MemberOfIndirectAncestorIsSeenFromItsUnit;
    /// <summary>Hat uB selbst eine Klasse TBasis, gilt für ihre Nachfahren diese, nicht die gleichnamige aus einer von
    /// uB verwendeten Unit.</summary>
    [Test]
    procedure ClassOfOwnUnitWinsOverUsedUnit;
    /// <summary>TKnopf = class(uA.TKnopf) in uB: Die Klasse wird nicht ihr eigener Vorfahr.</summary>
    [Test]
    procedure AncestorWithTheSameNameComesFromAnotherUnit;
    /// <summary>Ein Vorfahr, der nicht im Index steht, zählt mit seinem Namen; dahinter endet die Kette.</summary>
    [Test]
    procedure MissingAncestorCountsByName;
    /// <summary>Mitglieder aus einer $I-Datei im Klassenrumpf gehören zur Klasse, auch wenn ihre Zeilen in der anderen
    /// Datei außerhalb der Klasse liegen; Methodenrümpfe aus einer $I-Datei in implementation nicht.</summary>
    [Test]
    procedure MembersFromIncludeFileBelongToTheClass;
    /// <summary>Eine Klasse, die ganz in einer $I-Datei steht, behält ihre Mitglieder und ist über die einbindende Unit
    /// sichtbar.</summary>
    [Test]
    procedure ClassFromIncludeFileKeepsItsMembers;
    [Test]
    procedure LocalClassWithTheNameOfItsAncestor;
    [Test]
    procedure GenericNamesakeHasItsOwnMembers;
  end;

implementation

uses
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Contract;

/// <summary>Unit AName mit AUses (z. B. 'uses uA;') und den Klassen ATypes im interface.</summary>
function UnitOf(const AName, AUses, ATypes: string): TUnitIndex;
begin
  Result := TIndexExtractor.ExtractText('unit ' + AName + ';'#10'interface'#10 + AUses + #10 + ATypes +
    #10'implementation'#10'end.', AName + '.pas', nil);
end;

/// <summary>Unit uI mit ATypes im interface und ABodies in implementation; die $I-Dateien teil.inc und rumpf.inc haben
/// die
/// Inhalte APart und ABody.</summary>
function UnitWithIncludes(const ATypes, ABodies, APart, ABody: string): TUnitIndex;
var
  mResolver: TIncludeResolver;
begin
  mResolver :=
    function(const AName, AFromFile: string; out AFileName, AText: string): Boolean
    begin
      AFileName := AName;
      AText := APart;
      if AName = 'rumpf.inc' then
      begin
        AText := ABody;
      end;
      Result := True;
    end;
  Result := TIndexExtractor.ExtractText('unit uI;'#10'interface'#10'// Zeile'#10'// Zeile'#10 + ATypes +
    #10'implementation'#10 + ABodies + #10'end.', 'uI.pas', nil, mResolver);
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

procedure TInheritanceAncestryTests.MemberOfIndirectAncestorIsSeenFromItsUnit;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
  mMember: TIndexSymbol;
  mUnresolved, mUnitName: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uD', '', 'type TBasis = class(TFremd)'#10'public'#10'FWert: string;'#10'end;'));
  mIndex.AddUnit(UnitOf('uA', '', 'type TBasis = class'#10'public'#10'FWert: Integer;'#10'end;'));
  mIndex.AddUnit(UnitOf('uB', 'uses uA;', 'type TPlus = class(TBasis) end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uB, uD;', ''));
  try
    Assert.IsTrue(mAncestry.FindMember('TPlus', 'FWert', mMember, mUnresolved, mUnitName));
    Assert.AreEqual('uA', mUnitName);
    Assert.AreEqual('Integer', mMember.TypeName);
    Assert.IsFalse(mAncestry.FindMember('TPlus', 'FAnders', mMember, mUnresolved));
    Assert.AreEqual('', mUnresolved, 'Kette über uA.TBasis reicht bis TObject');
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

procedure TInheritanceAncestryTests.AncestorWithTheSameNameComesFromAnotherUnit;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
  mType: TSymbolLocation;
  mChain: TArray<TSymbolLocation>;
  mComplete, mObjectMissing: Boolean;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uA', '', 'type TKnopf = class(TPersistent) end;'));
  mIndex.AddUnit(UnitOf('uB', 'uses uA;', 'type TKnopf = class(uA.TKnopf) end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uB;', ''));
  try
    Assert.IsTrue(mAncestry.FindClass('TKnopf', mType));
    Assert.AreEqual('uB.pas', mType.FileName);
    mChain := mAncestry.Ancestors(mType, mComplete, mObjectMissing);
    Assert.AreEqual(1, Integer(Length(mChain)), 'nur uA.TKnopf');
    Assert.AreEqual('uA.pas', mChain[0].FileName);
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

procedure TInheritanceAncestryTests.MembersFromIncludeFileBelongToTheClass;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
  mType: TSymbolLocation;
  mMembers: TArray<TIndexSymbol>;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitWithIncludes('type TListe = class'#10'{$I teil.inc}'#10'end;', '{$I rumpf.inc}',
    'public'#10'procedure Leeren; virtual;', 'procedure TListe.Leeren;'#10'begin'#10'end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uI;', ''));
  try
    Assert.IsTrue(mAncestry.FindClass('TListe', mType), 'Klasse');
    mMembers := mAncestry.Members(mType);
    Assert.AreEqual(1, Integer(Length(mMembers)), 'Zahl der Mitglieder');
    Assert.IsTrue(mMembers[0].IsVirtual, 'Deklaration, nicht der Rumpf');
  finally
    mAncestry.Free;
  end;
end;

procedure TInheritanceAncestryTests.ClassFromIncludeFileKeepsItsMembers;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
  mType: TSymbolLocation;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uA', '', 'type TListe = class end;'));
  mIndex.AddUnit(UnitWithIncludes('{$I teil.inc}', '', 'type TListe = class'#10'public'#10'procedure Leeren;'#10 +
    'end;', ''));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uI;', ''));
  try
    Assert.IsTrue(mAncestry.FindClass('TListe', mType), 'Klasse');
    Assert.AreEqual('uI', mType.UnitName, 'Klasse der verwendeten Unit');
    Assert.AreEqual(1, Integer(Length(mAncestry.Members(mType))), 'Zahl der Mitglieder');
  finally
    mAncestry.Free;
  end;
end;

procedure TInheritanceAncestryTests.LocalClassWithTheNameOfItsAncestor;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
  mChain: TArray<TSymbolLocation>;
  mComplete, mObjectMissing: Boolean;
begin
  // #4597: Auch in der eigenen Datei ist nicht die Klasse selbst gemeint.
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uA', '', 'type TKnopf = class'#10'public'#10'procedure Klick;'#10'end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uA;', 'type TKnopf = class(uA.TKnopf) end;'));
  try
    mChain := mAncestry.Ancestors('TKnopf', mComplete, mObjectMissing);
    Assert.AreEqual(1, Integer(Length(mChain)));
    Assert.AreEqual('uA.pas', mChain[0].FileName);
  finally
    mAncestry.Free;
  end;
end;

procedure TInheritanceAncestryTests.GenericNamesakeHasItsOwnMembers;
var
  mIndex: ISymbolIndex;
  mAncestry: TAncestry;
  mType: TSymbolLocation;
  mMember: TIndexSymbol;
  mUnresolved: string;
  mOwners: TArray<string>;
begin
  // #4596: TFoo erbt von TFoo<Integer>; Mitglieder und offene abstrakte Methoden kommen aus der richtigen Klasse.
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UnitOf('uA', '', 'type'#10'TFoo = class'#10'end;'#10'TFoo<T> = class'#10'public'#10'Wert: T;'#10 +
    'procedure Mach; virtual; abstract;'#10'end;'#10'TBar = class(TFoo<Integer>)'#10'end;'));
  mAncestry := TAncestry.Create(mIndex, UnitOf('uC', 'uses uA;', ''));
  try
    Assert.IsTrue(mAncestry.FindMember('TBar', 'Wert', mMember, mUnresolved), 'Feld aus TFoo<T>');
    Assert.IsTrue(mAncestry.FindClass('TFoo<T>', mType));
    Assert.AreEqual(1, Integer(Length(mAncestry.OpenAbstractMethods(mType, mOwners))));
  finally
    mAncestry.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TInheritanceAncestryTests);

end.
