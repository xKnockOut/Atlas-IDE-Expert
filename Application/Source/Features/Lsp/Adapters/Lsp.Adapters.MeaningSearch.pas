/// <summary>Befehl atlas.server.searchMeaning (#2294): Suche nach Bedeutung aus der Befehlspalette des Plugins („?“)
/// über TMeaningSearchService.</summary>
/// <remarks>
/// Die Suche selbst macht TMeaningSearchService (Stufe 1 ohne KI, BM25 über Namen, Doku, Kommentare und Strings); der
/// Dienst entsteht erst bei der ersten Frage, weil er alle Projekt-Units liest. Argument: {"query": "Wo wird der
/// Rabatt berechnet?", "limit": 20, "uri": "file:///…"}; uri wählt die Einstellungen (eigene Synonyme
/// navigation.meaningSynonyms). Antwort: {"query", "documents", "units", "words", "hits": [{"name", "kind", "unit",
/// "file", "line", "reason"}]} mit absoluten Dateinamen und Zeilen ab 0; "words" zählt die Wörter mit Inhalt (0: Frage
/// ohne Inhalt).</remarks>
unit Lsp.Adapters.MeaningSearch;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Meaning.Service,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Search;

type
  /// <summary>Argument von atlas.server.searchMeaning.</summary>
  TLspMeaningRequest = record
    Query: string;
    Limit: Integer;
    Uri: string;
    /// <summary>Aus dem ersten Argument; limit fehlt oder liegt außerhalb: Vorgabe bzw. Grenze des Dienstes.
    /// </summary>
    class function From(const AArguments: TJSONArray): TLspMeaningRequest; static;
  end;

  TLspMeaningSearch = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.searchMeaning';
  private
    FIndex: ISymbolIndex;
    FReadText: TDocumentReadText;
    FSynonyms: TLspMeaningSynonyms;
    FLock: TObject;
    FService: TMeaningSearchService;
    /// <summary>Dienst, bei der ersten Frage angelegt.</summary>
    function Service: TMeaningSearchService;
  public
    /// <summary>AIndex: Symbolindex der Projekt-Units; AReadText liest eine Datei; ASynonyms darf nil sein.
    /// </summary>
    constructor Create(const AIndex: ISymbolIndex; const AReadText: TDocumentReadText;
      const ASynonyms: TLspMeaningSynonyms);
    destructor Destroy; override;
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Führt den Befehl aus; das Ergebnis gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort auf AResult als JSON-Objekt (gehört dem Aufrufer).</summary>
    class function AnswerJson(const AResult: TMeaningResult): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Common.Index.Meaning,
  Atlas.Common.Index.Meaning.Report,
  Atlas.Text.Locked;

const
  cKinds: array[TMeaningKind] of string = ('routine', 'type');

{ TLspMeaningRequest }

class function TLspMeaningRequest.From(const AArguments: TJSONArray): TLspMeaningRequest;
var
  mObject: TJSONObject;
begin
  Result := Default(TLspMeaningRequest);
  Result.Limit := TMeaningSearchService.cDefaultLimit;
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AArguments.Items[0]);
  if not mObject.TryGetValue<string>('query', Result.Query) then
  begin
    Result.Query := '';
  end;
  if not mObject.TryGetValue<Integer>('limit', Result.Limit) or (Result.Limit < 1) then
  begin
    Result.Limit := TMeaningSearchService.cDefaultLimit;
  end;
  if Result.Limit > TMeaningSearchService.cMaxLimit then
  begin
    Result.Limit := TMeaningSearchService.cMaxLimit;
  end;
  if not mObject.TryGetValue<string>('uri', Result.Uri) then
  begin
    Result.Uri := '';
  end;
end;

{ TLspMeaningSearch }

constructor TLspMeaningSearch.Create(const AIndex: ISymbolIndex; const AReadText: TDocumentReadText;
  const ASynonyms: TLspMeaningSynonyms);
begin
  inherited Create;
  FIndex := AIndex;
  FReadText := AReadText;
  FSynonyms := ASynonyms;
  FLock := TAtlasSharedLock.New;
end;

destructor TLspMeaningSearch.Destroy;
begin
  FreeAndNil(FService);
  FreeAndNil(FLock);
  inherited;
end;

procedure TLspMeaningSearch.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspMeaningSearch.Service: TMeaningSearchService;
begin
  System.TMonitor.Enter(FLock);
  try
    if FService = nil then
    begin
      FService := TMeaningSearchService.Create(FIndex, FReadText);
    end;
    Result := FService;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TLspMeaningSearch.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TLspMeaningRequest;
  mSynonyms: TArray<string>;
begin
  mRequest := TLspMeaningRequest.From(AArguments);
  mSynonyms := nil;
  if Assigned(FSynonyms) then
  begin
    mSynonyms := FSynonyms(mRequest.Uri);
  end;
  Result := AnswerJson(Service.Search(mRequest.Query, mRequest.Limit, mSynonyms));
end;

class function TLspMeaningSearch.AnswerJson(const AResult: TMeaningResult): TJSONObject;
var
  mHits: TJSONArray;
  mHit: TMeaningHit;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('query', AResult.Query);
  Result.AddPair('documents', TJSONNumber.Create(AResult.Documents));
  Result.AddPair('units', TJSONNumber.Create(AResult.Units));
  Result.AddPair('words', TJSONNumber.Create(Length(AResult.Words)));
  mHits := TJSONArray.Create;
  Result.AddPair('hits', mHits);
  for mHit in AResult.Hits do
  begin
    mItem := TJSONObject.Create;
    mHits.AddElement(mItem);
    mItem.AddPair('name', mHit.Document.Name);
    mItem.AddPair('kind', cKinds[mHit.Document.Kind]);
    mItem.AddPair('unit', mHit.Document.UnitName);
    mItem.AddPair('file', mHit.Document.FileName);
    mItem.AddPair('line', TJSONNumber.Create(mHit.Document.Line));
    mItem.AddPair('reason', TMeaningReport.Reason(mHit, AResult.Words));
  end;
end;

end.
