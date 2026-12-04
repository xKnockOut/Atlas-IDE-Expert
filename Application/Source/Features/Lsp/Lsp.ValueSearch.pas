unit Lsp.ValueSearch;

// Befehl atlas.server.findValue (#2607): Schalter „Wert“ der Atlas-Suchleiste. Findet einen Wert (Zahl, Zeichen,
// RGB, Farbe, Konstante, konstanter Ausdruck) in einem Text in allen Schreibweisen; die Suche selbst macht
// TValueSearch (Semantics.ValueSearch), die Werte der Konstanten kommen aus dem Index.
// Argument: {"value": "$F0F0F0", "systemColors": false, "text": "…"} oder statt text eine "uri" (der Server
// liest die Datei). Ohne text und uri prüft der Befehl nur die Eingabe.
// Antwort: {"value": 15790320, "display": "15790320 ($F0F0F0)", "hits": [{"line", "character", "endLine",
// "endCharacter", "form", "text"}]} mit Zeilen und Zeichen ab 0; bei nicht lesbarer Eingabe {"error": "…"}.
// Die Konstanten des Index werden je Stand des Index (Generation) einmal gesammelt: Die Leiste fragt bei jedem
// Tastendruck.

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.ValueSearch;

type
  /// <summary>Argument von atlas.server.findValue.</summary>
  TLspValueRequest = record
    Value: string;
    SystemColors: Boolean;
    Text: string;
    HasText: Boolean;
    FileName: string;
    /// <summary>Aus dem ersten Argument; ohne Objekt oder value ein leerer Wert (Antwort: Fehler).</summary>
    class function From(const AArguments: TJSONArray): TLspValueRequest; static;
  end;

  TLspValueSearch = class
  public const
    cCommand = 'atlas.server.findValue';
  private
    FIndex: ISymbolIndex;
    FReadText: TDocumentReadText;
    FLock: TObject;
    FConstants: TValueConstants;
    FGeneration: Int64;
    /// <summary>Konstanten des aktuellen Index; unter FLock.</summary>
    function Constants: TValueConstants;
  public
    /// <summary>AIndex darf nil sein (dann keine Konstanten); AReadText liest eine Datei für uri.</summary>
    constructor Create(const AIndex: ISymbolIndex; const AReadText: TDocumentReadText);
    destructor Destroy; override;
    /// <summary>Führt den Befehl aus; das Ergebnis gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort auf ARequest als JSON-Objekt (gehört dem Aufrufer).</summary>
    function Answer(const ARequest: TLspValueRequest): TJSONObject;
    /// <summary>Fundstellen AHits als Antwort mit Wert AQuery.</summary>
    class function HitsJson(const AQuery: TValueQuery; const AHits: TArray<TValueHit>): TJSONObject; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Common.Documents.Uris,
  Atlas.Text.Locked;

const
  cLow32 = -2147483648;
  cMask32 = $FFFFFFFF;

/// <summary>"15790320 ($F0F0F0)"; negative 32-Bit-Werte mit 8 Stellen.</summary>
function DisplayOf(AValue: Int64): string;
begin
  if (AValue < 0) and (AValue >= cLow32) then
  begin
    Result := Format('%d ($%s)', [AValue, IntToHex(AValue and cMask32, 8)]);
  end
  else
  begin
    Result := Format('%d ($%s)', [AValue, IntToHex(AValue, 1)]);
  end;
end;

{ TLspValueRequest }

class function TLspValueRequest.From(const AArguments: TJSONArray): TLspValueRequest;
var
  mObject: TJSONObject;
  mUri: string;
begin
  Result := Default(TLspValueRequest);
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AArguments.Items[0]);
  if not mObject.TryGetValue<string>('value', Result.Value) then
  begin
    Result.Value := '';
  end;
  if not mObject.TryGetValue<Boolean>('systemColors', Result.SystemColors) then
  begin
    Result.SystemColors := False;
  end;
  Result.HasText := mObject.TryGetValue<string>('text', Result.Text);
  if not Result.HasText then
  begin
    Result.Text := '';
  end;
  if mObject.TryGetValue<string>('uri', mUri) and (mUri <> '') then
  begin
    Result.FileName := TDocumentUris.ToPath(mUri);
  end;
end;

{ TLspValueSearch }

constructor TLspValueSearch.Create(const AIndex: ISymbolIndex; const AReadText: TDocumentReadText);
begin
  inherited Create;
  FIndex := AIndex;
  FReadText := AReadText;
  FLock := TAtlasSharedLock.New;
  FGeneration := -1;
end;

destructor TLspValueSearch.Destroy;
begin
  FreeAndNil(FConstants);
  FreeAndNil(FLock);
  inherited;
end;

function TLspValueSearch.Constants: TValueConstants;
var
  mGeneration: Int64;
begin
  mGeneration := 0;
  if FIndex <> nil then
  begin
    mGeneration := FIndex.Generation;
  end;
  if (FConstants = nil) or (mGeneration <> FGeneration) then
  begin
    FreeAndNil(FConstants);
    FConstants := TValueConstants.Create(FIndex);
    FGeneration := mGeneration;
  end;
  Result := FConstants;
end;

function TLspValueSearch.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Answer(TLspValueRequest.From(AArguments));
end;

function TLspValueSearch.Answer(const ARequest: TLspValueRequest): TJSONObject;
var
  mQuery: TValueQuery;
  mError, mText: string;
  mHits: TArray<TValueHit>;
begin
  mText := ARequest.Text;
  if not ARequest.HasText and (ARequest.FileName <> '') and
    not (Assigned(FReadText) and FReadText(ARequest.FileName, mText)) then
  begin
    mText := '';
  end;
  // TValueConstants wertet bei Bedarf aus und merkt sich die Werte: nur unter der Sperre.
  System.TMonitor.Enter(FLock);
  try
    if not TValueQuery.TryParse(ARequest.Value, Constants, mQuery, mError) then
    begin
      Result := TJSONObject.Create;
      Result.AddPair('error', mError);
      Exit;
    end;
    mQuery.SystemColors := ARequest.SystemColors;
    mHits := nil;
    if mText <> '' then
    begin
      mHits := TValueSearch.Find(mText, mQuery, Constants);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  Result := HitsJson(mQuery, mHits);
end;

class function TLspValueSearch.HitsJson(const AQuery: TValueQuery; const AHits: TArray<TValueHit>): TJSONObject;
var
  mHits: TJSONArray;
  mItem: TJSONObject;
  mHit: TValueHit;
begin
  Result := TJSONObject.Create;
  Result.AddPair('value', TJSONNumber.Create(AQuery.Value));
  Result.AddPair('display', DisplayOf(AQuery.Value));
  mHits := TJSONArray.Create;
  Result.AddPair('hits', mHits);
  for mHit in AHits do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('line', TJSONNumber.Create(mHit.Range.StartPos.Line));
    mItem.AddPair('character', TJSONNumber.Create(mHit.Range.StartPos.Character));
    mItem.AddPair('endLine', TJSONNumber.Create(mHit.Range.EndPos.Line));
    mItem.AddPair('endCharacter', TJSONNumber.Create(mHit.Range.EndPos.Character));
    mItem.AddPair('form', TValueSearch.FormName(mHit));
    mItem.AddPair('text', mHit.Text);
    mHits.AddElement(mItem);
  end;
end;

end.
