unit Lsp.Completion.Proposals.Tests;

// Tests der Vervollständigung für Vorschläge, die Code erzeugen.

interface

uses
  DUnitX.TestFramework,
  Lsp.Completion.TestSupport,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Lsp.Completion;

type
  /// <summary>Vorschläge, die Code erzeugen: Überschreiben, Ereignisse, case-Zweige, Felder, Deklarationen,
  /// Formularkomponenten.</summary>
  [TestFixture]
  TLspCompletionProposalTests = class(TLspCompletionTestCase)
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffersOverridesWithDeclarationAndBody;
    [Test]
    procedure OffersMatchingHandlersAndNewMethodForEvents;
    [Test]
    procedure OffersEnumValuesAndSetValues;
    [Test]
    procedure OffersMissingCaseBranches;
    /// <summary>Alle Felder zuweisen (#491).</summary>
    [Test]
    procedure AssignsAllFields;
    [Test]
    procedure AssignsManyFieldsThroughList;
    [Test]
    procedure OffersMissingInterfaceMethods;
    [Test]
    procedure OffersTryFinallyAfterConstructor;
    [Test]
    procedure OffersGenericInterfaceMethods;
    [Test]
    procedure GroupsByExpectedType;
    /// <summary>Neu deklarierte Property ohne Typ (published property Enabled;) passt mit dem geerbten Typ zum
    /// erwarteten Typ und steht vor ihrem Getter.</summary>
    [Test]
    procedure RedeclaredPropertyFitsWithInheritedType;
    /// <summary>#3233: Nachfahr des erwarteten Klassentyps passt und wird als TTyp.Create übernommen.</summary>
    [Test]
    procedure ClassTypeFitsExpectedAncestor;
    /// <summary>#3233: Konkrete passende Klassen vor abstrakten.</summary>
    [Test]
    procedure ConcreteBeforeAbstract;
    /// <summary>#3233: Mehr passende Typen als Abstrakt-Prüfungen: Liste vollständig, geprüfter abstrakter Typ
    /// hinter den konkreten.</summary>
    [Test]
    procedure ManyFittingTypesStayComplete;
    /// <summary>#3233: Typ aus nicht eingebundener Unit passt, mit .Create und uses-Eintrag.</summary>
    [Test]
    procedure ImportedTypeFits;
    /// <summary>#3435: Kurzform "class abstract(TVorfahr);" ist abstrakt und passt als Nachfahr.</summary>
    [Test]
    procedure AbstractShortFormFits;
    /// <summary>#3435: Unit des erwarteten Typs fehlt in uses: Typ über den Index, Nachfahren mit uses-Eintrag.
    /// </summary>
    [Test]
    procedure ExpectedTypeFromUnusedUnit;
    /// <summary>#3435: Bei "Result :=" passt die eigene Funktion nicht (Rekursion ohne Argumente).</summary>
    [Test]
    procedure OwnFunctionDoesNotFitResult;
    /// <summary>#3435: Metaklasse aus derselben Unit: passende Typen nur mit Namen.</summary>
    [Test]
    procedure MetaclassFromSameUnit;
    /// <summary>#3233: Interface, das erst ein Vorfahr implementiert.</summary>
    [Test]
    procedure InterfaceImplementedByAncestor;
    /// <summary>#3233: Erwartete Metaklasse: passender Typ nur mit Namen.</summary>
    [Test]
    procedure MetaclassExpectsTypeName;
    /// <summary>#3233: Bei erwartetem TObject passt kein Typ-Eintrag.</summary>
    [Test]
    procedure ObjectExpectedMarksNoTypes;
    /// <summary>#3233: In Typpositionen und vor "." bzw. "(" kein .Create.</summary>
    [Test]
    procedure ClassTypeInTypePositionWithoutCreate;
    /// <summary>#3233: Generischer erwarteter Typ (TList&lt;string&gt;): kein Typ-Eintrag passt, kein .Create.
    /// </summary>
    [Test]
    procedure GenericExpectedTypeMarksNoTypes;
    /// <summary>#3233: Klasse implementiert ein vom erwarteten abgeleitetes Interface.</summary>
    [Test]
    procedure DerivedInterfaceFits;
    /// <summary>#3233: Mehr Typen als Passungsprüfungen: keine Ausnahme, Liste vollständig.</summary>
    [Test]
    procedure ManyTypesStayComplete;
    /// <summary>Leerer Präfix: Nachfahr aus nicht eingebundener Unit passt, mit uses-Eintrag (Handtest 2.3.1).
    /// </summary>
    [Test]
    procedure EmptyPrefixOffersImportedDescendant;
    /// <summary>Leerer Präfix mit mehr Typen als Passungsprüfungen und Höchstzahl: der zuletzt deklarierte
    /// Nachfahr passt und bleibt in der Liste (Handtest 2.3.1).</summary>
    [Test]
    procedure EmptyPrefixManyTypesKeepsDescendant;
    /// <summary>Lokales Ziel schon mit Create belegt: passender Typ mit .Create hinter der Variablen (FitsLate);
    /// nach Free, FreeAndNil oder := nil und ohne frühere Zuweisung wieder vorn.</summary>
    [Test]
    procedure AssignedTargetPutsCreateLast;
    /// <summary>Das Ziel der Zuweisung selbst passt nicht (gleiche Deklaration): lokal, verdecktes Globales bleibt
    /// passend, Feld auch über Self.</summary>
    [Test]
    procedure AssignTargetDoesNotFit;
    /// <summary>#3233: Bei ausgeschalteten Typargument-Filtern gilt "TList&lt;TS" trotzdem nicht als Wertposition.
    /// </summary>
    [Test]
    procedure TypeArgumentWithoutConstraintsHasNoCreate;
    /// <summary>#3233: Objekt im Gültigkeitsbereich mit passendem Mitglied: Eintrag "Memo1.Lines" (Enthält T).
    /// </summary>
    [Test]
    procedure ContainsMemberOfExpectedType;
    /// <summary>#3233: Private Mitglieder und Mitglieder von Mitgliedern (zweite Stufe) erscheinen nicht.</summary>
    [Test]
    procedure ContainsSkipsPrivateAndDeep;
    /// <summary>#3233: Parameterlose Funktionen ja, mit Pflichtparameter nein; protected fremder Units nein.
    /// </summary>
    [Test]
    procedure ContainsFunctionsAndVisibility;
    /// <summary>#3233: Feld einer Formularklasse in deren Methode: "Memo1.Lines" ohne Self.</summary>
    [Test]
    procedure ContainsFromFormField;
    /// <summary>#3233: Passen nur Enthält-Einträge, bleibt der erwartete Typ (Gruppierung).</summary>
    [Test]
    procedure OnlyContainsKeepsGrouping;
    /// <summary>#3233: Ohne erwarteten Typ keine Enthält-Einträge.</summary>
    [Test]
    procedure NoContainsWithoutExpected;
    /// <summary>#3233: JSON schreibt data.containsVia und data.abstractType.</summary>
    [Test]
    procedure ContainsAndAbstractInJson;
    /// <summary>Collect mit vom Aufrufer gepinntem Baum liefert dasselbe.</summary>
    [Test]
    procedure CollectWithOuterPinSameItems;
    /// <summary>Jede Vorfahren-Unit wird einmal gelesen, nicht je Kandidat.</summary>
    [Test]
    procedure OverrideItemsReadsEachFileOnce;
    /// <summary>Eingebaute Typen werden nicht im Index gesucht (kein gleichnamiger Fremdtyp).</summary>
    [Test]
    procedure BuiltinTypeNotShadowedByIndexEnum;
    /// <summary>#456: Helper aus nicht eingebundenen Units nach den eigenen Mitgliedern, mit Kennzeichen und
    /// uses-Eintrag; eingebunden ohne uses-Eintrag.</summary>
    [Test]
    procedure HelpersFromOtherUnitsBringTheirUses;
  end;

implementation

uses
  Atlas.Common.Semantics.ExpectedTypes,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Completion.Lists,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.InterfaceStubs,
  Atlas.Common.Semantics.AssignFields,
  Atlas.Common.Completion.Request,
  Lsp.Completion.Postfix,
  Lsp.CompletionJson,
  Lsp.CompletionCollector,
  Lsp.Completion.Details,
  Atlas.Common.Completion.Contract;

const
  cEventsUnitBasis =
    'unit Basis;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TNotifyEvent = procedure(Sender: TObject) of object;'#13#10 +
    '  TButton = class'#13#10 +
    '  published'#13#10 +
    '    property OnClick: TNotifyEvent read FOnClick write FOnClick;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  cEventsText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'uses Basis;'#13#10 +
    'type'#13#10 +
    '  TForm1 = class'#13#10 +
    '    btnSave: TButton;'#13#10 +
    '    procedure FormCreate(Sender: TObject);'#13#10 +
    '    procedure Fertig(Sender: TObject; var Done: Boolean);'#13#10 +
    '    procedure btnSaveClick(Sender: TObject);'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TForm1.FormCreate(Sender: TObject);'#13#10 +
    'begin'#13#10 +
    '  btnSave.OnClick := '#13#10 +
    'end;'#13#10 +
    'procedure TForm1.Fertig(Sender: TObject; var Done: Boolean);'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    'procedure TForm1.btnSaveClick(Sender: TObject);'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    'end.';

const
  cGenericUnitListen =
    'unit Listen;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  IVergleich<T> = interface'#13#10 +
    '    function Compare(const Left, Right: T): Integer;'#13#10 +
    '  end;'#13#10 +
    '  IListe<T> = interface(IVergleich<T>)'#13#10 +
    '    procedure Add(const AItem: T);'#13#10 +
    '    function Items: TArray<T>;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  // Zeile 8: leere Zeile in der Klasse, Zeile 9: ihr end. Compare ist schon da (mit eingesetztem Typ).
  cGenericText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'uses Listen;'#13#10 +
    'type'#13#10 +
    '  TKunde = class'#13#10 +
    '  end;'#13#10 +
    '  TKundenListe = class(TInterfacedObject, IListe<TKunde>)'#13#10 +
    '    function Compare(const Left, Right: TKunde): Integer;'#13#10 +
    '    '#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';

const
  cMissingUnitBasis =
    'unit Basis;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  IFlush = interface'#13#10 +
    '    procedure Flush;'#13#10 +
    '  end;'#13#10 +
    '  IExporter = interface(IFlush)'#13#10 +
    '    procedure Export(const AFileName: string);'#13#10 +
    '    function GetName: string;'#13#10 +
    '    procedure SetName(const AValue: string);'#13#10 +
    '    property Name: string read GetName write SetName;'#13#10 +
    '  end;'#13#10 +
    '  TBasis = class(TInterfacedObject)'#13#10 +
    '  public'#13#10 +
    '    procedure SetName(const AValue: string);'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  // Zeile 7: leere Zeile in der Klasse, Zeile 8: ihr end.
  cMissingText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'uses Basis;'#13#10 +
    'type'#13#10 +
    '  TJsonExporter = class(TBasis, IExporter)'#13#10 +
    '  private'#13#10 +
    '    FText: string;'#13#10 +
    '    '#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  cMissingTyped =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'uses Basis;'#13#10 +
    'type'#13#10 +
    '  TJsonExporter = class(TBasis, IExporter)'#13#10 +
    '  private'#13#10 +
    '    FText: string;'#13#10 +
    '    Ex'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';

