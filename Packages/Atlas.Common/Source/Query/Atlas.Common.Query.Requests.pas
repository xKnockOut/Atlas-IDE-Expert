/// <summary>LSP-Anfragen der Code-Abfragen (#1351): atlas/query und die zugehörigen Hilfsanfragen im
/// Sprachserver.</summary>
/// <remarks>
/// Code-Abfragen (#1351) im LSP-Server.
///
/// Anfrage atlas/query (nebenläufig im Arbeitsthread, $/cancelRequest bricht ab):
///   params {"uri": Datei oder Ordner des Arbeitsbereichs (Einstellungen), "query": Abfrage, "limit": n (0 = ohne
///           Grenze), "members": Stellen je Gruppe bei group by (Vorgabe 0 = keine; alle Gruppen zusammen höchstens
///           TQueryGroups.cMaxMembers, mindestens eine je Gruppe), "fields": weitere Spalten, "format": "json"
///           (Vorgabe), "markdown", "csv" oder "text"}
///   Antwort {"enabled": true, "root": Projektordner, "format": "json", "data": {…}} mit den Daten aus
///   TQueryOutput.Json (Fehler mit Spalte und Vorschlag unter "data.error"), sonst {"enabled": true, "root": …,
///   "format": …, "text": "…"}; {"enabled": false} bei query.enabled = false.
/// Anfrage atlas/queryCatalog: params {"uri"} → {"enabled": …, "catalog": {…}} mit Mengen, Feldern, Prädikaten,
///   Schlüsselwörtern und gespeicherten Abfragen für die Vervollständigung im Fenster „Atlas-Abfrage“.
/// Befehl atlas.query: Argumente [uri, Optionen] mit denselben Optionen wie params, Antwort wie atlas/query.
///
/// Aufrufer und Aufgerufene liefert TQueryRequests.Calls über die Aufrufhierarchie (#1119, #1122), damit die Abfrage
/// dieselben Zahlen hat wie get_call_hierarchy; der Parser und die Auswertung kennen das LSP nicht.</remarks>
unit Atlas.Common.Query.Requests;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Query.Contract,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.References.Settings;

