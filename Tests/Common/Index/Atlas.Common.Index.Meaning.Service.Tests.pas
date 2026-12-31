unit Atlas.Common.Index.Meaning.Service.Tests;

// Tests der Suche nach Bedeutung (#2294) über Dokumente, Dienst und Ausgabe: Dokumente je Routine und Typ mit
// Doku aus Klasse und interface, Strings und Kommentare im Rumpf; der Dienst liest nur geänderte Units neu,
// entfernt verschwundene, übergeht Bibliotheks-Units, nimmt eigene Synonyme; Text und JSON der Ausgabe.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Meaning,
  Atlas.Common.Index.Meaning.Service;

type
  [TestFixture]
  TMeaningServiceTests = class
  private
    FIndex: ISymbolIndex;
    FTexts: TDictionary<string, string>;
    FReads: Integer;
    FService: TMeaningSearchService;
    procedure AddUnit(const AName, AText: string; AStamp: Int64; ALibrary: Boolean = False);
    function DocumentsOf(const AText: string): TArray<TMeaningDocument>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DocumentsForRoutinesAndTypes;
    [Test]
    procedure MethodTakesDocFromClassDeclaration;
    [Test]
    procedure RoutineTakesDocFromInterface;
    [Test]
    procedure BodyStringsAndCommentsCount;
    [Test]
    procedure FindsRoutineBySynonym;
    [Test]
    procedure ReadsOnlyChangedUnits;
    [Test]
    procedure RemovesVanishedUnitsAndSkipsLibraries;
    [Test]
    procedure OwnSynonymsFromSettings;
    [Test]
    procedure QueryWordsDropStopWordsAndDuplicates;
    [Test]
    procedure TextReportShowsReasonAndPosition;
    [Test]
    procedure WordsShowSynonymsAsWritten;
    [Test]
    procedure TextReportWithoutWords;
    [Test]
    procedure JsonReportCarriesHits;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Internals.Meaning.Terms,
  Atlas.Common.Index.Meaning.Documents,
  Atlas.Common.Index.Meaning.Report,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

const
  cOrders =
    'unit uAuftrag;' + sLineBreak +
    'interface' + sLineBreak +
    'type' + sLineBreak +
    '  /// <summary>Ein Auftrag eines Kunden.</summary>' + sLineBreak +
    '  TAuftrag = class' + sLineBreak +
    '  public' + sLineBreak +
    '    /// <summary>Zieht die Preisminderung der Kundengruppe ab.</summary>' + sLineBreak +
    '    procedure NachlassAnwenden;' + sLineBreak +
    '  end;' + sLineBreak +
    '/// <summary>Druckt den Summenblock.</summary>' + sLineBreak +
    'procedure SummenBlock;' + sLineBreak +
    'implementation' + sLineBreak +
    'procedure TAuftrag.NachlassAnwenden;' + sLineBreak +
    'begin' + sLineBreak +
    '  // je Kundengruppe' + sLineBreak +
    'end;' + sLineBreak +
    'procedure SummenBlock;' + sLineBreak +
    'begin' + sLineBreak +
    '  Writeln(''Skonto: %s'');' + sLineBreak +
    'end;' + sLineBreak +
    'end.' + sLineBreak;

  cOther =
    'unit uLager;' + sLineBreak +
    'interface' + sLineBreak +
    'procedure Einlagern;' + sLineBreak +
    'implementation' + sLineBreak +
    'procedure Einlagern;' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    'end.' + sLineBreak;

{ TMeaningServiceTests }

procedure TMeaningServiceTests.Setup;
var
  mTexts: TDictionary<string, string>;
  mSelf: TMeaningServiceTests;
begin
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  FReads := 0;
  mTexts := FTexts;
  mSelf := Self;
  FService := TMeaningSearchService.Create(FIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(mSelf.FReads);
      Result := mTexts.TryGetValue(AFileName, AText);
    end);
end;

procedure TMeaningServiceTests.TearDown;
begin
  FService.Free;
  FService := nil;
  FTexts.Free;
  FTexts := nil;
  FIndex := nil;
end;

procedure TMeaningServiceTests.AddUnit(const AName, AText: string; AStamp: Int64; ALibrary: Boolean);
var
  mUnit: TUnitIndex;
begin
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := AName;
  mUnit.FileName := PathDelim + 'p' + PathDelim + AName + '.pas';
  mUnit.Stamp := AStamp;
  mUnit.Library_ := ALibrary;
  FIndex.AddUnit(mUnit);
  FTexts.AddOrSetValue(mUnit.FileName, AText);
end;