/// <summary>Alle angehakt: ein neuer public-Abschnitt vor dem end, je Interface mit Kommentar; Rümpfe in die
/// implementation.</summary>
procedure AssertMergedInterfaceStubs(const AItems: TArray<TCompletionItem>);
var
  mEdits, mMerged: TArray<TTextEdit>;
  mItem: TCompletionItem;
begin
  // Alle angehakt: ein neuer public-Abschnitt vor dem end, je Interface mit Kommentar; Rümpfe in die implementation.
  mEdits := nil;
  for mItem in AItems do
  begin
    mEdits := mEdits + mItem.AdditionalEdits;
  end;
  mMerged := TInterfaceStubs.Merge(mEdits);
  Assert.AreEqual(2, Integer(Length(mMerged)));
  Assert.AreEqual(8, mMerged[0].Range.StartPos.Line);
  Assert.AreEqual(
    '  public'#13#10 +
    '    { IExporter }'#13#10 +
    '    procedure Export(const AFileName: string);'#13#10 +
    '    function GetName: string;'#13#10 +
    '    { IFlush }'#13#10 +
    '    procedure Flush;'#13#10, mMerged[0].NewText);
  Assert.IsTrue(mMerged[1].NewText.Contains(
    'function TJsonExporter.GetName: string;'#13#10'begin'#13#10'  Result := Default(string);'#13#10'end;'),
    mMerged[1].NewText);
  Assert.IsTrue(mMerged[1].NewText.Contains('procedure TJsonExporter.Flush;'#13#10'begin'#13#10#13#10'end;'),
    mMerged[1].NewText);
  Assert.IsFalse(mMerged[1].NewText.Contains('inherited'), mMerged[1].NewText);
end;
/// <summary>Angefangenes Wort: je Interface ein Hinweis, der seine Methoden anlegt und das Wort entfernt.</summary>
procedure AssertTypedInterfaceHints(AResolver: TNameResolver; ATree: TSyntaxTree);
var
  mItems: TArray<TCompletionItem>;
  mBatch: Boolean;
begin
  Assert.IsTrue(InterfaceAt(LookupOf(AResolver, nil, ATree, cMissingTyped,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cMissingUnitBasis;
      Result := True;
    end),
    TTextPosition.Create(7, 6), TCompletionInterfaceSection.Public, mItems, mBatch));
  Assert.IsFalse(mBatch);
  Assert.AreEqual(2, Integer(Length(mItems)));
  Assert.AreEqual('2 Methoden von IExporter fehlen', mItems[0].Name);
  Assert.AreEqual('1 Methode von IFlush fehlt', mItems[1].Name);
  Assert.IsTrue(mItems[0].Hint and mItems[0].HasTextEdit);
  Assert.AreEqual('', mItems[0].TextEdit.NewText);
  Assert.AreEqual(4, mItems[0].TextEdit.Range.StartPos.Character);
  Assert.IsTrue(mItems[0].AdditionalEdits[0].NewText.Contains('function GetName: string;'));
  Assert.IsFalse(mItems[0].AdditionalEdits[0].NewText.Contains('Flush'));
end;
const
  cCaseText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TShapeKind = (skCircle, skLine, skRect, skTriangle);'#13#10 +
    '  TShape = class'#13#10 +
    '    Kind: TShapeKind;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure Ergaenzen(Shape: TShape);'#13#10 +
    'begin'#13#10 +
    '  case Shape.Kind of'#13#10 +
    '    skCircle: Zeichne;'#13#10 +
    '    sk'#13#10 +
    '  end;'#13#10 +
    'end;'#13#10 +
    'procedure Vollstaendig(Shape: TShape);'#13#10 +
    'begin'#13#10 +
    '  case Shape.Kind of'#13#10 +
    '    skCircle..skRect, skTriangle: ;'#13#10 +
    '    '#13#10 +
    '  end;'#13#10 +
    'end;'#13#10 +
    // Zuletzt: Ohne end der case-Anweisung liest der Parser den Rest als ihren Teil.
    'procedure Neu(S: TShape);'#13#10 +
    'begin'#13#10 +
    '  case S.Kind of'#13#10 +
    '    '#13#10 +
    'end;'#13#10 +
    'end.';

const
  cAssignText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TKind = (kA, kB);'#13#10 +
    '  TKinds = set of TKind;'#13#10 +
    '  TOpts = record'#13#10 +
    '    Header: string;'#13#10 +
    '    Count: Integer;'#13#10 +
    '    Kind: TKind;'#13#10 +
    '  end;'#13#10 +
    '  TBase = class'#13#10 +
    '  private'#13#10 +
    '    FName: string;'#13#10 +
    '    function GetSize: Integer;'#13#10 +
    '  protected'#13#10 +
    '    property Hidden: string read FName write FName;'#13#10 +
    '  public'#13#10 +
    '    Tag: Integer;'#13#10 +
    '    property Name: string read FName write FName;'#13#10 +
    '    property Size: Integer read GetSize;'#13#10 +
    '  end;'#13#10 +
    '  TChild = class(TBase)'#13#10 +
    '  public'#13#10 +
    '    Owner: TBase;'#13#10 +
    '    Flags: TKinds;'#13#10 +
    '    property Hidden;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'function TBase.GetSize: Integer;'#13#10 +
    'begin'#13#10 +
    '  Result := 0;'#13#10 +
    'end;'#13#10 +
    'procedure P(Opts: TOpts; C: TChild);'#13#10 +
    'var'#13#10 +
    '  X: TOpts;'#13#10 +
    'begin'#13#10 +
    '  Opts.'#13#10 +
    '  Opts.Header := ''x'';'#13#10 +
    '  if True then'#13#10 +
    '    C.'#13#10 +
    '  X := Opts.'#13#10 +
    '  TOpts.'#13#10 +
    'end;'#13#10 +
    'end.';

const
  cEnumTypenFile = 'C:\P\Typen.pas';
  cEnumUnitTypen =
    'unit Typen;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TAlign = (alNone, alTop,'#13#10 +
    '    alClient);'#13#10 +
    '{$SCOPEDENUMS ON}'#13#10 +
    '  TShapeKind = (skCircle, skRect, skLine, skTriangle);'#13#10 +
    '{$SCOPEDENUMS OFF}'#13#10 +
    '  TAnchorKind = (akLeft, akTop, akRight, akBottom);'#13#10 +
    '  TAnchors = set of TAnchorKind;'#13#10 +
    '  TControl = class'#13#10 +
    '    Align: TAlign;'#13#10 +
    '    Anchors: TAnchors;'#13#10 +
    '    Kind: TShapeKind;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  cEnumText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'uses Typen;'#13#10 +
    'implementation'#13#10 +
    'procedure Setze(C: TControl; List: TArray<Integer>);'#13#10 +
    'begin'#13#10 +
    '  C.Align := ;'#13#10 +
    '  if C.Kind = sk then;'#13#10 +
    '  case C.Kind of'#13#10 +
    '    TShapeKind.skCircle: ;'#13#10 +
    '    '#13#10 +
    '  end;'#13#10 +
    '  C.Anchors := [akLeft, ];'#13#10 +
    '  if C.Kind in [] then;'#13#10 +
    '  List[0] := List[];'#13#10 +
    'end;'#13#10 +
    'end.';

/// <summary>Liest nur die Unit Typen.</summary>
function TypenReader: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cEnumUnitTypen;
      Result := SameText(AFileName, cEnumTypenFile);
    end;
end;
/// <summary>Scoped Enum: Typpräfix beim Einfügen; case-Zweig mit den fehlenden Werten.</summary>
procedure AssertScopedEnumAndCase(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
  const AReader: TDocumentReadText);
var
  mItems: TArray<TCompletionItem>;
  mSetMode: Boolean;
begin
  // Vergleich mit Scoped Enum: Typpräfix beim Einfügen, gefiltert nach dem Getippten.
  Assert.IsTrue(EnumAt(LookupOf(AResolver, AIndex, ATree, cEnumText, AReader),
    PositionOf(cEnumText, 'C.Kind = sk'), mItems, mSetMode));
  Assert.AreEqual(4, Integer(Length(mItems)));
  Assert.AreEqual('TShapeKind.skCircle', mItems[0].InsertText);
  // case-Zweig.
  Assert.IsTrue(EnumAt(LookupOf(AResolver, AIndex, ATree, cEnumText, AReader),
    PositionOf(cEnumText, 'skCircle: ;'#13#10'    '), mItems, mSetMode));
  Assert.AreEqual('Fehlende Werte ergänzen (3) skCircle skRect skLine skTriangle', ItemNames(mItems));
  Assert.AreEqual(#13#10'    TShapeKind.skRect: $0;'#13#10'    TShapeKind.skLine: ;'#13#10'    TShapeKind.skTriangle: ;',
    mItems[0].TextEdit.NewText, 'Scoped Enum mit Typpräfix (#449)');
end;
/// <summary>Menge: alle Werte des Elementtyps, akLeft angehakt; bei in der Elementtyp aus der linken Seite.</summary>
procedure AssertEnumSetItems(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
  const AReader: TDocumentReadText);
var
  mItems: TArray<TCompletionItem>;
  mSetMode: Boolean;
begin
  // Menge: alle Werte des Elementtyps, akLeft angehakt, Enter ersetzt die ganze Klammer.
  Assert.IsTrue(EnumAt(LookupOf(AResolver, AIndex, ATree, cEnumText, AReader),
    PositionOf(cEnumText, 'C.Anchors := [akLeft, '), mItems, mSetMode));
  Assert.IsTrue(mSetMode);
  Assert.AreEqual('akLeft akTop akRight akBottom', ItemNames(mItems));
  Assert.IsTrue(mItems[0].SetChecked);
  Assert.IsFalse(mItems[1].SetChecked);
  Assert.AreEqual('TAnchorKind', mItems[0].SetOf);
  Assert.AreEqual('TAnchors', mItems[0].Expected);
  Assert.AreEqual(12, mItems[0].SetRange.StartPos.Line);
  Assert.AreEqual(15, mItems[0].SetRange.StartPos.Character);
  Assert.AreEqual(25, mItems[0].SetRange.EndPos.Character);
  // "in": Elementtyp aus der linken Seite.
  Assert.IsTrue(EnumAt(LookupOf(AResolver, AIndex, ATree, cEnumText, AReader),
    PositionOf(cEnumText, 'C.Kind in ['), mItems, mSetMode));
  Assert.IsTrue(mSetMode);
  Assert.AreEqual('set of TShapeKind', mItems[0].Expected);
  Assert.AreEqual('TShapeKind.skCircle', mItems[0].InsertText);
end;
const
  cOverrideBasisFile = 'C:\P\Basis.pas';
  cOverrideMitteFile = 'C:\P\Mitte.pas';
  cOverrideUnitBasis =
    'unit Basis;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TBasisListe = class'#13#10 +
    '  protected'#13#10 +
    '    procedure Changed; virtual;'#13#10 +
    '    procedure Cleared; virtual;'#13#10 +
    '    procedure Sorted; virtual;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  cOverrideUnitMitte =
    'unit Mitte;'#13#10 +
    'interface'#13#10 +
    'uses Basis;'#13#10 +
    'type'#13#10 +
    '  TMitte = class(TBasisListe)'#13#10 +
    '  protected'#13#10 +
    '    procedure Moved; virtual;'#13#10 +
    '    procedure Renamed; virtual;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  cOverrideText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'uses Basis, Mitte;'#13#10 +
    'type'#13#10 +
    '  TLogList = class(TMitte)'#13#10 +
    '  protected'#13#10 +
    '    procedure '#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';

{ TLspCompletionProposalTests }

procedure TLspCompletionProposalTests.Setup;
begin
  Prepare;
end;
procedure TLspCompletionProposalTests.TearDown;
begin
  Release;
end;
procedure TLspCompletionProposalTests.OffersOverridesWithDeclarationAndBody;
const
  cUnitBasis =
    'unit Basis;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TBasisListe = class'#13#10 +
    '  protected'#13#10 +
    '    procedure Changed; virtual;'#13#10 +
    '    function Count: Integer; virtual;'#13#10 +
    '    procedure Fest;'#13#10 +
    '    procedure Pruefe(A: Integer; const B: string = ''''); virtual; abstract;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  cText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'uses Basis;'#13#10 +
    'type'#13#10 +
    '  TLogList = class(TBasisListe)'#13#10 +
    '  protected'#13#10 +
    '    procedure '#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TCompletionItems;
  mBody: string;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, 'C:\P\Basis.pas', nil));
  mTree := TPascalParser.Parse(cText);
  mResolver := TNameResolver.Create(FIndex);
  try
    Assert.IsTrue(OverrideAt(LookupOf(mResolver, nil, mTree, cText,
      function(const AFileName: string; out AText: string): Boolean
      begin
        AText := cUnitBasis;
        Result := SameText(AFileName, 'C:\P\Basis.pas');
      end),
      PositionOf(cText, '    procedure '), mItems));
    // Nur virtuelle Prozeduren; Count ist eine Funktion, Fest nicht virtuell.
    Assert.AreEqual('Changed Pruefe', Names(mItems));
    Assert.AreEqual('Changed; override;', mItems.Items[0].InsertText);
    Assert.AreEqual('TBasisListe', mItems.Items[0].Container);
    Assert.AreEqual(1, Integer(Length(mItems.Items[0].AdditionalEdits)));
    mBody := mItems.Items[0].AdditionalEdits[0].NewText;
    Assert.IsTrue(mBody.Contains('procedure TLogList.Changed;'#13#10'begin'#13#10'  inherited;'#13#10'end;'), mBody);
    // Abstrakt: ohne inherited; Standardwert nur in der Deklaration.
    Assert.AreEqual('Pruefe(A: Integer; const B: string = ''''); override;', mItems.Items[1].InsertText);
    mBody := mItems.Items[1].AdditionalEdits[0].NewText;
    Assert.IsTrue(mBody.Contains('procedure TLogList.Pruefe(A: Integer; const B: string);'), mBody);
    Assert.IsFalse(mBody.Contains('inherited'), mBody);
    // Außerhalb einer Klassendeklaration kein Override-Kontext.
    Assert.IsFalse(OverrideAt(LookupOf(mResolver, nil, mTree, cText, nil),
      PositionOf(cText, 'uses Ba'), mItems));
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;
procedure TLspCompletionProposalTests.OffersMatchingHandlersAndNewMethodForEvents;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
  mHandlers, mEdits: string;
  mEdit: TTextEdit;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cEventsUnitBasis, 'C:\P\Basis.pas', nil));
  mTree := TPascalParser.Parse(cEventsText);
  mResolver := TNameResolver.Create(FIndex);
  try
    Assert.IsTrue(EventsAt(LookupOf(mResolver, nil, mTree, cEventsText,
      function(const AFileName: string; out AText: string): Boolean
      begin
        AText := cEventsUnitBasis;
        Result := SameText(AFileName, 'C:\P\Basis.pas');
      end),
      PositionOf(cEventsText, 'btnSave.OnClick := '), mItems));
    // Nur Methoden mit (Sender: TObject); Fertig hat zwei Parameter.
    mHandlers := '';
    for mItem in mItems.Items do
    begin
      if mItem.Action = '' then
      begin
        mHandlers := mHandlers + ' ' + mItem.Name;
        Assert.AreEqual('TNotifyEvent', mItem.Expected);
        Assert.IsTrue(mItem.Fits);
      end;
    end;
    Assert.AreEqual(' FormCreate btnSaveClick', mHandlers);
    // Zuletzt die neue Methode; btnSaveClick ist vergeben.
    mItem := mItems.Items[High(mItems.Items)];
    Assert.AreEqual('create', mItem.Action);
    Assert.AreEqual('Neue Methode btnSaveClick2 …', mItem.Name);
    Assert.AreEqual('btnSaveClick2', mItem.InsertText);
    mEdits := '';
    for mEdit in mItem.AdditionalEdits do
    begin
      mEdits := mEdits + mEdit.NewText + '|';
    end;
    Assert.AreEqual(2, Integer(Length(mItem.AdditionalEdits)), mEdits);
    Assert.IsTrue(mEdits.Contains('private'#13#10'    procedure btnSaveClick2(Sender: TObject);'), mEdits);
    Assert.IsTrue(mEdits.Contains('procedure TForm1.btnSaveClick2(Sender: TObject);'#13#10'begin'#13#10#13#10'end;'),
      mEdits);
    // Keine Ereignis-Zuweisung: normale Vervollständigung.
    Assert.IsFalse(EventsAt(LookupOf(mResolver, nil, mTree, cEventsText, nil),
      PositionOf(cEventsText, 'uses Ba'), mItems));
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

procedure TLspCompletionProposalTests.OffersEnumValuesAndSetValues;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TArray<TCompletionItem>;
  mSetMode: Boolean;
  mReader: TDocumentReadText;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cEnumUnitTypen, cEnumTypenFile, nil));
  mReader := TypenReader();
  mTree := TPascalParser.Parse(cEnumText);
  mResolver := TNameResolver.Create(FIndex);
  try
    // Zuweisung: Werte in Deklarationsreihenfolge, auch über mehrere Zeilen.
    Assert.IsTrue(EnumAt(LookupOf(mResolver, FIndex, mTree, cEnumText, mReader),
      PositionOf(cEnumText, 'C.Align := '), mItems, mSetMode));
    Assert.IsFalse(mSetMode);
    Assert.AreEqual('alNone alTop alClient', ItemNames(mItems));
    Assert.AreEqual(3, mItems[2].Ordinal);
    Assert.AreEqual('TAlign', mItems[0].Expected);
    Assert.IsTrue(mItems[0].Fits);
    Assert.AreEqual('', mItems[0].InsertText);
    Assert.AreEqual(cEnumTypenFile, mItems[0].SourceFile, 'Position für completionItem/resolve');
    AssertScopedEnumAndCase(mResolver, FIndex, mTree, mReader);
    AssertEnumSetItems(mResolver, FIndex, mTree, mReader);
    // Index statt Menge.
    Assert.IsFalse(EnumAt(LookupOf(mResolver, FIndex, mTree, cEnumText, mReader),
      PositionOf(cEnumText, ':= List['), mItems, mSetMode));
    Assert.IsFalse(mSetMode);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

procedure TLspCompletionProposalTests.OffersMissingCaseBranches;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TArray<TCompletionItem>;
  mSetMode: Boolean;
  mPosition: TTextPosition;
begin
  mTree := TPascalParser.Parse(cCaseText);
  mResolver := TNameResolver.Create(FIndex);
  try
    // Ohne Zweige: „Alle Werte einfügen“ zuerst, mit Anzahl; alle vier Zweige und das fehlende end.
    mPosition := PositionOf(cCaseText, 'case S.Kind of'#13#10'    ');
    Assert.IsTrue(EnumAt(LookupOf(mResolver, FIndex, mTree, cCaseText, nil),
      mPosition, mItems, mSetMode));
    Assert.AreEqual('Alle Werte einfügen', mItems[0].Name);
    Assert.IsTrue(mItems[0].Pinned);
    Assert.AreEqual(4, Integer(mItems[0].Count));
    Assert.IsTrue(mItems[0].HasTextEdit);
    Assert.AreEqual(#13#10'    skCircle: $0;'#13#10'    skLine: ;'#13#10'    skRect: ;'#13#10'    skTriangle: ;' +
      #13#10'  end;', mItems[0].TextEdit.NewText);
    // Ersetzt wird ab dem "of" bis zum Cursor (der Leerraum der Zeile).
    Assert.AreEqual(24, mItems[0].TextEdit.Range.StartPos.Line);
    Assert.AreEqual(16, mItems[0].TextEdit.Range.StartPos.Character);
    Assert.AreEqual(mPosition.Line, mItems[0].TextEdit.Range.EndPos.Line);
    Assert.AreEqual(mPosition.Character, mItems[0].TextEdit.Range.EndPos.Character);
    Assert.AreEqual('skCircle', mItems[1].Name, 'darunter die einzelnen Werte');
    // Mit Zweig skCircle: nur die drei übrigen, end ist vorhanden.
    Assert.IsTrue(EnumAt(LookupOf(mResolver, FIndex, mTree, cCaseText, nil),
      PositionOf(cCaseText, 'skCircle: Zeichne;'#13#10'    sk'), mItems, mSetMode));
    Assert.AreEqual('Fehlende Werte ergänzen (3)', mItems[0].Name);
    Assert.AreEqual(0, Integer(mItems[0].Count));
    Assert.AreEqual(#13#10'    skLine: $0;'#13#10'    skRect: ;'#13#10'    skTriangle: ;', mItems[0].TextEdit.NewText);
    // Bereiche und Listen zählen als vorhanden: nichts mehr zu ergänzen.
    Assert.IsTrue(EnumAt(LookupOf(mResolver, FIndex, mTree, cCaseText, nil),
      PositionOf(cCaseText, 'skTriangle: ;'#13#10'    '), mItems, mSetMode));
    Assert.AreEqual('skCircle', mItems[0].Name);
    Assert.IsFalse(mItems[0].Pinned);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

procedure TLspCompletionProposalTests.AssignsAllFields;
var
  mItem: TCompletionItem;
  mText: string;
begin
  // Abnahme: drei Felder mit Platzhaltern; steht Opts.Header schon in der nächsten Zeile, nur zwei.
  mText := StringReplace(cAssignText, '  Opts.Header := ''x'';'#13#10, '', []);
  Assert.IsTrue(AssignItem(mText, #10'  Opts.', True, True, mItem));
  Assert.AreEqual('Alle Felder zuweisen (3)', mItem.Name);
  Assert.IsTrue(mItem.Pinned);
  Assert.IsTrue(mItem.Snippet);
  Assert.AreEqual('Opts.Header := ${1:''''};'#10'Opts.Count := ${2:0};'#10'Opts.Kind := ${3:kA};',
    mItem.TextEdit.NewText);
  Assert.AreEqual(2, mItem.TextEdit.Range.StartPos.Character, 'ab dem Anfang des Ausdrucks');
  Assert.AreEqual(7, mItem.TextEdit.Range.EndPos.Character);
  Assert.IsTrue(AssignItem(cAssignText, #10'  Opts.', True, True, mItem));
  Assert.AreEqual('Alle Felder zuweisen (2)', mItem.Name);
  Assert.AreEqual('Opts.Count := ${1:0};'#10'Opts.Kind := ${2:kA};', mItem.TextEdit.NewText);
  // Ohne Platzhalter: Klartext mit der Einrückung der Zeile.
  Assert.IsTrue(AssignItem(cAssignText, #10'  Opts.', False, True, mItem));
  Assert.IsFalse(mItem.Snippet);
  Assert.AreEqual('Opts.Count := 0;'#13#10'  Opts.Kind := kA;', mItem.TextEdit.NewText);
  // Klasse: Vorfahren zuerst; geschützte Property, die der Nachfahr öffentlich macht, ja; nur lesbare und
  // private nicht.
  Assert.IsTrue(AssignItem(cAssignText, #10'    C.', False, True, mItem));
  Assert.AreEqual('C.Hidden := '''';'#13#10'    C.Tag := 0;'#13#10'    C.Name := '''';'#13#10 +
    '    C.Owner := nil;'#13#10'    C.Flags := [];', mItem.TextEdit.NewText);
  // Nicht am Anweisungsanfang, nach einem Typ und abgeschaltet: nichts.
  Assert.IsFalse(AssignItem(cAssignText, 'X := Opts.', True, True, mItem), 'Zuweisung');
  Assert.IsFalse(AssignItem(cAssignText, '  TOpts.', True, True, mItem), 'Typ');
  Assert.IsFalse(AssignItem(cAssignText, #10'  Opts.', True, False, mItem), 'abgeschaltet');
  mItem := Default(TCompletionItem);
end;
procedure TLspCompletionProposalTests.AssignsManyFieldsThroughList;
var
  mItem: TCompletionItem;
  mText, mFields: string;
  mIndex: Integer;
  mJson: TJSONArray;
  mData, mLine: TJSONObject;
begin
  // Mehr als 15 Felder: erst die Liste mit Kontrollkästchen, je Zeile samt Umbruch für die nächste.
  mFields := '';
  for mIndex := 0 to TAssignFields.cListThreshold do
  begin
    mFields := mFields + '    F' + IntToStr(mIndex) + ': Integer;'#13#10;
  end;
  mText := StringReplace(cAssignText, '    Header: string;'#13#10, mFields, []);
  mText := StringReplace(mText, '  Opts.Header := ''x'';'#13#10, '', []);
  Assert.IsTrue(AssignItem(mText, #10'  Opts.', True, True, mItem));
  Assert.AreEqual('Alle Felder zuweisen (18)', mItem.Name);
  Assert.IsFalse(mItem.Snippet);
  Assert.AreEqual('Opts.', mItem.TextEdit.NewText, 'Text bleibt bis zur Auswahl');
  Assert.AreEqual(18, Integer(Length(mItem.Assignments)));
  Assert.AreEqual('F0', mItem.Assignments[0].Name);
  Assert.AreEqual('Integer', mItem.Assignments[0].Detail);
  Assert.AreEqual('Opts.F0 := 0;'#13#10'  ', mItem.Assignments[0].Text);
  Assert.AreEqual('Opts.Kind := kA;'#13#10'  ', mItem.Assignments[17].Text);
  // Im JSON unter data.assign.
  mJson := TLspCompletion.ToJson([mItem], 0);
  try
    mData := TJSONObject(mJson.Items[0]).GetValue('data') as TJSONObject;
    Assert.AreEqual('assign', mData.GetValue<string>('action'));
    mLine := (mData.GetValue('assign') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('F0', mLine.GetValue<string>('name'));
    Assert.AreEqual('Integer', mLine.GetValue<string>('detail'));
    Assert.AreEqual('Opts.F0 := 0;'#13#10'  ', mLine.GetValue<string>('text'));
  finally
    mJson.Free;
  end;
  mItem := Default(TCompletionItem);
end;

procedure TLspCompletionProposalTests.OffersMissingInterfaceMethods;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TArray<TCompletionItem>;
  mList: TCompletionItems;
  mBatch: Boolean;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cMissingUnitBasis, 'C:\P\Basis.pas', nil));
  mTree := TPascalParser.Parse(cMissingText);
  mResolver := TNameResolver.Create(FIndex);
  try
    // Strg+Leer auf der leeren Zeile: Liste mit Kontrollkästchen. SetName erbt die Klasse von TBasis.
    Assert.IsTrue(InterfaceAt(LookupOf(mResolver, nil, mTree, cMissingText,
      function(const AFileName: string; out AText: string): Boolean
      begin
        AText := cMissingUnitBasis;
        Result := SameText(AFileName, 'C:\P\Basis.pas');
      end),
      TTextPosition.Create(7, 4), TCompletionInterfaceSection.Public, mItems, mBatch));
    Assert.IsTrue(mBatch);
    mList.Items := mItems;
    Assert.AreEqual('Export GetName Flush', Names(mList));
    Assert.AreEqual('IExporter', mItems[0].Container);
    Assert.AreEqual('IFlush', mItems[2].Container);
    Assert.AreEqual('IExporter, IFlush', mItems[0].SetOf);
    Assert.IsTrue(mItems[0].Batch and mItems[0].SetChecked);
    Assert.AreEqual(3, mItems[2].Ordinal);
    Assert.AreEqual(7, mItems[0].SetRange.StartPos.Line);
    AssertMergedInterfaceStubs(mItems);
    // Abschnitt nach Einstellung: private steht schon als letzter da, also kein neuer.
    Assert.IsTrue(InterfaceAt(LookupOf(mResolver, nil, mTree, cMissingText,
      function(const AFileName: string; out AText: string): Boolean
      begin
        AText := cMissingUnitBasis;
        Result := True;
      end),
      TTextPosition.Create(7, 4), TCompletionInterfaceSection.Private, mItems, mBatch));
    Assert.AreEqual('    { IExporter }'#13#10, mItems[0].AdditionalEdits[0].NewText);
    // Außerhalb der Klasse nichts.
    Assert.IsFalse(InterfaceAt(LookupOf(mResolver, nil, mTree, cMissingText, nil),
      TTextPosition.Create(2, 0), TCompletionInterfaceSection.Public, mItems, mBatch));
  finally
    mTree.Free;
  end;
  // Angefangenes Wort: je Interface ein Hinweis, der seine Methoden anlegt und das Wort entfernt.
  mTree := TPascalParser.Parse(cMissingTyped);
  try
    AssertTypedInterfaceHints(mResolver, mTree);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;
procedure TLspCompletionProposalTests.OffersTryFinallyAfterConstructor;
const
  cUnitTeile =
    'unit Teile;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TComponent = class'#13#10 +
    '  end;'#13#10 +
    '  TTimer = class(TComponent)'#13#10 +
    '  end;'#13#10 +
    '  TPunkt = record'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';

  /// <summary>Anweisung in Zeile 8, ARest danach.</summary>
  function Guards(const AVar, AStatement, ARest: string; AStyle: TCompletionFreeStyle;
    out AItems: TCompletionItems): Boolean;
  var
    mText: string;
    mTree: TSyntaxTree;
    mResolver: TNameResolver;
  begin
    mText := 'unit Haupt;'#13#10'interface'#13#10'implementation'#13#10'uses Teile;'#13#10 +
      'procedure Laden;'#13#10'var'#13#10'  ' + AVar + #13#10'begin'#13#10'  ' + AStatement + #13#10 + ARest +
      'end;'#13#10'end.';
    mTree := TPascalParser.Parse(mText);
    mResolver := TNameResolver.Create(FIndex);
    try
      Result := GuardAt(LookupOf(mResolver, nil, mTree, mText, nil),
        TTextPosition.Create(8,
        2 + Length(AStatement)), AStyle, False, AItems);
    finally
      mResolver.Free;
      mTree.Free;
    end;
  end;

  /// <summary>Wie Guards, aber nach Enter am Zeilenende: Zeile 9 enthält ALine, der Cursor steht dort.</summary>
  function GuardsAfterEnter(const AStatement, ALine: string; out AItems: TCompletionItems): Boolean;
  var
    mText: string;
    mTree: TSyntaxTree;
    mResolver: TNameResolver;
  begin
    mText := 'unit Haupt;'#13#10'interface'#13#10'implementation'#13#10'uses Teile;'#13#10 +
      'procedure Laden;'#13#10'var'#13#10'  List: TStringList;'#13#10'begin'#13#10'  ' + AStatement + #13#10 +
      ALine + #13#10'end;'#13#10'end.';
    mTree := TPascalParser.Parse(mText);
    mResolver := TNameResolver.Create(FIndex);
    try
      Result := GuardAt(LookupOf(mResolver, nil, mTree, mText, nil),
        TTextPosition.Create(9, Length(ALine)), TCompletionFreeStyle.Free, True, AItems);
    finally
      mResolver.Free;
      mTree.Free;
    end;
  end;

var
  mItems: TCompletionItems;
  mJson: TJSONObject;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitTeile, 'C:\P\Teile.pas', nil));
  // Neue Zeile: ein Eintrag mit Cursor im try.
  Assert.IsTrue(Guards('List: TStringList;', 'List := TStringList.Create;', '', TCompletionFreeStyle.Free, mItems));
  Assert.AreEqual(1, Integer(Length(mItems.Items)));
  Assert.AreEqual('Mit try…finally absichern', mItems.Items[0].Name);
  Assert.AreEqual('List.Free', mItems.Items[0].Detail);
  Assert.AreEqual('newLine', mItems.Items[0].Guard);
  Assert.IsTrue(mItems.Items[0].TextEdit.NewText.Contains('try'#13#10'    $0'));
  mJson := TLspCompletion.ToJson(mItems);
  try
    Assert.IsTrue(mJson.ToJSON.Contains('"guard":"newLine"'));
  finally
    mJson.Free;
  end;
  // Folgende Zeilen: zweiter Eintrag bis zum Routinenende; FreeAndNil nach Einstellung.
  Assert.IsTrue(Guards('List: TStringList;', 'List := TStringList.Create;', '  List.Add(''a'');'#13#10,
    TCompletionFreeStyle.FreeAndNil, mItems));
  Assert.AreEqual(2, Integer(Length(mItems.Items)));
  Assert.AreEqual('routineEnd', mItems.Items[1].Guard);
  Assert.AreEqual('FreeAndNil(List)', mItems.Items[1].Detail);
  // Komponente mit Owner und Record: nichts; Komponente ohne Owner: angeboten.
  Assert.IsFalse(Guards('Timer: TTimer;', 'Timer := TTimer.Create(pnlOben);', '', TCompletionFreeStyle.Free, mItems));
  Assert.IsTrue(Guards('Timer: TTimer;', 'Timer := TTimer.Create(nil);', '', TCompletionFreeStyle.Free, mItems));
  Assert.IsFalse(Guards('P: TPunkt;', 'P := TPunkt.Create;', '', TCompletionFreeStyle.Free, mItems));
  // Enter am Zeilenende ohne ";": Das ";" kommt dazu, die leere Zeile wird ersetzt.
  Assert.IsTrue(GuardsAfterEnter('List := TStringList.Create', '  ', mItems));
  Assert.AreEqual(1, Integer(Length(mItems.Items)));
  Assert.IsTrue(mItems.Items[0].TextEdit.NewText.StartsWith(';'#13#10'  try'), mItems.Items[0].TextEdit.NewText);
  Assert.AreEqual(8, mItems.Items[0].TextEdit.Range.StartPos.Line);
  Assert.AreEqual(9, mItems.Items[0].TextEdit.Range.EndPos.Line);
  // Mit ";" ebenso; Inhalt in der Zeile des Cursors: nichts.
  Assert.IsTrue(GuardsAfterEnter('List := TStringList.Create;', '', mItems));
  Assert.IsFalse(GuardsAfterEnter('List := TStringList.Create', '  List', mItems));
end;

procedure TLspCompletionProposalTests.OffersGenericInterfaceMethods;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TArray<TCompletionItem>;
  mList: TCompletionItems;
  mEdits, mMerged: TArray<TTextEdit>;
  mItem: TCompletionItem;
  mBatch: Boolean;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cGenericUnitListen, 'C:\P\Listen.pas', nil));
  mTree := TPascalParser.Parse(cGenericText);
  mResolver := TNameResolver.Create(FIndex);
  try
    Assert.IsTrue(InterfaceAt(LookupOf(mResolver, nil, mTree, cGenericText,
      function(const AFileName: string; out AText: string): Boolean
      begin
        AText := cGenericUnitListen;
        Result := SameText(AFileName, 'C:\P\Listen.pas');
      end),
      TTextPosition.Create(8, 4), TCompletionInterfaceSection.Public, mItems, mBatch));
    mList.Items := mItems;
    Assert.AreEqual('Add Items', Names(mList));
    Assert.AreEqual('IListe<TKunde>', mItems[0].Container);
    Assert.Contains(mItems[0].Detail, 'procedure Add(const AItem: TKunde)');
    Assert.Contains(mItems[1].Detail, 'function Items: TArray<TKunde>');
    mEdits := nil;
    for mItem in mItems do
    begin
      mEdits := mEdits + mItem.AdditionalEdits;
    end;
    mMerged := TInterfaceStubs.Merge(mEdits);
    Assert.IsTrue(mMerged[0].NewText.Contains('{ IListe<TKunde> }'), mMerged[0].NewText);
    Assert.IsTrue(mMerged[1].NewText.Contains('procedure TKundenListe.Add(const AItem: TKunde);'), mMerged[1].NewText);
    Assert.IsTrue(mMerged[1].NewText.Contains('Result := Default(TArray<TKunde>);'), mMerged[1].NewText);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;
procedure TLspCompletionProposalTests.GroupsByExpectedType;

  function MakeText(const ALine: string): string;
  begin
    Result :=
      'unit Haupt;'#13#10 +
      'interface'#13#10 +
      'type'#13#10 +
      '  TBasis = class'#13#10 +
      '  end;'#13#10 +
      '  TKind = class(TBasis)'#13#10 +
      '  end;'#13#10 +
      '  TListe = class'#13#10 +
      '  public'#13#10 +
      '    function Count: Integer;'#13#10 +
      '    function Name: string;'#13#10 +
      '    function IndexOf(const S: string): Integer;'#13#10 +
      '    procedure Clear;'#13#10 +
      '    property Erstes: TKind read FErstes;'#13#10 +
      '  end;'#13#10 +
      'function Rechne(A: Integer; B: TBasis): Integer;'#13#10 +
      'implementation'#13#10 +
      'function Rechne(A: Integer; B: TBasis): Integer;'#13#10 +
      'var'#13#10 +
      '  L: TListe;'#13#10 +
      '  I: Integer;'#13#10 +
      '  Obj: TBasis;'#13#10 +
      'begin'#13#10 +
      '  ' + ALine + #13#10 +
      'end;'#13#10 +
      'end.';
  end;

  function Check(const ALine, AExpected, AFits: string): string;
  var
    mText, mFits: string;
    mTree: TSyntaxTree;
    mResolver: TNameResolver;
    mItems: TCompletionItems;
    mItem: TCompletionItem;
    mPosition: TTextPosition;
    mFitting: Boolean;
  begin
    mText := MakeText(ALine);
    mPosition := PositionOf(mText, ALine);
    mTree := TPascalParser.Parse(mText);
    mResolver := TNameResolver.Create(FIndex);
    try
      Result := TExpectedTypes.At(mResolver, mTree, cHauptFile, mPosition);
      mItems := TCompletionLists.Collect(mResolver, FIndex, mTree, cHauptFile, mPosition);
      // Passende zuerst, danach keine passenden mehr.
      mFits := '';
      mFitting := True;
      for mItem in mItems.Items do
      begin
        Assert.AreEqual(AExpected, mItem.Expected, ALine + ': ' + mItem.Name);
        if mItem.Fits then
        begin
          Assert.IsTrue(mFitting, ALine + ': ' + mItem.Name + ' steht hinter nicht passenden');
          mFits := mFits + ' ' + mItem.Name;
        end
        else
        begin
          mFitting := False;
        end;
      end;
      Assert.AreEqual(AFits, Trim(mFits), ALine);
    finally
      mResolver.Free;
      mTree.Free;
    end;
  end;

begin
  // Beispiel aus #417: Integer-Zuweisung, Count und IndexOf oben.
  Assert.AreEqual('Integer', Check('I := L.', 'Integer', 'Count IndexOf'));
  // Klasse: Nachfahr passt.
  Assert.AreEqual('TBasis', Check('Obj := L.', 'TBasis', 'Erstes'));
  // Parameter im Aufruf.
  Assert.AreEqual('TBasis', Check('Rechne(1, L.', 'TBasis', 'Erstes'));
  // Rückgabetyp bei Result.
  Assert.AreEqual('Integer', Check('Result := L.', 'Integer', 'Count IndexOf'));
  // Ohne erwarteten Typ keine Gruppierung.
  Assert.AreEqual('', Check('L.', '', ''));
end;
procedure TLspCompletionProposalTests.RedeclaredPropertyFitsWithInheritedType;
const
  cUnitBasis =
    'unit Basis;'#13#10'interface'#13#10'type'#13#10 +
    '  TSteuer = class'#13#10 +
    '  protected'#13#10 +
    '    function GetEnabled: Boolean; virtual;'#13#10 +
    '    procedure SetEnabled(AValue: Boolean); virtual;'#13#10 +
    '  public'#13#10 +
    '    property Enabled: Boolean read GetEnabled write SetEnabled;'#13#10 +
    '  end;'#13#10 +
    '  TBox = class(TSteuer)'#13#10'  published'#13#10'    property Enabled;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';
  cText =
    'unit Haupt;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TForm = class(TSteuer)'#13#10 +
    '    Box1, Box2: TBox;'#13#10 +
    '    procedure Teste;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TForm.Teste;'#13#10 +
    'begin'#13#10 +
    '  Box2.Enabled := Box1.Enab'#13#10 +
    'end;'#13#10 +
    'end.';
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
  mFits: string;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, 'C:\P\Basis.pas', nil));
  mTree := TPascalParser.Parse(cText);
  mResolver := TNameResolver.Create(FIndex);
  try
    mItems := TCompletionLists.Collect(mResolver, FIndex, mTree, cHauptFile, PositionOf(cText, 'Box1.Enab'));
    mFits := '';
    for mItem in mItems.Items do
    begin
      Assert.AreEqual('Boolean', mItem.Expected, mItem.Name);
      if mItem.Fits then
      begin
        mFits := mFits + ' ' + mItem.Name;
      end;
    end;
    // Vorher passte nur der Getter: Die Neudeklaration in TBox hatte keinen Typ.
    Assert.AreEqual('Enabled GetEnabled', Trim(mFits));
    Assert.AreEqual('Enabled', mItems.Items[0].Name);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;
const
  cTypeFitBasis =
    'unit Basis;'#13#10'interface'#13#10'type'#13#10 +
    '  TListe = class abstract'#13#10'  end;'#13#10 +
    '  TStringListe = class(TListe)'#13#10'  end;'#13#10 +
    '  TRahmen = class(TObject)'#13#10'  end;'#13#10 +
    '  TListeClass = class of TListe;'#13#10 +
    '  IBar = interface'#13#10'  end;'#13#10 +
    '  TBase = class(TInterfacedObject, IBar)'#13#10'  end;'#13#10 +
    '  TFoo = class(TBase)'#13#10'  end;'#13#10 +
    '  IFoo = interface(IBar)'#13#10'  end;'#13#10 +
    '  TImpl = class(TInterfacedObject, IFoo)'#13#10'  end;'#13#10 +
    '  TList = class'#13#10'  end;'#13#10 +
    '  TList<T> = class'#13#10'  end;'#13#10 +
    '  TBox<T> = class'#13#10'  end;'#13#10 +
    '  TMyList = class(TList)'#13#10'  end;'#13#10 +
    '  TInnen = class'#13#10'  public'#13#10'    Items: TListe;'#13#10'  end;'#13#10 +
    '  TMemo = class'#13#10'  private'#13#10'    FGeheim: TListe;'#13#10 +
    '  protected'#13#10'    Schutz: TListe;'#13#10'  public'#13#10 +
    '    Inner: TInnen;'#13#10'    function Erste: TListe;'#13#10'    function Nte(I: Integer): TListe;'#13#10 +
    '    property Lines: TListe read FGeheim;'#13#10'  end;'#13#10 +
    'procedure Nimm(AListe: TListe);'#13#10 +
    'implementation'#13#10'end.';
  cTypeFitWeitere =
    'unit Weitere;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TSammlung = class(TListe)'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';

/// <summary>Vervollständigung in Haupt (uses Basis und AExtraUses) an AMarker der Zeile ALine im Rumpf von
/// Teste.</summary>
function TypeFitItems(const AIndex: ISymbolIndex; const ALine, AMarker: string;
  const AExtraUses: string = ''; AConstraints: Boolean = True): TCompletionItems;
var
  mText: string;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mRequest: TCompletionRequest;
  mSettings: TCompletionSettings;
  mPostfix: TPostfixOptions;
begin
  AIndex.AddUnit(TIndexExtractor.ExtractText(cTypeFitBasis, 'C:\P\Basis.pas', nil));
  AIndex.AddUnit(TIndexExtractor.ExtractText(cTypeFitWeitere, 'C:\P\Weitere.pas', nil));
  mText :=
    'unit Haupt;'#13#10'interface'#13#10'uses Basis' + AExtraUses + ';'#13#10'implementation'#13#10 +
    'procedure Teste;'#13#10'var'#13#10 +
    '  L: TListe;'#13#10'  C: TListeClass;'#13#10'  B: IBar;'#13#10'  O: TObject;'#13#10 +
    '  G: TList<string>;'#13#10'  Memo1: TMemo;'#13#10 +
    'begin'#13#10'  ' + ALine + #13#10'end;'#13#10'end.';
  mTree := TPascalParser.Parse(mText);
  mResolver := nil;
  mRequest := nil;
  try
    mResolver := TNameResolver.Create(AIndex);
    mRequest := TCompletionRequest.Create('', cHauptFile, PositionOf(mText, AMarker));
    mRequest.Tree := mTree;
    mRequest.Resolver := mResolver;
    mRequest.Index := AIndex;
    mRequest.Matching := TCompletionMatching.Fuzzy;
    mSettings := mRequest.Settings;
    mSettings.GenericConstraints := AConstraints;
    mRequest.Settings := mSettings;
    mPostfix := TPostfixOptions.Default;
    mPostfix.Enabled := False;
    Result := TCompletionLists.Collect(mRequest, mPostfix, nil);
  finally
    mRequest.Free;
    mResolver.Free;
    mTree.Free;
  end;
end;

/// <summary>Eintrag AName aus AItems; ohne ihn schlägt der Test fehl.</summary>
function ItemNamed(const AItems: TCompletionItems; const AName: string): TCompletionItem;
var
  mItem: TCompletionItem;
begin
  for mItem in AItems.Items do
  begin
    if mItem.Name = AName then
    begin
      Exit(mItem);
    end;
  end;
  Assert.Fail('Eintrag fehlt: ' + AName);
  Result := Default(TCompletionItem);
end;

/// <summary>Position von AName in AItems; -1 ohne.</summary>
function ItemPos(const AItems: TCompletionItems; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AItems.Items) do
  begin
    if AItems.Items[mIndex].Name = AName then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TLspCompletionProposalTests.ClassTypeFitsExpectedAncestor;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'L := TS', 'L := TS');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits);
  Assert.AreEqual('TStringListe.Create', ItemNamed(mItems, 'TStringListe').InsertText);
  mItems := TypeFitItems(FIndex, 'L := TR', 'L := TR');
  Assert.IsFalse(ItemNamed(mItems, 'TRahmen').Fits);
end;

procedure TLspCompletionProposalTests.ConcreteBeforeAbstract;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'L := T', 'L := T');
  Assert.IsTrue(ItemNamed(mItems, 'TListe').Fits);
  Assert.IsTrue(ItemNamed(mItems, 'TListe').AbstractType);
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').AbstractType);
  Assert.IsTrue(ItemPos(mItems, 'TStringListe') < ItemPos(mItems, 'TListe'));
end;

procedure TLspCompletionProposalTests.ManyFittingTypesStayComplete;
const
  cCount = 80;
var
  mText: string;
  mIndex, mAbstractPos: Integer;
  mItems: TCompletionItems;
begin
  // Abstrakt nur über eine offene abstrakte Methode, nicht über "class abstract".
  mText := 'unit Viele;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TVAbstrakt = class(TListe)'#13#10'    procedure M; virtual; abstract;'#13#10'  end;'#13#10;
  for mIndex := 1 to cCount do
  begin
    mText := mText + Format('  TV%.3d = class(TListe)'#13#10'  end;'#13#10, [mIndex]);
  end;
  mText := mText + 'implementation'#13#10'end.';
  FIndex.AddUnit(TIndexExtractor.ExtractText(mText, 'C:\P\Viele.pas', nil));
  mItems := TypeFitItems(FIndex, 'L := TV', 'L := TV', ', Viele');
  mAbstractPos := ItemPos(mItems, 'TVAbstrakt');
  Assert.IsTrue(ItemNamed(mItems, 'TVAbstrakt').AbstractType);
  for mIndex := 1 to cCount do
  begin
    Assert.IsTrue(ItemPos(mItems, Format('TV%.3d', [mIndex])) >= 0, Format('TV%.3d fehlt', [mIndex]));
  end;
  Assert.IsTrue(ItemPos(mItems, 'TV001') < mAbstractPos);
end;

procedure TLspCompletionProposalTests.ImportedTypeFits;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TypeFitItems(FIndex, 'L := TSa', 'L := TSa');
  mItem := ItemNamed(mItems, 'TSammlung');
  Assert.IsTrue(mItem.Fits);
  Assert.AreEqual('TSammlung.Create', mItem.InsertText);
  Assert.IsTrue(Length(mItem.AdditionalEdits) > 0, 'uses-Eintrag fehlt');
end;

procedure TLspCompletionProposalTests.InterfaceImplementedByAncestor;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'B := TF', 'B := TF');
  Assert.IsTrue(ItemNamed(mItems, 'TFoo').Fits);
end;

const
  // Fälle zu #3435: abstrakte Kurzform in fremder und eigener Unit, Lage wie System.Classes.
  cKurz =
    'unit Kurz;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TKurzListe = class abstract(TListe);'#13#10 +
    '  TKurzKonkret = class(TKurzListe);'#13#10 +
    'implementation'#13#10'end.';
  cKlassen =
    'unit Klassen;'#13#10'interface'#13#10'type'#13#10 +
    '  TPers = class(TObject)'#13#10'  public'#13#10'    procedure Assign(ASource: TPers); virtual;'#13#10'  end;'#13#10 +
    '  TStrs = class(TPers)'#13#10'  protected'#13#10 +
    '    function Get(Index: Integer): string; virtual; abstract;'#13#10 +
    '    function GetCount: Integer; virtual; abstract;'#13#10'  public'#13#10 +
    '    procedure Clear; virtual; abstract;'#13#10'  end;'#13#10 +
    '  TStrList = class(TStrs)'#13#10'  protected'#13#10 +
    '    function Get(Index: Integer): string; override;'#13#10 +
    '    function GetCount: Integer; override;'#13#10'  public'#13#10 +
    '    procedure Clear; override;'#13#10'  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TPers.Assign(ASource: TPers); begin end;'#13#10 +
    'function TStrList.Get(Index: Integer): string; begin end;'#13#10 +
    'function TStrList.GetCount: Integer; begin end;'#13#10 +
    'procedure TStrList.Clear; begin end;'#13#10 +
    'end.';
  cHandtest =
    'unit Haupt;'#13#10'interface'#13#10'uses Klassen;'#13#10'type'#13#10 +
    '  TBasisListe = class abstract(TStrs);'#13#10 +
    'var'#13#10'  mList: TStrs;'#13#10'procedure Fall1;'#13#10'implementation'#13#10 +
    'procedure Fall1;'#13#10'var'#13#10'  mList: TStrs;'#13#10'begin'#13#10'  mList := '#13#10 +
    '  mList := nil;'#13#10'  mList.Free;'#13#10'end;'#13#10'end.';
  cEigen =
    'unit Haupt;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TEigenAbstrakt = class abstract(TListe);'#13#10 +
    '  TEigenKonkret = class(TListe);'#13#10'implementation'#13#10 +
    'procedure Teste;'#13#10'var'#13#10'  L: TListe;'#13#10'begin'#13#10'  L := TE'#13#10 +
    '  L := nil;'#13#10'  if L is TE then'#13#10'    L := nil;'#13#10'end;'#13#10'end.';

procedure TLspCompletionProposalTests.AbstractShortFormFits;
var
  mItems: TCompletionItems;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cKurz, 'C:\P\Kurz.pas', nil));
  mItems := TypeFitItems(FIndex, 'L := TK', 'L := TK', ', Kurz');
  Assert.IsTrue(ItemNamed(mItems, 'TKurzListe').Fits, 'abstrakte Kurzform passt');
  Assert.IsTrue(ItemNamed(mItems, 'TKurzListe').AbstractType, 'abstrakt');
  Assert.IsTrue(ItemNamed(mItems, 'TKurzKonkret').Fits, 'Nachfahr der Kurzform');
  Assert.IsFalse(ItemNamed(mItems, 'TKurzKonkret').AbstractType, 'konkret');
  Assert.IsTrue(ItemPos(mItems, 'TKurzKonkret') < ItemPos(mItems, 'TKurzListe'), 'konkret vor abstrakt');
  // Dieselbe Kurzform in der eigenen Unit.
  mItems := ItemsAt(cEigen, '  L := TE', TCompletionMatching.Fuzzy);
  Assert.IsTrue(ItemNamed(mItems, 'TEigenAbstrakt').Fits, 'eigene Unit: passt');
  Assert.IsTrue(ItemNamed(mItems, 'TEigenAbstrakt').AbstractType, 'eigene Unit: abstrakt');
  Assert.IsTrue(ItemPos(mItems, 'TEigenKonkret') < ItemPos(mItems, 'TEigenAbstrakt'), 'eigene Unit: konkret vorn');
  // Konkrete Klasse aus einer anderen Unit vor der abstrakten der eigenen.
  mItems := ItemsAt(cEigen, '  L := T', TCompletionMatching.Fuzzy);
  Assert.IsTrue(ItemPos(mItems, 'TStringListe') < ItemPos(mItems, 'TEigenAbstrakt'),
    'fremd konkret vor eigen abstrakt');
  // Wie System.Classes: abstrakte Methoden im Vorfahr, überschrieben im Nachfahr (protected).
  FIndex.AddUnit(TIndexExtractor.ExtractText(cKlassen, 'C:\P\Klassen.pas', nil));
  mItems := ItemsAt(cHandtest, '  mList := ', TCompletionMatching.Fuzzy);
  Assert.IsTrue(ItemNamed(mItems, 'TStrList').Fits, 'Handtest: TStrList passt');
  Assert.IsFalse(ItemNamed(mItems, 'TStrList').AbstractType, 'Handtest: TStrList konkret');
  Assert.IsTrue(ItemNamed(mItems, 'TBasisListe').AbstractType, 'Handtest: TBasisListe abstrakt');
  Assert.IsTrue(ItemNamed(mItems, 'TStrs').AbstractType, 'Handtest: TStrs abstrakt');
  Assert.IsTrue(ItemPos(mItems, 'TStrList') < ItemPos(mItems, 'TBasisListe'), 'Handtest: konkret vorn');
end;

procedure TLspCompletionProposalTests.ExpectedTypeFromUnusedUnit;
const
  cText =
    'unit Haupt;'#13#10'interface'#13#10'implementation'#13#10'procedure Teste;'#13#10'var'#13#10 +
    '  L: TListe;'#13#10'begin'#13#10'  L := '#13#10'  L := nil;'#13#10'end;'#13#10'end.';
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cTypeFitBasis, 'C:\P\Basis.pas', nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cTypeFitWeitere, 'C:\P\Weitere.pas', nil));
  mItems := ItemsAt(cText, '  L := ', TCompletionMatching.Fuzzy);
  mItem := ItemNamed(mItems, 'TStringListe');
  Assert.IsTrue(mItem.Fits, 'Nachfahr passt');
  Assert.AreEqual('TStringListe.Create', mItem.InsertText);
  Assert.IsTrue(Length(mItem.AdditionalEdits) > 0, 'uses-Eintrag fehlt');
  Assert.IsTrue(ItemNamed(mItems, 'TSammlung').Fits, 'Nachfahr aus Weitere');
  Assert.IsFalse(ItemNamed(mItems, 'L').Fits, 'Ziel unter Weitere');
end;

procedure TLspCompletionProposalTests.OwnFunctionDoesNotFitResult;
const
  cText =
    'unit Haupt;'#13#10'interface'#13#10'uses Basis;'#13#10'function Hole: TListe;'#13#10 +
    'function Andere: TListe;'#13#10'implementation'#13#10 +
    'function Hole: TListe;'#13#10'begin'#13#10'  Result := '#13#10'  Result := nil;'#13#10'end;'#13#10 +
    'function Andere: TListe;'#13#10'begin'#13#10'end;'#13#10'end.';
var
  mItems: TCompletionItems;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cTypeFitBasis, 'C:\P\Basis.pas', nil));
  mItems := ItemsAt(cText, '  Result := ', TCompletionMatching.Fuzzy);
  Assert.IsFalse(ItemNamed(mItems, 'Hole').Fits, 'eigene Funktion');
  Assert.IsTrue(ItemNamed(mItems, 'Andere').Fits, 'andere Funktion');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits, 'Typ');
end;

procedure TLspCompletionProposalTests.MetaclassFromSameUnit;
const
  cText =
    'unit Haupt;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TEigeneKlasse = class of TListe;'#13#10'implementation'#13#10 +
    'procedure Teste;'#13#10'var'#13#10'  K: TEigeneKlasse;'#13#10'begin'#13#10'  K := T'#13#10'  K := nil;'#13#10'end;'#13#10 +
    'end.';
var
  mItems: TCompletionItems;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cTypeFitBasis, 'C:\P\Basis.pas', nil));
  mItems := ItemsAt(cText, '  K := T', TCompletionMatching.Fuzzy);
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits, 'passt zur Metaklasse');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText, 'nur der Name');
  Assert.IsFalse(ItemNamed(mItems, 'TRahmen').Fits, 'unpassend');
end;

procedure TLspCompletionProposalTests.MetaclassExpectsTypeName;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'C := TS', 'C := TS');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits);
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText);
end;

procedure TLspCompletionProposalTests.ObjectExpectedMarksNoTypes;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TypeFitItems(FIndex, 'O := T', 'O := T');
  for mItem in mItems.Items do
  begin
    Assert.IsFalse(mItem.Fits and MatchStr(mItem.Name, ['TListe', 'TStringListe', 'TRahmen', 'TBase', 'TFoo']),
      mItem.Name);
  end;
end;

procedure TLspCompletionProposalTests.ClassTypeInTypePositionWithoutCreate;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'if L is TS then', 'L is TS');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText, 'is');
  mItems := TypeFitItems(FIndex, 'var X: TS', 'X: TS');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText, 'var');
  mItems := TypeFitItems(FIndex, 'L := TS.Create;', 'L := TS');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText, '.Create dahinter');
  mItems := TypeFitItems(FIndex, 'L := TS(O);', 'L := TS');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText, 'Typumwandlung');
  mItems := TypeFitItems(FIndex, 'L := O as TS', 'O as TS');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText, 'as');
  mItems := TypeFitItems(FIndex, 'var K: class of TS', 'class of TS');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText, 'class of');
  mItems := TypeFitItems(FIndex, 'var Q: TList<TS', 'TList<TS');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText, 'Typargument');
  // Nach "inherited" stehen nur Methoden der Vorfahren in der Liste, nie ein Typ (also auch kein .Create).
  mItems := TypeFitItems(FIndex, 'L := inherited TS', 'inherited TS');
  Assert.AreEqual(-1, ItemPos(mItems, 'TStringListe'), 'inherited');
