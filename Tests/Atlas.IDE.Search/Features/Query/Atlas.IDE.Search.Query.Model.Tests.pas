unit Atlas.IDE.Search.Query.Model.Tests;

// Kern des Fensters „Atlas-Abfrage“ (#1351): Antwort lesen, sortieren mit
// eindeutigem Gleichstand, CSV wie der Server, Katalog, Vervollständigung,
// „Als Regel speichern …“ und Parameter der Anfragen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasQueryModelTests = class
  public
    [Test]
    procedure ParsesRowsAndCells;
    [Test]
    procedure ParsesErrorAndDisabled;
    [Test]
    procedure SortsNumbersTextAndTies;
    [Test]
    procedure CsvLikeServer;
    [Test]
    procedure ParsesCatalog;
    [Test]
    procedure CompletesEntitiesFieldsAndKeywords;
    [Test]
    procedure CompletesSymbolNamesAfterPredicates;
    [Test]
    procedure SymbolNamesFitPredicate;
    [Test]
    procedure SavedQueryReplacesSameName;
    [Test]
    procedure RequestParams;
    [Test]
    procedure BooleanCellsAsText;
    [Test]
    procedure RowWithoutObjectHasEmptyCells;
    [Test]
    procedure TiesBreakByCharacterThenServerOrder;
    [Test]
    procedure UnknownEntityIsNotFound;
    [Test]
    procedure ModelReadsAnswerAndCatalog;
    [Test]
    procedure ModelCompletesSavesAndBuildsRequests;
    /// <summary>group by (#3924): Stellen je Gruppe aus der Antwort, aufgeklappt hinter ihrer Zeile.</summary>
    [Test]
    procedure GroupsExpandToTheirMembers;
    /// <summary>Hat der Server die Stellen gekürzt, steht dahinter eine Zeile mit der Zahl der fehlenden.</summary>
    [Test]
    procedure ShortenedGroupsNameTheRest;
    /// <summary>Die aufgeklappte Gruppe bleibt nach dem Sortieren aufgeklappt.</summary>
    [Test]
    procedure ExpandedGroupsSurviveSorting;
  end;

/// <summary>Beispielantwort von atlas/query bzw. atlas/queryCatalog (auch für die Tests des Fensters).</summary>
function QuerySampleAnswer: string;
function QuerySampleCatalog: string;
/// <summary>Antwort auf group by mit den Stellen je Gruppe.</summary>
function QuerySampleGroups: string;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Search.Query.Model,
  Atlas.IDE.Search.Query.Contract;

const
  cAnswer = '{"enabled": true, "root": "C:\\P", "format": "json", "data": {"query": "classes where methods > 0", ' +
    '"entity": "classes", "columns": ["name", "unit", "line", "methods"], "total": 3, "truncated": true, ' +
    '"inferred": 1, "elapsedMs": 12, "rows": [' +
    '{"name": "TB", "container": "", "unit": "U", "path": "U.pas", "file": "C:\\P\\U.pas", "line": 9, ' +
      '"character": 3, "inferred": false, "values": {"name": "TB", "unit": "U", "line": 9, "methods": 2}},' +
    '{"name": "TA", "container": "", "unit": "U", "path": "U.pas", "file": "C:\\P\\U.pas", "line": 4, ' +
      '"character": 3, "inferred": true, "inferredDetail": "interface", "values": {"name": "TA", "unit": "U", ' +
      '"line": 4, "methods": 10}},' +
    '{"name": "TC;x", "container": "", "unit": "V", "path": "V.pas", "file": "C:\\P\\V.pas", "line": 1, ' +
      '"character": 1, "inferred": false, "values": {"name": "TC;x", "unit": "V", "line": 1, "methods": null}}]}}';

  cCatalog = '{"enabled": true, "catalog": {"entities": [' +
    '{"name": "units", "caption": "Units", "fields": [{"name": "name", "type": "Text", "description": "Name"}, ' +
      '{"name": "usedBy", "type": "Zahl", "description": "Verwender"}], "predicates": [{"name": "uses", ' +
      '"description": "bindet ein"}]},' +
    '{"name": "classes", "caption": "Klassen", "fields": [{"name": "name", "type": "Text", "description": "Name"}, ' +
      '{"name": "methods", "type": "Zahl", "description": "Methoden"}], "predicates": [{"name": "inherits", ' +
      '"description": "erbt"}, {"name": "has attribute", "description": "Attribut"}]}], ' +
    '"keywords": ["where", "and", "or", "not", "order", "by", "asc", "desc", "limit", "like"], ' +
    '"queries": [{"name": "gross", "query": "classes where methods > 40", "description": "Große Klassen", ' +
    '"failIfAny": true}]}}';