function TMeaningServiceTests.DocumentsOf(const AText: string): TArray<TMeaningDocument>;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TMeaningDocuments.Build(mTree, 'uAuftrag', PathDelim + 'p' + PathDelim + 'uAuftrag.pas');
  finally
    mTree.Free;
  end;
end;

function HasTerm(const ADocument: TMeaningDocument; const ATerm: string; AField: TMeaningField): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ADocument.Terms) do
  begin
    if ADocument.Terms[mIndex] = TMeaningTerms.Stem(ATerm) then
    begin
      Exit(AField in ADocument.Fields[mIndex]);
    end;
  end;
  Result := False;
end;

procedure TMeaningServiceTests.DocumentsForRoutinesAndTypes;
var
  mDocuments: TArray<TMeaningDocument>;
begin
  mDocuments := DocumentsOf(cOrders);
  Assert.AreEqual(3, Integer(Length(mDocuments)));
  Assert.AreEqual('TAuftrag', mDocuments[0].Name);
  Assert.AreEqual(Ord(TMeaningKind.TypeDecl), Ord(mDocuments[0].Kind));
  Assert.AreEqual('TAuftrag.NachlassAnwenden', mDocuments[1].Name);
  Assert.AreEqual(12, mDocuments[1].Line);
  Assert.AreEqual('SummenBlock', mDocuments[2].Name);
  Assert.IsTrue(HasTerm(mDocuments[0], 'kunden', TMeaningField.Doc));
  Assert.IsTrue(HasTerm(mDocuments[0], 'nachlass', TMeaningField.Context), 'Mitglieder als Zusammenhang');
end;

procedure TMeaningServiceTests.MethodTakesDocFromClassDeclaration;
var
  mDocuments: TArray<TMeaningDocument>;
begin
  mDocuments := DocumentsOf(cOrders);
  Assert.IsTrue(HasTerm(mDocuments[1], 'nachlass', TMeaningField.Name));
  Assert.IsTrue(HasTerm(mDocuments[1], 'preisminderung', TMeaningField.Doc));
  Assert.IsTrue(HasTerm(mDocuments[1], 'auftrag', TMeaningField.Context));
end;

procedure TMeaningServiceTests.RoutineTakesDocFromInterface;
begin
  Assert.IsTrue(HasTerm(DocumentsOf(cOrders)[2], 'druckt', TMeaningField.Doc));
end;

procedure TMeaningServiceTests.BodyStringsAndCommentsCount;
var
  mDocuments: TArray<TMeaningDocument>;
begin
  mDocuments := DocumentsOf(cOrders);
  Assert.IsTrue(HasTerm(mDocuments[2], 'skonto', TMeaningField.Text));
  Assert.IsTrue(HasTerm(mDocuments[1], 'kundengruppe', TMeaningField.Comment));
end;

procedure TMeaningServiceTests.FindsRoutineBySynonym;
var
  mResult: TMeaningResult;
begin
  AddUnit('uAuftrag', cOrders, 1);
  mResult := FService.Search('Wo wird der Nachlass angewendet?', 5, nil);
  Assert.IsTrue(Length(mResult.Hits) > 0);
  Assert.AreEqual('TAuftrag.NachlassAnwenden', mResult.Hits[0].Document.Name);
  Assert.AreEqual(3, mResult.Documents);
  Assert.AreEqual(1, mResult.Units);
end;

procedure TMeaningServiceTests.ReadsOnlyChangedUnits;
var
  mResult: TMeaningResult;
begin
  AddUnit('uAuftrag', cOrders, 1);
  AddUnit('uLager', cOther, 1);
  mResult := FService.Search('Nachlass', 5, nil);
  Assert.AreEqual(2, mResult.Updated);
  Assert.AreEqual(2, FReads);
  mResult := FService.Search('Nachlass', 5, nil);
  Assert.AreEqual(0, mResult.Updated);
  AddUnit('uLager', cOther, 2);
  mResult := FService.Search('Nachlass', 5, nil);
  Assert.AreEqual(1, mResult.Updated);
  Assert.AreEqual(3, FReads);
end;

procedure TMeaningServiceTests.RemovesVanishedUnitsAndSkipsLibraries;
var
  mResult: TMeaningResult;
begin
  AddUnit('uAuftrag', cOrders, 1);
  AddUnit('System.Lager', cOther, 1, True);
  mResult := FService.Search('Einlagern', 5, nil);
  Assert.AreEqual(1, mResult.Units, 'Bibliotheks-Unit zählt nicht');
  Assert.AreEqual(0, Integer(Length(mResult.Hits)));
  FIndex.RemoveFile(PathDelim + 'p' + PathDelim + 'uAuftrag.pas');
  mResult := FService.Search('Nachlass', 5, nil);
  Assert.AreEqual(0, mResult.Units);
  Assert.AreEqual(0, mResult.Documents);