end;

procedure TLspCompletionProposalTests.TypeArgumentWithoutConstraintsHasNoCreate;
var
  mItems: TCompletionItems;
begin
  // "L := TList<TS" hat keinen erwarteten Typ (vor TS steht kein ":=", der Vergleich mit "<" liefert keinen);
  // als Argument von Nimm(AListe: TListe) erwartet die Stelle TListe, TStringListe passt. TBox statt TList:
  // Den Namen TList trägt auch eine nicht generische Klasse.
  mItems := TypeFitItems(FIndex, 'Nimm(TBox<TS', 'TBox<TS', '', False);
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits, 'passt');
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText);
  // Gegenprobe: ohne Typargument an derselben Stelle mit .Create.
  mItems := TypeFitItems(FIndex, 'Nimm(TS', 'Nimm(TS', '', False);
  Assert.AreEqual('TStringListe.Create', ItemNamed(mItems, 'TStringListe').InsertText);
end;

procedure TLspCompletionProposalTests.ContainsFunctionsAndVisibility;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TypeFitItems(FIndex, 'L := Me', 'L := Me');
  mItem := ItemNamed(mItems, 'Memo1.Erste');
  Assert.AreEqual('Memo1.Erste', mItem.InsertText);
  Assert.AreEqual('Erste', mItem.ContainsVia);
  for mItem in mItems.Items do
  begin
    // Funktion mit Pflichtparameter und protected-Mitglied einer fremden Unit nicht.
    Assert.IsFalse(MatchText(mItem.Name, ['Memo1.Nte', 'Memo1.Schutz']), mItem.Name);
  end;
