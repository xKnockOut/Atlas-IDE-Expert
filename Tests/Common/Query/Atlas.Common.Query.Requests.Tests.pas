unit Atlas.Common.Query.Requests.Tests;

// atlas/query, atlas/queryCatalog und Befehl atlas.query (#1351) sowie Aufrufer
// und Aufgerufene über die Aufrufhierarchie (TQueryRequests.Calls).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TQueryRequestsTests = class
  public
    [Test]
    procedure RequestAnswersJsonRows;
    [Test]
    procedure RequestReportsErrorWithColumn;
    /// <summary>"members" liefert bei group by die Stellen je Gruppe, ohne die Angabe keine (#3924).</summary>
    [Test]
    procedure RequestMembersListGroupedPlaces;
    [Test]
    procedure DisabledAnswersEnabledFalse;
    [Test]
    procedure TextFormatsAndInvalidFormat;
    [Test]
    procedure CatalogListsEntitiesAndSavedQueries;
    [Test]
    procedure CommandTakesUriAndOptions;
    [Test]
    procedure CallsFromCallHierarchy;
    /// <summary>tested mit der echten Aufrufhierarchie: Aufrufer in einer Testunit zählen, andere nicht.</summary>
    [Test]
    procedure TestedFromCallHierarchy;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Service,
  Atlas.Common.Query.Engine,
  Atlas.Common.Query.Engine.Tests,
  Atlas.Common.Query.Requests,
  Atlas.Common.Semantics.References.Settings;

const
  cHauptFile = 'C:\W\Haupt.pas';
  cWerkzeugFile = 'C:\W\Werkzeug.pas';

  cWerkzeug =
    'unit Werkzeug;'#10 +
    'interface'#10 +
    'procedure Rechne;'#10 +
    'implementation'#10 +
    'procedure Rechne;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Werkzeug;'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '    procedure Bar;'#10 +
    '    procedure Baz;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TFoo.Bar;'#10 +
    'begin'#10 +
    '  Rechne;'#10 +
    '  Baz;'#10 +
    '  Rechne;'#10 +
    'end;'#10 +
    'procedure TFoo.Baz;'#10 +
    'begin'#10 +
    '  Rechne;'#10 +
    'end;'#10 +
    'end.';

  cPruefungFile = 'C:\W\Haupt.Tests.pas';
  cPruefung =
    'unit Haupt.Tests;'#10 +
    'interface'#10 +
    'uses DUnitX.TestFramework;'#10 +
    'procedure Pruefe;'#10 +
    'implementation'#10 +
    'uses Haupt;'#10 +
    'procedure Pruefe;'#10 +
    'var'#10 +
    '  mFoo: TFoo;'#10 +
    'begin'#10 +
    '  mFoo := TFoo.Create;'#10 +
    '  mFoo.Bar;'#10 +
    'end;'#10 +
    'end.';

function NewQuery(const ASettingsJson: string): TQueryRequests;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.Parse(ASettingsJson, mIssues);
  Result := TQueryRequests.Create(
    TCodeQueryService.Create(
      function(out ASource: TQuerySource): Boolean
      begin
        ASource := QueryTestSource;
        Result := True;
      end),
    function(const AFileName: string; out ASettings: TServerSettings; out ARoot: string): Boolean
    begin
      ASettings := mSettings;
      ARoot := 'C:\P';
      Result := True;
    end);
end;

function Params(const AJson: string): TJSONValue;
begin
  Result := TJSONObject.ParseJSONValue(AJson);
end;

function Ask(AQuery: TQueryRequests; const AJson: string): TJSONObject;
var
  mParams: TJSONValue;
begin
  mParams := Params(AJson);
  try
    Result := AQuery.Request(mParams, nil) as TJSONObject;
  finally
    mParams.Free;
  end;
end;

{ TQueryRequestsTests }

procedure TQueryRequestsTests.RequestAnswersJsonRows;
var
  mQuery: TQueryRequests;
  mAnswer: TJSONObject;
  mRows: TJSONArray;
begin
  mQuery := NewQuery('{}');
  try
    mAnswer := Ask(mQuery, '{"query": "classes where methods > 0 order by name", "limit": 1}');
    try
      Assert.IsTrue(mAnswer.GetValue<Boolean>('enabled'));
      Assert.AreEqual('C:\P', mAnswer.GetValue<string>('root'));
      Assert.AreEqual('json', mAnswer.GetValue<string>('format'));
      mRows := mAnswer.GetValue<TJSONArray>('data.rows');
      Assert.AreEqual(1, Integer(mRows.Count));
      Assert.AreEqual('TBasis', (mRows.Items[0] as TJSONObject).GetValue<string>('name'));
      Assert.IsTrue(mAnswer.GetValue<Integer>('data.total') > 1);
      Assert.IsTrue(mAnswer.GetValue<Boolean>('data.truncated'));
    finally
      mAnswer.Free;
    end;
  finally
    mQuery.Free;
  end;
