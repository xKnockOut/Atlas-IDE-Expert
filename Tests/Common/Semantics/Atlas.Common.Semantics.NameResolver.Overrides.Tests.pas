unit Atlas.Common.Semantics.NameResolver.Overrides.Tests;

// Tests von TResolverOverrides über TNameResolver.Queries.OverriddenMethods (#3959): override bis zur einführenden
// Methode, Interface-Methoden samt geerbter und zugeordneter, Generics mit eingesetzten Typargumenten; keine Einträge
// für verdeckende Methoden, andere Signaturen und per implements übernommene Interfaces.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TResolverOverridesTests = class
  private
    FIndex: ISymbolIndex;
    /// <summary>Nimmt die Unit AText mit dem Namen AUnitName in den Index auf.</summary>
    procedure AddUnit(const AUnitName, AText: string);
    /// <summary>Überschriebene Methoden der Deklaration AMethod (Typ.Name) in AUnitName als "Unit.Typ.Name" in
    /// Reihenfolge, mit Leerzeichen getrennt.</summary>
    function Overridden(const AUnitName, AMethod: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>override nennt jede Stufe bis zur einführenden Methode, nächste zuerst.</summary>
    [Test]
    procedure OverrideListsChainToIntroduction;
    /// <summary>Eine neu eingeführte virtuelle Methode beendet die Kette; die darüber ist eine andere.</summary>
    [Test]
    procedure ReintroducedVirtualEndsChain;
    /// <summary>Verdeckende Methoden (reintroduce, ohne override) überschreiben nichts.</summary>
    [Test]
    procedure HidingMethodsOverrideNothing;
    /// <summary>Überladene virtuelle Methoden: nur die mit gleicher Signatur.</summary>
    [Test]
    procedure OverloadsMatchBySignature;
    /// <summary>Methoden eines Interfaces und seiner Vorfahren; eine Methodenzuordnung geht dem Namen vor.</summary>
    [Test]
    procedure InterfaceMethodsWithResolution;
    /// <summary>override in einer Ableitung setzt auch die Interface-Methode des Vorfahren um.</summary>
    [Test]
    procedure OverrideImplementsInterfaceOfAncestor;
    /// <summary>Ein per implements übernommenes Interface setzt die Klasse nicht selbst um.</summary>
    [Test]
    procedure DelegatedInterfaceIsSkipped;
    /// <summary>Generischer Vorfahr und generisches Interface: Vergleich mit eingesetzten Typargumenten.</summary>
    [Test]
    procedure GenericAncestorsMatchBoundTypes;
    /// <summary>TOrdner = class(TSortierer&lt;TItem&gt;) in einer Klasse mit eigenem TItem (#3927).</summary>
    [Test]
    procedure NestedTypeArgumentsMatch;
    /// <summary>Unbekannter Vorfahr: kein Eintrag statt eines geratenen; Rümpfe bleiben leer.</summary>
    [Test]
    procedure UnknownAncestorAndBodiesStayEmpty;
    /// <summary>IRepo und IRepo&lt;T&gt; in einer Unit: nur die Methoden des genannten Interfaces.</summary>
    [Test]
    procedure SameNameWithTypeParametersIsOtherType;
    /// <summary>Selbst aufgeführter Vorfahr eines per implements übernommenen Interfaces: Den setzt die Klasse
    /// um.</summary>
    [Test]
    procedure ListedAncestorOfDelegatedIsImplemented;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver;

const
  cBasis =
    'unit Basis;'#10'interface'#10'type'#10 +
    '  IGrund = interface'#10 +
    '    procedure Starte;'#10 +
    '  end;'#10 +
    '  IDienst = interface(IGrund)'#10 +
    '    function Lies(const AName: string): Integer;'#10 +
    '    procedure Halte;'#10 +
    '  end;'#10 +
    '  TGrund = class'#10 +
    '  public'#10 +
    '    procedure Lauf; virtual;'#10 +
    '    procedure Fest;'#10 +
    '    procedure Neu; virtual;'#10 +
    '    procedure Zaehle(A: Integer); overload; virtual;'#10 +
    '    procedure Zaehle(const A: string); overload; virtual;'#10 +
    '  end;'#10 +
    '  TMitte = class(TGrund)'#10 +
    '  public'#10 +
    '    procedure Lauf; override;'#10 +
    '    procedure Neu; reintroduce; virtual;'#10 +
    '  end;'#10 +
    '  TListe<T> = class'#10 +
    '  public'#10 +
    '    procedure Nimm(const A: T); virtual;'#10 +
    '  end;'#10 +
    '  IFabrik<T> = interface'#10 +
    '    function Baue: T;'#10 +
    '  end;'#10 +
    'implementation'#10'end.';
  cHaupt =
    'unit Haupt;'#10'interface'#10'uses Basis;'#10'type'#10 +
    '  TSpitze = class(TMitte)'#10 +
    '  public'#10 +
    '    procedure Lauf; override;'#10 +
    '    procedure Fest; reintroduce;'#10 +
    '    procedure Neu; override;'#10 +
    '    procedure Zaehle(const A: string); override;'#10 +
    '  end;'#10 +
    '  TDienst = class(TInterfacedObject, IDienst)'#10 +
    '  public'#10 +
    '    procedure Starte; virtual;'#10 +
    '    function Lies(const AName: string): Integer;'#10 +
    '    procedure IDienst.Halte = Stoppe;'#10 +
    '    procedure Stoppe;'#10 +
    '    procedure Halte;'#10 +
    '  end;'#10 +
    '  TSpezial = class(TDienst)'#10 +
    '  public'#10 +
    '    procedure Starte; override;'#10 +
    '    function Lies(const AName: string): Integer;'#10 +
    '  end;'#10 +
    '  THuelle = class(TInterfacedObject, IDienst)'#10 +
    '  private'#10 +
    '    FDienst: IDienst;'#10 +
    '  public'#10 +
    '    procedure Halte;'#10 +
    '    property Dienst: IDienst read FDienst implements IDienst;'#10 +
    '  end;'#10 +
    '  TZahlen = class(TListe<Integer>, IFabrik<string>)'#10 +
    '  public'#10 +
    '    procedure Nimm(const A: Integer); override;'#10 +
    '    function Baue: string;'#10 +
    '  end;'#10 +
    '  TOffen = class(TUnbekannt)'#10 +
    '  public'#10 +
    '    procedure Lauf; override;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TSpitze.Lauf;'#10'begin'#10'end;'#10 +
    'end.';

procedure TResolverOverridesTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  AddUnit('Basis', cBasis);
  AddUnit('Haupt', cHaupt);
end;

procedure TResolverOverridesTests.TearDown;
begin
  FIndex := nil;
end;

procedure TResolverOverridesTests.AddUnit(const AUnitName, AText: string);
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(AText, 'C:\P\' + AUnitName + '.pas', nil));
end;

function TResolverOverridesTests.Overridden(const AUnitName, AMethod: string): string;
var
  mResolver: TNameResolver;
  mUnit: TUnitIndex;
  mFound: TResolvedOverrides;
  mSymbol: TResolvedSymbol;
  mIndex: Integer;
begin
  Result := '';
  Assert.IsTrue(FIndex.FindUnit(AUnitName, mUnit), AUnitName);
  mResolver := TNameResolver.Create(FIndex);
  try
    mFound := mResolver.Queries.OverriddenMethods(mUnit);
  finally
    mResolver.Free;
  end;
  Assert.AreEqual<Integer>(Length(mUnit.Symbols), Length(mFound), 'ein Eintrag je Symbol');
  for mIndex := 0 to High(mUnit.Symbols) do
  begin
    if SameText(mUnit.Symbols[mIndex].QualifiedName, AMethod) then
    begin
      for mSymbol in mFound[mIndex] do
      begin
        Result := Result + ' ' + mSymbol.UnitName + '.' + mSymbol.QualifiedName;
      end;
    end;
  end;
  Result := Trim(Result);
end;

procedure TResolverOverridesTests.OverrideListsChainToIntroduction;
begin
  Assert.AreEqual('Basis.TMitte.Lauf Basis.TGrund.Lauf', Overridden('Haupt', 'TSpitze.Lauf'));
  Assert.AreEqual('Basis.TGrund.Lauf', Overridden('Basis', 'TMitte.Lauf'));
end;

procedure TResolverOverridesTests.ReintroducedVirtualEndsChain;
begin
  Assert.AreEqual('Basis.TMitte.Neu', Overridden('Haupt', 'TSpitze.Neu'));
end;

procedure TResolverOverridesTests.HidingMethodsOverrideNothing;
begin
  Assert.AreEqual('', Overridden('Haupt', 'TSpitze.Fest'));
  Assert.AreEqual('', Overridden('Basis', 'TMitte.Neu'));
  Assert.AreEqual('', Overridden('Basis', 'TGrund.Lauf'));
end;

procedure TResolverOverridesTests.OverloadsMatchBySignature;
var
  mResolver: TNameResolver;
  mUnit: TUnitIndex;
  mFound: TResolvedOverrides;
  mPosition: Integer;
begin
  Assert.AreEqual('Basis.TGrund.Zaehle', Overridden('Haupt', 'TSpitze.Zaehle'));
  Assert.IsTrue(FIndex.FindUnit('Haupt', mUnit));
  mResolver := TNameResolver.Create(FIndex);
  try
    mFound := mResolver.Queries.OverriddenMethods(mUnit);
  finally
    mResolver.Free;
  end;
  mPosition := mUnit.SymbolsNamed('Zaehle')[0];
  Assert.AreEqual<Integer>(1, Length(mFound[mPosition]));
  Assert.AreEqual('string', LowerCase(mFound[mPosition][0].ParamTypes[0]));
end;

procedure TResolverOverridesTests.InterfaceMethodsWithResolution;
begin
  Assert.AreEqual('Basis.IGrund.Starte', Overridden('Haupt', 'TDienst.Starte'));
  Assert.AreEqual('Basis.IDienst.Lies', Overridden('Haupt', 'TDienst.Lies'));
  Assert.AreEqual('Basis.IDienst.Halte', Overridden('Haupt', 'TDienst.Stoppe'));
  Assert.AreEqual('', Overridden('Haupt', 'TDienst.Halte'));
end;

procedure TResolverOverridesTests.OverrideImplementsInterfaceOfAncestor;
var
  mStart: string;
begin
  mStart := Overridden('Haupt', 'TSpezial.Starte');
  Assert.Contains(mStart, 'Haupt.TDienst.Starte');
  Assert.Contains(mStart, 'Basis.IGrund.Starte');
  // Ohne override verdeckt Lies nur; die Tabelle des Interfaces ruft weiter TDienst.Lies auf.
  Assert.AreEqual('', Overridden('Haupt', 'TSpezial.Lies'));
end;

procedure TResolverOverridesTests.DelegatedInterfaceIsSkipped;
begin
  Assert.AreEqual('', Overridden('Haupt', 'THuelle.Halte'));
end;

procedure TResolverOverridesTests.GenericAncestorsMatchBoundTypes;
begin
  Assert.AreEqual('Basis.TListe.Nimm', Overridden('Haupt', 'TZahlen.Nimm'));
  Assert.AreEqual('Basis.IFabrik.Baue', Overridden('Haupt', 'TZahlen.Baue'));
end;

procedure TResolverOverridesTests.NestedTypeArgumentsMatch;
begin
  AddUnit('Ordnung', 'unit Ordnung;'#10'interface'#10'type'#10'  TSortierer<T> = class'#10 +
    '    procedure Ordne(const A: TArray<T>; B: T); virtual;'#10'  end;'#10'  TKartei = class'#10'  type'#10 +
    '    TItem = record'#10'    end;'#10'    TOrdner = class(TSortierer<TItem>)'#10 +
    '      procedure Ordne(const A: TArray<TItem>; B: TItem); override;'#10'    end;'#10'  end;'#10 +
    'implementation'#10'end.');
  Assert.AreEqual('Ordnung.TSortierer.Ordne', Overridden('Ordnung', 'TKartei.TOrdner.Ordne'));
end;

procedure TResolverOverridesTests.UnknownAncestorAndBodiesStayEmpty;
var
  mResolver: TNameResolver;
  mUnit: TUnitIndex;
  mFound: TResolvedOverrides;
  mPosition, mFilled: Integer;
begin
  Assert.AreEqual('', Overridden('Haupt', 'TOffen.Lauf'));
  Assert.IsTrue(FIndex.FindUnit('Haupt', mUnit));
  mResolver := TNameResolver.Create(FIndex);
  try
    mFound := mResolver.Queries.OverriddenMethods(mUnit);
  finally
    mResolver.Free;
  end;
  mFilled := 0;
  for mPosition in mUnit.SymbolsNamed('Lauf') do
  begin
    Inc(mFilled, Ord(Length(mFound[mPosition]) > 0));
  end;
  Assert.AreEqual(1, mFilled, 'nur die Deklaration, nicht der Rumpf');
end;

procedure TResolverOverridesTests.SameNameWithTypeParametersIsOtherType;
begin
  AddUnit('Lager', 'unit Lager;'#10'interface'#10'type'#10 +
    '  IRepo<T> = interface'#10'    procedure Nimm;'#10'    procedure Gib;'#10'  end;'#10 +
    '  IRepo = interface'#10'    procedure Nimm;'#10'  end;'#10 +
    '  TRepo<T> = class'#10'    procedure Leere; virtual;'#10'  end;'#10 +
    '  TRepo = class'#10'    procedure Leere; virtual;'#10'  end;'#10 +
    '  TLager = class(TRepo, IRepo)'#10'    procedure Nimm;'#10'    procedure Gib;'#10 +
    '    procedure Leere; override;'#10'  end;'#10 +
    'implementation'#10'end.');
  Assert.AreEqual('Lager.IRepo.Nimm', Overridden('Lager', 'TLager.Nimm'));
  Assert.AreEqual('', Overridden('Lager', 'TLager.Gib'));
  Assert.AreEqual('Lager.TRepo.Leere', Overridden('Lager', 'TLager.Leere'));
end;

procedure TResolverOverridesTests.ListedAncestorOfDelegatedIsImplemented;
begin
  AddUnit('Doppelt', 'unit Doppelt;'#10'interface'#10'uses Basis;'#10'type'#10 +
    '  TDoppelt = class(TInterfacedObject, IGrund, IDienst)'#10 +
    '  private'#10'    FDienst: IDienst;'#10 +
    '  public'#10'    procedure Starte;'#10'    procedure Halte;'#10 +
    '    property Dienst: IDienst read FDienst implements IDienst;'#10'  end;'#10 +
    'implementation'#10'end.');
  Assert.AreEqual('Basis.IGrund.Starte', Overridden('Doppelt', 'TDoppelt.Starte'));
  Assert.AreEqual('', Overridden('Doppelt', 'TDoppelt.Halte'));
end;

initialization
  TDUnitX.RegisterTestFixture(TResolverOverridesTests);

end.