function QuerySampleGroups: string;
begin
  Result := '{"enabled": true, "data": {"query": "usages where symbol = TFoo group by pattern", ' +
    '"entity": "usages", "columns": ["pattern", "count", "example"], "total": 3, "truncated": false, ' +
    '"inferred": 0, "elapsedMs": 4, "rows": [' +
    '{"path": "A.pas", "file": "C:\\P\\A.pas", "line": 7, "character": 3, "values": {"pattern": "Create", ' +
      '"count": 3, "example": "F := TFoo.Create;"}, "members": [' +
      '{"path": "A.pas", "file": "C:\\P\\A.pas", "line": 7, "character": 3, "text": "F := TFoo.Create;"}, ' +
      '{"path": "B.pas", "file": "C:\\P\\B.pas", "line": 20, "character": 5, "text": "Use(TFoo.Create);"}]}, ' +
    '{"path": "C.pas", "file": "C:\\P\\C.pas", "line": 2, "character": 1, "values": {"pattern": "is", "count": 1, ' +
      '"example": "X is TFoo"}, "members": [{"path": "C.pas", "file": "C:\\P\\C.pas", "line": 2, "character": 1, ' +
      '"text": "X is TFoo"}]}, ' +
    '{"path": "D.pas", "file": "C:\\P\\D.pas", "line": 1, "character": 1, "values": {"pattern": "as", "count": 1, ' +
      '"example": "X as TFoo"}}]}}';
end;

function QuerySampleAnswer: string;
begin
  Result := cAnswer;
end;

function QuerySampleCatalog: string;
begin
  Result := cCatalog;
end;

function Names(const AAnswer: TAtlasQueryAnswer): string;
var
  mRow: TAtlasQueryRow;
begin
  Result := '';
  for mRow in AAnswer.Rows do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mRow.Cells[0].Text;
  end;
end;

function Texts(const ASuggestions: TArray<TAtlasQuerySuggestion>): string;
var
  mItem: TAtlasQuerySuggestion;
begin
  Result := '';
  for mItem in ASuggestions do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mItem.Text;
  end;
end;

function Catalog: TAtlasQueryCatalog;
begin
  Assert.IsTrue(TAtlasQueryCatalog.Parse(cCatalog, Result));
end;

{ TAtlasQueryModelTests }

procedure TAtlasQueryModelTests.ParsesRowsAndCells;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(cAnswer, mAnswer));
  Assert.IsTrue(mAnswer.Enabled);
  Assert.IsFalse(mAnswer.Failed);
  Assert.AreEqual('classes', mAnswer.Entity);
  Assert.AreEqual('name,unit,line,methods', string.Join(',', mAnswer.Columns));
  Assert.AreEqual(3, mAnswer.Total);
  Assert.IsTrue(mAnswer.Truncated);
  Assert.AreEqual(Int64(12), mAnswer.ElapsedMs);
  Assert.AreEqual(Integer(3), Integer(Length(mAnswer.Rows)));
  Assert.AreEqual('C:\P\U.pas', mAnswer.Rows[1].FileName);
  Assert.AreEqual(4, mAnswer.Rows[1].Line);
  Assert.IsTrue(mAnswer.Rows[1].Inferred);
  Assert.AreEqual('interface', mAnswer.Rows[1].InferredDetail);
  Assert.IsTrue(mAnswer.Rows[1].Cells[3].IsNumber);
  Assert.AreEqual(Int64(10), mAnswer.Rows[1].Cells[3].Number);
  Assert.IsFalse(mAnswer.Rows[2].Cells[3].HasValue);
  Assert.AreEqual(3, mAnswer.ColumnOf('METHODS'));
  Assert.IsFalse(TAtlasQueryAnswer.Parse('kein json', mAnswer));
