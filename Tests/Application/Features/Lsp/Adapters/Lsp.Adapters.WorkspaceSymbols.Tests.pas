unit Lsp.Adapters.WorkspaceSymbols.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TLspWorkspaceSymbolsTests = class
  private
    FIndex: ISymbolIndex;
    function Names(const AQuery: string): string; overload;
    function Names(const AQuery: string; AMax: Integer): string; overload;
    /// <summary>Treffer aus dem Namensindex der Bibliothek als „Unit.Name“, höchstens AMax.</summary>
    function LibraryHits(const AQuery: string; AMax: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RanksExactPrefixAndSubstring;
    [Test]
    procedure FindsAbbreviations;
    [Test]
    procedure IgnoresCase;
    [Test]
    procedure ListsRoutinesOnce;
    [Test]
    procedure LimitsResults;
    [Test]
    procedure EmptyQueryFindsNothing;
    [Test]
    procedure MapsKinds;
    [Test]
    procedure WritesSymbolInformation;
    /// <summary>Benannte Stellen (Lesezeichen, #306) nach Güte der Übereinstimmung, mit Unit aus dem Dateinamen.
    /// </summary>
    [Test]
    procedure SearchesPlaces;
    /// <summary>Lokale Routinen der Projekt-Units mit Unit und umgebender Routine als containerName.</summary>
    [Test]
    procedure FindsLocalRoutinesOfProjectUnits;
    /// <summary>#2610: "fn(…)" sucht nach Signatur; ein ungültiges Muster liefert nichts.</summary>
    [Test]
    procedure SearchesBySignature;
    /// <summary>#4020: Namen der Bibliotheks-Units nach Güte; Units aus dem Index und Überladungen nicht doppelt.
    /// </summary>
    [Test]
    procedure SearchesLibraryNames;
    /// <summary>#4020: Ein Zeichen, eine leere Anfrage und die Suche nach Signatur fragen die Bibliothek nicht.</summary>
    [Test]
    procedure ShortQueriesSkipLibrary;
    /// <summary>#4020: workspace/symbol nennt die Gruppe hinter den Symbolen, mit Kennzeichen und Stelle; auch bei
    /// voller Trefferliste bleibt ihr Platz.</summary>
    [Test]
    procedure AnswersLibraryGroupLast;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.LibraryNames,
  Atlas.Common.Index.Extractor,
  Lsp.Adapters.WorkspaceSymbols;

const
  cUnitKunden =
    'unit Kunden;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKunde = class'#10 +
    '    FName: string;'#10 +
    '    procedure Speichere;'#10 +
    '  end;'#10 +
    '  TKundenListe = class'#10 +
    '  end;'#10 +
    'function KundeLaden: TKunde;'#10 +
    'implementation'#10 +
    'procedure TKunde.Speichere;'#10 +
    'begin'#10 +
    'end;'#10 +
    'function KundeLaden: TKunde;'#10 +
    'begin'#10 +
    'end;'#10 +
    'var GroßKunde: TKunde;'#10 +
    'end.';

/// <summary>Name AName der Art AKind in Zeile ALine für den Namensindex der Bibliothek.</summary>
function LibraryName(const AName: string; AKind: TIndexSymbolKind; ALine: Integer): TLibraryName;
begin
  Result := Default(TLibraryName);
  Result.Name := AName;
  Result.Kind := AKind;
  Result.Line := ALine;
end;

/// <summary>Bibliotheks-Unit AUnitName unter C:\Lib mit ANames.</summary>
function LibraryUnit(const AUnitName: string; const ANames: TArray<TLibraryName>): TLibraryNameUnit;
begin
  Result := Default(TLibraryNameUnit);
  Result.UnitName := AUnitName;
  Result.FileName := 'C:\Lib\' + AUnitName + '.pas';
  Result.Names := ANames;
end;

/// <summary>Winapi.ShellAPI mit ShellExecute (zweimal) und SHELLEXECUTEINFO, Fremd mit TShellTool, dazu Kunden, das im
/// Index steht.</summary>
function SampleLibrary: TLibraryNames;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  SetLength(mUnits, 3);
  mUnits[0] := LibraryUnit('Fremd', TArray<TLibraryName>.Create(
    LibraryName('TShellTool', TIndexSymbolKind.ClassType, 3)));
  mUnits[1] := LibraryUnit('Winapi.ShellAPI', TArray<TLibraryName>.Create(
    LibraryName('SHELLEXECUTEINFO', TIndexSymbolKind.RecordType, 7),
    LibraryName('ShellExecute', TIndexSymbolKind.Routine, 11),
    LibraryName('ShellExecute', TIndexSymbolKind.Routine, 12)));
  mUnits[2] := LibraryUnit('Kunden', TArray<TLibraryName>.Create(
    LibraryName('ShellKunde', TIndexSymbolKind.Routine, 1)));
  Result := TLibraryNameIndex.Snapshot(mUnits);
end;

{ TLspWorkspaceSymbolsTests }

function TLspWorkspaceSymbolsTests.LibraryHits(const AQuery: string; AMax: Integer): string;
var
  mItem: TWorkspaceSymbol;
begin
  Result := '';
  for mItem in TLspWorkspaceSymbols.SearchLibrary(FIndex, SampleLibrary, AQuery, AMax, nil) do
  begin
    Assert.IsTrue(mItem.Library_);
    Result := Result + mItem.UnitName + '.' + mItem.Symbol.Name + ' ';
  end;
end;

procedure TLspWorkspaceSymbolsTests.SearchesLibraryNames;
begin
  Assert.AreEqual('Winapi.ShellAPI.ShellExecute Winapi.ShellAPI.SHELLEXECUTEINFO ', LibraryHits('ShellExecute', 10));
  Assert.AreEqual('Winapi.ShellAPI.ShellExecute ', LibraryHits('ShellExecute', 1));
  Assert.AreEqual('Fremd.TShellTool ', LibraryHits('TST', 10));
  Assert.AreEqual('', LibraryHits('ShellKunde', 10));
end;

procedure TLspWorkspaceSymbolsTests.ShortQueriesSkipLibrary;
begin
  Assert.AreEqual('', LibraryHits('', 10));
  Assert.AreEqual('', LibraryHits('s', 10));
  Assert.AreEqual('', LibraryHits('fn(shell)', 10));
  Assert.AreNotEqual('', LibraryHits('sh', 10));
end;

procedure TLspWorkspaceSymbolsTests.AnswersLibraryGroupLast;
var
  mSymbols: TLspWorkspaceSymbols;
  mDispatcher: TJsonRpcDispatcher;
  mRequest, mResponse: TJSONObject;
  mItems: TJSONArray;
  mText: string;
  mIndex: Integer;
begin
  mText := 'unit Viele;'#10'interface'#10;
  for mIndex := 1 to TLspWorkspaceSymbols.cMaxResults + 10 do
  begin
    mText := mText + 'procedure ShellViel' + IntToStr(mIndex) + ';'#10;
  end;
  FIndex.AddUnit(TIndexExtractor.ExtractText(mText + 'implementation'#10'end.', 'C:\P\Viele.pas', nil));
  mSymbols := TLspWorkspaceSymbols.Create(FIndex);
  mDispatcher := TJsonRpcDispatcher.Create;
  mRequest := nil;
  mResponse := nil;
  try
    mSymbols.LibraryNames :=
      function: TLibraryNames
      begin
        Result := SampleLibrary;
      end;
    mSymbols.Attach(mDispatcher);
    mRequest := TJSONObject.ParseJSONValue(
      '{"jsonrpc":"2.0","id":1,"method":"workspace/symbol","params":{"query":"shell"}}') as TJSONObject;
    mResponse := mDispatcher.DispatchMessage(mRequest);
    mItems := mResponse.GetValue<TJSONArray>('result');
    Assert.AreEqual(TLspWorkspaceSymbols.cMaxResults, Integer(mItems.Count));
    Assert.IsNull(TJSONObject(mItems.Items[196]).GetValue('atlasLibrary'));
    Assert.IsTrue(TJSONObject(mItems.Items[197]).GetValue<Boolean>('atlasLibrary'));
    Assert.AreEqual('ShellExecute', TJSONObject(mItems.Items[197]).GetValue<string>('name'));
    Assert.AreEqual('Winapi.ShellAPI', TJSONObject(mItems.Items[197]).GetValue<string>('containerName'));
    Assert.AreEqual(11, TJSONObject(mItems.Items[197]).GetValue<Integer>('location.range.start.line'));
  finally
    mResponse.Free;
    mRequest.Free;
    mDispatcher.Free;
    mSymbols.Free;
  end;
end;

function TLspWorkspaceSymbolsTests.Names(const AQuery: string): string;
begin
  Result := Names(AQuery, 100);
end;

function TLspWorkspaceSymbolsTests.Names(const AQuery: string; AMax: Integer): string;
var
  mItem: TWorkspaceSymbol;
begin
  Result := '';
  for mItem in TLspWorkspaceSymbols.Search(FIndex, AQuery, AMax) do
  begin
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + mItem.Symbol.Name;
  end;
end;

procedure TLspWorkspaceSymbolsTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitKunden, 'C:\P\Kunden.pas', nil));
end;

procedure TLspWorkspaceSymbolsTests.TearDown;
begin
  FIndex := nil;
end;

procedure TLspWorkspaceSymbolsTests.RanksExactPrefixAndSubstring;
begin
  // Exakt, dann Anfang, dann Teilstring.
  Assert.AreEqual('TKunde TKundenListe', Names('TKunde'));
  Assert.AreEqual('KundeLaden TKunde TKundenListe GroßKunde', Names('Kunde'));
end;

procedure TLspWorkspaceSymbolsTests.FindsAbbreviations;
begin
  // Großbuchstaben-Kürzel und Teilfolgen (#39).
  Assert.AreEqual('TKundenListe', Names('TKL'));
  Assert.AreEqual('TKundenListe', Names('tkl'));
  Assert.AreEqual('KundeLaden TKundenListe', Names('KL'));
end;

procedure TLspWorkspaceSymbolsTests.SearchesBySignature;
var
  mFound: TArray<TWorkspaceSymbol>;
begin
  mFound := TLspWorkspaceSymbols.Search(FIndex, 'fn(): TKunde', 10);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('KundeLaden', mFound[0].Symbol.Name);
  Assert.AreEqual('C:\P\Kunden.pas', mFound[0].FileName);
  Assert.AreEqual('KundeLaden Speichere', Names('fn()'));
  Assert.AreEqual('', Names('fn(string'));
end;

procedure TLspWorkspaceSymbolsTests.IgnoresCase;
begin
  Assert.AreEqual('Speichere', Names('speich'));
end;

procedure TLspWorkspaceSymbolsTests.ListsRoutinesOnce;
var
  mFound: TArray<TWorkspaceSymbol>;
begin
  mFound := TLspWorkspaceSymbols.Search(FIndex, 'Speichere', 10);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('TKunde', mFound[0].Symbol.Container);
  Assert.AreEqual(5, mFound[0].Symbol.SelectionRange.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(TLspWorkspaceSymbols.Search(FIndex, 'KundeLaden', 10))));