type
  /// <summary>Eingaben einer Abfrage-Datenquelle (TQueryRequests.Source).</summary>
  TQueryRequestInput = record
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Projektordner für die Spalte "Datei".</summary>
    Root: string;
    Files: TArray<string>;
    Namespaces: TArray<string>;
    ReadText: TReferenceReadText;
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
  end;

  /// <summary>Einstellungen und Projektordner zum Arbeitsbereich von AFileName ('' = der einzige oder erste);
  /// False, wenn keiner passt.</summary>
  TQueryRequestSettingsFunc = reference to function(const AFileName: string; out ASettings: TServerSettings;
    out ARoot: string): Boolean;

  TQueryRequests = class
  public const
    cMethod = 'atlas/query';
    cCatalogMethod = 'atlas/queryCatalog';
    cCommand = 'atlas.query';
  private
    FQueries: ICodeQueries;
    FSettingsFor: TQueryRequestSettingsFunc;
    /// <summary>Beantwortet atlas/query für ein Parameterobjekt: format prüfen, Einstellungen zum Arbeitsbereich holen,
    /// bei eingeschalteten Abfragen auswerten. EJsonRpcError (InvalidParams) bei unbekanntem Format oder ohne Projekt;
    /// ein Abbruch löst die Abbruch-Ausnahme aus.</summary>
    function Answer(const AParams: TJSONObject; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  public
    /// <summary>AQueries rechnet die Abfragen, ASettingsFor liefert Einstellungen und Projektordner zu einer Datei;
    /// beide bleiben beim Aufrufer.</summary>
    constructor Create(const AQueries: ICodeQueries; const ASettingsFor: TQueryRequestSettingsFunc);
    /// <summary>Meldet atlas/query und atlas/queryCatalog als nebenläufige Anfragen am Dispatcher an.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Antwort auf atlas/query; der Aufrufer übernimmt das Ergebnis.</summary>
    function Request(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Antwort auf atlas/queryCatalog; der Aufrufer übernimmt das Ergebnis.</summary>
    function Catalog(const AParams: TJSONValue): TJSONValue;
    /// <summary>Befehl atlas.query: [uri, Optionen]; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Aufrufer (AIncoming) bzw. Aufgerufene eines Symbols über die Aufrufhierarchie: eingehende mit den
    /// erschlossenen Treffern nach ASettings (#1119), ausgehende mit Aufrufen über Interface oder virtuelle Methode
    /// als erschlossen (#1122).</summary>
    class function Calls(const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc;
      const ANamespaces, AFiles: TArray<string>; const AReadText: TReferenceReadText;
      const ASourceOf: TPascalSourceFunc; const ASettings: TReferenceSettings): TQueryCallsFunc; static;
    /// <summary>Datenquelle einer Abfrage über AInput.Files mit Calls wie oben; ein Weg für LSP-Server, MCP und
    /// --check, damit alle dieselben Zahlen liefern.</summary>
    class function Source(const AInput: TQueryRequestInput; const AReferences: TReferenceSettings): TQuerySource;
      static;
  end;

implementation

uses
  System.Math,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Query.Output,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.Names,
  Atlas.Common.Query.Settings,
  Atlas.Common.Query.SavedQueries.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TQueryText = (QueryMissing, QueryResultIsNotValid, FormatIsJsonMarkdownCsv, NoProjectLoaded, CatalogIsNotValidJSON);

const
  cTexts: array[TQueryText] of TAtlasText = (
    (De: '"query" fehlt'; En: '"query" missing'),
    (De: 'Abfrageergebnis ist kein gültiges JSON'; En: 'Query result is not valid JSON'),
    (De: '"format" ist json, markdown, csv oder text'; En: '"format" is json, markdown, csv or text'),
    (De: 'Kein Projekt geladen'; En: 'No project loaded'),
    (De: 'Katalog ist kein gültiges JSON'; En: 'Catalog is not valid JSON'));

{$SCOPEDENUMS OFF}

function ParamsOf(const AParams: TJSONValue): TJSONObject;
begin
  if AParams is TJSONObject then
  begin
    Result := TJSONObject(AParams);
  end
  else
  begin
    Result := nil;
  end;
end;

function CancelOf(const ACancellation: IJsonRpcCancellationToken): TQueryCancelled;
begin
  if ACancellation = nil then
  begin
    Exit(nil);
  end;
  Result :=
    function: Boolean
    begin
      Result := ACancellation.IsCancellationRequested;
    end;
end;

{ TQueryRequests }

constructor TQueryRequests.Create(const AQueries: ICodeQueries; const ASettingsFor: TQueryRequestSettingsFunc);
begin
  inherited Create;
  FQueries := AQueries;
  FSettingsFor := ASettingsFor;
end;

procedure TQueryRequests.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  // Aufrufer über die Referenzsuche können Sekunden dauern: nebenläufig, abbrechbar.
  ADispatcher.RegisterConcurrentRequest(cMethod,
    function(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      Result := Request(AParams, ACancellation);
    end);
  ADispatcher.RegisterConcurrentRequest(cCatalogMethod,
    function(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      Result := Catalog(AParams);
    end);
end;

/// <summary>Abfrage aus AParams: query, limit, members (Stellen je Gruppe, #3924) und fields; EJsonRpcError ohne
/// query.</summary>
function RequestOf(const AParams: TJSONObject; const ACancellation: IJsonRpcCancellationToken): TQueryRequest;
var
  mQuery: string;
  mLimit: Integer;
  mFields: TJSONArray;
  mValue: TJSONValue;
begin
  mQuery := TJsonRead.TrimmedText(AParams, 'query');
  if mQuery = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TQueryText.QueryMissing].Text);
  end;
  mLimit := 0;
  if AParams <> nil then
  begin
    AParams.TryGetValue<Integer>('limit', mLimit);
  end;
  if not ((AParams <> nil) and AParams.TryGetValue<TJSONArray>('fields', mFields)) then
  begin
    mFields := nil;
  end;
  Result := TQueryRequest.Create(mQuery, mLimit);
  if mFields <> nil then
  begin
    for mValue in mFields do
    begin
      if mValue is TJSONString then
      begin
        Result.Fields := Result.Fields + [mValue.Value];
      end;
    end;
  end;
  Result.Members := Max(0, Integer(TJsonRead.Int64Or(AParams, 'members', 0)));
  Result.Cancelled := CancelOf(ACancellation);
end;

/// <summary>Ergebnis AResult im Format AFormat (Text AFormatText) in AAnswer.</summary>
procedure AddResult(AAnswer: TJSONObject; const AResult: TQueryResult; AFormat: TQueryOutputFormat;
  const AFormatText: string);
var
  mValue: TJSONValue;
begin
  if AFormat <> TQueryOutputFormat.Json then
  begin
    AAnswer.AddPair('format', LowerCase(AFormatText));
    AAnswer.AddPair('text', TQueryOutput.Render(AResult, AFormat));
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(TQueryOutput.Json(AResult));
  if mValue = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, cTexts[TQueryText.QueryResultIsNotValid].Text);
  end;
  AAnswer.AddPair('format', 'json');
  AAnswer.AddPair('data', mValue);
end;

function TQueryRequests.Answer(const AParams: TJSONObject; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mSettings: TServerSettings;
  mRoot, mFormatText: string;
  mFormat: TQueryOutputFormat;
  mResult: TQueryResult;
  mAnswer: TJSONObject;
begin
  mFormatText := TJsonRead.TrimmedText(AParams, 'format');
  if not TQueryOutput.TryParseFormat(mFormatText, TQueryOutputFormat.Json, mFormat) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TQueryText.FormatIsJsonMarkdownCsv].Text);
  end;
  if not (Assigned(FSettingsFor) and FSettingsFor(TDocumentUris.PathOrSelf(TJsonRead.TrimmedText(AParams, 'uri')), mSettings, mRoot)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TQueryText.NoProjectLoaded].Text);
  end;
  mAnswer := TJSONObject.Create;
  try
    mAnswer.AddPair('enabled', TJSONBool.Create(TQuerySettings.From(mSettings).Enabled));
    if TQuerySettings.From(mSettings).Enabled then
    begin
      mResult := FQueries.Execute(RequestOf(AParams, ACancellation));
      if (ACancellation <> nil) and ACancellation.IsCancellationRequested then
      begin
        ACancellation.ThrowIfCancellationRequested;
      end;
      mAnswer.AddPair('root', mRoot);
      AddResult(mAnswer, mResult, mFormat, mFormatText);
    end;
    Result := mAnswer;
    mAnswer := nil;
  finally
    mAnswer.Free;
  end;
