unit Atlas.IDE.Search.Query.Providers.Model.Tests;

// Tests des Vertrags IAtlasQueryModel (#1351): Der Provider reicht Antwort, Katalog, Vervollständigung und Anfragen
// aus dem Kern in Internals durch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasQueryModelServiceTests = class
  public
    [Test]
    procedure ReadsAnswerAndCatalog;
    [Test]
    procedure CompletesSavesAndBuildsRequests;
    /// <summary>group by (#3924): aufgeklappte Gruppen zeigen ihre Stellen.</summary>
    [Test]
    procedure ExpandsGroups;
    /// <summary>Namen aus der Symbolsuche, die hinter das Wort der Abfrage passen.</summary>
    [Test]
    procedure FiltersSymbolNames;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Search.Query.Contract,
  Atlas.IDE.Search.Query.Internals.Model.Tests,
  Atlas.IDE.Search.Query.Providers.Model;

{ TAtlasQueryModelServiceTests }

procedure TAtlasQueryModelServiceTests.ReadsAnswerAndCatalog;
var
  mModel: IAtlasQueryModel;
  mAnswer: TAtlasQueryAnswer;
  mCatalog: TAtlasQueryCatalog;
begin
  mModel := TAtlasQueryModel.Create;
  Assert.IsTrue(mModel.ParseAnswer(QuerySampleAnswer, mAnswer));
  Assert.AreEqual(Integer(3), Integer(Length(mAnswer.Rows)));
  Assert.IsFalse(mModel.ParseAnswer('kein json', mAnswer));
  Assert.IsTrue(mModel.ParseAnswer(QuerySampleAnswer, mAnswer));
  mModel.SortAnswer(mAnswer, 3, True);
  Assert.AreEqual('TA', mAnswer.Rows[0].Cells[0].Text, 'meiste Methoden zuerst');
  Assert.AreEqual('name;unit;line;methods;path;inferred', mModel.AnswerCsv(mAnswer).Split([sLineBreak])[0]);
  Assert.IsTrue(mModel.ParseCatalog(QuerySampleCatalog, mCatalog));
  Assert.AreEqual(Integer(2), Integer(Length(mCatalog.Entities)));
  Assert.IsFalse(mModel.ParseCatalog('[]', mCatalog));
end;

procedure TAtlasQueryModelServiceTests.CompletesSavesAndBuildsRequests;
var
  mModel: IAtlasQueryModel;
  mCatalog: TAtlasQueryCatalog;
  mSuggestions: TArray<TAtlasQuerySuggestion>;
  mStart: Integer;
  mPrefix, mPredicate: string;
  mQuery: TAtlasSavedQuery;
begin
  mModel := TAtlasQueryModel.Create;
  Assert.IsTrue(mModel.ParseCatalog(QuerySampleCatalog, mCatalog));
  mSuggestions := mModel.Suggest(mCatalog, 'cl', 2, mStart);
  Assert.AreEqual(1, Integer(Length(mSuggestions)));
  Assert.AreEqual('classes', mSuggestions[0].Text);
  Assert.AreEqual(0, mStart);
  Assert.IsTrue(mModel.SymbolPredicate('classes where implements IF', 27, mStart, mPrefix, mPredicate));
  Assert.AreEqual('implements', mPredicate);
  Assert.AreEqual('IF', mPrefix);
  Assert.AreEqual(25, mStart);
  Assert.IsTrue(mModel.ValidName('gross'));
  Assert.IsFalse(mModel.ValidName('gross klein'));
  mQuery := Default(TAtlasSavedQuery);
  mQuery.Name := 'leer';
  mQuery.Query := 'units where usedBy = 0';
  Assert.AreEqual('[{"name":"leer","query":"units where usedBy = 0","severity":"hint"}]',
    mModel.WithQuery('', mQuery, 'hint', ''));
  Assert.AreEqual('{"uri":"file:///P.dproj","query":"units","limit":5,"members":200,"format":"json"}',
    mModel.QueryParams('file:///P.dproj', 'units', 5));
  Assert.AreEqual('{"uri":"file:///P.dproj"}', mModel.CatalogParams('file:///P.dproj'));
end;

procedure TAtlasQueryModelServiceTests.ExpandsGroups;
var
  mModel: IAtlasQueryModel;
  mAnswer: TAtlasQueryAnswer;
begin
  mModel := TAtlasQueryModel.Create;
  Assert.IsTrue(mModel.ParseAnswer(QuerySampleGroups, mAnswer));
  Assert.AreEqual(3, Integer(Length(mModel.VisibleLines(mAnswer, nil))));
  Assert.AreEqual(4, Integer(Length(mModel.VisibleLines(mAnswer, [1]))));
end;

procedure TAtlasQueryModelServiceTests.FiltersSymbolNames;
var
  mModel: IAtlasQueryModel;
  mSymbols: TArray<TAtlasSymbol>;
begin
  mModel := TAtlasQueryModel.Create;
  SetLength(mSymbols, 2);
  mSymbols[0] := Default(TAtlasSymbol);
  mSymbols[0].Name := 'IWerkzeug';
  mSymbols[0].Kind := 11;
  mSymbols[1] := Default(TAtlasSymbol);
  mSymbols[1].Name := 'Rechne';
  mSymbols[1].Kind := 6;
  Assert.AreEqual('IWerkzeug', string.Join(',', mModel.SymbolNames('implements', mSymbols)));
  Assert.AreEqual('Rechne', string.Join(',', mModel.SymbolNames('calls', mSymbols)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryModelServiceTests);

end.
