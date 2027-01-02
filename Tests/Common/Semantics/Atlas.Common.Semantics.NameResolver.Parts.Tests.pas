unit Atlas.Common.Semantics.NameResolver.Parts.Tests;

// Tests der Teile von TNameResolver einzeln (Stelle, Units, Nachschlagen, Typen, Mitglieder, lokale Namen,
// Ausdrücke, Ketten, Kandidaten, fehlende Interface-Methoden, Abfragen, Kern). Das Verhalten der Fassade prüfen
// Atlas.Common.Semantics.NameResolver.Tests und NameResolver.LanguageFeatures.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver.Core;

type
  [TestFixture]
  TResolverPartsTests = class
  private
    FIndex: ISymbolIndex;
    FCore: TResolverCore;
    FTree: TSyntaxTree;
    FMain: string;
    /// <summary>Ersetzt die Hauptdatei durch AText.</summary>
    procedure OpenMain(const AText: string);
    /// <summary>Typ des Mitglieds AMember (TFoo.FWert) bzw. des lokalen Namens AMember an {M}, Aliase verfolgt:
    /// "Unit.TAussen.TInnen", dahinter "|T=…" je Typargument; '' ohne.</summary>
    function TypeOfName(const AMember: string): string;
    procedure AddUnit(const AFileName, AText: string);
    procedure MoveTo(const AMarker: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TextSplitsAndBindsTypeArguments;
    [Test]
    procedure TextKnowsArgumentsAndClassReferences;
    [Test]
    procedure SymbolsDescribeShadowedDeclarations;
    [Test]
    procedure PlaceKnowsTheSection;
    [Test]
    procedure UnitsFindIndexedUnits;
    [Test]
    procedure LookupFindsNamesThroughUses;
    [Test]
    procedure TypingKnowsMethodClassAndAncestor;
    /// <summary>Helfer der eigenen Unit und aus dem interface einer Unit der uses-Liste gelten für ihren Typ, für
    /// andere nicht.</summary>
    [Test]
    procedure TypingFindsHelperOfUsedUnit;
    /// <summary>Felder, Aliase und Vorfahren im interface-Teil meinen nicht den gleichnamigen Typ aus dem
    /// implementation-Teil (#3927).</summary>
    [Test]
    procedure TypingUsesTheSectionOfTheDeclaration;
    [Test]
    procedure TypingFindsInheritedNestedTypes;
    /// <summary>TListe&lt;TItem&gt; mit TItem aus der eigenen Klasse: Das Typargument behält seine Bedeutung, auch
    /// wenn die Unit von TListe ein anderes TItem hat (#3927).</summary>
    [Test]
    procedure TypingKeepsNestedTypeArguments;
    /// <summary>TBaum&lt;Integer&gt; und TBaum&lt;TKunde&gt;: Der geschachtelte Vorfahr trägt die Typargumente der
    /// gefragten Instanz, nicht die der ersten (#3927).</summary>
    [Test]
    procedure TypingKeepsInstancesApart;
    /// <summary>Ein Typargument ohne eindeutigen Namen nimmt auch beim Vorfahren und beim Alias keinen gleichnamigen
    /// Typ der fremden Unit an (#3927).</summary>
    [Test]
    procedure TypingKeepsUnnamedArgumentsOfAncestors;
    /// <summary>TFoo.TItem ohne Unit davor, auch geerbt, über einen Alias und als Typargument (#3927).</summary>
    [Test]
    procedure TypingFindsTypesBehindTheirContainer;
    /// <summary>Unvollständiger Code beim Tippen: ein Vorfahr, der über die eigene Klasse führt.</summary>
    [Test]
    procedure TypingEndsForCircularAncestors;
    [Test]
    procedure MembersIncludeInheritedOnes;
    [Test]
    procedure LocalsFindParameters;
    [Test]
    procedure ExpressionsSelectOverloadsByArgumentCount;
    [Test]
    procedure ChainsResolveMemberChains;
    [Test]
    procedure CandidateListMergesOverloadsAndShadows;
    [Test]
    procedure CandidatesListOwnAndUsedScope;
    [Test]
    procedure UnqualifyRemovesUnitPrefixes;
    [Test]
    procedure QueriesListMissingInterfaceMembers;
    [Test]
    procedure CoreInfersInlineVariableTypes;
    /// <summary>ChildAround sucht bei vielen Kindern binär; das Ergebnis gleicht der linearen Suche an jedem
    /// Token.</summary>
    [Test]
    procedure ChildAroundMatchesLinearSearch;
    /// <summary>Umlaute gehören zum Bezeichner: TÖl ist nicht T (#4632).</summary>
    [Test]
    procedure TextSubstitutesWholeIdentifiers;
    /// <summary>"class of TItem" mit einem verschachtelten Typ TItem desselben Typs (#4632).</summary>
    [Test]
    procedure TypingFindsNestedClassReferenceTarget;
    /// <summary>Verdeckte Namen in der Sprache von Atlas (#4631).</summary>
    [Test]
    procedure ShadowTextInEnglish;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.NameResolver.Place,
  Atlas.Common.Semantics.NameResolver.Units,
  Atlas.Common.Semantics.NameResolver.Lookup,
  Atlas.Common.Semantics.NameResolver.Typing,
  Atlas.Common.Semantics.NameResolver.Members,
  Atlas.Common.Semantics.NameResolver.Locals,
  Atlas.Common.Semantics.NameResolver.Expressions,
  Atlas.Common.Semantics.NameResolver.Chains,
  Atlas.Common.Semantics.NameResolver.Candidates,
  Atlas.Common.Semantics.NameResolver.InterfaceMembers,
  Atlas.Common.Semantics.NameResolver.SignatureKeys,
  Atlas.Common.Semantics.NameResolver.Queries,
  Atlas.Common.Localization.Texts;

const
  cMainFile = 'C:\P\Haupt.pas';

  cUnitSystem =
    'unit System;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TObject = class'#10 +
    '  public'#10 +
    '    constructor Create;'#10 +
    '    procedure Free;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';

  cUnitBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBasis = class'#10 +
    '  public'#10 +
    '    FName: string;'#10 +
    '    procedure Melde;'#10 +
    '  end;'#10 +
    '  TBasisHilfe = class helper for TBasis'#10 +
    '    function Doppelt: Integer;'#10 +
    '  end;'#10 +
    'function Wert: Integer;'#10 +
    'implementation'#10 +
    'function Wert: Integer; begin Result := 1; end;'#10 +
    'procedure TBasis.Melde; begin end;'#10 +
    'function TBasisHilfe.Doppelt: Integer; begin Result := 2; end;'#10 +
    'end.';

  cUnitMain =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  TKunde = class(TBasis)'#10 +
    '    procedure Tu(AZahl: Integer);'#10 +
    '  end;'#10 +
    '  IZaehler = interface'#10 +
    '    procedure Zaehle;'#10 +
    '    function Stand: Integer;'#10 +
    '  end;'#10 +
    '  TZaehler = class(TInterfacedObject, IZaehler)'#10 +
    '    procedure Zaehle;'#10 +
    '  end;'#10 +
    '  TKundeHilfe = class helper for TKunde'#10 +
    '  end;'#10 +
    'var G: TKunde;'#10 +
    'implementation'#10 +
    'procedure TKunde.Tu(AZahl: Integer);'#10 +
    'begin'#10 +
    '  var mNeu := TKunde.Create;'#10 +
    '  G.Melde; {M}'#10 +
    'end;'#10 +
    'procedure TZaehler.Zaehle; begin end;'#10 +
    'end.';

/// <summary>Routine ohne Unit mit AArgs Parametern ohne Typ.</summary>
function Routine(AArgs: Integer): TResolvedSymbol;
begin
  Result := TResolvedSymbol.Empty;
  Result.Kind := TResolvedKind.Symbol;
  Result.Name := 'Rechne';
  Result.SymbolKind := TIndexSymbolKind.Routine;
  Result.MinArgs := AArgs;
  Result.MaxArgs := AArgs;
end;

{ TResolverPartsTests }

procedure TResolverPartsTests.AddUnit(const AFileName, AText: string);
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(AText, AFileName, nil));
end;