end;

procedure TLspCompletionProposalTests.ContainsFromFormField;
const
  cForm =
    'unit Haupt;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TForm1 = class'#13#10'    Memo1: TMemo;'#13#10'    procedure Teste;'#13#10'  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TForm1.Teste;'#13#10'var'#13#10'  L: TListe;'#13#10'begin'#13#10'  L := Me'#13#10'end;'#13#10'end.';
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cTypeFitBasis, 'C:\P\Basis.pas', nil));
  mTree := TPascalParser.Parse(cForm);
  mResolver := TNameResolver.Create(FIndex);
  try
    mItems := TCompletionLists.Collect(mResolver, FIndex, mTree, cHauptFile, PositionOf(cForm, 'L := Me'));
  finally
    mResolver.Free;
    mTree.Free;
  end;
  mItem := ItemNamed(mItems, 'Memo1.Lines');
  Assert.AreEqual('Memo1.Lines', mItem.InsertText);
  Assert.AreEqual('Lines', mItem.ContainsVia);
end;

procedure TLspCompletionProposalTests.OnlyContainsKeepsGrouping;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TypeFitItems(FIndex, 'L := Memo1', 'L := Memo1');
  for mItem in mItems.Items do
  begin
    Assert.IsFalse(mItem.Fits, mItem.Name);
  end;
  mItem := ItemNamed(mItems, 'Memo1.Lines');
  Assert.AreEqual('TListe', mItem.Expected, 'Gruppierung bleibt');
