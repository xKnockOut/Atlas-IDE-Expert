/// <summary>Tests zu Lsp.Internals.ConditionSafety (#3927): Was der Debugger ohne Rückfrage auswerten darf.</summary>
/// <remarks>
/// Jeder Ausdruck steht als Bedingung in einer Methode der Unit Haupt; erwartet wird der Grund ("" = sicher). Der
/// wichtigste Teil sind die unsicheren Ausdrücke, die wie ein Feld aussehen: Aufrufe ohne Klammern, Getter,
/// Klassenoperatoren, Methodenreferenzen, verdeckte Namen und alles, was die Namensauflösung nicht kennt.</remarks>
unit Lsp.Internals.ConditionSafety.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TLspConditionSafetyTests = class
  private
    FIndex: ISymbolIndex;
    /// <summary>Urteil über die Bedingung der if-Anweisung in Zeile ALine von ASource: Grund, dahinter "=" bei einer
    /// Konstanten.</summary>
    function VerdictOf(const ASource: string; ALine: Integer): string;
    /// <summary>VerdictOf für die Bedingung AExpression an der Marke AMark (@@, ## oder %%) von Haupt.</summary>
    function VerdictAt(const AMark, AExpression: string): string;
    /// <summary>Urteil über AExpression an der Marke @@ in AHaupt (Unit Haupt), das neben AUnits (je ein Quelltext)
    /// als Einziges im Index steht.</summary>
    function VerdictIn(const AUnits: TArray<string>; const AHaupt, AExpression: string): string;
    /// <summary>Erwartet AVerdict (VerdictIn) für jeden Ausdruck aus AExpressions.</summary>
    procedure ExpectIn(const AUnits: TArray<string>; const AHaupt, AVerdict: string;
      const AExpressions: TArray<string>);
    /// <summary>Erwartet AVerdict für jeden Ausdruck in der Methode TKind.Lauf.</summary>
    procedure Expect(const AVerdict: string; const AExpressions: TArray<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure VariablesFieldsAndFieldPropertiesAreSafe;
    [Test]
    procedure ConstantsAreMarked;
    [Test]
    procedure CallsWithAndWithoutParentheses;
    [Test]
    procedure GettersAlsoInherited;
    [Test]
    procedure PropertyWithoutKnownRead;
    [Test]
    procedure UnknownNamesAndTypes;
    [Test]
    procedure MethodReferencesAreCalls;
    [Test]
    procedure RecordsWithOperators;
    [Test]
    procedure VariantsAreNeverSafe;
    [Test]
    procedure InterfacesReadPointersOnly;
    [Test]
    procedure IndexReadsArraysNotDefaultProperties;
    [Test]
    procedure PointersAreFollowed;
    [Test]
    procedure IntrinsicsWithSafeArguments;
    [Test]
    procedure CastsCheckTypeAndArgument;
    [Test]
    procedure LocalNamesHideFieldsAndRoutines;
    [Test]
    procedure GenericTypes;
    [Test]
    procedure TypeParameterIsUnknown;
    [Test]
    procedure AliasesKeepTheirKind;
    [Test]
    procedure DescendantRedeclaresWithGetter;
    [Test]
    procedure HelperMembersGoFirst;
    [Test]
    procedure NestedScopes;
    [Test]
    procedure WithMembersAreUnknown;
    [Test]
    procedure UnknownAncestorHidesNames;
    [Test]
    procedure UnknownUnitMayHideGlobals;
    [Test]
    procedure OtherExpressionsAreUnknown;
    /// <summary>Eine Deklaration im interface-Teil sieht die uses und Typen des implementation-Teils nicht.</summary>
    [Test]
    procedure InterfaceDeclarationsIgnoreImplementationTypes;
    /// <summary>Alias und Vorfahr im interface-Teil: wie bei Feldern.</summary>
    [Test]
    procedure InterfaceAliasesAndAncestorsIgnoreImplementationTypes;
    /// <summary>Geschachtelter oder lokaler Typ als Typargument, gleichnamige Typen in der Unit des generischen Typs
    /// und in der eigenen.</summary>
    [Test]
    procedure NestedTypeArgumentsKeepTheirMeaning;
    /// <summary>Ein Typargument, das die eigene Unit nicht kennt, meint nicht den gleichnamigen Typ der Unit des
    /// generischen Typs.</summary>
    [Test]
    procedure UnknownTypeArgumentsStayUnknown;
    /// <summary>for var X in in einer anonymen Methode hat nicht den Typ der Inline-Variablen um sie herum.</summary>
    [Test]
    procedure LoopVariablesInsideInitializers;
    /// <summary>Ein geschachtelter Typ des Vorfahren geht dem gleichnamigen der Unit vor.</summary>
    [Test]
    procedure InheritedNestedTypesGoFirst;
    /// <summary>Eingebaute Typnamen und Aufzählungswerte kann ein Vorfahr ohne Quelltext verdecken.</summary>
    [Test]
    procedure BuiltinNamesMayBeHiddenMembers;
    /// <summary>P.X mit einem Zeiger aus einer anderen Unit sieht die Helfer der eigenen.</summary>
    [Test]
    procedure HelpersBehindForeignPointers;
    /// <summary>Ein Kommentar oder eine Direktive in A.B ändert nicht, wessen Mitglied B ist.</summary>
    [Test]
    procedure CommentsInsideMemberAccess;
    /// <summary>FZahlen und FPreds sind TBaum mit verschiedenen Typargumenten: Der Vorfahr von TBlatt gehört zur
    /// jeweiligen Instanz.</summary>
    [Test]
    procedure InstancesOfGenericTypesStayApart;
    /// <summary>FListe: TObjListe&lt;TEintrag&gt; mit einem TEintrag, das nur an seiner Stelle eindeutig ist, und
    /// einem anderen in der Unit der Liste.</summary>
    [Test]
    procedure TypeArgumentsOfAncestorsStayUnknown;
    [Test]
    procedure TypesBehindTheirContainer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.ConditionSafety;

const
  cBasisFile = 'C:\P\Basis.pas';
  cHauptFile = 'C:\P\Haupt.pas';

  cBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TArt = (arA, arB);'#10 +
    '  TArten = set of TArt;'#10 +
    '  TZahlen = array of Integer;'#10 +
    '  TPunkt = record'#10 +
    '    X, Y: Integer;'#10 +
    '    Name: string;'#10 +
    '    Wert: Variant;'#10 +
    '    function Laenge: Integer;'#10 +
    '    property Breite: Integer read X;'#10 +
    '    property Hoehe: Integer read Laenge;'#10 +
    '  end;'#10 +
    '  PPunkt = ^TPunkt;'#10 +
    '  TPunkte = array[0..3] of TPunkt;'#10 +
    '  TBetrag = record'#10 +
    '    Cent: Integer;'#10 +
    '    class operator Equal(const A, B: TBetrag): Boolean;'#10 +
    '  end;'#10 +
    '  TGeld = TBetrag;'#10 +
    '  TEigenerBetrag = type TBetrag;'#10 +
    '  TNull<T> = record'#10 +
    '    Inhalt: T;'#10 +
    '    class operator Implicit(const A: TNull<T>): T;'#10 +
    '  end;'#10 +
    '  TLose = Variant;'#10 +
    '  TPruefer = function(A: Integer): Boolean of object;'#10 +
    '  TProbe = reference to function: Boolean;'#10 +
    '  TEinfach = function: Boolean;'#10 +
    '  TNochEinfacher = TEinfach;'#10 +
    '  IDing = interface'#10 +
    '    function GetWert: Integer;'#10 +
    '    function Zahl: Integer;'#10 +
    '    property Wert: Integer read GetWert;'#10 +
    '  end;'#10 +
    '  TBasis = class'#10 +
    '  private'#10 +
    '    FAktiv: Boolean;'#10 +
    '    FPunkt: TPunkt;'#10 +
    '    FProbe: TProbe;'#10 +
    '    function GetItem(I: Integer): string;'#10 +
    '  protected'#10 +
    '    function GetAnzahl: Integer;'#10 +
    '    function Menge: Integer;'#10 +
    '  public'#10 +
    '    Frei: Integer;'#10 +
    '    Ort: TPunkt;'#10 +
    '    Naechster: TBasis;'#10 +
    '    Punkte: TPunkte;'#10 +
    '    Zeiger: PPunkt;'#10 +
    '    Ding: IDing;'#10 +
    '    Text: string;'#10 +
    '    Merker: Boolean;'#10 +
    '    Art: TArt;'#10 +
    '    Betrag: TBetrag;'#10 +
    '    Lose: Variant;'#10 +
    '    Zeiten: array of Double;'#10 +
    '    class var Zaehler: Integer;'#10 +
    '    function Fertig: Boolean;'#10 +
    '    class function Global: Boolean;'#10 +
    '    property Aktiv: Boolean read FAktiv write FAktiv;'#10 +
    '    property Anzahl: Integer read GetAnzahl;'#10 +
    '    property Bestand: Integer read Menge;'#10 +
    '    property PunktX: Integer read FPunkt.X;'#10 +
    '    property OhneLesen: Integer write Frei;'#10 +
    '    property Probe: TProbe read FProbe;'#10 +
    '    property Fremd: TUnbekannt read FFremd;'#10 +
    '    property Items[I: Integer]: string read GetItem; default;'#10 +
    '  end;'#10 +
    '  TNeu = class(TBasis)'#10 +
    '  private'#10 +
    '    function GetAktiv: Boolean;'#10 +
    '    function GetKante(AIndex: Integer): Integer;'#10 +
    '    class function GetGesamt: Integer; static;'#10 +
    '  public'#10 +
    '    Geld: TGeld;'#10 +
    '    Eigen: TEigenerBetrag;'#10 +
    '    Leer: TNull<Integer>;'#10 +
    '    Lose2: TLose;'#10 +
    '    Noch: TNochEinfacher;'#10 +
    '    Dinge: array of IDing;'#10 +
    '    property Aktiv: Boolean read GetAktiv;'#10 +
    '    property Links: Integer index 0 read GetKante;'#10 +
    '    class property Gesamt: Integer read GetGesamt;'#10 +
    '    property OnPruefe: TPruefer read FOnPruefe;'#10 +
    '  private'#10 +
    '    FOnPruefe: TPruefer;'#10 +
    '  end;'#10 +
    '  TBasisHelfer = class helper for TBasis'#10 +
    '    function Merker: Boolean;'#10 +
    '    function Tempo: Integer;'#10 +
    '  end;'#10 +
    '  TBox<T> = class'#10 +
    '  private'#10 +
    '    FWert: T;'#10 +
    '    FListe: TArray<T>;'#10 +
    '    function GetErster: T;'#10 +
    '  public'#10 +
    '    property Wert: T read FWert;'#10 +
    '    property Erster: T read GetErster;'#10 +
    '    property Liste: TArray<T> read FListe;'#10 +
    '  end;'#10 +
    'const'#10 +
    '  cMax = 10;'#10 +
    '  cNamen: array[TArt] of string = (''a'', ''b'');'#10 +
    'var'#10 +
    '  GBereit: Boolean;'#10 +
    '  GBasis: TBasis;'#10 +
    'function Pruefe: Boolean;'#10 +
    'function Hole(A: Integer): TBasis;'#10 +
    'implementation'#10 +
    'end.'#10;

  /// <summary>TWert mit Getter und Klassenoperator und TStamm mit Getter.</summary>
  cMitte = 'unit Mitte;'#10'interface'#10'type'#10'  TWert = record'#10'  private'#10 +
    '    function GetZahl: Integer;'#10'  public'#10'    property Zahl: Integer read GetZahl;'#10 +
    '    class operator Equal(const A, B: TWert): Boolean;'#10'  end;'#10'  TStamm = class'#10'  private'#10 +
    '    function GetHoehe: Integer;'#10'  public'#10'    property Hoehe: Integer read GetHoehe;'#10'  end;'#10 +
    'implementation'#10'end.'#10;
  /// <summary>Gleichnamige Typen, die nur Speicher sind.</summary>
  cWerte = 'unit Werte;'#10'interface'#10'type'#10'  TWert = record'#10'    Zahl: Integer;'#10'  end;'#10 +
    '  TStamm = class'#10'    Hoehe: Integer;'#10'  end;'#10'implementation'#10'end.'#10;

  cHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  T = class'#10 +
    '    Frei: Integer;'#10 +
    '  end;'#10 +
    '  TKind = class(TBasis)'#10 +
    '  type'#10 +
    '    TInnen = record'#10 +
    '      Tief: Integer;'#10 +
    '    end;'#10 +
    '  private'#10 +
    '    FName: string;'#10 +
    '    FBox: TBox<Integer>;'#10 +
    '    FKiste: TBox<TBasis>;'#10 +
    '    FNeu: TNeu;'#10 +
    '    FInnen: TInnen;'#10 +
    '    FMuster: TUnbekannt;'#10 +
    '    FPruefer: TPruefer;'#10 +
    '    FEinfach: TEinfach;'#10 +
    '    property Aktiv;'#10 +
    '  public'#10 +
    '    procedure Lauf(AAndere: TKind; const AWerte: array of Integer; ADing: IDing; AZeiger: Pointer;'#10 +
    '      Menge: Integer);'#10 +
    '  end;'#10 +
    '  TKiste<T> = class'#10 +
    '    FInhalt: T;'#10 +
    '    FReihe: array of T;'#10 +
    '    procedure Lauf(AInhalt: T);'#10 +
    '  end;'#10 +
    '  TForm = class'#10 +
    '  private'#10 +
    '    FOffen: Boolean;'#10 +
    '    function Zustand: Boolean;'#10 +
    '    function Pruefen(AEigen: Boolean): Boolean;'#10 +
    '  end;'#10 +
    '  TFremd = class(TNichtDa)'#10 +
    '    procedure Lauf(AFeld: Boolean);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'var'#10 +
    '  GEigen: Boolean;'#10 +
    'function Eigene: Boolean;'#10 +
    'begin'#10 +
    '  Result := True;'#10 +
    'end;'#10 +
    'procedure TKind.Lauf(AAndere: TKind; const AWerte: array of Integer; ADing: IDing; AZeiger: Pointer;'#10 +
    '  Menge: Integer);'#10 +
    'type'#10 +
    '  TLokal = record'#10 +
    '    Innen: Integer;'#10 +
    '  end;'#10 +
    'var'#10 +
    '  I: Integer;'#10 +
    '  S: string;'#10 +
    '  L: TLokal;'#10 +
    '  LListe: array[0..2, 0..3] of Integer;'#10 +
    '  LLokale: array of TLokal;'#10 +
    '  LTeil: 1..7;'#10 +
    '  LMenge: set of Byte;'#10 +
    '  LBetraege: array of TBetrag;'#10 +
    '  V: Variant;'#10 +
    '  F: TProbe;'#10 +
    '  P: ^Integer;'#10 +
    '  C: PChar;'#10 +
    '  O: TObject;'#10 +
    '  K: TClass;'#10 +
    '  Eigene: Boolean;'#10 +
    '  Fertig: Boolean;'#10 +
    '  Ergebnis: Boolean;'#10 +
    '  function GBereit: Boolean;'#10 +
    '  begin'#10 +
    '    Result := True;'#10 +
    '  end;'#10 +
    'begin'#10 +
    '  if @@ then ;'#10 +
    'end;'#10 +
    'procedure TKiste<T>.Lauf(AInhalt: T);'#10 +
    'var'#10 +
    '  LInhalt: T;'#10 +
    '  LReihe: array of T;'#10 +
    '  LBox: TBox<T>;'#10 +
    '  LFeld: TArray<T>;'#10 +
    'begin'#10 +
    '  if ## then ;'#10 +
    'end;'#10 +
    'function TForm.Pruefen(AEigen: Boolean): Boolean;'#10 +
    '  function FOffen: Boolean;'#10 +
    '  begin'#10 +
    '    Result := True;'#10 +
    '  end;'#10 +
    'var'#10 +
    '  Abs: Integer;'#10 +
    'begin'#10 +
    '  for var LZahl := 0 to 9 do'#10 +
    '    for var LTeil in cNamen do'#10 +
    '    begin'#10 +
    '      var LText := ''a'';'#10 +
    '      var LHilf := Hole(1);'#10 +
    '      TThread.Queue('#10 +
    '        procedure(AInnen: Boolean)'#10 +
    '        var'#10 +
    '          Zustand: Boolean;'#10 +
    '        begin'#10 +
    '          if $$ then ;'#10 +
    '        end);'#10 +
    '    end;'#10 +
    'end;'#10 +
    'procedure TFremd.Lauf(AFeld: Boolean);'#10 +
    'begin'#10 +
    '  if %% then ;'#10 +
    'end;'#10 +
    'end.'#10;

/// <summary>Bedingung der if-Anweisung in Zeile ALine.</summary>
function ConditionAt(ATree: TSyntaxTree; ALine: Integer): TSyntaxNode;
begin
  Result := ATree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.IfStatement) and (ANode.StartPos.Line = ALine) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end)[0];