end;

procedure TQueryRequestsTests.RequestReportsErrorWithColumn;
var
  mQuery: TQueryRequests;
  mAnswer: TJSONObject;
begin
  mQuery := NewQuery('{}');
  try
    mAnswer := Ask(mQuery, '{"query": "classes where methds > 3"}');
    try
      Assert.AreEqual(15, mAnswer.GetValue<Integer>('data.error.column'));
      Assert.AreEqual('methods', mAnswer.GetValue<string>('data.error.suggestion'));
    finally
      mAnswer.Free;
    end;
  finally
    mQuery.Free;
  end;
end;

procedure TQueryRequestsTests.RequestMembersListGroupedPlaces;
const
  cQuery = '{"query": "classes group by unit"%s}';
var
  mQuery: TQueryRequests;
  mAnswer, mRow, mMember: TJSONObject;
begin
  mQuery := NewQuery('{}');
  try
    mAnswer := Ask(mQuery, Format(cQuery, [', "members": 1']));
    try
      mRow := mAnswer.GetValue<TJSONArray>('data.rows').Items[0] as TJSONObject;
      Assert.AreEqual(1, Integer(mRow.GetValue<TJSONArray>('members').Count));
      mMember := mRow.GetValue<TJSONArray>('members').Items[0] as TJSONObject;
      Assert.AreEqual(mRow.GetValue<string>('path'), mMember.GetValue<string>('path'));
      Assert.AreEqual(mRow.GetValue<Integer>('line'), mMember.GetValue<Integer>('line'));
      Assert.AreEqual(mRow.GetValue<string>('values.example'), mMember.GetValue<string>('text'));
    finally
      mAnswer.Free;
    end;
    // Dieselbe Abfrage ohne members kommt nicht aus dem Speicher der ersten.
    mAnswer := Ask(mQuery, Format(cQuery, ['']));
    try
      mRow := mAnswer.GetValue<TJSONArray>('data.rows').Items[0] as TJSONObject;
      Assert.IsNull(mRow.GetValue('members'));
    finally
      mAnswer.Free;
    end;
  finally
    mQuery.Free;
  end;
end;

procedure TQueryRequestsTests.DisabledAnswersEnabledFalse;
var
  mQuery: TQueryRequests;
  mAnswer: TJSONObject;
  mValue: TJSONValue;
begin
  mQuery := NewQuery('{"query": {"enabled": false}}');
  try
    mAnswer := Ask(mQuery, '{"query": "classes where methods > 0"}');
    try
      Assert.IsFalse(mAnswer.GetValue<Boolean>('enabled'));
      Assert.IsNull(mAnswer.GetValue('data'));
    finally
      mAnswer.Free;
    end;
    mValue := mQuery.Catalog(nil);
    try
      Assert.IsFalse((mValue as TJSONObject).GetValue<Boolean>('enabled'));
      Assert.IsNull((mValue as TJSONObject).GetValue('catalog'));
    finally
      mValue.Free;
    end;
  finally
    mQuery.Free;
  end;
end;

procedure TQueryRequestsTests.TextFormatsAndInvalidFormat;
var
  mQuery: TQueryRequests;
  mAnswer: TJSONObject;
  mRaised: Boolean;
begin
  mQuery := NewQuery('{}');
  try
    mAnswer := Ask(mQuery, '{"query": "classes where name = TBasis", "format": "csv"}');
    try
      Assert.AreEqual('csv', mAnswer.GetValue<string>('format'));
      Assert.IsTrue(mAnswer.GetValue<string>('text').StartsWith('name;unit;line;path;inferred'),
        mAnswer.GetValue<string>('text'));
    finally
      mAnswer.Free;
    end;
    mRaised := False;
    try
      Ask(mQuery, '{"query": "classes where name = TBasis", "format": "sarif"}').Free;
    except
      on E: EJsonRpcError do
        mRaised := True;
    end;
    Assert.IsTrue(mRaised);
  finally
    mQuery.Free;
  end;
end;

procedure TQueryRequestsTests.CatalogListsEntitiesAndSavedQueries;
var
  mQuery: TQueryRequests;
  mValue: TJSONValue;
  mCatalog: TJSONObject;
  mEntities, mQueries: TJSONArray;