end;

procedure TLspWorkspaceSymbolsTests.LimitsResults;
begin
  Assert.AreEqual('TKunde', Names('TKunde', 1));
end;

procedure TLspWorkspaceSymbolsTests.EmptyQueryFindsNothing;
begin
  Assert.AreEqual('', Names('  '));
  Assert.AreEqual('', Names('Gibtsnicht'));
end;

procedure TLspWorkspaceSymbolsTests.MapsKinds;
begin
  Assert.AreEqual(5, TLspWorkspaceSymbols.LspKind(TIndexSymbolKind.ClassType));
  Assert.AreEqual(23, TLspWorkspaceSymbols.LspKind(TIndexSymbolKind.RecordType));
  Assert.AreEqual(6, TLspWorkspaceSymbols.LspKind(TIndexSymbolKind.Method));
  Assert.AreEqual(12, TLspWorkspaceSymbols.LspKind(TIndexSymbolKind.Routine));
end;

procedure TLspWorkspaceSymbolsTests.WritesSymbolInformation;
var
  mJson: TJSONArray;
  mSymbol: TJSONValue;
  mName, mContainer, mUri: string;
  mKind, mLine: Integer;
begin
  mJson := TLspWorkspaceSymbols.ToJson(TLspWorkspaceSymbols.Search(FIndex, 'Speichere', 10));
  try
    Assert.AreEqual(1, Integer(mJson.Count));
    // Werte erst in typisierte Variablen lesen: Json.Items[0].GetValue<T>
    // direkt als Argument von Assert.AreEqual übersetzt dcc64 (Delphi 13) nicht.
    mSymbol := mJson.Items[0];
    mName := mSymbol.GetValue<string>('name');
    mKind := mSymbol.GetValue<Integer>('kind');
    mContainer := mSymbol.GetValue<string>('containerName');
    mUri := mSymbol.GetValue<string>('location.uri');
    mLine := mSymbol.GetValue<Integer>('location.range.start.line');
    Assert.AreEqual('Speichere', mName);
    Assert.AreEqual(6, mKind);
    Assert.AreEqual('Kunden.TKunde', mContainer);
    Assert.AreEqual(TDocumentUris.FromPath('C:\P\Kunden.pas'), mUri);
    Assert.AreEqual(5, mLine);
  finally
    mJson.Free;
  end;
