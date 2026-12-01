unit Lsp.Completion.TypeFit.Tests;

// Tests der Vervollständigung nach dem erwarteten Typ (#3233): Typ-Einträge, Enthält-Einträge, Ziel der
// Zuweisung (Lsp.Completion.TypeFit, Lsp.CompletionCollector).

interface

uses
  DUnitX.TestFramework,
  Lsp.Completion.TestSupport;

type
  [TestFixture]
  TLspCompletionTypeFitTests = class(TLspCompletionTestCase)
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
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
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract,
  Lsp.Completion.Lists,
  Lsp.Completion.Postfix,
  Lsp.CompletionJson;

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
  try
    mResolver := TNameResolver.Create(AIndex);
    try
      mRequest := TCompletionRequest.Create('', cHauptFile, PositionOf(mText, AMarker));
      try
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
      end;
    finally
      mResolver.Free;
    end;
  finally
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

procedure TLspCompletionTypeFitTests.ClassTypeFitsExpectedAncestor;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'L := TS', 'L := TS');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits);
  Assert.AreEqual('TStringListe.Create', ItemNamed(mItems, 'TStringListe').InsertText);
  mItems := TypeFitItems(FIndex, 'L := TR', 'L := TR');
  Assert.IsFalse(ItemNamed(mItems, 'TRahmen').Fits);
end;

procedure TLspCompletionTypeFitTests.ConcreteBeforeAbstract;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'L := T', 'L := T');
  Assert.IsTrue(ItemNamed(mItems, 'TListe').Fits);
  Assert.IsTrue(ItemNamed(mItems, 'TListe').AbstractType);
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').AbstractType);
  // Im Plugin stehen lose passende hinter den genauen: abstrakte Klassen passen nur lose.
  Assert.IsTrue(ItemNamed(mItems, 'TListe').FitsLoosely);
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLoosely);
  Assert.IsTrue(ItemPos(mItems, 'TStringListe') < ItemPos(mItems, 'TListe'));
end;

procedure TLspCompletionTypeFitTests.ManyFittingTypesStayComplete;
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

procedure TLspCompletionTypeFitTests.ImportedTypeFits;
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

procedure TLspCompletionTypeFitTests.InterfaceImplementedByAncestor;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'B := TF', 'B := TF');
  Assert.IsTrue(ItemNamed(mItems, 'TFoo').Fits);
end;

procedure TLspCompletionTypeFitTests.MetaclassExpectsTypeName;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'C := TS', 'C := TS');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits);
  Assert.AreEqual('', ItemNamed(mItems, 'TStringListe').InsertText);
end;

procedure TLspCompletionTypeFitTests.ObjectExpectedMarksNoTypes;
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

procedure TLspCompletionTypeFitTests.ClassTypeInTypePositionWithoutCreate;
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

procedure TLspCompletionTypeFitTests.TypeArgumentWithoutConstraintsHasNoCreate;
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

procedure TLspCompletionTypeFitTests.ContainsFunctionsAndVisibility;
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

procedure TLspCompletionTypeFitTests.ContainsFromFormField;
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

procedure TLspCompletionTypeFitTests.OnlyContainsKeepsGrouping;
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

procedure TLspCompletionTypeFitTests.ContainsMemberOfExpectedType;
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

procedure TLspCompletionTypeFitTests.ContainsSkipsPrivateAndDeep;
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

procedure TLspCompletionTypeFitTests.NoContainsWithoutExpected;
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

procedure TLspCompletionTypeFitTests.ContainsAndAbstractInJson;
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

procedure TLspCompletionTypeFitTests.GenericExpectedTypeMarksNoTypes;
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

procedure TLspCompletionTypeFitTests.DerivedInterfaceFits;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'B := TI', 'B := TI');
  Assert.IsTrue(ItemNamed(mItems, 'TImpl').Fits);
end;

procedure TLspCompletionTypeFitTests.ManyTypesStayComplete;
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

procedure TLspCompletionTypeFitTests.EmptyPrefixOffersImportedDescendant;
var
  mItem: TCompletionItem;
begin
  mItem := ItemNamed(TypeFitItems(FIndex, 'L := ', 'L := '), 'TSammlung');
  Assert.IsTrue(mItem.Fits);
  Assert.IsTrue(Length(mItem.AdditionalEdits) > 0, 'uses-Eintrag fehlt');
end;

procedure TLspCompletionTypeFitTests.AssignedTargetPutsCreateLast;
var
  mItems: TCompletionItems;
begin
  mItems := TypeFitItems(FIndex, 'L := TStringListe.Create; L := ', 'Create; L := ');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').Fits, 'belegt: passt');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').FitsLate, 'belegt');
  Assert.IsTrue(ItemNamed(mItems, 'TStringListe').FitsLoosely, 'belegt: lose');
  mItems := TypeFitItems(FIndex, 'L := TStringListe.Create; L.Free; L := ', 'Free; L := ');
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLate, 'Free');
  mItems := TypeFitItems(FIndex, 'L := TStringListe.Create; FreeAndNil(L); L := ', '(L); L := ');
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLate, 'FreeAndNil');
  mItems := TypeFitItems(FIndex, 'L := TStringListe.Create; L := nil; L := ', 'nil; L := ');
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLate, 'nil');
  mItems := TypeFitItems(FIndex, 'L := ', 'L := ');
  Assert.IsFalse(ItemNamed(mItems, 'TStringListe').FitsLate, 'ohne');
end;

procedure TLspCompletionTypeFitTests.AssignTargetDoesNotFit;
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

procedure TLspCompletionTypeFitTests.EmptyPrefixManyTypesKeepsDescendant;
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

{ TLspCompletionTypeFitTests }

procedure TLspCompletionTypeFitTests.Setup;
begin
  Prepare;
end;

procedure TLspCompletionTypeFitTests.TearDown;
begin
  Release;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCompletionTypeFitTests);

end.