end;

procedure TAtlasQueryModelTests.ParsesErrorAndDisabled;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse('{"enabled": true, "data": {"query": "classes where methds > 3", ' +
    '"error": {"message": "Unbekanntes Feld", "column": 15, "suggestion": "methods"}}}', mAnswer));
  Assert.IsTrue(mAnswer.Failed);
  Assert.AreEqual(15, mAnswer.ErrorColumn);
  Assert.AreEqual('methods', mAnswer.Suggestion);
  Assert.IsTrue(TAtlasQueryAnswer.Parse('{"enabled": false}', mAnswer));
  Assert.IsFalse(mAnswer.Enabled);
  Assert.IsFalse(mAnswer.Failed);
end;

procedure TAtlasQueryModelTests.SortsNumbersTextAndTies;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(cAnswer, mAnswer));
  // Zahl als Zahl (10 nach 2), ohne Wert zuletzt, auch absteigend.
  mAnswer.Sort(3, False);
  Assert.AreEqual('TB,TA,TC;x', Names(mAnswer));
  mAnswer.Sort(3, True);
  Assert.AreEqual('TA,TB,TC;x', Names(mAnswer));
  mAnswer.Sort(0, False);
  Assert.AreEqual('TA,TB,TC;x', Names(mAnswer));
  // Gleichstand in unit: nach Pfad, dann Zeile.
  mAnswer.Sort(1, True);
  Assert.AreEqual('TC;x,TA,TB', Names(mAnswer));
  mAnswer.Sort(1, False);
  Assert.AreEqual('TA,TB,TC;x', Names(mAnswer));
end;

procedure TAtlasQueryModelTests.CsvLikeServer;
var
  mAnswer: TAtlasQueryAnswer;
  mLines: TArray<string>;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(cAnswer, mAnswer));
  mLines := mAnswer.Csv.Split([sLineBreak]);
  Assert.AreEqual('name;unit;line;methods;path;inferred', mLines[0]);
  Assert.AreEqual('TB;U;9;2;U.pas;', mLines[1]);
  Assert.AreEqual('TA;U;4;10;U.pas;erschlossen', mLines[2]);
  Assert.AreEqual('"TC;x";V;1;;V.pas;', mLines[3]);
end;

procedure TAtlasQueryModelTests.ParsesCatalog;
var
  mCatalog: TAtlasQueryCatalog;
  mEntity: TAtlasQueryEntity;
  mSaved: TAtlasSavedQuery;
begin
  mCatalog := Catalog;
  Assert.IsTrue(mCatalog.Enabled);
  Assert.AreEqual(Integer(2), Integer(Length(mCatalog.Entities)));
  Assert.IsTrue(mCatalog.TryEntity('CLASSES', mEntity));
  Assert.AreEqual('Klassen', mEntity.Caption);
  Assert.AreEqual(Integer(2), Integer(Length(mEntity.Predicates)));
  Assert.IsTrue(mCatalog.TrySaved('Gross', mSaved));
  Assert.IsTrue(mSaved.FailIfAny);
  Assert.IsFalse(mCatalog.TrySaved('fehlt', mSaved));
end;

procedure TAtlasQueryModelTests.CompletesEntitiesFieldsAndKeywords;
var
  mStart: Integer;