procedure TResolverPartsTests.MoveTo(const AMarker: string);
begin
  FCore.Place.MoveTo(FTree, cMainFile, Pos(AMarker, FMain) - 1);
end;

procedure TResolverPartsTests.OpenMain(const AText: string);
begin
  FMain := AText;
  AddUnit(cMainFile, FMain);
  FTree.Free;
  FTree := TPascalParser.Parse(FMain);
  MoveTo('{M}');
end;

function TResolverPartsTests.TypeOfName(const AMember: string): string;
var
  mSymbol, mType: TResolvedSymbol;
  mMembers: TArray<TResolvedSymbol>;
  mDot: Integer;
begin
  mDot := LastDelimiter('.', AMember);
  if mDot = 0 then
  begin
    Assert.IsTrue(FCore.Locals.LookupLocal(AMember, mSymbol), AMember);
  end
  else
  begin
    Assert.IsTrue(FCore.Lookup.LookupGlobal(FCore.Place.Current, Copy(AMember, 1, mDot - 1), True, True, mType),
      AMember);
    mMembers := FCore.Members.FindMembers(mType, Copy(AMember, mDot + 1, MaxInt));
    Assert.AreEqual(1, Integer(Length(mMembers)), AMember);
    mSymbol := mMembers[0];
  end;
  Result := '';
  if FCore.Typing.TypeOf(mSymbol, mType) then
  begin
    Result := string.Join('|', TArray<string>.Create(mType.UnitName + '.' + mType.QualifiedName) + mType.Bindings);
  end;