end;

procedure TLspCompletionProposalTests.ContainsMemberOfExpectedType;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TypeFitItems(FIndex, 'L := Me', 'L := Me');
  mItem := ItemNamed(mItems, 'Memo1.Lines');
  Assert.AreEqual('Memo1.Lines', mItem.InsertText);
  Assert.AreEqual('Lines', mItem.ContainsVia);
  Assert.IsFalse(mItem.Fits);
  Assert.AreEqual('TListe', mItem.Expected);
end;

procedure TLspCompletionProposalTests.ContainsSkipsPrivateAndDeep;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TypeFitItems(FIndex, 'L := Me', 'L := Me');
  for mItem in mItems.Items do
  begin
    Assert.IsFalse(MatchText(mItem.Name, ['Memo1.FGeheim', 'Memo1.Inner', 'Memo1.Inner.Items']), mItem.Name);
  end;
end;

procedure TLspCompletionProposalTests.NoContainsWithoutExpected;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TypeFitItems(FIndex, 'Me', 'Me');
  Assert.IsTrue(ItemPos(mItems, 'Memo1') >= 0, 'Memo1 selbst');
  for mItem in mItems.Items do
  begin
    Assert.AreEqual('', mItem.ContainsVia, mItem.Name);
  end;
end;

procedure TLspCompletionProposalTests.ContainsAndAbstractInJson;
var
  mItem: TCompletionItem;
  mJson: TJSONArray;
  mData: TJSONObject;