end;

/// <summary>cHaupt mit AExpression an der Marke AMark und True an den anderen.</summary>
function SourceWith(const AMark, AExpression: string): string;
begin
  Result := cHaupt.Replace(AMark, AExpression).Replace('@@', 'True').Replace('##', 'True').Replace('$$', 'True')
    .Replace('%%', 'True');
end;

/// <summary>Zeile (ab 0) der Marke AMark in ASource.</summary>
function LineOfMark(const ASource, AMark: string): Integer;
begin
  Result := Integer(Length(ASource.Substring(0, ASource.IndexOf(AMark)).Split([#10]))) - 1;
end;

{ TLspConditionSafetyTests }

procedure TLspConditionSafetyTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cBasis, cBasisFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(SourceWith('@@', 'True'), cHauptFile, nil));
end;

procedure TLspConditionSafetyTests.TearDown;
begin
  FIndex := nil;
end;

function TLspConditionSafetyTests.VerdictOf(const ASource: string; ALine: Integer): string;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mSafety: TLspConditionSafety;
  mVerdict: TLspConditionVerdict;
begin
  mTree := TSyntaxTreeCache.Parse(ASource);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)), 'Syntaxfehler: ' + ASource.Split([#10])[ALine]);
    mResolver := TNameResolver.Create(FIndex);
    try
      mSafety := TLspConditionSafety.Create(mResolver, mTree, cHauptFile);
      try
        mVerdict := mSafety.Check(ConditionAt(mTree, ALine));
      finally
        mSafety.Free;
      end;
    finally
      mResolver.Free;
    end;
  finally
    mTree.Free;
  end;
  Assert.AreEqual(mVerdict.Reason = '', mVerdict.Safe);
  Result := mVerdict.Reason;
  if mVerdict.Constant then
  begin
    Result := Result + '=';
  end;
end;

function TLspConditionSafetyTests.VerdictAt(const AMark, AExpression: string): string;
begin
  Result := VerdictOf(SourceWith(AMark, AExpression), LineOfMark(cHaupt, AMark));
end;

procedure TLspConditionSafetyTests.Expect(const AVerdict: string; const AExpressions: TArray<string>);
var
  mExpression: string;
begin
  for mExpression in AExpressions do
  begin
    Assert.AreEqual(AVerdict, VerdictAt('@@', mExpression), mExpression);
  end;
end;

function TLspConditionSafetyTests.VerdictIn(const AUnits: TArray<string>; const AHaupt, AExpression: string): string;
var
  mUnit, mName: string;
begin
  FIndex := TSymbolIndex.Create;
  for mUnit in AUnits do
  begin
    mName := mUnit.Substring(5, mUnit.IndexOf(';') - 5);
    FIndex.AddUnit(TIndexExtractor.ExtractText(mUnit, 'C:\P\' + mName + '.pas', nil));
  end;
  FIndex.AddUnit(TIndexExtractor.ExtractText(AHaupt.Replace('@@', 'True'), cHauptFile, nil));
  Result := VerdictOf(AHaupt.Replace('@@', AExpression), LineOfMark(AHaupt, '@@'));
end;

procedure TLspConditionSafetyTests.ExpectIn(const AUnits: TArray<string>; const AHaupt, AVerdict: string;
  const AExpressions: TArray<string>);
var
  mExpression: string;
begin
  for mExpression in AExpressions do
  begin
    Assert.AreEqual(AVerdict, VerdictIn(AUnits, AHaupt, mExpression), mExpression);
  end;
end;

procedure TLspConditionSafetyTests.VariablesFieldsAndFieldPropertiesAreSafe;
begin
  Expect('', ['Ergebnis', 'I > 0', 'Frei = 1', 'Self.Frei = 1', 'AAndere.FName = S', 'AAndere.Naechster.Frei > 1',
    'PunktX > 1', 'AAndere.PunktX > 1', 'Naechster.Aktiv', 'FInnen.Tief = 1', 'GEigen',
    'GBasis.Naechster.Aktiv', 'Basis.GBereit', 'Zaehler > 0', 'TBasis.Zaehler > 0', 'Ort.Breite = 1',
    'not Ergebnis', '-I > 0', '(I + 1) * 2 > Frei', '(I and 4) <> 0', 'S = ''x''', 'S + ''a'' > FName',
    'I in [1, Frei]', 'LTeil = 3', 'I not in LMenge', 'Art = arA', 'Ergebnis and (I > 0) or GEigen',
    'Self <> AAndere', 'O = nil']);
end;

procedure TLspConditionSafetyTests.ConstantsAreMarked;
begin
  Expect('=', ['True', '1', '-1', '''x''', 'nil', 'cMax', 'arA', 'TArt.arA', 'Basis.cMax', '(cMax)', '[1, 2]', '[arA]',
    'TBasis']);
  Expect('', ['I', 'cNamen[Art] = S', 'cMax = I']);
end;

procedure TLspConditionSafetyTests.CallsWithAndWithoutParentheses;
begin
  Expect('call', ['Pruefe', 'Pruefe()', 'Basis.Pruefe', 'Hole(1).Frei = 1', 'AAndere.Fertig', 'AAndere.Fertig()',
    'Naechster.Fertig', 'TBasis.Global', 'Global', 'GBasis.Fertig', 'Ort.Laenge > 0', 'Ergebnis and Pruefe',
    'I > Hole(1).Frei', 'not Pruefe', 'S[Hole(1).Frei] = ''x''', 'inherited Fertig',
    'O as TBasis = nil', '(O as TBasis).Frei = 1', 'Unbekannt(1)', 'Trim(S) = ''''']);
end;

procedure TLspConditionSafetyTests.GettersAlsoInherited;
begin
  Expect('getter', ['Anzahl > 0', 'Self.Anzahl > 0', 'AAndere.Anzahl > 0', 'GBasis.Anzahl > 0', 'Bestand > 0',
    'Naechster.Bestand > 0', 'AAndere.Items[0] = ''x''', 'Items[I] = S', 'Ort.Hoehe > 0',
    'Ergebnis or (Anzahl = 0)', 'Punkte[Anzahl].X = 1']);
end;

procedure TLspConditionSafetyTests.PropertyWithoutKnownRead;
begin
  // Ohne read, mit unbekanntem Feld und neu veröffentlicht (property Aktiv;) steht das Lesen nicht fest.
  Expect('unknown', ['OhneLesen = 1', 'Fremd = nil', 'Aktiv', 'AAndere.Aktiv']);
end;

procedure TLspConditionSafetyTests.UnknownNamesAndTypes;
begin
  Expect('unknown', ['GibtEsNicht', 'AAndere.GibtEsNicht', 'GibtEsNicht.Frei = 1', 'FMuster = nil', 'FMuster.Frei = 1',
    'I = GibtEsNicht', 'NichtDa.Wert', 'not GibtEsNicht', 'FMuster[1] = 2', 'Basis = nil', 'O.GibtEsNicht',
    'TKind.Create.Frei = 1']);
end;

procedure TLspConditionSafetyTests.MethodReferencesAreCalls;
begin
  // Eine Methodenreferenz oder ein Funktionszeiger ruft schon beim Lesen auf.
  Expect('call', ['F', 'F()', 'AAndere.Probe', 'Probe', 'FEinfach', 'AAndere.FEinfach', 'Ergebnis and F', 'not F',
    'F = True', 'FPruefer(1)']);
  // Assigned liest nur den Zeiger.
  Expect('', ['Assigned(F)', 'Assigned(FPruefer)', 'Assigned(AAndere.Probe)', '@FEinfach = nil']);
end;

procedure TLspConditionSafetyTests.RecordsWithOperators;
begin
  Expect('operator', ['Betrag = GBasis.Betrag', 'AAndere.Betrag <> Betrag', 'LBetraege[0] = Betrag',
    'Betrag in [Betrag]']);
  Expect('', ['Betrag.Cent = 1', 'LBetraege[I].Cent = 1']);
end;

procedure TLspConditionSafetyTests.VariantsAreNeverSafe;
begin
  Expect('operator', ['V', 'V = 1', 'Lose = 1', 'AAndere.Lose > 1', 'I + V > 1', 'Ort.Wert = 1', 'Punkte[1].Wert = 1',
    'V[1] = 2', 'S = V', 'Integer(V) = 1']);
  Expect('call', ['V.Count = 1']);
end;

procedure TLspConditionSafetyTests.InterfacesReadPointersOnly;
begin
  Expect('', ['ADing = nil', 'nil <> ADing', 'ADing = Ding', 'Assigned(ADing)']);
  Expect('getter', ['ADing.Wert = 1', 'AAndere.Ding.Wert = 1']);
  Expect('call', ['ADing.Zahl = 1', 'ADing.GetWert = 1', 'ADing is TBasis', 'ADing = AAndere', 'TBasis(ADing).Frei = 1',
    'ADing as IDing = nil']);
end;

procedure TLspConditionSafetyTests.IndexReadsArraysNotDefaultProperties;
begin
  Expect('', ['AWerte[I] > 0', 'Punkte[1].X = 1', 'AAndere.Punkte[I].Name = S', 'LListe[1, 2] > 1',
    'LListe[1][2] > 1', 'S[1] = ''x''', 'Text[I] = ''x''', 'Zeiten[0] > 1.5', 'cNamen[arA] = S', 'C[0] = ''x''']);
  Expect('getter', ['AAndere[0] = ''x''', 'Self[0] = ''x''', 'GBasis[I] = S', 'Naechster[0] = S', 'O[1] = 2']);
  Expect('unknown', ['I[1] = 2', 'LListe[1, 2, 3] = 4']);
end;

procedure TLspConditionSafetyTests.PointersAreFollowed;
begin
  Expect('', ['P^ = 1', 'Zeiger^.X = 1', 'Zeiger.X = 1', 'AAndere.Zeiger^.Name = S', 'AZeiger = nil', 'P <> nil',
    '@I = AZeiger', 'Zeiger^.Breite = 1', 'PPunkt(AZeiger)^.X = 1', 'PPunkt(AZeiger).X = 1']);
  Expect('getter', ['Zeiger^.Hoehe = 1', 'Zeiger.Hoehe = 1']);
  Expect('call', ['Zeiger^.Laenge = 1']);
  Expect('operator', ['Zeiger^.Wert = 1']);
  Expect('unknown', ['AZeiger^ = 1', 'Zeiger^.Fehlt = 1', 'I^ = 1']);
end;

procedure TLspConditionSafetyTests.IntrinsicsWithSafeArguments;
begin
  Expect('', ['Assigned(AAndere)', 'Assigned(AAndere) and AAndere.Naechster.Aktiv', 'Length(S) > 0',
    'Length(AWerte) > 1', 'High(AWerte) > I', 'Low(TArt) = Art', 'Ord(Art) = 1', 'Odd(I)', 'Abs(I) > 2',
    'SizeOf(TPunkt) > 8', 'Succ(I) < Pred(cMax)', 'Chr(I) = ''x''', 'Assigned(FMuster)', 'Sqr(I) > 2']);
  Expect('call', ['Assigned(Pruefe)', 'Assigned(AAndere.Fertig)', 'Length(Hole(1).Text) > 1',
    'Round(1.5) = 2', 'Random(3) = 1', 'Ord(Hole(1).Art) = 1']);
  Expect('getter', ['Assigned(AAndere.Items[0])', 'Length(Items[0]) > 0', 'Abs(Anzahl) > 1']);
  Expect('unknown', ['Length(FMuster) > 1', 'Assigned(GibtEsNicht)']);
end;

procedure TLspConditionSafetyTests.CastsCheckTypeAndArgument;
begin
  Expect('', ['TKind(O).Frei = 1', 'Integer(Art) = 1', 'TArt(I) = arA', 'Integer(AZeiger) = 1', 'Boolean(I)',
    'O is TBasis', 'O is not TBasis', 'O is K', 'Pointer(O) = nil']);
  Expect('getter', ['TKind(O).Anzahl = 1', 'TBasis(O)[0] = S']);
  Expect('call', ['TKind(Hole(1)).Frei = 1', 'TKind(O).Fertig', 'IDing(O) = nil', 'Integer(Pruefe) = 1',
    'Integer(ADing) = 0']);
  Expect('operator', ['TBetrag(I) = Betrag']);
  Expect('unknown', ['O is TUnbekannt', 'TKind(GibtEsNicht).Frei = 1', 'I is TBasis']);
end;

procedure TLspConditionSafetyTests.LocalNamesHideFieldsAndRoutines;
begin
  // Lokale Variable verdeckt eine Routine der Unit und eine Methode, Parameter eine geerbte Methode.
  Expect('', ['Eigene', 'Fertig', 'Menge > 0']);
  Expect('call', ['Self.Fertig', 'Self.Menge > 0', 'Haupt.Eigene']);
  // Eine lokale Funktion verdeckt die Variable der benutzten Unit.
  Expect('call', ['GBereit', 'not GBereit']);
end;

procedure TLspConditionSafetyTests.GenericTypes;
begin
  Expect('', ['FBox.Wert = 1', 'FKiste.Wert.Frei = 1', 'FBox.Liste[0] = 1']);
  Expect('getter', ['FBox.Erster = 1', 'FKiste.Erster.Frei = 1', 'FKiste.Wert.Anzahl = 1']);
  Expect('call', ['FKiste.Wert.Fertig']);
end;

procedure TLspConditionSafetyTests.TypeParameterIsUnknown;
begin
  // T ist hier der Typparameter, nicht die gleichnamige Klasse der Unit.
  Assert.AreEqual('unknown', VerdictAt('##', 'FInhalt = AInhalt'), 'Feld');
  Assert.AreEqual('unknown', VerdictAt('##', 'AInhalt = nil'), 'Parameter');
  Assert.AreEqual('unknown', VerdictAt('##', 'AInhalt.Frei = 1'), 'Mitglied des Parameters');
  Assert.AreEqual('unknown', VerdictAt('##', 'LInhalt.Frei = 1'), 'Mitglied der lokalen Variablen');
  Assert.AreEqual('unknown', VerdictAt('##', 'LReihe[0].Frei = 1'), 'Element der lokalen Variablen');
  Assert.AreEqual('unknown', VerdictAt('##', 'FReihe[0].Frei = 1'), 'Element des Felds');
  Assert.AreEqual('unknown', VerdictAt('##', 'LBox.Wert.Frei = 1'), 'über einen anderen generischen Typ');
  Assert.AreEqual('unknown', VerdictAt('##', 'LBox.Liste[0].Frei = 1'));
  Assert.AreEqual('unknown', VerdictAt('##', 'LFeld[0].Frei = 1'));
  Assert.AreEqual('', VerdictAt('##', 'LBox <> nil'));
end;

procedure TLspConditionSafetyTests.AliasesKeepTheirKind;
begin
  Expect('operator', ['FNeu.Geld = FNeu.Geld', 'FNeu.Eigen = FNeu.Eigen', 'FNeu.Leer = 1', 'FNeu.Lose2 = 1',
    'Abs(FNeu.Geld) = 1']);
  Expect('call', ['FNeu.Noch', 'FNeu.OnPruefe(1)']);
  Expect('', ['FNeu.Geld.Cent = 1', 'FNeu.Leer.Inhalt = 1', 'Assigned(FNeu.OnPruefe)', 'SizeOf(TGeld) = 4',
    'FNeu.Dinge[0] = nil', 'LBetraege = nil']);
  Expect('getter', ['FNeu.Dinge[0].Wert = 1']);
end;

procedure TLspConditionSafetyTests.DescendantRedeclaresWithGetter;
begin
  // Dieselbe Eigenschaft liest in TBasis ein Feld, in TNeu eine Methode.
  Expect('getter', ['FNeu.Aktiv', 'FNeu.Links = 1', 'TNeu.Gesamt = 1', 'FNeu.Gesamt = 1']);
  Expect('', ['TBasis(FNeu).Aktiv', 'FNeu.PunktX = 1']);
end;

procedure TLspConditionSafetyTests.HelperMembersGoFirst;
begin
  // TBasisHelfer.Merker verdeckt das Feld TBasis.Merker.
  Expect('call', ['GBasis.Merker', 'Naechster.Tempo = 1', 'Naechster.Merker', 'Merker', 'Self.Merker']);
end;

procedure TLspConditionSafetyTests.NestedScopes;
begin
  Assert.AreEqual('', VerdictAt('$$', 'AInnen'), 'Parameter der anonymen Methode');
  Assert.AreEqual('', VerdictAt('$$', 'AEigen'), 'eingefangener Parameter');
  Assert.AreEqual('', VerdictAt('$$', 'Zustand'), 'lokale Variable verdeckt die Methode');
  Assert.AreEqual('call', VerdictAt('$$', 'Self.Zustand'));
  Assert.AreEqual('call', VerdictAt('$$', 'FOffen'), 'lokale Funktion verdeckt das Feld');
  Assert.AreEqual('', VerdictAt('$$', 'Self.FOffen'));
  Assert.AreEqual('', VerdictAt('$$', 'LZahl > 3'), 'for var … to');
  Assert.AreEqual('', VerdictAt('$$', 'LText = ''a'''), 'Typ aus dem Literal');
  Assert.AreEqual('', VerdictAt('$$', 'LHilf.Aktiv'), 'Typ aus dem Aufruf, gelesen wird nur die Variable');
  Assert.AreEqual('getter', VerdictAt('$$', 'LHilf.Anzahl > 0'));
  Assert.AreEqual('unknown', VerdictAt('$$', 'LTeil = ''a'''), 'for var … in nennt keinen Typ');
  Assert.AreEqual('', VerdictAt('$$', 'Result'));
  Assert.AreEqual('', VerdictAt('$$', '&Zustand'));
  Assert.AreEqual('getter', VerdictAt('$$', 'LHilf.&Anzahl > 0'));
  Assert.AreEqual('call', VerdictAt('$$', 'Pruefen(True)'));
  Assert.AreEqual('call', VerdictAt('$$', 'Pruefen'));
  Assert.AreEqual('call', VerdictAt('$$', 'Abs(1) = 1'), 'Abs ist hier eine Variable');
end;

procedure TLspConditionSafetyTests.WithMembersAreUnknown;

  /// <summary>Urteil über AExpression im Rumpf von with AWith do.</summary>
  function InWith(const AWith, AExpression: string): string;
  begin
    // Die Bedingung der Marke wird zu „True then with … do if … “: ConditionAt nimmt das if der eigenen Zeile.
    Result := VerdictAt('  if @@', '  with ' + AWith + ' do if ' + AExpression);
  end;

begin
  // Der Debugger kennt den Bereich von with nicht: Der Name träfe womöglich etwas anderes.
  Assert.AreEqual('unknown', InWith('AAndere', 'Frei = 1'), 'Mitglied des with-Objekts');
  Assert.AreEqual('unknown', InWith('AAndere', 'Aktiv'));
  Assert.AreEqual('unknown', InWith('FMuster', 'Ergebnis'), 'unbekannter Typ kann jeden Namen verdecken');
  Assert.AreEqual('call', InWith('FMuster', 'Assigned(O)'), 'Assigned kann dort eine Methode sein');
  Assert.AreEqual('', InWith('L', 'Ergebnis'), 'bekannter Typ ohne dieses Mitglied');
  Assert.AreEqual('', InWith('L', 'Assigned(O)'));
end;

procedure TLspConditionSafetyTests.UnknownAncestorHidesNames;
begin
  // TNichtDa ist nicht im Index und könnte die Namen deklarieren.
  Assert.AreEqual('unknown', VerdictAt('%%', 'GEigen'));
  Assert.AreEqual('call', VerdictAt('%%', 'Assigned(GBasis)'), 'Assigned kann dort eine Methode sein');
  Assert.AreEqual('unknown', VerdictAt('%%', 'Visible'));
  Assert.AreEqual('', VerdictAt('%%', 'AFeld'), 'Parameter gehen Mitgliedern vor');
end;

procedure TLspConditionSafetyTests.UnknownUnitMayHideGlobals;
begin
  Expect('', ['GBasis = nil']);
  // Eine Unit ohne Quelltext hinter Basis kann eine Funktion GBasis haben.
  Assert.AreEqual('unknown', VerdictOf(SourceWith('@@', 'GBasis = nil').Replace('uses Basis;', 'uses Basis, NichtDa;'),
    LineOfMark(cHaupt, '@@')));
  Assert.AreEqual('', VerdictOf(SourceWith('@@', 'GBasis = nil').Replace('uses Basis;', 'uses NichtDa, Basis;'),
    LineOfMark(cHaupt, '@@')), 'Basis steht weiter hinten und geht vor');
end;

procedure TLspConditionSafetyTests.OtherExpressionsAreUnknown;
begin
  Expect('unknown', ['(if Ergebnis then I else Frei) = 1', 'I = {$I Teil.inc}']);
  // Mitglieder lokaler Records führt der Index nicht.
  Expect('unknown', ['L.Innen = 1', 'LLokale[0].Innen = 1']);
end;

procedure TLspConditionSafetyTests.InterfaceDeclarationsIgnoreImplementationTypes;
const
  cUses = 'unit Haupt;'#10'interface'#10'uses Mitte;'#10'type'#10'  TFeld = class'#10 +
    '    FW: TWert;'#10'    FA: array of TWert;'#10'    FT: TArray<TWert>;'#10'    FP: ^TWert;'#10 +
    '    procedure Lauf;'#10'  end;'#10'var'#10'  GA: array of TWert;'#10'implementation'#10;
  cRest = 'var'#10'  GI: array of TWert;'#10'procedure TFeld.Lauf;'#10'var'#10'  L: array of TWert;'#10'begin'#10 +
    '  if @@ then ;'#10'end;'#10'end.'#10;
var
  mUnits: TArray<string>;
  mHaupt: string;
begin
  mUnits := TArray<string>.Create(cMitte, cWerte);
  for mHaupt in TArray<string>.Create(cUses + 'uses Werte;'#10 + cRest,
    cUses + 'type'#10'  TWert = record'#10'    Zahl: Integer;'#10'  end;'#10 + cRest) do
  begin
    ExpectIn(mUnits, mHaupt, 'getter', ['FW.Zahl = 1', 'FA[0].Zahl = 1', 'FT[0].Zahl = 1', 'FP.Zahl = 1',
      'FP^.Zahl = 1', 'GA[0].Zahl = 1']);
    ExpectIn(mUnits, mHaupt, 'operator', ['FA[0] = FA[0]', 'FP^ = FW']);
    // Im implementation-Teil gilt der andere Typ.
    ExpectIn(mUnits, mHaupt, '', ['GI[0].Zahl = 1', 'L[0].Zahl = 1']);
  end;
end;

procedure TLspConditionSafetyTests.InterfaceAliasesAndAncestorsIgnoreImplementationTypes;
const
  cHauptText = 'unit Haupt;'#10'interface'#10'uses Mitte;'#10'type'#10'  TName = TWert;'#10 +
    '  TNamen = array of TWert;'#10'  TErbe = class(TStamm)'#10'    FN: TName;'#10'    FL: TNamen;'#10 +
    '    procedure Lauf(AErbe: TErbe);'#10'  end;'#10'implementation'#10'uses Werte;'#10 +
    'procedure TErbe.Lauf(AErbe: TErbe);'#10'begin'#10'  if @@ then ;'#10'end;'#10'end.'#10;
begin
  ExpectIn(TArray<string>.Create(cMitte, cWerte), cHauptText, 'getter', ['FN.Zahl = 1', 'FL[0].Zahl = 1',
    'AErbe.Hoehe = 1', 'Self.Hoehe = 1', 'Hoehe = 1']);
  ExpectIn(TArray<string>.Create(cMitte, cWerte), cHauptText, 'operator', ['FN = FN']);
end;

procedure TLspConditionSafetyTests.NestedTypeArgumentsKeepTheirMeaning;
const
  cListe = 'unit Basis;'#10'interface'#10'type'#10'  TListe<T> = class'#10'  public'#10'  type'#10 +
    '    TItem = record'#10'      Wert: Integer;'#10'    end;'#10'  private'#10'    FItems: TArray<T>;'#10 +
    '    FErster: T;'#10'  public'#10'    property List: TArray<T> read FItems;'#10 +
    '    property Erster: T read FErster;'#10'  end;'#10'  TEintrag = record'#10'    Wert: Integer;'#10'  end;'#10 +
    'implementation'#10'end.'#10;
  cGetter = ' = record'#10'    private'#10'      function GetWert: Integer;'#10'    public'#10 +
    '      property Wert: Integer read GetWert;'#10'      class operator Equal(const A, B: %s): Boolean;'#10 +
    '    end;'#10;
  cHauptText = 'unit Haupt;'#10'interface'#10'uses Basis;'#10'type'#10'%s  TFoo = class'#10'  public'#10 +
    '  type'#10'    TItem%s    TEintrag%s    TPaar<U> = record'#10'      Wert: U;'#10'    end;'#10'  private'#10 +
    '    FListe: TListe<TItem>;'#10'    FEintraege: TListe<TEintrag>;'#10'    FTief: TListe<TListe<TItem>>;'#10 +
    '    FPaar: TPaar<TEintrag>;'#10'    procedure Lauf;'#10'  end;'#10'implementation'#10'procedure TFoo.Lauf;'#10 +
    'type'#10'  TLokal = record'#10'    Wert: Integer;'#10'  end;'#10'var'#10'  L: TListe<TItem>;'#10 +
    '  LLokal: TListe<TLokal>;'#10'begin'#10'  if @@ then ;'#10'end;'#10'end.'#10;
  cEigene = '  TEintrag = record'#10'    Wert: Integer;'#10'  end;'#10'  TItem = TEintrag;'#10 +
    '  TLokal = TEintrag;'#10'  TPaar<U> = record'#10'    Wert: Integer;'#10'  end;'#10;
var
  mOwn, mHaupt: string;
begin
  // Ohne und mit gleichnamigen Typen auf der Ebene der eigenen Unit.
  for mOwn in TArray<string>.Create('', cEigene) do
  begin
    mHaupt := Format(cHauptText, [mOwn, Format(cGetter, ['TItem']), Format(cGetter, ['TEintrag'])]);
    ExpectIn(TArray<string>.Create(cListe), mHaupt, 'getter', ['FListe.List[0].Wert = 1', 'FListe.Erster.Wert = 1',
      'FEintraege.List[0].Wert = 1', 'FEintraege.Erster.Wert = 1', 'L.Erster.Wert = 1', 'L.List[0].Wert = 1',
      'FTief.Erster.Erster.Wert = 1', 'FPaar.Wert.Wert = 1']);
    ExpectIn(TArray<string>.Create(cListe), mHaupt, 'operator', ['FListe.Erster = FListe.Erster',
      'FEintraege.List[0] = FEintraege.Erster']);
    // Mitglieder lokaler Records führt der Index nicht.
    ExpectIn(TArray<string>.Create(cListe), mHaupt, 'unknown', ['LLokal.Erster.Wert = 1', 'LLokal.List[0].Wert = 1']);
  end;
end;

procedure TLspConditionSafetyTests.UnknownTypeArgumentsStayUnknown;
const
  cListe = 'unit Basis;'#10'interface'#10'type'#10'  TFremd = record'#10'    Wert: Integer;'#10'  end;'#10 +
    '  TListe<T> = class'#10'    Erster: T;'#10'    Alle: array of T;'#10'  end;'#10'implementation'#10'end.'#10;
  cHauptText = 'unit Haupt;'#10'interface'#10'uses NichtDa;'#10'type'#10'  TFoo = class'#10 +
    '    FListe: Basis.TListe<TFremd>;'#10'    FZahlen: Basis.TListe<Integer>;'#10 +
    '    FFelder: Basis.TListe<TArray<Integer>>;'#10'    procedure Lauf;'#10'  end;'#10'implementation'#10 +
    'procedure TFoo.Lauf;'#10'begin'#10'  if @@ then ;'#10'end;'#10'end.'#10;
begin
  ExpectIn(TArray<string>.Create(cListe), cHauptText, 'unknown', ['FListe.Erster.Wert = 1', 'FListe.Alle[0].Wert = 1']);
  ExpectIn(TArray<string>.Create(cListe), cHauptText, '', ['FListe = nil', 'FZahlen.Erster = 1', 'FZahlen.Alle[0] = 1',
    'FFelder.Erster[0] = 1']);
end;

procedure TLspConditionSafetyTests.LoopVariablesInsideInitializers;
const
  cHauptText = 'unit Haupt;'#10'interface'#10'type'#10'  TWert = record'#10'    Zahl: Integer;'#10 +
    '    class operator Equal(const A, B: TWert): Boolean;'#10'  end;'#10'  TKunde = class'#10'  end;'#10 +
    '  TPred = reference to function: Boolean;'#10'  TFoo = class'#10'    FWerte: array of TWert;'#10 +
    '    FPreds: array of TPred;'#10'    procedure Lauf;'#10'  end;'#10'function Pruefe(const A: TPred): Boolean;'#10 +
    'implementation'#10'procedure TFoo.Lauf;'#10'begin'#10'  %s Pruefe('#10'    function: Boolean'#10'    begin'#10 +
    '      for var I := 0 to 3 do'#10'      for var W in FWerte do'#10'      for var T: TWert in FWerte do'#10 +
    '      for var mOk in FPreds do'#10'      for var P in FPreds do'#10'        if @@ then Exit(True);'#10 +
    '    end);'#10'end;'#10'end.'#10;
var
  mStart, mHaupt: string;
begin
  for mStart in TArray<string>.Create('var mOk: Boolean :=', 'var K: TKunde :=', 'const cOk: Boolean =', 'Pruefe :=') do
  begin
    mHaupt := Format(cHauptText, [mStart]);
    ExpectIn(nil, mHaupt, 'unknown', ['P', 'W = 5', 'mOk', 'P = nil']);
    ExpectIn(nil, mHaupt, 'operator', ['T = T']);
    ExpectIn(nil, mHaupt, '', ['I = 1', 'T.Zahl = 1']);
  end;
end;

procedure TLspConditionSafetyTests.InheritedNestedTypesGoFirst;
const
  cStamm = 'unit Basis;'#10'interface'#10'type'#10'  TItem = record'#10'    Wert: Integer;'#10'  end;'#10 +
    '  TGeheim = record'#10'    Wert: Integer;'#10'  end;'#10'  TBasis = class'#10'  private'#10'  type'#10 +
    '    TGeheim = class'#10'    end;'#10'  public'#10'  type'#10'    TItem = record'#10'    private'#10 +
    '      function GetWert: Integer;'#10'    public'#10'      property Wert: Integer read GetWert;'#10 +
    '      class operator Equal(const A, B: TItem): Boolean;'#10'    end;'#10'  end;'#10 +
    '  TZwischen = class(TBasis)'#10'  end;'#10'implementation'#10'end.'#10;
  cHauptText = 'unit Haupt;'#10'interface'#10'uses Basis;'#10'type'#10'  TFoo = class(TZwischen)'#10 +
    '    FItem: TItem;'#10'    FItems: array of TItem;'#10'    FItems2: TArray<TItem>;'#10'    FP2: ^TItem;'#10 +
    '    FGeheim: TGeheim;'#10'    procedure Lauf(A: TItem; const B: array of TItem);'#10'  end;'#10 +
    '  TAussen = class(TBasis)'#10'  type'#10'    TInnen = class'#10'      FTief: TItem;'#10'    end;'#10 +
    '  public'#10'    FInnen: TInnen;'#10'  end;'#10'  TFrei = class'#10'    FItem: TItem;'#10'  end;'#10 +
    'implementation'#10'procedure TFoo.Lauf(A: TItem; const B: array of TItem);'#10'var'#10'  L: TItem;'#10 +
    '  LL: array of TItem;'#10'  LAussen: TAussen;'#10'  LFrei: TFrei;'#10'begin'#10'  if @@ then ;'#10'end;'#10 +
    'end.'#10;
begin
  ExpectIn(TArray<string>.Create(cStamm), cHauptText, 'getter', ['FItem.Wert = 1', 'FItems[0].Wert = 1',
    'FItems2[0].Wert = 1', 'FP2.Wert = 1', 'A.Wert = 1', 'B[0].Wert = 1', 'L.Wert = 1', 'LL[0].Wert = 1',
    'LAussen.FInnen.FTief.Wert = 1']);
  ExpectIn(TArray<string>.Create(cStamm), cHauptText, 'operator', ['FItem = FItem', 'L = A']);
  // Private Typen einer anderen Unit zählen nicht, ebenso wenig die Vorfahren anderer Klassen.
  ExpectIn(TArray<string>.Create(cStamm), cHauptText, '', ['FGeheim.Wert = 1', 'LFrei.FItem.Wert = 1']);
end;

procedure TLspConditionSafetyTests.BuiltinNamesMayBeHiddenMembers;
const
  cHauptText = 'unit Haupt;'#10'interface'#10'type'#10'  TArt = (Offen, Zu);'#10'  TFremd = class(TNichtDa)'#10 +
    '  type'#10'    TLage = (Oben, Unten);'#10'  public'#10'    FArt: TArt;'#10'    FLage: TLage;'#10 +
    '    procedure Lauf(AFeld: Byte);'#10'  end;'#10'  TEigen = class'#10'    FArt: TArt;'#10 +
    '    FFremd: TNichtDa;'#10'    procedure Lauf(AFeld: Byte);'#10'  end;'#10'implementation'#10 +
    '%s(AFeld: Byte);'#10'begin'#10'  %s if @@ then ;'#10'end;'#10'end.'#10;
var
  mFremd, mWith: string;
begin
  mFremd := Format(cHauptText, ['procedure TFremd.Lauf', '']);
  mWith := Format(cHauptText, ['procedure TEigen.Lauf', 'with FFremd do']);
  ExpectIn(nil, mFremd, 'unknown', ['Currency', 'Currency = 5', 'Word = AFeld', 'Offen', 'FArt = Offen']);
  ExpectIn(nil, mWith, 'unknown', ['Currency = 5', 'Offen']);
  // Ziel einer Umwandlung ist immer der Typ; Werte einer Aufzählung der eigenen Klasse gehen Vorfahren vor.
  ExpectIn(nil, mFremd, '', ['Byte(AFeld) = 1', 'FLage = Oben', 'FArt = TArt.Offen']);
  ExpectIn(nil, Format(cHauptText, ['procedure TEigen.Lauf', '']), '', ['FArt = Offen', 'Word(AFeld) = 1']);
end;

procedure TLspConditionSafetyTests.HelpersBehindForeignPointers;
const
  cPunkt = 'unit Basis;'#10'interface'#10'type'#10'  TPunkt = record'#10'    Breite: Integer;'#10'    X: Integer;'#10 +
    '  end;'#10'  PPunkt = ^TPunkt;'#10'implementation'#10'end.'#10;
  cHauptText = 'unit Haupt;'#10'interface'#10'uses Basis;'#10'type'#10'  TPunktHelfer = record helper for TPunkt'#10 +
    '    function Breite: Integer;'#10'    function Hoehe: Integer;'#10'  end;'#10'  TFoo = class'#10 +
    '    FP: PPunkt;'#10'    FQ: ^TPunkt;'#10'    procedure Lauf;'#10'  end;'#10'implementation'#10 +
    'procedure TFoo.Lauf;'#10'begin'#10'  if @@ then ;'#10'end;'#10'end.'#10;
begin
  ExpectIn(TArray<string>.Create(cPunkt), cHauptText, 'call', ['FP.Breite = 1', 'FP^.Breite = 1', 'FQ.Breite = 1',
    'FP.Hoehe = 1', 'FP^.Hoehe = 1']);
  ExpectIn(TArray<string>.Create(cPunkt), cHauptText, '', ['FP.X = 1', 'FQ.X = 1']);
end;

procedure TLspConditionSafetyTests.InstancesOfGenericTypesStayApart;
const
  cHauptText = 'unit Haupt;'#10'interface'#10'type'#10'  TPred = reference to function: Boolean;'#10 +
    '  TBaum<T> = class'#10'  type'#10'    TKnoten = class'#10'      Wert: T;'#10'    end;'#10 +
    '    TBlatt = class(TKnoten)'#10'    end;'#10'  public'#10'    FBlatt: TBlatt;'#10'  end;'#10'  TFoo = class'#10 +
    '    FZahlen: TBaum<Integer>;'#10'    FPreds: TBaum<TPred>;'#10'    procedure Lauf;'#10'  end;'#10 +
    'implementation'#10'procedure TFoo.Lauf;'#10'begin'#10'  if @@ then ;'#10'end;'#10'end.'#10;
begin
  ExpectIn(nil, cHauptText, 'call', ['(FZahlen.FBlatt.Wert = 1) and FPreds.FBlatt.Wert', 'FPreds.FBlatt.Wert']);
  ExpectIn(nil, cHauptText, '', ['FZahlen.FBlatt.Wert = 1']);
end;

procedure TLspConditionSafetyTests.TypeArgumentsOfAncestorsStayUnknown;
const
  cListe = 'unit Basis;'#10'interface'#10'type'#10'  TEintrag = record'#10'    Wert: Integer;'#10'  end;'#10 +
    '  TWeg = class'#10'  type'#10'    TEintrag = record'#10'      Wert: Integer;'#10'    end;'#10'  end;'#10 +
    '  TListe<T> = class'#10'    Erster: T;'#10'    Alle: TArray<T>;'#10'  end;'#10 +
    '  TObjListe<T> = class(TListe<T>)'#10'  end;'#10'  TAlias<T> = TListe<T>;'#10'implementation'#10'end.'#10;
  cHauptText = 'unit Haupt;'#10'interface'#10'uses NichtDa;'#10'type'#10'  TKarte<U> = class'#10'  type'#10 +
    '    TEintrag = record'#10'    private'#10'      function GetWert: Integer;'#10'    public'#10 +
    '      property Wert: Integer read GetWert;'#10'    end;'#10'  public'#10 +
    '    FListe: Basis.TObjListe<TEintrag>;'#10'    FAlias: Basis.TAlias<TEintrag>;'#10 +
    '    FFremd: Basis.TObjListe<TWeg.TEintrag>;'#10'    FZahlen: Basis.TObjListe<Integer>;'#10 +
    '    FAliasZahlen: Basis.TAlias<Integer>;'#10'    procedure Lauf;'#10'  end;'#10'implementation'#10 +
    'procedure TKarte<U>.Lauf;'#10'type'#10'  TEintrag = record'#10'    Zahl: Integer;'#10'  end;'#10'var'#10 +
    '  L: Basis.TObjListe<TEintrag>;'#10'begin'#10'  if @@ then ;'#10'end;'#10'end.'#10;
begin
  ExpectIn(TArray<string>.Create(cListe), cHauptText, 'unknown', ['FListe.Erster.Wert = 1',
    'FListe.Alle[0].Wert = 1', 'FAlias.Erster.Wert = 1', 'FFremd.Erster.Wert = 1', 'L.Erster.Wert = 1']);
  ExpectIn(TArray<string>.Create(cListe), cHauptText, '', ['FZahlen.Erster = 1', 'FZahlen.Alle[0] = 1',
    'FAliasZahlen.Erster = 1', 'FListe = nil']);
end;

procedure TLspConditionSafetyTests.TypesBehindTheirContainer;
const
  cHauptText = 'unit Haupt;'#10'interface'#10'type'#10'  TFoo = class'#10'  public type'#10'    TArt = (Auf, Zu);'#10 +
    '    TItem = record'#10'      Zahl: Integer;'#10'    private'#10'      function GetWert: Integer;'#10 +
    '    public'#10'      property Wert: Integer read GetWert;'#10'    end;'#10'  end;'#10'implementation'#10 +
    'procedure Lauf(const A: TFoo.TItem; const B: array of TFoo.TItem; C: TFoo.TArt);'#10'var'#10 +
    '  L: TFoo.TItem;'#10'begin'#10'  if @@ then ;'#10'end;'#10'end.'#10;
begin
  ExpectIn(nil, cHauptText, '', ['A.Zahl = 1', 'B[0].Zahl = 1', 'L.Zahl = 1', 'C = TFoo.TArt.Auf']);
  ExpectIn(nil, cHauptText, 'getter', ['A.Wert = 1', 'B[0].Wert = 1', 'L.Wert = 1']);
end;

procedure TLspConditionSafetyTests.CommentsInsideMemberAccess;
const
  cHauptText = 'unit Haupt;'#10'interface'#10'type'#10'  TKunde = class'#10'    Name: string;'#10 +
    '    function Aktiv: Boolean;'#10'  end;'#10'  THalter = class'#10'    FKunde: TKunde;'#10'  end;'#10 +
    '  TFoo = class'#10'    Aktiv: Boolean;'#10'    Zahl: Boolean;'#10'    FEigen: TFoo;'#10'    FKunde: TKunde;'#10 +
    '    FHalter: THalter;'#10'    procedure Lauf;'#10'  end;'#10'implementation'#10'procedure TFoo.Lauf;'#10 +
    'begin'#10'  if @@ then ;'#10'end;'#10'end.'#10;
begin
  ExpectIn(nil, cHauptText, 'call', ['FKunde.{x}Aktiv', 'FKunde. // der Kunde'#10'  Aktiv', 'FHalter.{x}FKunde.Aktiv',
    'FHalter.FKunde.{$R-}Aktiv', 'FKunde{x}.Aktiv']);
  ExpectIn(nil, cHauptText, '', ['FKunde.{x}Name = ''a''', 'FHalter.{x}FKunde.(*y*)Name = ''a''', 'FEigen.{x}Aktiv']);
end;

end.