end;

procedure TResolverPartsTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  AddUnit('C:\Lib\System.pas', cUnitSystem);
  AddUnit('C:\P\Basis.pas', cUnitBasis);
  AddUnit(cMainFile, cUnitMain);
  FCore := TResolverCore.Create(FIndex, nil, nil);
  FMain := cUnitMain;
  FTree := TPascalParser.Parse(FMain);
end;

procedure TResolverPartsTests.TearDown;
begin
  FCore.Free;
  FTree.Free;
  FIndex := nil;
  FMain := '';
end;

procedure TResolverPartsTests.TextSplitsAndBindsTypeArguments;
var
  mArgs: TArray<string>;
begin
  mArgs := TResolverText.SplitArgs('TPair<A, B>, C');
  Assert.AreEqual(2, Integer(Length(mArgs)));
  Assert.AreEqual('TPair<A, B>', mArgs[0]);
  Assert.AreEqual('TList<TKunde>', TResolverText.Substitute('TList<T>',
    TResolverText.Bind('T', TArray<string>.Create('TKunde'))));
end;

procedure TResolverPartsTests.TextKnowsArgumentsAndClassReferences;
begin
  Assert.IsTrue(TResolverText.ArgumentFits('Double', 'Integer'));
  Assert.IsTrue(TResolverText.ArgumentFits('string', 'Char'));
  Assert.IsFalse(TResolverText.ArgumentFits('Integer', 'string'));
  Assert.AreEqual('Exception', TResolverText.ClassRefTarget('ExceptClass = class of Exception;'));
  Assert.IsTrue(TResolverText.LooksLikeException('System.SysUtils.EFehler'));
  Assert.IsFalse(TResolverText.LooksLikeException('Eagle'));
end;

procedure TResolverPartsTests.SymbolsDescribeShadowedDeclarations;
var
  mSymbol: TResolvedSymbol;
begin
  mSymbol := TResolvedSymbol.Empty;
  mSymbol.Kind := TResolvedKind.Local;
  mSymbol.Name := 'X';
  mSymbol.IsParameter := True;
  Assert.AreEqual('Parameter X', mSymbol.ShadowText);
  mSymbol.Kind := TResolvedKind.Symbol;
  mSymbol.Container := 'TKunde';
  mSymbol.SymbolKind := TIndexSymbolKind.Field;
  Assert.AreEqual('Feld TKunde.X', mSymbol.ShadowText);
end;

procedure TResolverPartsTests.PlaceKnowsTheSection;
var
  mMoves: Integer;
begin
  MoveTo('G: TKunde');
  Assert.IsFalse(FCore.Place.InImplementation);
  MoveTo('{M}');
  Assert.IsTrue(FCore.Place.InImplementation);
  Assert.AreEqual('Haupt', FCore.Place.Current.UnitName);
  mMoves := FCore.Place.MoveCount;
  FCore.Place.MoveToUnit(FCore.Place.Current);
  Assert.IsTrue(FCore.Place.MoveCount > mMoves);
  Assert.IsNull(FCore.Place.Tree);
end;

procedure TResolverPartsTests.UnitsFindIndexedUnits;
var
  mUnit: TUnitIndex;
begin
  Assert.IsTrue(FCore.Units.FindUnit('Basis', mUnit));
  Assert.AreEqual('Basis', mUnit.UnitName);
  Assert.IsFalse(FCore.Units.FindUnit('Fehlt', mUnit));
  MoveTo('{M}');
  Assert.IsTrue(Pos('Basis', string.Join(',', FCore.Units.ScopeUnits(FCore.Place.Current, True))) > 0);
end;

procedure TResolverPartsTests.LookupFindsNamesThroughUses;
var
  mFound: TResolvedSymbol;
begin
  MoveTo('{M}');
  Assert.IsTrue(FCore.Lookup.LookupGlobal(FCore.Place.Current, 'Wert', True, False, mFound));
  Assert.AreEqual('Basis', mFound.UnitName);
  Assert.AreEqual('Basis.TBasis', FCore.Lookup.QualifyType('TBasis', FCore.Place.Current, True));
end;

procedure TResolverPartsTests.TypingKnowsMethodClassAndAncestor;
var
  mClass, mAncestor: TResolvedSymbol;
begin
  MoveTo('{M}');
  Assert.IsTrue(FCore.Typing.CurrentClass(mClass));
  Assert.AreEqual('TKunde', mClass.Name);
  Assert.IsTrue(FCore.Typing.AncestorOf(mClass, mAncestor));
  Assert.AreEqual('TBasis', mAncestor.Name);
end;

procedure TResolverPartsTests.TypingFindsHelperOfUsedUnit;
var
  mType, mHelper: TResolvedSymbol;