begin
  mQuery := NewQuery('{"queries": [{"name": "gross", "query": "classes where methods > 40", ' +
    '"description": "Große Klassen"}]}');
  try
    mValue := mQuery.Catalog(nil);
    try
      mCatalog := (mValue as TJSONObject).GetValue<TJSONObject>('catalog');
      mEntities := mCatalog.GetValue<TJSONArray>('entities');
      // Neun Mengen aus #1351 und usages (#3924).
      Assert.AreEqual(10, Integer(mEntities.Count));
      Assert.AreEqual('units', (mEntities.Items[0] as TJSONObject).GetValue<string>('name'));
      Assert.IsTrue((mEntities.Items[0] as TJSONObject).GetValue<TJSONArray>('fields').Count > 3);
      mQueries := mCatalog.GetValue<TJSONArray>('queries');
      Assert.AreEqual(1, Integer(mQueries.Count));
      Assert.AreEqual('Große Klassen', (mQueries.Items[0] as TJSONObject).GetValue<string>('description'));
      Assert.IsTrue(mCatalog.GetValue<TJSONArray>('keywords').Count > 5);
    finally
      mValue.Free;
    end;
  finally
    mQuery.Free;
  end;
end;

procedure TQueryRequestsTests.CommandTakesUriAndOptions;
var
  mQuery: TQueryRequests;
  mArguments: TJSONValue;
  mAnswer: TJSONValue;
begin
  mQuery := NewQuery('{}');
  try
    mArguments := TJSONObject.ParseJSONValue('["file:///C:/P/Main.pas", {"query": "forms where components > 0", ' +
      '"format": "text"}]');
    try
      mAnswer := mQuery.Execute(mArguments as TJSONArray);
      try
        Assert.IsTrue((mAnswer as TJSONObject).GetValue<string>('text').Contains('TMainForm'));
      finally
        mAnswer.Free;
      end;
    finally
      mArguments.Free;
    end;
  finally
    mQuery.Free;
  end;
end;

function ReadWorkFile(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, cHauptFile) then
  begin
    AText := cHaupt;
  end
  else if SameText(AFileName, cWerkzeugFile) then
  begin
    AText := cWerkzeug;
  end
  else if SameText(AFileName, cPruefungFile) then
  begin
    AText := cPruefung;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>Quelle mit den Units AFiles im Index und der echten Aufrufhierarchie.</summary>
function WorkSource(const AFiles: TArray<string>): TQuerySource;
var
  mFile, mText: string;
begin
  Result := Default(TQuerySource);
  Result.Index := TSymbolIndex.Create;
  for mFile in AFiles do
  begin
    ReadWorkFile(mFile, mText);
    Result.Index.AddUnit(TIndexExtractor.ExtractText(mText, mFile, nil));
  end;
  Result.Root := 'C:\W';
  Result.ReadText := ReadWorkFile;
  Result.Calls := TQueryRequests.Calls(Result.Index, nil, nil, AFiles, ReadWorkFile, nil, TReferenceSettings.Default);
end;

procedure TQueryRequestsTests.CallsFromCallHierarchy;
var
  mSource: TQuerySource;
  mResult: TQueryResult;
begin
  mSource := WorkSource(TArray<string>.Create(cHauptFile, cWerkzeugFile));
  // Rechne wird von TFoo.Bar und TFoo.Baz aufgerufen; TFoo.Bar ruft Rechne und Baz.
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create('routines where callers = 2', 0), nil);
  Assert.AreEqual('Rechne', RowNames(mResult));
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create('methods where callees = 2', 0), nil);
  Assert.AreEqual('TFoo.Bar', RowNames(mResult));
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create('methods where calls Rechne order by name', 0), nil);
  Assert.AreEqual('TFoo.Bar,TFoo.Baz', RowNames(mResult));
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create('methods where callers = 0', 0), nil);
  Assert.AreEqual('TFoo.Bar', RowNames(mResult));
end;

procedure TQueryRequestsTests.TestedFromCallHierarchy;
var
  mSource: TQuerySource;
  mResult: TQueryResult;
begin
  // TFoo.Bar (Zeilen 12 und 14) ruft die Testunit auf, TFoo.Baz (Zeile 18) nur TFoo.Bar.
  mSource := WorkSource(TArray<string>.Create(cHauptFile, cWerkzeugFile, cPruefungFile));
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create('usages where symbol = Rechne and tested = true', 0),
    nil);
  Assert.IsFalse(mResult.Failed, mResult.Error);
  Assert.AreEqual(2, mResult.Total);
  mResult := TCodeQueryEngine.Run(mSource, TQueryRequest.Create('usages where symbol = Rechne and tested = false', 0),
    nil);
  Assert.AreEqual(1, mResult.Total);
  Assert.AreEqual(17, mResult.Rows[0].Range.StartPos.Line);
end;

initialization
  TDUnitX.RegisterTestFixture(TQueryRequestsTests);

end.
