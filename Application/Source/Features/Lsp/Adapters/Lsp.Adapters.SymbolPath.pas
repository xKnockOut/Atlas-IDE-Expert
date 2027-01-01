/// <summary>Weg zwischen zwei Symbolen oder Units (atlas/symbolPath und Befehl atlas.symbolPath, #1117) über die
/// gewählten Kantenarten wie uses und Aufrufe.</summary>
/// <remarks>
/// Weg zwischen zwei Symbolen oder Units (#1117) im LSP-Server.
///
/// Anfrage atlas/symbolPath (nebenläufig im Arbeitsthread):
///   params {"uri": Datei oder Projekt (wählt den Arbeitsbereich), "from",
///           "to": Name wie bei find_symbol oder Unit, "via": ["uses",
///           "calls", …, "library"] (Vorgabe alle Kantenarten, Bibliothek
///           kein Durchgang), "maxSteps": 1–16 (Vorgabe 8), "all": bool}
///   Antwort {"enabled": true, …} mit den Feldern aus TSymbolPathJson.ToJson
///   (Zeilen und Spalten ab 0, Dateien als Pfad), {"enabled": false} bei
///   navigation.symbolPath = false.
/// Befehl atlas.symbolPath (für das Plugin): Argumente [uri, Optionen] mit
///   denselben Feldern wie params, Antwort wie oben.
/// Zeitlimit: vier Fünftel von requestTimeoutMs, damit die Antwort „abgebrochen“
/// vor dem Watchdog kommt; $/cancelRequest bricht ebenfalls ab.
/// Der Uses-Graph enthält hier auch die Bibliotheks-Units (Ziel oder Start);
/// er gehört diesem Dienst und folgt dem Index.</remarks>
unit Lsp.Adapters.SymbolPath;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Architecture.UsesLocator,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Architecture.SymbolPath.Search,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Einstellungen und Namensräume zum Arbeitsbereich von AFileName ('' = der einzige oder erste);
  /// False, wenn kein Arbeitsbereich passt.</summary>
  TLspSymbolPathSourceFunc = reference to function(const AFileName: string; out ASettings: TServerSettings;
    out ANamespaces: TArray<string>): Boolean;

  TLspSymbolPath = class(TInterfacedObject, IJsonRpcFeature, IServerCommandFeature)
  public const
    cMethod = 'atlas/symbolPath';
    cCommand = 'atlas.symbolPath';
  private
    FIndex: ISymbolIndex;
    FGraphs: TUsesGraphService;
    FLocator: TUsesLocator;
    FReadText: TSymbolPathReadText;
    FSourceOf: TPascalSourceFunc;
    FEnsureUnit: TEnsureUnitFunc;
    FSourceFor: TLspSymbolPathSourceFunc;
  public
    /// <summary>Anfrage über AIndex, AReadText, ASourceOf und ADefines (Symbole je Datei für Baum und uses),
    /// AEnsureUnit und ASourceFor (Arbeitsbereich zur URI); legt Graph und Suche der uses an.</summary>
    constructor Create(const AIndex: ISymbolIndex; const AReadText: TSymbolPathReadText;
      const ASourceOf: TPascalSourceFunc; const ADefines: TUsesDefinesFunc; const AEnsureUnit: TEnsureUnitFunc;
      const ASourceFor: TLspSymbolPathSourceFunc);
    destructor Destroy; override;
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Registriert atlas/symbolPath als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Antwort auf atlas/symbolPath; der Aufrufer übernimmt das Ergebnis.</summary>
    function Request(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Befehl atlas.symbolPath: [uri, Optionen]; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  Lsp.Internals.SymbolPathJson,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.Architecture.SymbolPath.Request,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Common.Semantics.Navigation.Settings,
  Atlas.Common.Architecture.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspSymbolPathText = (NoProjectLoaded);

const
  cTexts: array[TLspSymbolPathText] of TAtlasText = (
    (De: 'Kein Projekt geladen'; En: 'No project loaded'));

{$SCOPEDENUMS OFF}

/// <summary>Uses-Graph mit Bibliotheks-Units: Sie sind Start oder Ziel eines Wegs.</summary>
function GraphOptions(const ANamespaces: TArray<string>): TUsesGraphOptions;
begin
  Result := TUsesGraphOptions.Default;
  Result.IncludeLibrary := True;
  Result.Namespaces := ANamespaces;
end;

{ TLspSymbolPath }

constructor TLspSymbolPath.Create(const AIndex: ISymbolIndex; const AReadText: TSymbolPathReadText;
  const ASourceOf: TPascalSourceFunc; const ADefines: TUsesDefinesFunc; const AEnsureUnit: TEnsureUnitFunc;
  const ASourceFor: TLspSymbolPathSourceFunc);
var
  mReadText: TSymbolPathReadText;
begin
  inherited Create;
  FIndex := AIndex;
  FReadText := AReadText;
  FSourceOf := ASourceOf;
  FEnsureUnit := AEnsureUnit;
  FSourceFor := ASourceFor;
  FGraphs := TUsesGraphService.Create(AIndex, GraphOptions(nil));
  mReadText := AReadText;
  FLocator := TUsesLocator.Create(
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := Assigned(mReadText) and mReadText(AFileName, AText);
    end, ADefines);
end;

destructor TLspSymbolPath.Destroy;
begin
  FLocator.Free;
  FGraphs.Free;
  inherited;
end;

procedure TLspSymbolPath.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

procedure TLspSymbolPath.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod,
    function(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue
    begin
      Result := Request(AParams, ACancellation);
    end);
end;

function TLspSymbolPath.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mParams: TJSONObject;
  mOptions: TJSONObject;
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
      mOptions := TJSONObject(AArguments.Items[1]);
      for mPair in mOptions do
      begin
        if mPair.JsonString.Value <> 'uri' then
        begin
          mParams.AddPair(mPair.JsonString.Value, TJSONValue(mPair.JsonValue.Clone));
        end;
      end;
    end;
    // Befehle laufen ohne eigenes Token-Argument: Abbruch über die laufende Anfrage.
    Result := Request(mParams, TJsonRpcCurrentRequest.Token);
  finally
    mParams.Free;
  end;
end;

/// <summary>Quellen der Pfadsuche über den Graphen des Dienstes.</summary>
function SourcesOf(const AIndex: ISymbolIndex; AGraphs: TUsesGraphService; ALocator: TUsesLocator;
  const AReadText: TSymbolPathReadText; const ASourceOf: TPascalSourceFunc; const AEnsureUnit: TEnsureUnitFunc;
  const ANamespaces: TArray<string>): TSymbolPathSources;
begin
  Result := Default(TSymbolPathSources);
  Result.Index := AIndex;
  Result.Graphs := AGraphs;
  Result.Locator := ALocator;
  Result.ReadText := AReadText;
  Result.SourceOf := ASourceOf;
  Result.EnsureUnit := AEnsureUnit;
  Result.Namespaces := ANamespaces;
end;

function TLspSymbolPath.Request(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mParams, mAnswer: TJSONObject;
  mSettings: TServerSettings;
  mNamespaces: TArray<string>;
  mSearch: TSymbolPathRequest;
  mFound: TSymbolPathResult;
  mPair: TJSONPair;
  mData: TJSONObject;
  mToken: IJsonRpcCancellationToken;
begin
  if AParams is TJSONObject then
  begin
    mParams := TJSONObject(AParams);
  end
  else
  begin
    mParams := nil;
  end;
  if not (Assigned(FSourceFor) and FSourceFor(TDocumentUris.PathOrSelf(TJsonRead.TrimmedText(mParams, 'uri')), mSettings, mNamespaces)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspSymbolPathText.NoProjectLoaded].Text);
  end;
  mAnswer := TJSONObject.Create;
  try
    mAnswer.AddPair('enabled', TJSONBool.Create(TNavigationSettings.From(mSettings).SymbolPath));
    if TNavigationSettings.From(mSettings).SymbolPath then
    begin
      mSearch := TSymbolPathRequests.Read(mParams);
      mSearch.TimeoutMs := mSettings.RequestTimeoutMs div 5 * 4;
      // Namensräume des Projekts: neuer Graph nur, wenn sie sich ändern.
      if string.Join(',', FGraphs.Options.Namespaces) <> string.Join(',', mNamespaces) then
      begin
        FGraphs.SetOptions(GraphOptions(mNamespaces));
      end;
      mToken := ACancellation;
      mFound := TSymbolPathSearch.Run(SourcesOf(FIndex, FGraphs, FLocator, FReadText, FSourceOf, FEnsureUnit,
        mNamespaces),
        mSearch,
        function: Boolean
        begin
          Result := (mToken <> nil) and mToken.IsCancellationRequested;
        end);
      mData := TSymbolPathJson.ToJson(mFound);
      try
        for mPair in mData do
        begin
          mAnswer.AddPair(mPair.JsonString.Value, TJSONValue(mPair.JsonValue.Clone));
        end;
      finally
        mData.Free;
      end;
    end;
    Result := mAnswer;
    mAnswer := nil;
  finally
    mAnswer.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.SymbolPath', cTexts);

end.