begin
  Assert.AreEqual('units,classes,@gross', Texts(TAtlasQueryCompletion.Suggest(Catalog, '', 0, mStart)));
  Assert.AreEqual('classes', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'cl', 2, mStart)));
  Assert.AreEqual(0, mStart);
  Assert.AreEqual('where', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes w', 9, mStart)));
  Assert.AreEqual(8, mStart);
  Assert.AreEqual('name,methods,inherits,has attribute,not',
    Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes where ', 14, mStart)));
  Assert.AreEqual('methods', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes where me', 16, mStart)));
  Assert.AreEqual('=,<>,<,>,<=,>=,like,not like',
    Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes where methods ', 22, mStart)));
  Assert.AreEqual('', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes where methods > ', 24, mStart)));
  Assert.AreEqual('and,or,group,order,limit',
    Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes where methods > 4 ', 26, mStart)));
  Assert.AreEqual('by', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes order ', 14, mStart)));
  Assert.AreEqual('by', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes group ', 14, mStart)));
  Assert.AreEqual('name,methods', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes group by ', 17, mStart)));
  Assert.AreEqual('name,methods', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes order by ', 17, mStart)));
  // Hinter dem Feld einer Klausel folgt die nächste Klausel, kein Vergleich.
  Assert.AreEqual('order,limit',
    Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes group by methods ', 25, mStart)));
  Assert.AreEqual('asc,desc,limit',
    Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes order by methods ', 25, mStart)));
  // Nach group by sortiert order by nur nach dem Feld der Gruppe oder count.
  Assert.AreEqual('methods,count',
    Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes group by methods order by ', 34, mStart)));
  Assert.AreEqual('asc,desc,limit',
    Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes group by methods order by count ', 40, mStart)));
  // Text in Anführungszeichen zählt als ein Wert.
  Assert.AreEqual('and', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes where name like ''T a*'' a', 32,
    mStart)));
  // Mitten im Text: nur bis zur Schreibmarke.
  Assert.AreEqual('units', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'un where', 2, mStart)));
end;

procedure TAtlasQueryModelTests.CompletesSymbolNamesAfterPredicates;
var
  mStart: Integer;
  mPrefix, mPredicate: string;
begin
  Assert.IsTrue(TAtlasQueryCompletion.SymbolPredicate('classes where inherits TFo', 26, mStart, mPrefix, mPredicate));
  Assert.AreEqual('inherits', mPredicate);
  Assert.AreEqual('TFo', mPrefix);
  Assert.AreEqual(23, mStart);
  // Kein Vorschlag aus dem Katalog hinter inherits (dort steht ein Typ, keine Verknüpfung).
  Assert.AreEqual('', Texts(TAtlasQueryCompletion.Suggest(Catalog, 'classes where inherits ', 23, mStart)));
  Assert.IsTrue(TAtlasQueryCompletion.SymbolPredicate('classes where has attribute ', 28, mStart, mPrefix,
    mPredicate));
  Assert.AreEqual('attribute', mPredicate);
  Assert.AreEqual('', mPrefix);
  Assert.IsTrue(TAtlasQueryCompletion.SymbolPredicate('methods where calls Re', 22, mStart, mPrefix, mPredicate));
  Assert.AreEqual('calls', mPredicate);
  Assert.IsFalse(TAtlasQueryCompletion.SymbolPredicate('classes where methods > ', 24, mStart, mPrefix, mPredicate));
  Assert.IsFalse(TAtlasQueryCompletion.SymbolPredicate('uses', 4, mStart, mPrefix, mPredicate));
end;

function Symbol(const AName: string; AKind: Integer): TAtlasSymbol;
begin
  Result := Default(TAtlasSymbol);
  Result.Name := AName;
  Result.Kind := AKind;
end;

procedure TAtlasQueryModelTests.SymbolNamesFitPredicate;
var
  mSymbols: TArray<TAtlasSymbol>;
begin
  // Klasse, Interface, Methode, Routine, Attributklasse, Record.
  mSymbols := TArray<TAtlasSymbol>.Create(Symbol('TForm1', 5), Symbol('IWerkzeug', 11), Symbol('Rechne', 6),
    Symbol('Hilfe', 12), Symbol('WeakAttribute', 5), Symbol('TPunkt', 23));
  Assert.AreEqual('TForm1,IWerkzeug,WeakAttribute,TPunkt',
    string.Join(',', TAtlasQueryCompletion.SymbolNames('inherits', mSymbols)));
  Assert.AreEqual('IWerkzeug', string.Join(',', TAtlasQueryCompletion.SymbolNames('implements', mSymbols)));
  Assert.AreEqual('Rechne,Hilfe', string.Join(',', TAtlasQueryCompletion.SymbolNames('calls', mSymbols)));
  Assert.AreEqual('WeakAttribute', string.Join(',', TAtlasQueryCompletion.SymbolNames('attribute', mSymbols)));
  Assert.AreEqual(0, Integer(Length(TAtlasQueryCompletion.SymbolNames('uses', mSymbols))));
  // Nur im Namensindex der Bibliothek (#4020): Eine Abfrage fände den Namen nicht.
  mSymbols[0].Library_ := True;
  Assert.AreEqual('IWerkzeug,WeakAttribute,TPunkt',
    string.Join(',', TAtlasQueryCompletion.SymbolNames('inherits', mSymbols)));
end;

procedure TAtlasQueryModelTests.SavedQueryReplacesSameName;
var
  mQuery: TAtlasSavedQuery;
  mValue: TJSONValue;
  mList: TJSONArray;
begin
  Assert.IsTrue(TAtlasSavedQueries.ValidName('grosse-klassen.v2_a'));
  Assert.IsFalse(TAtlasSavedQueries.ValidName('mit leer'));
  Assert.IsFalse(TAtlasSavedQueries.ValidName(''));
  mQuery := Default(TAtlasSavedQuery);
  mQuery.Name := 'Gross';
  mQuery.Query := 'classes where methods > 50';
  mQuery.FailIfAny := True;
  mValue := TJSONObject.ParseJSONValue(TAtlasSavedQueries.WithQuery('[{"name": "a", "query": "q"}, ' +
    '{"name": "gross", "query": "alt"}]', mQuery, 'error', '{name} hat {methods} Methoden'));
  try
    mList := mValue as TJSONArray;
    Assert.AreEqual(2, Integer(mList.Count));
    Assert.AreEqual('a', (mList.Items[0] as TJSONObject).GetValue<string>('name'));
    Assert.AreEqual('classes where methods > 50', (mList.Items[1] as TJSONObject).GetValue<string>('query'));
    Assert.IsTrue((mList.Items[1] as TJSONObject).GetValue<Boolean>('failIfAny'));
    Assert.AreEqual('error', (mList.Items[1] as TJSONObject).GetValue<string>('severity'));
    Assert.AreEqual('{name} hat {methods} Methoden', (mList.Items[1] as TJSONObject).GetValue<string>('message'));
  finally
    mValue.Free;
  end;
  mQuery.FailIfAny := False;
  Assert.AreEqual('[{"name":"Gross","query":"classes where methods > 50"}]',
    TAtlasSavedQueries.WithQuery('', mQuery, '', ''));
end;

procedure TAtlasQueryModelTests.RequestParams;
begin
  Assert.AreEqual('{"uri":"file:///C:/P/A.dproj","query":"units where usedBy = 0","limit":500,"members":200,' +
    '"format":"json"}',
    TAtlasQueryRequest.Params('file:///C:/P/A.dproj', 'units where usedBy = 0', 500));
  Assert.AreEqual('{"uri":"file:///C:/P/A.dproj"}', TAtlasQueryRequest.CatalogParams('file:///C:/P/A.dproj'));
end;

procedure TAtlasQueryModelTests.BooleanCellsAsText;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse('{"enabled": true, "data": {"columns": ["abstract"], "rows": [' +
    '{"path": "A.pas", "values": {"abstract": true}}, {"path": "B.pas", "values": {"abstract": false}}]}}',
    mAnswer));
  Assert.AreEqual('ja', mAnswer.Rows[0].Cells[0].Text);
  Assert.AreEqual('nein', mAnswer.Rows[1].Cells[0].Text);
  Assert.IsTrue(mAnswer.Rows[1].Cells[0].HasValue, 'false ist ein Wert');
  Assert.IsFalse(mAnswer.Rows[1].Cells[0].IsNumber);
end;

procedure TAtlasQueryModelTests.RowWithoutObjectHasEmptyCells;
var
  mAnswer: TAtlasQueryAnswer;
  mLines: TArray<string>;
begin
  // Eine Zeile, die kein Objekt ist, bleibt leer, verschiebt aber keine Spalten der CSV.
  Assert.IsTrue(TAtlasQueryAnswer.Parse('{"enabled": true, "data": {"columns": ["name", "line"], "rows": [42, ' +
    '{"path": "A.pas", "values": {"name": "TA", "line": 3}}]}}', mAnswer));
  Assert.AreEqual(Integer(2), Integer(Length(mAnswer.Rows)));
  Assert.AreEqual(Integer(0), Integer(Length(mAnswer.Rows[0].Cells)));
  Assert.AreEqual('', mAnswer.Rows[0].Path);
  mLines := mAnswer.Csv.Split([sLineBreak]);
  Assert.AreEqual(';;;', mLines[1]);
  Assert.AreEqual('TA;3;A.pas;', mLines[2]);
end;

procedure TAtlasQueryModelTests.TiesBreakByCharacterThenServerOrder;
var
  mAnswer: TAtlasQueryAnswer;
begin
  // Gleicher Wert, Pfad und Zeile: erst die Spalte, dann die Reihenfolge des Servers entscheidet.
  Assert.IsTrue(TAtlasQueryAnswer.Parse('{"enabled": true, "data": {"columns": ["name", "kind"], "rows": [' +
    '{"path": "U.pas", "line": 5, "character": 9, "values": {"name": "B", "kind": "x"}}, ' +
    '{"path": "U.pas", "line": 5, "character": 2, "values": {"name": "C", "kind": "x"}}, ' +
    '{"path": "U.pas", "line": 5, "character": 2, "values": {"name": "A", "kind": "x"}}]}}', mAnswer));
  // Erst nach Namen, damit A vor C steht: Die Reihenfolge des Servers muss C wieder nach vorn holen.
  mAnswer.Sort(0, False);
  Assert.AreEqual('A,B,C', Names(mAnswer));
  mAnswer.Sort(1, False);
  Assert.AreEqual('C,A,B', Names(mAnswer));
  mAnswer.Sort(1, True);
  Assert.AreEqual('C,A,B', Names(mAnswer), 'Gleichstand bleibt aufsteigend nach Ort');
end;

procedure TAtlasQueryModelTests.UnknownEntityIsNotFound;
var
  mEntity: TAtlasQueryEntity;
begin
  Assert.IsFalse(Catalog.TryEntity('methods', mEntity));
  Assert.AreEqual('', mEntity.Name);
  Assert.AreEqual(Integer(0), Integer(Length(mEntity.Fields)));
end;

procedure TAtlasQueryModelTests.ModelReadsAnswerAndCatalog;
var
  mModel: IAtlasQueryModel;
  mAnswer: TAtlasQueryAnswer;
  mCatalog: TAtlasQueryCatalog;
begin
  mModel := TAtlasQueryModel.Create;
  Assert.IsTrue(mModel.ParseAnswer(cAnswer, mAnswer));
  Assert.AreEqual(Integer(3), Integer(Length(mAnswer.Rows)));
  Assert.IsFalse(mModel.ParseAnswer('kein json', mAnswer));
  Assert.IsTrue(mModel.ParseAnswer(cAnswer, mAnswer));
  mModel.SortAnswer(mAnswer, 3, True);
  Assert.AreEqual('TA,TB,TC;x', Names(mAnswer));
  Assert.AreEqual('name;unit;line;methods;path;inferred', mModel.AnswerCsv(mAnswer).Split([sLineBreak])[0]);
  Assert.IsTrue(mModel.ParseCatalog(cCatalog, mCatalog));
  Assert.AreEqual(Integer(2), Integer(Length(mCatalog.Entities)));
  Assert.IsFalse(mModel.ParseCatalog('[]', mCatalog));
end;

procedure TAtlasQueryModelTests.ModelCompletesSavesAndBuildsRequests;
var
  mModel: IAtlasQueryModel;
  mStart: Integer;
  mPrefix, mPredicate: string;
  mQuery: TAtlasSavedQuery;
begin
  mModel := TAtlasQueryModel.Create;
  Assert.AreEqual('classes', Texts(mModel.Suggest(Catalog, 'cl', 2, mStart)));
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

/// <summary>Gezeigte Zeilen als „Treffer:Stelle“, dahinter + (aufgeklappt) und die Zahl der fehlenden.</summary>
function LineTexts(const ALines: TArray<TAtlasQueryLine>): string;
var
  mLine: TAtlasQueryLine;
begin
  Result := '';
  for mLine in ALines do
  begin
    Result := Result + Format('%d:%d', [mLine.Row, mLine.Member]);
    if mLine.Expanded then
    begin
      Result := Result + '+';
    end;
    if mLine.Hidden > 0 then
    begin
      Result := Result + Format('(%d)', [mLine.Hidden]);
    end;
    Result := Result + ' ';
  end;
end;

procedure TAtlasQueryModelTests.GroupsExpandToTheirMembers;
var
  mModel: IAtlasQueryModel;
  mAnswer: TAtlasQueryAnswer;
begin
  mModel := TAtlasQueryModel.Create;
  Assert.IsTrue(mModel.ParseAnswer(QuerySampleGroups, mAnswer));
  Assert.AreEqual(2, Integer(Length(mAnswer.Rows[0].Members)));
  Assert.AreEqual('C:\P\B.pas', mAnswer.Rows[0].Members[1].FileName);
  Assert.AreEqual('B.pas', mAnswer.Rows[0].Members[1].Path);
  Assert.AreEqual(20, mAnswer.Rows[0].Members[1].Line);
  Assert.AreEqual(5, mAnswer.Rows[0].Members[1].Character);
  Assert.AreEqual('Use(TFoo.Create);', mAnswer.Rows[0].Members[1].Text);
  Assert.AreEqual(0, Integer(Length(mAnswer.Rows[2].Members)));
  Assert.AreEqual('0:-1 1:-1 2:-1 ', LineTexts(mModel.VisibleLines(mAnswer, nil)));
  Assert.AreEqual('0:-1 1:-1+ 1:0+ 2:-1 ', LineTexts(mModel.VisibleLines(mAnswer, [1])));
end;

procedure TAtlasQueryModelTests.ShortenedGroupsNameTheRest;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(QuerySampleGroups, mAnswer));
  Assert.AreEqual('0:-1+ 0:0+ 0:1+ 0:2+(1) 1:-1 2:-1 ', LineTexts(mAnswer.Lines([0])));
end;

procedure TAtlasQueryModelTests.ExpandedGroupsSurviveSorting;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(QuerySampleGroups, mAnswer));
  mAnswer.Sort(0, True);
  Assert.AreEqual('is,Create,as', Names(mAnswer));
  Assert.AreEqual('0:-1+ 0:0+ 1:-1 2:-1 ', LineTexts(mAnswer.Lines([1])));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryModelTests);

end.
