unit Atlas.Common.Index.Meaning.Tests;

// Tests des Index der Suche nach Bedeutung (#2294): Gewichte der Felder, BM25-Rangfolge, Synonyme zählen je
// Wort einmal und schwächer, eindeutige Rangfolge bei Gleichstand, Dateien ersetzen und entfernen, Grenze.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Meaning;

type
  [TestFixture]
  TMeaningIndexTests = class
  private
    FIndex: TMeaningIndex;
    function Document(const AName, AText: string; AField: TMeaningField): TMeaningDocument;
    function Query(const ATerms: array of string): TArray<TMeaningQueryWord>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuilderWeightsFields;
    [Test]
    procedure NameOutranksComment;
    [Test]
    procedure RareTermsWeighMore;
    [Test]
    procedure SynonymCountsOnceAndWeaker;
    [Test]
    procedure TiesAreOrderedByName;
    [Test]
    procedure SetFileReplacesAndRemoveFileDeletes;
    [Test]
    procedure LimitCutsResults;
    [Test]
    procedure DocumentsWithoutMatchAreLeftOut;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Internals.Meaning.Terms;

{ TMeaningIndexTests }

procedure TMeaningIndexTests.Setup;
begin
  FIndex := TMeaningIndex.Create;
end;

procedure TMeaningIndexTests.TearDown;
begin
  FIndex.Free;
  FIndex := nil;
end;

function TMeaningIndexTests.Document(const AName, AText: string; AField: TMeaningField): TMeaningDocument;
var
  mBuilder: TMeaningDocumentBuilder;
begin
  mBuilder := TMeaningDocumentBuilder.Create;
  try
    mBuilder.Add(AField, AText);
    mBuilder.Add(TMeaningField.Context, 'Probe');
    Result := mBuilder.Finish(AName, TMeaningKind.Routine, 'Probe', 'Probe.pas', 0);
  finally
    mBuilder.Free;
  end;
end;

function TMeaningIndexTests.Query(const ATerms: array of string): TArray<TMeaningQueryWord>;
var
  mIndex: Integer;
begin
  // Erster Eintrag: Wort und Term, weitere: Synonyme davon.
  SetLength(Result, 1);
  Result[0].Word := ATerms[0];
  Result[0].Variants := nil;
  for mIndex := 0 to High(ATerms) do
  begin
    Result[0].Variants := Result[0].Variants + [ATerms[mIndex]];
  end;
end;

procedure TMeaningIndexTests.BuilderWeightsFields;
var
  mDocument: TMeaningDocument;
  mBuilder: TMeaningDocumentBuilder;
begin
  mBuilder := TMeaningDocumentBuilder.Create;
  try
    mBuilder.Add(TMeaningField.Name, 'Rabatt');
    mBuilder.Add(TMeaningField.Comment, 'Rabatt Preis');
    mDocument := mBuilder.Finish('Calc', TMeaningKind.Routine, 'U', 'U.pas', 4);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(TMeaningTerms.Stem('preis') + ' rabatt', string.Join(' ', mDocument.Terms));
  Assert.AreEqual(Double(4), Double(mDocument.Weights[1]), 'Name 3 + Kommentar 1');
  Assert.IsTrue(TMeaningField.Name in mDocument.Fields[1]);
  Assert.IsTrue(TMeaningField.Comment in mDocument.Fields[1]);
  Assert.IsFalse(TMeaningField.Doc in mDocument.Fields[1]);
  Assert.AreEqual(Double(5), Double(mDocument.Size));
end;

procedure TMeaningIndexTests.NameOutranksComment;
var
  mHits: TArray<TMeaningHit>;
begin
  FIndex.SetFile('a.pas', [Document('InComment', 'rabatt', TMeaningField.Comment),
    Document('InName', 'rabatt', TMeaningField.Name)]);
  mHits := FIndex.Search(Query(['rabatt']), 10);
  Assert.AreEqual(2, Integer(Length(mHits)));
  Assert.AreEqual('InName', mHits[0].Document.Name);
