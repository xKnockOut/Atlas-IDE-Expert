unit Lsp.Adapters.MeaningSearch.Tests;

// Tests des Befehls atlas.server.searchMeaning (#2294): Argumente, Antwort mit Grund und absoluter Stelle, eigene
// Synonyme je Datei, Frage ohne Inhalt, Dienst erst bei der ersten Frage.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.MeaningSearch;

type
  [TestFixture]
  TLspMeaningSearchTests = class
  private
    FIndex: ISymbolIndex;
    FTexts: TDictionary<string, string>;
    FReads: Integer;
    FSynonymUri: string;
    function NewSearch(const ASynonyms: TArray<string>): TLspMeaningSearch;
    function Run(ASearch: TLspMeaningSearch; const AArgument: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RequestReadsArguments;
    [Test]
    procedure AnswerCarriesPlaceAndReason;
    [Test]
    procedure OwnSynonymsPerFile;
    [Test]
    procedure QuestionWithoutWords;
    [Test]
    procedure ReadsUnitsOnlyWhenAsked;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Meaning.Service;

const
  cOrders =
    'unit uAuftrag;' + sLineBreak +
    'interface' + sLineBreak +
    'type' + sLineBreak +
    '  TAuftrag = class' + sLineBreak +
    '  public' + sLineBreak +
    '    /// <summary>Zieht die Preisminderung der Kundengruppe ab.</summary>' + sLineBreak +
    '    procedure NachlassAnwenden;' + sLineBreak +
    '  end;' + sLineBreak +
    'implementation' + sLineBreak +
    'procedure TAuftrag.NachlassAnwenden;' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    'end.' + sLineBreak;

{ TLspMeaningSearchTests }

procedure TLspMeaningSearchTests.Setup;
var
  mUnit: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  FReads := 0;
  FSynonymUri := '';
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'uAuftrag';
  mUnit.FileName := '/p/uAuftrag.pas';
  mUnit.Stamp := 1;
  FIndex.AddUnit(mUnit);
  FTexts.Add(mUnit.FileName, cOrders);
end;

procedure TLspMeaningSearchTests.TearDown;
begin
  FTexts.Free;
  FTexts := nil;
  FIndex := nil;
  FSynonymUri := '';
end;

function TLspMeaningSearchTests.NewSearch(const ASynonyms: TArray<string>): TLspMeaningSearch;
var
  mTexts: TDictionary<string, string>;
  mSelf: TLspMeaningSearchTests;
begin
  mTexts := FTexts;
  mSelf := Self;
  Result := TLspMeaningSearch.Create(FIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(mSelf.FReads);
      Result := mTexts.TryGetValue(AFileName, AText);
    end,
    function(AUri: string): TArray<string>
    begin
      mSelf.FSynonymUri := AUri;
      Result := ASynonyms;
    end);
end;

function TLspMeaningSearchTests.Run(ASearch: TLspMeaningSearch; const AArgument: string): string;
var
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue(AArgument));
    mAnswer := ASearch.Execute(mArguments);
    try
      Result := mAnswer.ToJSON([]);
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TLspMeaningSearchTests.RequestReadsArguments;
var
  mArguments: TJSONArray;
  mRequest: TLspMeaningRequest;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"query": "Rabatt", "limit": 500, "uri": "file:///p/a.pas"}'));
    mRequest := TLspMeaningRequest.From(mArguments);
    Assert.AreEqual('Rabatt', mRequest.Query);
    Assert.AreEqual(TMeaningSearchService.cMaxLimit, mRequest.Limit, 'auf die Grenze gekürzt');
    Assert.AreEqual('file:///p/a.pas', mRequest.Uri);
  finally
    mArguments.Free;
  end;
  mRequest := TLspMeaningRequest.From(nil);
  Assert.AreEqual('', mRequest.Query);
  Assert.AreEqual(TMeaningSearchService.cDefaultLimit, mRequest.Limit);
end;

procedure TLspMeaningSearchTests.AnswerCarriesPlaceAndReason;
var
  mSearch: TLspMeaningSearch;
  mAnswer: string;
begin
  mSearch := NewSearch(nil);
  try
    mAnswer := Run(mSearch, '{"query": "Wo wird der Nachlass angewendet?", "uri": "file:///p/x.pas"}');
  finally
    mSearch.Free;
  end;
  Assert.IsTrue(mAnswer.Contains('"name":"TAuftrag.NachlassAnwenden","kind":"routine","unit":"uAuftrag",' +
    '"file":"/p/uAuftrag.pas","line":9,"reason":"'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"units":1'), mAnswer);
  Assert.AreEqual('file:///p/x.pas', FSynonymUri);
end;

procedure TLspMeaningSearchTests.OwnSynonymsPerFile;
var
  mSearch: TLspMeaningSearch;
  mAnswer: string;
begin
  mSearch := NewSearch(nil);
  try
    mAnswer := Run(mSearch, '{"query": "Ermäßigung"}');
  finally
    mSearch.Free;
  end;
  Assert.IsFalse(mAnswer.Contains('NachlassAnwenden'), mAnswer);
  mSearch := NewSearch(TArray<string>.Create('ermäßigung=nachlass'));
  try
    mAnswer := Run(mSearch, '{"query": "Ermäßigung"}');
  finally
    mSearch.Free;
  end;
  Assert.IsTrue(mAnswer.Contains('NachlassAnwenden'), mAnswer);
end;

procedure TLspMeaningSearchTests.QuestionWithoutWords;
var
  mSearch: TLspMeaningSearch;
  mAnswer: string;
begin
  mSearch := NewSearch(nil);
  try
    mAnswer := Run(mSearch, '{"query": "wo wird der"}');
  finally
    mSearch.Free;
  end;
  Assert.IsTrue(mAnswer.Contains('"words":0'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"hits":[]'), mAnswer);
end;

procedure TLspMeaningSearchTests.ReadsUnitsOnlyWhenAsked;
var
  mSearch: TLspMeaningSearch;
begin
  mSearch := NewSearch(nil);
  try
    Assert.AreEqual(0, FReads, 'ohne Frage liest der Dienst nichts');
    Run(mSearch, '{"query": "Nachlass"}');
    Assert.AreEqual(1, FReads);
    Run(mSearch, '{"query": "Nachlass"}');
    Assert.AreEqual(1, FReads, 'unveränderte Units nicht neu');
  finally
    mSearch.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspMeaningSearchTests);

end.