begin
  mItem := Default(TCompletionItem);
  mItem.Name := 'Memo1.Lines';
  mItem.Expected := 'TListe';
  mItem.ContainsVia := 'Lines';
  mItem.AbstractType := True;
  Assert.IsTrue(NeedsData(mItem));
  mJson := CompletionItemsToJson([mItem], 0);
  try
    mData := (mJson.Items[0] as TJSONObject).GetValue('data') as TJSONObject;
    Assert.AreEqual('Lines', mData.GetValue('containsVia').Value);
    Assert.IsTrue(mData.GetValue<Boolean>('abstractType'));
  finally
    mJson.Free;
  end;
  // Ohne die Merkmale fehlen die Felder.
  mItem.ContainsVia := '';
  mItem.AbstractType := False;
  mJson := CompletionItemsToJson([mItem], 0);
  try
    mData := (mJson.Items[0] as TJSONObject).GetValue('data') as TJSONObject;
    Assert.IsNull(mData.GetValue('containsVia'));
    Assert.IsNull(mData.GetValue('abstractType'));
  finally
    mJson.Free;
  end;
end;

procedure TLspCompletionProposalTests.GenericExpectedTypeMarksNoTypes;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := TypeFitItems(FIndex, 'G := TM', 'G := TM');
  Assert.IsTrue(ItemPos(mItems, 'TMyList') >= 0, 'TMyList in der Liste');
  for mItem in mItems.Items do
  begin
    Assert.IsFalse(mItem.Fits and MatchStr(mItem.Name, ['TMyList', 'TList']), mItem.Name);
    Assert.IsFalse(mItem.InsertText.EndsWith('.Create'), mItem.Name);
  end;
