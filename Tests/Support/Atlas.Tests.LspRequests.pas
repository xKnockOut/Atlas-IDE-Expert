unit Atlas.Tests.LspRequests;

// Testhilfe: Anfragen eines LSP-Features über den Dispatcher stellen, mit eigenem Dokumentspeicher, Index und
// Dateien im Speicher. Die Testunit verbindet ihr Feature selbst (Attach) und prüft die Antwort als kurzen Text.

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Semantics.Feature;

type
  /// <summary>Dokumentspeicher, Index, Dateien und Dispatcher für die Anfragen eines LSP-Features.</summary>
  TLspRequestBench = class
  private
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FDispatcher: TJsonRpcDispatcher;
    FTexts: TDictionary<string, string>;
    FFiles: TArray<string>;
    FId: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Unit in Index und Dateien, aber nicht im Editor geöffnet.</summary>
    procedure AddUnit(const AFileName, AText: string);
    /// <summary>Datei nur im Editor (etwa eine Formulardatei), nicht im Index.</summary>
    procedure OpenText(const AFileName, AText: string);
    /// <summary>Unit in Index und Dateien und im Editor geöffnet.</summary>
    procedure OpenUnit(const AFileName, AText: string);
    /// <summary>Liest die Units aus AddUnit und OpenUnit; für andere Dateien liefert die Funktion False.</summary>
    function Reader: TDocumentReadText;
    /// <summary>Liefert alle Units aus AddUnit und OpenUnit in dieser Reihenfolge.</summary>
    function UnitFiles: TProjectFilesProvider;
    /// <summary>Ganze Antwort auf die Anfrage AMethod mit den Parametern AParams (JSON). Der Aufrufer gibt frei.
    /// </summary>
    function Ask(const AMethod, AParams: string): TJSONObject;
    /// <summary>Feld result der Antwort als JSON-Text; bei einem Fehler ErrorText mit dessen Code.</summary>
    function ResultOf(const AMethod, AParams: string): string;
    /// <summary>Orte einer Antwort aus Location-Objekten: "Haupt.pas 5:14", mit Leerzeichen und Strich getrennt;
    /// "null", wenn result null ist; bei einem Fehler ErrorText mit dessen Code.</summary>
    function LocationsOf(const AMethod, AParams: string): string;
    /// <summary>Parameter mit textDocument.uri und position (Zeile und Zeichen ab 0); AMore sind weitere Felder als
    /// JSON ohne Klammern oder ''.</summary>
    class function Place(const AFileName: string; const APosition: TTextPosition; const AMore: string): string;
      static;
    /// <summary>Text, den ResultOf für den Fehlercode ACode liefert.</summary>
    class function ErrorText(ACode: Integer): string; static;
    property Store: IDocumentStore read FStore;
    property Index: ISymbolIndex read FIndex;
    /// <summary>Dateien aus AddUnit und OpenUnit in dieser Reihenfolge.</summary>
    property Files: TArray<string> read FFiles;
    property Dispatcher: TJsonRpcDispatcher read FDispatcher;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex;

/// <summary>Name der Datei hinter dem letzten Schrägstrich der URI AUri.</summary>
function FileOf(const AUri: string): string;
begin
  Result := AUri.Substring(AUri.LastIndexOf('/') + 1);
end;

{ TLspRequestBench }

constructor TLspRequestBench.Create;
begin
  inherited Create;
  FStore := TDocumentStore.Create;
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  FDispatcher := TJsonRpcDispatcher.Create;
end;

destructor TLspRequestBench.Destroy;
begin
  FDispatcher.Free;
  FTexts.Free;
  inherited;
end;

procedure TLspRequestBench.AddUnit(const AFileName, AText: string);
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(AText, AFileName, nil));
  FTexts.Add(LowerCase(AFileName), AText);
  FFiles := FFiles + [AFileName];
end;

procedure TLspRequestBench.OpenText(const AFileName, AText: string);
begin
  FStore.Open(TDocumentUris.FromPath(AFileName), 'delphi', 1, AText);
end;

procedure TLspRequestBench.OpenUnit(const AFileName, AText: string);
begin
  AddUnit(AFileName, AText);
  OpenText(AFileName, AText);
end;

// Reader und UnitFiles bauen die Methodenreferenz hier: Eine Methode eines Feldes (FBench.Lies) als Referenz
// zuzuweisen, bringt FPC zum Absturz.
function TLspRequestBench.Reader: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := FTexts.TryGetValue(LowerCase(AFileName), AText);
    end;
end;

function TLspRequestBench.UnitFiles: TProjectFilesProvider;
begin
  Result :=
    function: TArray<string>
    begin
      Result := FFiles;
    end;
end;

function TLspRequestBench.Ask(const AMethod, AParams: string): TJSONObject;
var
  mRequest: TJSONObject;
begin
  Inc(FId);
  mRequest := TJSONObject.ParseJSONValue(Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}',
    [FId, AMethod, AParams])) as TJSONObject;
  try
    Result := FDispatcher.DispatchMessage(mRequest);
  finally
    mRequest.Free;
  end;
end;

function TLspRequestBench.ResultOf(const AMethod, AParams: string): string;
var
  mResponse: TJSONObject;
  mResult: TJSONValue;
begin
  mResponse := Ask(AMethod, AParams);
  try
    mResult := mResponse.GetValue('result');
    if mResult = nil then
    begin
      Exit(ErrorText(mResponse.GetValue<Integer>('error.code')));
    end;
    Result := mResult.ToJSON([]);
  finally
    mResponse.Free;
  end;
end;

function TLspRequestBench.LocationsOf(const AMethod, AParams: string): string;
var
  mResponse: TJSONObject;
  mResult, mItem: TJSONValue;
  mParts: TArray<string>;
begin
  mResponse := Ask(AMethod, AParams);
  try
    mResult := mResponse.GetValue('result');
    if mResult = nil then
    begin
      Exit(ErrorText(mResponse.GetValue<Integer>('error.code')));
    end;
    if not (mResult is TJSONArray) then
    begin
      Exit(mResult.ToJSON([]));
    end;
    mParts := nil;
    for mItem in TJSONArray(mResult) do
    begin
      mParts := mParts + [Format('%s %d:%d', [FileOf(mItem.GetValue<string>('uri')),
        mItem.GetValue<Integer>('range.start.line'), mItem.GetValue<Integer>('range.start.character')])];
    end;
    Result := string.Join(' | ', mParts);
  finally
    mResponse.Free;
  end;
end;

class function TLspRequestBench.Place(const AFileName: string; const APosition: TTextPosition;
  const AMore: string): string;
begin
  Result := Format('{"textDocument":{"uri":"%s"},"position":{"line":%d,"character":%d}',
    [TDocumentUris.FromPath(AFileName), APosition.Line, APosition.Character]);
  if AMore <> '' then
  begin
    Result := Result + ',' + AMore;
  end;
  Result := Result + '}';
end;

class function TLspRequestBench.ErrorText(ACode: Integer): string;
begin
  Result := 'Fehler ' + IntToStr(ACode);
end;

end.