begin
  MoveTo('{M}');
  Assert.IsTrue(FCore.Lookup.LookupGlobal(FCore.Place.Current, 'TBasis', True, True, mType));
  Assert.IsTrue(FCore.Typing.HelperFor(mType, mHelper));
  Assert.AreEqual('TBasisHilfe', mHelper.Name);
  Assert.AreEqual('Basis', mHelper.UnitName);
  Assert.IsTrue(FCore.Lookup.LookupGlobal(FCore.Place.Current, 'TKunde', True, True, mType));
  Assert.IsTrue(FCore.Typing.HelperFor(mType, mHelper), 'Helfer der eigenen Unit');
  Assert.AreEqual('TKundeHilfe', mHelper.Name);
  Assert.IsTrue(FCore.Lookup.LookupGlobal(FCore.Place.Current, 'IZaehler', True, True, mType));
  Assert.IsFalse(FCore.Typing.HelperFor(mType, mHelper), 'IZaehler hat keinen Helfer');
  Assert.IsFalse(mHelper.Found);
end;

procedure TResolverPartsTests.TypingUsesTheSectionOfTheDeclaration;
var
  mClass, mType: TResolvedSymbol;
  mUnit: string;
begin
  for mUnit in TArray<string>.Create('Mitte', 'Innen') do
  begin
    AddUnit('C:\P\' + mUnit + '.pas', 'unit ' + mUnit + ';'#10'interface'#10'type'#10'  TWert = class'#10'  end;'#10 +
      'implementation'#10'end.');
  end;
  OpenMain('unit Haupt;'#10'interface'#10'uses Mitte;'#10'type'#10'  TName = TWert;'#10'  TFoo = class(TWert)'#10 +
    '    FWert: TWert;'#10'    FName: TName;'#10'    FListe: TArray<TWert>;'#10'    procedure Lauf;'#10'  end;'#10 +
    'implementation'#10'uses Innen;'#10'type'#10'  TBar = class(TWert)'#10'    FWert: TWert;'#10'  end;'#10 +
    'procedure TFoo.Lauf;'#10'var'#10'  L: TWert;'#10'begin'#10'  {M}'#10'end;'#10'end.');
  Assert.AreEqual('Mitte.TWert', TypeOfName('TFoo.FWert'));
  Assert.AreEqual('Mitte.TWert', TypeOfName('TFoo.FName'));
  Assert.AreEqual('Innen.TWert', TypeOfName('TBar.FWert'));
  Assert.AreEqual('Innen.TWert', TypeOfName('L'));
  Assert.IsTrue(FCore.Typing.CurrentClass(mClass));
  Assert.IsTrue(FCore.Typing.AncestorOf(mClass, mType));
  Assert.AreEqual('Mitte', mType.UnitName);
  Assert.IsTrue(FCore.Typing.DeclaredTypeOf(FCore.Members.FindMembers(mClass, 'FListe')[0], 'TWert', mType));
  Assert.AreEqual('Mitte', mType.UnitName);
  Assert.AreEqual('Haupt', FCore.Place.Current.UnitName, 'die Stelle bleibt');
end;

procedure TResolverPartsTests.TypingFindsInheritedNestedTypes;
begin
  AddUnit('C:\P\Stamm.pas', 'unit Stamm;'#10'interface'#10'type'#10'  TItem = class'#10'  end;'#10 +
    '  TGeheim = class'#10'  end;'#10'  TStamm<T> = class'#10'  private'#10'  type'#10'    TGeheim = class'#10 +
    '    end;'#10'  public'#10'  type'#10'    TItem = class'#10'      Wert: T;'#10'    end;'#10'  end;'#10 +
    'implementation'#10'end.');
  OpenMain('unit Haupt;'#10'interface'#10'uses Stamm;'#10'type'#10'  TZwischen = class(TStamm<Integer>)'#10'  end;'#10 +
    '  TFoo = class(TZwischen)'#10'    FItem: TItem;'#10'    FGeheim: TGeheim;'#10'    procedure Lauf(A: TItem);'#10 +
    '  end;'#10'  TFrei = class'#10'    FItem: TItem;'#10'  end;'#10'implementation'#10 +
    'procedure TFoo.Lauf(A: TItem);'#10'begin'#10'  {M}'#10'end;'#10'end.');
  Assert.AreEqual('Stamm.TStamm.TItem|T=Integer', TypeOfName('TFoo.FItem'));
  Assert.AreEqual('Stamm.TStamm.TItem|T=Integer', TypeOfName('A'));
  Assert.AreEqual('Stamm.TGeheim', TypeOfName('TFoo.FGeheim'), 'private in der anderen Unit');
  Assert.AreEqual('Stamm.TItem', TypeOfName('TFrei.FItem'));
end;

procedure TResolverPartsTests.TypingKeepsNestedTypeArguments;
var
  mClass, mType: TResolvedSymbol;
begin
  AddUnit('C:\P\Liste.pas', 'unit Liste;'#10'interface'#10'type'#10'  TItem = class'#10'  end;'#10 +
    '  TListe<T> = class'#10'    Erster: T;'#10'    Rest: TListe<T>;'#10'  end;'#10'implementation'#10'end.');
  OpenMain('unit Haupt;'#10'interface'#10'uses Liste;'#10'type'#10'  TItem = class'#10'  end;'#10'  TFoo = class'#10 +
    '  type'#10'    TItem = class'#10'    end;'#10'    TErbe = class(TListe<TItem>)'#10'    end;'#10'  public'#10 +
    '    FListe: TListe<TItem>;'#10'    FTief: TListe<TListe<TItem>>;'#10'  end;'#10 +
    '  TBar = class'#10'    FListe: TListe<TItem>;'#10'  end;'#10'  TKiste<U> = class'#10'  type'#10 +
    '    TItem = class'#10'    end;'#10'  public'#10'    FListe: TListe<TItem>;'#10'  end;'#10'implementation'#10 +
    'procedure Lauf;'#10'type'#10'  TItem = record'#10'  end;'#10'var'#10'  L: TListe<TItem>;'#10'begin'#10'  {M}'#10 +
    'end;'#10'end.');
  Assert.AreEqual('Liste.TListe|T=Haupt.TFoo.TItem', TypeOfName('TFoo.FListe'));
  Assert.AreEqual('Liste.TListe|T=Liste.TListe<Haupt.TFoo.TItem>', TypeOfName('TFoo.FTief'));
  Assert.AreEqual('Liste.TListe|T=Haupt.TItem', TypeOfName('TBar.FListe'));
  // Auch als Typargument des Vorfahren.
  Assert.IsTrue(FCore.Lookup.ResolveTypeName('Haupt.TFoo.TErbe', FCore.Place.Current, True, mClass));
  Assert.IsTrue(FCore.Typing.TypeOf(FCore.Members.FindMembers(mClass, 'Erster')[0], mType));
  Assert.AreEqual('Haupt.TFoo.TItem', mType.UnitName + '.' + mType.QualifiedName);
  // Ohne eindeutigen Namen bleibt der bloße: lokale Typen und Typen in einem generischen Typ.
  Assert.AreEqual('Liste.TListe|T=TItem', TypeOfName('TKiste.FListe'));
  Assert.AreEqual('Liste.TListe|T=TItem', TypeOfName('L'));
end;

procedure TResolverPartsTests.TypingKeepsInstancesApart;
var
  mName, mActual: string;
  mBlatt, mType: TResolvedSymbol;
  mOrder: TArray<string>;
begin
  for mActual in TArray<string>.Create('FZahlen,FKunden', 'FKunden,FZahlen') do
  begin
    OpenMain('unit Haupt;'#10'interface'#10'type'#10'  TKunde = class'#10'  end;'#10'  TBaum<T> = class'#10'  type'#10 +
      '    TKnoten = class'#10'      Wert: T;'#10'    end;'#10'    TBlatt = class(TKnoten)'#10'    end;'#10 +
      '  public'#10'    FBlatt: TBlatt;'#10'  end;'#10'  TFoo = class'#10'    FZahlen: TBaum<Integer>;'#10 +
      '    FKunden: TBaum<TKunde>;'#10'  end;'#10'implementation'#10'begin'#10'  {M}'#10'end.' + mActual);
    mOrder := nil;
    for mName in mActual.Split([',']) do
    begin
      Assert.IsTrue(FCore.Lookup.ResolveTypeName('TFoo', FCore.Place.Current, True, mType));
      Assert.IsTrue(FCore.Typing.TypeOf(FCore.Members.FindMembers(mType, mName)[0], mBlatt), mName);
      Assert.IsTrue(FCore.Typing.TypeOf(FCore.Members.FindMembers(mBlatt, 'FBlatt')[0], mType), mName);
      Assert.IsTrue(FCore.Typing.TypeOf(FCore.Members.FindMembers(mType, 'Wert')[0], mBlatt), mName);
      mOrder := mOrder + [mName + '=' + mBlatt.Name];
    end;
    Assert.AreEqual(mActual.Replace('FZahlen', 'FZahlen=Integer').Replace('FKunden', 'FKunden=TKunde'),
      string.Join(',', mOrder));
  end;
end;

procedure TResolverPartsTests.TypingKeepsUnnamedArgumentsOfAncestors;
var
  mFields, mType: TResolvedSymbol;
  mMembers: TArray<TResolvedSymbol>;
  mName: string;
begin
  AddUnit('C:\P\Liste.pas', 'unit Liste;'#10'interface'#10'type'#10'  TItem = class'#10'  end;'#10 +
    '  TListe<T> = class'#10'    Erster: T;'#10'  end;'#10'  TObjListe<T> = class(TListe<T>)'#10'  end;'#10 +
    '  TAlias<T> = TListe<T>;'#10'implementation'#10'end.');
  OpenMain('unit Haupt;'#10'interface'#10'uses Liste;'#10'type'#10'  TKiste<U> = class'#10'  type'#10 +
    '    TItem = class'#10'    end;'#10'  public'#10'    FErbe: TObjListe<TItem>;'#10'    FAlias: TAlias<TItem>;'#10 +
    '  end;'#10'implementation'#10'begin'#10'  {M}'#10'end.');
  Assert.IsTrue(FCore.Lookup.ResolveTypeName('TKiste', FCore.Place.Current, True, mFields));
  for mName in TArray<string>.Create('FErbe', 'FAlias') do
  begin
    Assert.IsTrue(FCore.Typing.TypeOf(FCore.Members.FindMembers(mFields, mName)[0], mType), mName);
    mMembers := FCore.Members.FindMembers(mType, 'Erster');
    Assert.AreEqual(1, Integer(Length(mMembers)), mName);
    Assert.AreEqual('T=TItem', string.Join('|', mMembers[0].Bindings), mName);
  end;
end;

procedure TResolverPartsTests.TypingFindsTypesBehindTheirContainer;
begin
  AddUnit('C:\P\Liste.pas', 'unit Liste;'#10'interface'#10'type'#10'  TFoo = class'#10'  type'#10 +
    '    TItem = class'#10'    end;'#10'  end;'#10'  TListe<T> = class'#10'  end;'#10'implementation'#10'end.');
  OpenMain('unit Haupt;'#10'interface'#10'uses Liste;'#10'type'#10'  TFoo = class'#10'  type'#10'    TItem = class'#10 +
    '    end;'#10'  end;'#10'  TErbe = class(TFoo)'#10'  end;'#10'  TName = TErbe;'#10'  TBar = class'#10 +
    '    FItem: TFoo.TItem;'#10'    FErbe: TErbe.TItem;'#10'    FName: TName.TItem;'#10 +
    '    FFremd: Liste.TFoo.TItem;'#10'    FListe: TListe<TFoo.TItem>;'#10'    FFehlt: TFoo.TFehlt;'#10 +
    '  end;'#10'implementation'#10'procedure Lauf(A: TFoo.TItem);'#10'begin'#10'  {M}'#10'end;'#10'end.');
  Assert.AreEqual('Haupt.TFoo.TItem', TypeOfName('TBar.FItem'));
  Assert.AreEqual('Haupt.TFoo.TItem', TypeOfName('TBar.FErbe'));
  Assert.AreEqual('Haupt.TFoo.TItem', TypeOfName('TBar.FName'));
  Assert.AreEqual('Liste.TFoo.TItem', TypeOfName('TBar.FFremd'));
  Assert.AreEqual('Haupt.TFoo.TItem', TypeOfName('A'));
  Assert.AreEqual('Liste.TListe|T=Haupt.TFoo.TItem', TypeOfName('TBar.FListe'));
  Assert.AreEqual('', TypeOfName('TBar.FFehlt'));
end;

procedure TResolverPartsTests.TypingEndsForCircularAncestors;
begin
  OpenMain('unit Haupt;'#10'interface'#10'uses Basis;'#10'type'#10'  TFoo = class(TFoo.TAlias)'#10'  type'#10 +
    '    TAlias = TBasis;'#10'  public'#10'    FItem: TBasis;'#10'  end;'#10'  TA = class(TB)'#10'    FA: TFehlt;'#10 +
    '  end;'#10'  TB = class(TA)'#10'  end;'#10 +
    '  TC = class(TC.TFehlt)'#10'    FC: TC.TFehlt;'#10'  end;'#10'implementation'#10'begin'#10'  {M}'#10'end.');
  Assert.AreEqual('Basis.TBasis', TypeOfName('TFoo.FItem'));
  Assert.AreEqual('', TypeOfName('TA.FA'));
  Assert.AreEqual('', TypeOfName('TC.FC'));
end;

procedure TResolverPartsTests.MembersIncludeInheritedOnes;
var
  mClass: TResolvedSymbol;
  mMembers: TArray<TResolvedSymbol>;
begin
  MoveTo('{M}');
  Assert.IsTrue(FCore.Typing.CurrentClass(mClass));
  mMembers := FCore.Members.FindMembers(mClass, 'Melde');
  Assert.AreEqual(1, Integer(Length(mMembers)));
  Assert.AreEqual('TBasis', mMembers[0].Container);
end;

procedure TResolverPartsTests.LocalsFindParameters;
var
  mLocal: TResolvedSymbol;
begin
  MoveTo('{M}');
  Assert.IsTrue(FCore.Locals.LookupLocal('AZahl', mLocal));
  Assert.AreEqual<TResolvedKind>(TResolvedKind.Local, mLocal.Kind);
  Assert.IsTrue(mLocal.IsParameter);
end;

procedure TResolverPartsTests.ExpressionsSelectOverloadsByArgumentCount;
var
  mSelected: TArray<TResolvedSymbol>;
begin
  mSelected := FCore.Expressions.SelectOverloads(TArray<TResolvedSymbol>.Create(Routine(1), Routine(2)), 2, nil);
  Assert.AreEqual(1, Integer(Length(mSelected)));
  Assert.AreEqual(2, mSelected[0].MaxArgs);
end;

procedure TResolverPartsTests.ChainsResolveMemberChains;
var
  mField: TResolvedSymbol;
  mChain: TResolvedChainType;
begin
  mField := FCore.Chains.ResolveChain(FTree, cMainFile, TArray<string>.Create('G', 'FName'),
    Pos('{M}', cUnitMain) - 1, False);
  Assert.AreEqual('FName', mField.Name);
  Assert.AreEqual('TBasis', mField.Container);
  Assert.IsTrue(FCore.Chains.ChainType(FTree, cMainFile, TArray<string>.Create('G'), Pos('{M}', cUnitMain) - 1,
    mChain));
  Assert.IsTrue(mChain.TypeFound);
  Assert.AreEqual('TKunde', mChain.TypeInfo.Name);
end;

procedure TResolverPartsTests.CandidateListMergesOverloadsAndShadows;
var
  mList: TResolverCandidateList;
  mSymbol, mOther: TResolvedSymbol;
  mItems: TArray<TResolvedSymbol>;
begin
  mSymbol := Routine(1);
  mSymbol.ParamTypes := TArray<string>.Create('Integer');
  mOther := mSymbol;
  mOther.ParamTypes := TArray<string>.Create('string');
  mList := TResolverCandidateList.Create;
  try
    mList.Add(mSymbol);
    mList.Add(mOther);
    mOther.Kind := TResolvedKind.Local;
    mOther.IsParameter := True;
    mList.Add(mOther);
    mItems := mList.ToArray;
  finally
    mList.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual(1, Integer(Length(mItems[0].Overloads)));
  Assert.AreEqual(1, Integer(Length(mItems[0].Hides)));
  Assert.AreEqual('Parameter Rechne', mItems[0].Hides[0]);
end;

procedure TResolverPartsTests.CandidatesListOwnAndUsedScope;
var
  mNames: string;
  mSymbol: TResolvedSymbol;
begin
  mNames := '';
  for mSymbol in FCore.Candidates.OwnScopeCandidates(FTree, cMainFile, Pos('{M}', cUnitMain) - 1) do
  begin
    mNames := mNames + mSymbol.Name + ',';
  end;
  Assert.IsTrue(Pos('AZahl,', mNames) > 0);
  Assert.IsTrue(Pos('Self,', mNames) > 0);
  mNames := '';
  for mSymbol in FCore.Candidates.UsedScopeCandidates do
  begin
    mNames := mNames + mSymbol.Name + ',';
  end;
  Assert.IsTrue(Pos('Wert,', mNames) > 0);
end;

procedure TResolverPartsTests.UnqualifyRemovesUnitPrefixes;
begin
  Assert.AreEqual('TBasis<TObject>', TResolverUnqualify.TypeText(FIndex, 'Basis.TBasis<System.TObject>', ''));
  Assert.AreEqual('TEigen', TResolverUnqualify.TypeText(FIndex, 'Eigen.TEigen', 'Eigen'));
  Assert.AreEqual('Fremd.TTyp', TResolverUnqualify.TypeText(FIndex, 'Fremd.TTyp', ''));
end;

procedure TResolverPartsTests.QueriesListMissingInterfaceMembers;
var
  mMain: TUnitIndex;
  mMissing: TArray<TResolvedSymbol>;
  mComplete: Boolean;
begin
  Assert.IsTrue(FCore.Units.FindUnit('Haupt', mMain));
  mMissing := FCore.Queries.MissingInterfaceMembers(mMain, 'TZaehler', nil, nil, mComplete);
  Assert.AreEqual(1, Integer(Length(mMissing)));
  Assert.AreEqual('Stand', mMissing[0].Name);
  Assert.IsTrue(mComplete);
end;

procedure TResolverPartsTests.CoreInfersInlineVariableTypes;
var
  mLocal, mType: TResolvedSymbol;
  mConsumed: Integer;
begin
  Assert.IsTrue(Assigned(FCore.Typing.Infer));
  MoveTo('{M}');
  Assert.IsTrue(FCore.Expressions.ResolveFirst(TArray<string>.Create('mNeu'), mConsumed, mLocal), 'mNeu');
  Assert.IsTrue(FCore.Typing.TypeOf(mLocal, mType), 'Typ von mNeu');
  Assert.AreEqual('TKunde', mType.Name);
end;

/// <summary>Erstes Kind von ANode, das AOffset enthält, linear (Referenz für ChildAround).</summary>
function LinearChildAround(ANode: TSyntaxNode; AOffset: Integer): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if (Result = nil) and TResolverNodes.Contains(ANode[mIndex], AOffset) then
    begin
      Result := ANode[mIndex];
    end;
  end;
end;

/// <summary>Knoten mit den meisten Kindern unter ANode.</summary>
function WidestNode(ANode: TSyntaxNode): TSyntaxNode;
var
  mWidest: TSyntaxNode;
begin
  mWidest := ANode;
  ANode.Walk(
    function(AVisited: TSyntaxNode): Boolean
    begin
      if AVisited.ChildCount > mWidest.ChildCount then
      begin
        mWidest := AVisited;
      end;
      Result := True;
    end);
  Result := mWidest;
end;

procedure TResolverPartsTests.ChildAroundMatchesLinearSearch;
var
  mText: string;
  mIndex, mOffset: Integer;
  mTree: TSyntaxTree;
  mWide: TSyntaxNode;
begin
  mText := 'unit Viele;'#10'interface'#10'implementation'#10;
  for mIndex := 0 to 39 do
  begin
    mText := mText + Format('procedure P%d;'#10'begin'#10'  P%d;'#10'end;'#10#10, [mIndex, mIndex]);
  end;
  mText := mText + 'end.';
  mTree := TPascalParser.Parse(mText);
  try
    mWide := WidestNode(mTree.Root);
    Assert.IsTrue(mWide.ChildCount > 16, IntToStr(mWide.ChildCount));
    for mOffset := 0 to Length(mText) + 1 do
    begin
      // Zeigervergleich statt Assert.AreSame: DUnitX ruft dort Equals auf dem erwarteten Objekt auf und
      // stürzt bei nil ab (Offset zwischen zwei Kindern, beide Suchen liefern nil).
      Assert.AreEqual<Pointer>(Pointer(LinearChildAround(mWide, mOffset)),
        Pointer(TResolverNodes.ChildAround(mWide, mOffset)), IntToStr(mOffset));
    end;
  finally
    mTree.Free;
  end;
end;

procedure TResolverPartsTests.TextSubstitutesWholeIdentifiers;
var
  mBindings: TArray<string>;
begin
  mBindings := TResolverText.Bind('T', TArray<string>.Create('Integer'));
  Assert.AreEqual('TÖl', TResolverText.Substitute('TÖl', mBindings));
  Assert.AreEqual('TList<Integer>', TResolverText.Substitute('TList<T>', mBindings));
end;

procedure TResolverPartsTests.TypingFindsNestedClassReferenceTarget;
var
  mField, mType, mTarget: TResolvedSymbol;
begin
  OpenMain('unit Haupt;'#10'interface'#10'type'#10 +
    '  TListe = class'#10'  public'#10'    type'#10'      TItem = class'#10'      end;'#10 +
    '      TItemClass = class of TItem;'#10'    var'#10'      FKlasse: TItemClass;'#10'    procedure Lauf;'#10'  end;'#10 +
    'implementation'#10'procedure TListe.Lauf;'#10'begin'#10'  {M}'#10'end;'#10'end.');
  Assert.IsTrue(FCore.Lookup.LookupGlobal(FCore.Place.Current, 'TListe', True, True, mType));
  mField := FCore.Members.FindMembers(mType, 'FKlasse')[0];
  Assert.IsTrue(FCore.Typing.TypeOf(mField, mType));
  Assert.AreEqual('TListe.TItemClass', mType.QualifiedName);
  Assert.IsTrue(FCore.Typing.ClassRefTargetOf(mType, mTarget));
  Assert.AreEqual('TListe.TItem', mTarget.QualifiedName);
end;

procedure TResolverPartsTests.ShadowTextInEnglish;
var
  mSymbol: TResolvedSymbol;
  mLanguage: TTextLanguage;
begin
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mSymbol := TResolvedSymbol.Empty;
    mSymbol.Kind := TResolvedKind.Local;
    mSymbol.Name := 'X';
    Assert.AreEqual('local variable X', mSymbol.ShadowText);
    mSymbol.IsParameter := True;
    Assert.AreEqual('parameter X', mSymbol.ShadowText);
    mSymbol.Kind := TResolvedKind.Symbol;
    mSymbol.Container := 'TKunde';
    mSymbol.SymbolKind := TIndexSymbolKind.Method;
    Assert.AreEqual('method TKunde.X', mSymbol.ShadowText);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TResolverPartsTests);

end.