end;

function TQueryRequests.Request(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
begin
  Result := Answer(ParamsOf(AParams), ACancellation);
end;

function TQueryRequests.Catalog(const AParams: TJSONValue): TJSONValue;
var
  mSettings: TServerSettings;
  mRoot: string;
  mAnswer: TJSONObject;
  mValue: TJSONValue;
begin
  if not (Assigned(FSettingsFor) and
    FSettingsFor(TDocumentUris.PathOrSelf(TJsonRead.TrimmedText(ParamsOf(AParams), 'uri')), mSettings, mRoot)) then
  begin
    mSettings := TServerSettings.Default;
  end;
  mAnswer := TJSONObject.Create;
  try
    mAnswer.AddPair('enabled', TJSONBool.Create(TQuerySettings.From(mSettings).Enabled));
    if TQuerySettings.From(mSettings).Enabled then
    begin
      mValue := TJSONObject.ParseJSONValue(TQueryOutput.CatalogJson(TSavedQuerySettings.From(mSettings).Items));
      if mValue = nil then
      begin
        raise EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, cTexts[TQueryText.CatalogIsNotValidJSON].Text);
      end;
      mAnswer.AddPair('catalog', mValue);
    end;
    Result := mAnswer;
    mAnswer := nil;
  finally
    mAnswer.Free;
  end;
end;

function TQueryRequests.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mParams: TJSONObject;
  mPair: TJSONPair;