end;

procedure TLspWorkspaceSymbolsTests.FindsLocalRoutinesOfProjectUnits;
const
  cLokal = 'unit Lokal;'#10'interface'#10'implementation'#10'procedure Lade;'#10'  procedure PruefeKunde; begin end;'#10 +
    'begin'#10'  PruefeKunde;'#10'end;'#10'end.';
var
  mJson: TJSONArray;
  mContainer: string;
  mLine: Integer;
begin
  Assert.AreEqual('', Names('PruefeKunde'));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cLokal, 'C:\P\Lokal.pas', nil, nil, False, True));
  mJson := TLspWorkspaceSymbols.ToJson(TLspWorkspaceSymbols.Search(FIndex, 'PruefeKunde', 10));
  try
    Assert.AreEqual(1, Integer(mJson.Count));
    mContainer := mJson.Items[0].GetValue<string>('containerName');
    mLine := mJson.Items[0].GetValue<Integer>('location.range.start.line');
    Assert.AreEqual('Lokal.Lade', mContainer);
    Assert.AreEqual(4, mLine);
  finally
    mJson.Free;
  end;
end;

procedure TLspWorkspaceSymbolsTests.SearchesPlaces;
var
  mPlace: TWorkspacePlace;
  mFound: TArray<TWorkspaceSymbol>;
begin
  mPlace.Name := 'Abrechnung';
  mPlace.FileName := 'C:\P\Kasse.pas';
  mPlace.Range := TTextRange.Create(2, 0, 2, 23);
  mFound := TLspWorkspaceSymbols.SearchPlaces([mPlace], 'Abrechnung');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(mFound[0].Place);
  Assert.AreEqual('Kasse', mFound[0].UnitName);
  Assert.AreEqual(2, mFound[0].Symbol.Range.StartPos.Line);
  Assert.AreEqual(0, Integer(Length(TLspWorkspaceSymbols.SearchPlaces([mPlace], 'Lieferung'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspWorkspaceSymbolsTests);

end.