end;

procedure TLspCompletionProposalTests.DerivedInterfaceFits;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'B := TI', 'B := TI');
  Assert.IsTrue(ItemNamed(mItems, 'TImpl').Fits);
end;

procedure TLspCompletionProposalTests.ManyTypesStayComplete;
const
  cCount = 450;
var
  mText: string;
  mIndex, mFound: Integer;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mText := 'unit Viele;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10;
  for mIndex := 1 to cCount do
  begin
    mText := mText + Format('  TViel%.3d = class(TListe)'#13#10'  end;'#13#10, [mIndex]);
  end;
  mText := mText + 'implementation'#13#10'end.';
  FIndex.AddUnit(TIndexExtractor.ExtractText(mText, 'C:\P\Viele.pas', nil));
  mItems := TypeFitItems(FIndex, 'L := TViel', 'L := TViel', ', Viele');
  mFound := 0;
  for mItem in mItems.Items do
  begin
    if mItem.Name.StartsWith('TViel') then
    begin
      Inc(mFound);
    end;
  end;
  // Über der Grenze der Passungsprüfungen bleiben alle Einträge in der Liste.
  Assert.AreEqual(cCount, mFound);
end;

procedure TLspCompletionProposalTests.EmptyPrefixOffersImportedDescendant;
var
  mItem: TCompletionItem;
begin
  mItem := ItemNamed(TypeFitItems(FIndex, 'L := ', 'L := '), 'TSammlung');
  Assert.IsTrue(mItem.Fits);
  Assert.IsTrue(Length(mItem.AdditionalEdits) > 0, 'uses-Eintrag fehlt');
end;

procedure TLspCompletionProposalTests.AssignedTargetPutsCreateLast;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'L := TStringListe.Create; L := ', 'Create; L := ');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits, 'belegt: passt');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').FitsLate, 'belegt');
  mItems := TypeFitItems(FIndex, 'L := TStringListe.Create; L.Free; L := ', 'Free; L := ');
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLate, 'Free');
  mItems := TypeFitItems(FIndex, 'L := TStringListe.Create; FreeAndNil(L); L := ', '(L); L := ');
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLate, 'FreeAndNil');
  mItems := TypeFitItems(FIndex, 'L := TStringListe.Create; L := nil; L := ', 'nil; L := ');
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLate, 'nil');
  mItems := TypeFitItems(FIndex, 'L := ', 'L := ');
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLate, 'ohne');
end;