end;

procedure TMeaningIndexTests.RareTermsWeighMore;
var
  mHits: TArray<TMeaningHit>;
  mWords: TArray<TMeaningQueryWord>;
begin
  FIndex.SetFile('a.pas', [Document('Common1', 'load', TMeaningField.Name),
    Document('Common2', 'load', TMeaningField.Name), Document('Common3', 'load', TMeaningField.Name),
    Document('Rare', 'skonto', TMeaningField.Name)]);
  mWords := Query(['load']) + Query(['skonto']);
  mHits := FIndex.Search(mWords, 10);
  Assert.AreEqual('Rare', mHits[0].Document.Name);
end;

procedure TMeaningIndexTests.SynonymCountsOnceAndWeaker;
var
  mHits: TArray<TMeaningHit>;
begin
  FIndex.SetFile('a.pas', [Document('Direct', 'rabatt', TMeaningField.Name),
    Document('Both', 'nachlass discount', TMeaningField.Name), Document('Other', 'preis', TMeaningField.Name)]);
  mHits := FIndex.Search(Query(['rabatt', 'nachlass', 'discount']), 10);
  Assert.AreEqual(2, Integer(Length(mHits)));
  Assert.AreEqual('Direct', mHits[0].Document.Name, 'Synonym schwächer als das Wort selbst');
  Assert.AreEqual(1, Integer(Length(mHits[1].Matches)), 'zwei Synonyme zählen als ein Wort');
  Assert.IsTrue(mHits[1].Matches[0].Synonym);
  Assert.AreEqual('rabatt', mHits[1].Matches[0].Word);
end;

procedure TMeaningIndexTests.TiesAreOrderedByName;
var
  mHits: TArray<TMeaningHit>;
begin
  FIndex.SetFile('b.pas', [Document('Zeta', 'rabatt', TMeaningField.Name)]);
  FIndex.SetFile('a.pas', [Document('Alpha', 'rabatt', TMeaningField.Name)]);
  mHits := FIndex.Search(Query(['rabatt']), 10);
  Assert.AreEqual('Alpha', mHits[0].Document.Name);
  Assert.AreEqual('Zeta', mHits[1].Document.Name);
  Assert.AreEqual(mHits[0].Score, mHits[1].Score);
end;

procedure TMeaningIndexTests.SetFileReplacesAndRemoveFileDeletes;
begin
  FIndex.SetFile('a.pas', [Document('Old', 'rabatt', TMeaningField.Name)]);
  Assert.AreEqual(1, Integer(Length(FIndex.Search(Query(['rabatt']), 10))));
  FIndex.SetFile('a.pas', [Document('New', 'preis', TMeaningField.Name)]);
  Assert.AreEqual(0, Integer(Length(FIndex.Search(Query(['rabatt']), 10))));
  Assert.AreEqual(1, FIndex.DocumentCount);
  FIndex.RemoveFile('a.pas');
  Assert.AreEqual(0, FIndex.DocumentCount);
  Assert.IsFalse(FIndex.HasFile('a.pas'));
end;

procedure TMeaningIndexTests.LimitCutsResults;
begin
  FIndex.SetFile('a.pas', [Document('A', 'rabatt', TMeaningField.Name), Document('B', 'rabatt', TMeaningField.Name),
    Document('C', 'rabatt', TMeaningField.Name)]);
  Assert.AreEqual(2, Integer(Length(FIndex.Search(Query(['rabatt']), 2))));
end;

procedure TMeaningIndexTests.DocumentsWithoutMatchAreLeftOut;
begin
  FIndex.SetFile('a.pas', [Document('A', 'preis', TMeaningField.Name)]);
  Assert.AreEqual(0, Integer(Length(FIndex.Search(Query(['rabatt']), 10))));
end;

initialization
  TDUnitX.RegisterTestFixture(TMeaningIndexTests);

end.