begin
  mParams := TJSONObject.Create;
  try
    if (AArguments <> nil) and (AArguments.Count > 0) and (AArguments.Items[0] is TJSONString) then
    begin
      mParams.AddPair('uri', AArguments.Items[0].Value);
    end;
    if (AArguments <> nil) and (AArguments.Count > 1) and (AArguments.Items[1] is TJSONObject) then
    begin
      for mPair in TJSONObject(AArguments.Items[1]) do
      begin
        if mPair.JsonString.Value <> 'uri' then
        begin
          mParams.AddPair(mPair.JsonString.Value, TJSONValue(mPair.JsonValue.Clone));
        end;
      end;
    end;
    Result := Answer(mParams, nil);
  finally
    mParams.Free;
  end;
end;

/// <summary>Eintrag der Aufrufhierarchie ACall als Aufrufer (AIncoming) bzw. aufgerufene Routine einer Abfrage.
/// </summary>
function QueryCallOf(const AIndex: ISymbolIndex; const ACall: THierarchyCall; AIncoming: Boolean): TQueryCall;
var
  mUnit: TUnitIndex;
begin
  Result := Default(TQueryCall);
  Result.Name := TTextNames.Qualified(ACall.Item.Container, ACall.Item.Name);
  Result.UnitName := ACall.Item.UnitName;
  Result.FileName := ACall.Item.FileName;
  // Aufrufer stammen aus dem Syntaxbaum ihrer Datei und kennen ihre Unit nicht.
  if (Result.UnitName = '') and AIndex.FindFile(Result.FileName, mUnit) then
  begin
    Result.UnitName := mUnit.UnitName;
  end;
  if AIncoming then
  begin
    Result.Inferred := not ACall.Confidence.IsSure;
    Result.Reason := ACall.Confidence.ReasonName;
  end
  else
  begin
    Result.Inferred := ACall.Dispatch <> TReferenceReason.None;
    Result.Reason := TReferenceConfidence.NameOfReason(ACall.Dispatch);
  end;
end;

class function TQueryRequests.Calls(const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc;
  const ANamespaces, AFiles: TArray<string>; const AReadText: TReferenceReadText;
  const ASourceOf: TPascalSourceFunc; const ASettings: TReferenceSettings): TQueryCallsFunc;
begin
  Result :=
    function(const ALocation: TSymbolLocation; AIncoming: Boolean; const AOnly: TArray<string>): TArray<TQueryCall>
    var
      mFiles: TArray<string>;
      mResolver: TNameResolver;
      mSource: THierarchyCallSource;
      mItem: THierarchyItem;
      mCalls: TArray<THierarchyCall>;
      mCall: THierarchyCall;
    begin
      mItem := THierarchies.ItemOf(ALocation.UnitName, ALocation.FileName, ALocation.Symbol);
      mResolver := TNameResolver.Create(AIndex, AEnsureUnit);
      try
        mResolver.Namespaces := ANamespaces;
        mSource := THierarchyCallSource.Create(mResolver, AIndex, AReadText, ASourceOf, nil);
        if AIncoming then
        begin
          mFiles := AOnly;
          if mFiles = nil then
          begin
            mFiles := AFiles;
          end;
          mCalls := THierarchies.IncomingCalls(mSource, mItem, mFiles, ASettings);
        end
        else
        begin
          mCalls := THierarchies.OutgoingCalls(mSource, mItem);
        end;
      finally
        mResolver.Free;
      end;
      Result := nil;
      for mCall in mCalls do
      begin
        Result := Result + [QueryCallOf(AIndex, mCall, AIncoming)];
      end;
    end;
end;

class function TQueryRequests.Source(const AInput: TQueryRequestInput; const AReferences: TReferenceSettings): TQuerySource;
begin
  Result := Default(TQuerySource);
  Result.Index := AInput.Index;
  Result.Root := AInput.Root;
  Result.Files := AInput.Files;
  Result.Namespaces := AInput.Namespaces;
  Result.ReadText := AInput.ReadText;
  Result.Calls := Calls(AInput.Index, AInput.EnsureUnit, AInput.Namespaces, AInput.Files, AInput.ReadText,
    AInput.SourceOf, AReferences);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Query.Requests', cTexts);

end.