procedure TLspCompletionProposalTests.AssignTargetDoesNotFit;
const
  cGlobal =
    'unit Glob;'#13#10'interface'#13#10'uses Basis;'#13#10'var'#13#10'  L: TListe;'#13#10 +
    '  M: TListe;'#13#10'implementation'#13#10'end.';
  cFeld =
    'unit Haupt;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TForm1 = class'#13#10'    FList: TListe;'#13#10'    FAndere: TListe;'#13#10'    procedure Run;'#13#10 +
    '  end;'#13#10'implementation'#13#10'procedure TForm1.Run;'#13#10'begin'#13#10 +
    '  FList := ;'#13#10'  Self.FList := ;'#13#10'end;'#13#10'end.';
  cZahl =
    'unit Haupt;'#13#10'interface'#13#10'implementation'#13#10'procedure Teste;'#13#10'var'#13#10 +
    '  Count: Integer;'#13#10'begin'#13#10'  Count := Co'#13#10'end;'#13#10'end.';
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  // Lokales Ziel: L steht unter „Weitere“, die Typen passen weiter.
  mItems := TypeFitItems(FIndex, 'L := ', 'L := ');
  Assert.IsFalse(ItemNamed(mItems, 'L').Fits, 'lokal');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits, 'Typ');
  // Lokales L verdeckt das globale: Nur die Deklaration des Ziels passt nicht, M aus Glob passt.
  FIndex.AddUnit(TIndexExtractor.ExtractText(cGlobal, 'C:\P\Glob.pas', nil));
  mItems := TypeFitItems(FIndex, 'L := ', 'L := ', ', Glob');
  Assert.IsTrue(ItemNamed(mItems, 'M').Fits, 'globales M');
  for mItem in mItems.Items do
  begin
    if mItem.Name = 'L' then
    begin
      Assert.AreEqual(EndsText('Glob.pas', mItem.SourceFile), mItem.Fits, 'L aus ' + mItem.SourceFile);
    end;
  end;
  // Feld als Ziel, auch über Self.
  mItems := ItemsAt(cFeld, '  FList := ');
  Assert.IsFalse(ItemNamed(mItems, 'FList').Fits, 'Feld');
  Assert.IsTrue(ItemNamed(mItems, 'FAndere').Fits, 'anderes Feld');
  mItems := ItemsAt(cFeld, 'Self.FList := ');
  Assert.IsFalse(ItemNamed(mItems, 'FList').Fits, 'Self.Feld');
  // Einfacher Typ: "Count := Co" behält Count unter „Passt zu“ (Count := Count + 1).
  mItems := ItemsAt(cZahl, 'Count := Co');
  Assert.IsTrue(ItemNamed(mItems, 'Count').Fits, 'Integer-Ziel');
end;

procedure TLspCompletionProposalTests.EmptyPrefixManyTypesKeepsDescendant;
const
  cCount = 1100;
var
  mText: string;
  mIndex: Integer;
begin
  mText := 'unit Viele;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10;
  for mIndex := 1 to cCount do
  begin
    mText := mText + Format('  TFremd%.4d = class'#13#10'  end;'#13#10, [mIndex]);
  end;
  mText := mText + '  TZuletzt = class(TListe)'#13#10'  end;'#13#10'implementation'#13#10'end.';
  FIndex.AddUnit(TIndexExtractor.ExtractText(mText, 'C:\P\Viele.pas', nil));
  Assert.IsTrue(ItemNamed(TypeFitItems(FIndex, 'L := ', 'L := ', ', Viele'), 'TZuletzt').Fits);
end;

procedure TLspCompletionProposalTests.CollectWithOuterPinSameItems;
var
  mText, mPlain: string;
  mTree: TSyntaxTree;
begin
  mText := WithCode('  ');
  mPlain := Names(ItemsAt(mText, #10'begin'#10'  '));
  mTree := TPascalParser.Parse(mText);
  try
    FResolver.PinTree(mTree, cHauptFile);
    try
      Assert.AreEqual(mPlain, Names(TCompletionLists.Collect(FResolver, FIndex, mTree, cHauptFile,
        PositionOf(mText, #10'begin'#10'  '), TCompletionMatching.Prefix)));
      // Ein zweiter Aufruf im selben Pin (wie Handle mit mehreren Stufen).
      Assert.AreEqual(mPlain, Names(TCompletionLists.Collect(FResolver, FIndex, mTree, cHauptFile,
        PositionOf(mText, #10'begin'#10'  '), TCompletionMatching.Prefix)));
    finally
      FResolver.UnpinTree;
    end;
  finally
    mTree.Free;
  end;
  Assert.AreEqual('Wert Anzahl Self Name Bar Zaehler Melde TFoo TBasis Rechne', mPlain);
end;
procedure TLspCompletionProposalTests.OverrideItemsReadsEachFileOnce;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TCompletionItems;
  mReads: TDictionary<string, Integer>;
  mCount: Integer;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cOverrideUnitBasis, cOverrideBasisFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cOverrideUnitMitte, cOverrideMitteFile, nil));
  mReads := nil;
  mResolver := nil;
  mTree := nil;
  try
    mReads := TDictionary<string, Integer>.Create;
    mTree := TPascalParser.Parse(cOverrideText);
    mResolver := TNameResolver.Create(FIndex);
    Assert.IsTrue(OverrideAt(LookupOf(mResolver, nil, mTree, cOverrideText,
      function(const AFileName: string; out AText: string): Boolean
      var
        Seen: Integer;
      begin
        if not mReads.TryGetValue(UpperCase(AFileName), Seen) then
        begin
          Seen := 0;
        end;
        mReads.AddOrSetValue(UpperCase(AFileName), Seen + 1);
        Result := True;
        if SameText(AFileName, cOverrideBasisFile) then
        begin
          AText := cOverrideUnitBasis;
        end
        else if SameText(AFileName, cOverrideMitteFile) then
        begin
          AText := cOverrideUnitMitte;
        end
        else
        begin
          Result := False;
        end;
      end),
      PositionOf(cOverrideText,
      '    procedure '), mItems));
    Assert.AreEqual('Moved Renamed Changed Cleared Sorted', Names(mItems));
    // Vorher je Kandidat einmal (3 bzw. 2), jetzt je Datei einmal.
    Assert.AreEqual(2, Integer(mReads.Count));
    Assert.IsTrue(mReads.TryGetValue(UpperCase(cOverrideBasisFile), mCount));
    Assert.AreEqual(1, mCount);
    Assert.IsTrue(mReads.TryGetValue(UpperCase(cOverrideMitteFile), mCount));
    Assert.AreEqual(1, mCount);
  finally
    mResolver.Free;
    mTree.Free;
    mReads.Free;
  end;
end;

procedure TLspCompletionProposalTests.BuiltinTypeNotShadowedByIndexEnum;
const
  cUnitFremd =
    'unit Fremd;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  Integer = (Eins, Zwei);'#13#10 +
    'implementation'#13#10 +
    'end.';
  cText =
    'unit Haupt;'#13#10 +
    'interface'#13#10 +
    'implementation'#13#10 +
    'procedure Lauf;'#13#10 +
    'var'#13#10 +
    '  I: Integer;'#13#10 +
    'begin'#13#10 +
    '  I := '#13#10 +
    'end;'#13#10 +
    'end.';
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mItems: TArray<TCompletionItem>;
  mSetMode: Boolean;
  mItem: TCompletionItem;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitFremd, 'C:\P\Fremd.pas', nil));
  mTree := TPascalParser.Parse(cText);
  mResolver := TNameResolver.Create(FIndex);
  try
    if EnumAt(LookupOf(mResolver, FIndex, mTree, cText,
      function(const AFileName: string; out AText: string): Boolean
      begin
        AText := cUnitFremd;
        Result := SameText(AFileName, 'C:\P\Fremd.pas');
      end), PositionOf(cText, '  I := '), mItems, mSetMode) then
    begin
      for mItem in mItems do
      begin
        Assert.AreNotEqual('Eins', mItem.Name);
      end;
    end;
    Assert.IsFalse(mSetMode);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

procedure TLspCompletionProposalTests.HelpersFromOtherUnitsBringTheirUses;
const
  cUnitHilfen = 'unit Hilfen;'#10'interface'#10'uses Werkzeug;'#10'type'#10 +
    '  TBasisHelper = class helper for TBasis'#10'  public'#10'    procedure Hilfe;'#10'  end;'#10 +
    '  TTextHelper = record helper for string'#10'  public'#10'    function Laenge: Integer;'#10 +
    '  private'#10'    procedure Intern;'#10'  end;'#10'implementation'#10'end.';
var
  mText: string;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
  mFound: Boolean;
  mDetails: TJSONObject;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitHilfen, 'C:\P\Hilfen.pas', nil));
  // Detailpanel: „TTextHelper · Hilfen“ (Zeile 10: function Laenge).
  mDetails := TCompletionDetails.Details(FIndex, 'C:\P\Hilfen.pas', cUnitHilfen, TTextPosition.Create(10, 13));
  try
    Assert.AreEqual('TTextHelper', mDetails.GetValue<string>('container'));
    // TJSONBool.Create(True) ist kein TJSONTrue; erst der Parser erzeugt diese Klasse.
    Assert.IsTrue((mDetails.GetValue('helper') is TJSONBool) and TJSONBool(mDetails.GetValue('helper')).AsBoolean,
      mDetails.ToJSON);
  finally
    mDetails.Free;
  end;
  mText := WithCode('  Wert.');
  mItems := ItemsAt(mText, 'Wert.');
  // Eigene und geerbte Mitglieder zuerst, der Helper des Vorfahren dahinter.
  Assert.AreEqual('Name Bar Zaehler Melde Hilfe', Names(mItems));
  mFound := False;
  for mItem in mItems.Items do
  begin
    if mItem.Name = 'Hilfe' then
    begin
      mFound := True;
      Assert.IsTrue(mItem.IsHelper);
      Assert.AreEqual(1, mItem.Depth);
      Assert.AreEqual('Hilfen (uses ergänzen)', mItem.Detail);
      Assert.AreEqual(1, Integer(Length(mItem.AdditionalEdits)));
      // Verwendung im implementation-Teil: dort ein neuer uses-Abschnitt.
      Assert.IsTrue(mItem.AdditionalEdits[0].NewText.Contains('Hilfen'), mItem.AdditionalEdits[0].NewText);
    end;
  end;
  Assert.IsTrue(mFound);
  // Eingebauter Typ: nur die öffentlichen Helper-Mitglieder.
  Assert.AreEqual('Laenge', Names(ItemsAt(WithCode('  Wert.Name.'), 'Wert.Name.')));
  // Eingebunden: aktiver Helper ohne uses-Eintrag.
  mText := StringReplace(WithCode('  Wert.'), 'uses Werkzeug;', 'uses Werkzeug, Hilfen;', []);
  for mItem in ItemsAt(mText, 'Wert.').Items do
  begin
    if mItem.Name = 'Hilfe' then
    begin
      Assert.IsTrue(mItem.IsHelper);
      Assert.AreEqual(0, Integer(Length(mItem.AdditionalEdits)));
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCompletionProposalTests);

end.