end;

procedure TMeaningServiceTests.OwnSynonymsFromSettings;
var
  mResult: TMeaningResult;
begin
  AddUnit('uAuftrag', cOrders, 1);
  mResult := FService.Search('Rabatt', 5, nil);
  Assert.AreEqual(0, Integer(Length(mResult.Hits)), 'Rabatt steht nirgends');
  mResult := FService.Search('Rabatt', 5, TArray<string>.Create('rabatt=nachlass,skonto'));
  Assert.AreEqual(3, Integer(Length(mResult.Hits)), 'Name, Mitglied und String');
  Assert.IsTrue(mResult.Hits[0].Matches[0].Synonym);
end;

procedure TMeaningServiceTests.QueryWordsDropStopWordsAndDuplicates;
var
  mWords: TArray<TMeaningQueryWord>;
begin
  mWords := TMeaningSearchService.QueryWords('Wo wird der Rabatt, die Rabatte berechnet', nil);
  Assert.AreEqual(2, Integer(Length(mWords)));
  Assert.AreEqual('rabatt', mWords[0].Word);
  Assert.AreEqual('berechnet', mWords[1].Word);
  Assert.AreEqual(1, Integer(Length(mWords[0].Variants)));
  // Füllwörter aus der Auswertung (#2294): nach, beim.
  Assert.AreEqual(3, Integer(Length(TMeaningSearchService.QueryWords('Einrückung nach begin beim Laden', nil))));
end;

procedure TMeaningServiceTests.TextReportShowsReasonAndPosition;
var
  mSaved: TTextLanguage;
  mText: string;
begin
  AddUnit('uAuftrag', cOrders, 1);
  mSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  try
    mText := TMeaningReport.Text(FService.Search('Rabatt', 5, TArray<string>.Create('rabatt=nachlass')), PathDelim + 'p');
  finally
    TAtlasLocale.Use(mSaved);
  end;
  Assert.IsTrue(mText.StartsWith('Suche nach Bedeutung „Rabatt“ · 2 Treffer · 3 Dokumente in 1 Units'), mText);
  Assert.IsTrue(mText.Contains('Wörter: rabatt (≈ discount, nachlass)'), mText);
  Assert.IsTrue(mText.Contains('1. TAuftrag.NachlassAnwenden (Routine) – uAuftrag.pas:13 – Name: nachlass ≈ rabatt'),
    mText);
end;

procedure TMeaningServiceTests.WordsShowSynonymsAsWritten;
var
  mSynonyms: TMeaningSynonyms;
  mWords: TArray<TMeaningQueryWord>;
begin
  // Die Zeile „Wörter“ zeigt die Synonyme wie im Eintrag, nicht als Stamm (languag, str).
  mSynonyms := TMeaningSynonyms.Create;
  try
    mSynonyms.AddEntries(TArray<string>.Create('Sprache=language, locale'));
    mWords := TMeaningSearchService.QueryWords('Sprache', mSynonyms);
  finally
    mSynonyms.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mWords)));
  Assert.AreEqual(TMeaningTerms.Stem('language') + ' ' + TMeaningTerms.Stem('locale'),
    string.Join(' ', Copy(mWords[0].Variants, 1, MaxInt)));
  Assert.AreEqual('sprache language locale', string.Join(' ', mWords[0].Shown));
end;

procedure TMeaningServiceTests.TextReportWithoutWords;
var
  mSaved: TTextLanguage;
begin
  mSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  try
    Assert.AreEqual('Die Frage enthält keine Wörter mit Inhalt.',
      TMeaningReport.Text(FService.Search('wo ist der', 5, nil), ''));
  finally
    TAtlasLocale.Use(mSaved);
  end;
end;

procedure TMeaningServiceTests.JsonReportCarriesHits;
var
  mRoot, mHit: TJSONObject;
begin
  AddUnit('uAuftrag', cOrders, 1);
  mRoot := TJsonRead.ParseObject(TMeaningReport.Json(FService.Search('Skonto', 5, nil), PathDelim + 'p'));
  try
    Assert.AreEqual('Skonto', TJsonRead.Text(mRoot, 'query'));
    mHit := (mRoot.GetValue('hits') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('SummenBlock', TJsonRead.Text(mHit, 'name'));
    Assert.AreEqual('routine', TJsonRead.Text(mHit, 'kind'));
    Assert.AreEqual('uAuftrag.pas', TJsonRead.Text(mHit, 'file'));
    Assert.AreEqual(17, TJsonRead.Int(mHit, 'line'));
  finally
    mRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMeaningServiceTests);

end.
