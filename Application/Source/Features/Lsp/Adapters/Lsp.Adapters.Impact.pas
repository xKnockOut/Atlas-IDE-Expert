/// <summary>Auswirkungen einer Änderung (atlas/impact, #1120) über TImpactAnalysis.</summary>
/// <remarks>
/// Parameter: {textDocument, position, depth?}. Die Stellen, Tests und Grenzen rechnet
/// Atlas.Common.Semantics.Impact; die Einstellungen je Datei kommen von der Komposition (OptionsFor).</remarks>
unit Lsp.Adapters.Impact;

interface

uses
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Feature,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.Contract;

type
  TLspImpact = class(TProjectFeature, INamespaceFeature)
  public const
    cMethod = 'atlas/impact';
  private
    FNamespaces: TArray<string>;
    FOptionsFor: TImpactOptionsProvider;
    /// <summary>Optionen für die Datei AUri (OptionsFor oder Vorgaben), dazu depth aus AParams.</summary>
    function OptionsFrom(AParams: TJSONObject; const AUri: string): TImpactOptions;
    /// <summary>atlas/impact: Auswirkungen des Symbols an textDocument.uri und position; null, wenn Datei oder Symbol
    /// fehlen. Ungültige Parameter lösen EJsonRpcError aus.</summary>
    function HandleImpact(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Auswirkungen über AStore und AIndex; AReadText und AFiles liefern Text und Dateien des Projekts,
    /// AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider); overload;
    /// <summary>Meldet atlas/impact als nebenläufige Anfrage an ARegistrar an.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Optionen je Datei; nicht gesetzt: Vorgaben.</summary>
    property OptionsFor: TImpactOptionsProvider read FOptionsFor write FOptionsFor;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.Namespaces,
  Atlas.Common.Semantics.RequestCancellation;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TImpactText = (FieldsTextDocumentUriAndPosition);

const
  cTexts: array[TImpactText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen in ';
     En: 'Fields "textDocument.uri" and "position" missing in '));

{$SCOPEDENUMS OFF}

{ TLspImpact }

constructor TLspImpact.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, ASourceOf, AIndex, AReadText, AFiles, AEnsureUnit);
end;

constructor TLspImpact.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider);
begin
  Create(AStore, ASourceOf, AIndex, AReadText, AFiles, nil);
end;

function TLspImpact.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspImpact.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

function TLspImpact.OptionsFrom(AParams: TJSONObject; const AUri: string): TImpactOptions;
var
  mDepth: Integer;
begin
  if Assigned(FOptionsFor) then
  begin
    Result := FOptionsFor(AUri);
  end
  else
  begin
    Result := TImpactOptions.Default;
  end;
  if AParams.TryGetValue<Integer>('depth', mDepth) then
  begin
    Result.Depth := mDepth;
  end;
end;

procedure TLspImpact.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, HandleImpact);
end;

function TLspImpact.HandleImpact(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mPositionValue: TJSONValue;
  mShared: ISharedSyntaxTree;
  mTree, mOwnTree: TSyntaxTree;
  mResolver: TNameResolver;
  mStart: THierarchyItem;
  mFound: Boolean;
  mOptions: TImpactOptions;
  mFiles: TArray<string>;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TImpactText.FieldsTextDocumentUriAndPosition].Text + cMethod);
  end;
  mOptions := OptionsFrom(TJSONObject(AParams), mUri);
  mCancellation := TRequestCancellation.Create(ACancellation);
  mTree := ReferenceTreeOf(FStore, FReadText, FSourceOf, mUri, mCancellation, mShared, mOwnTree);
  if mTree = nil then
  begin
    Exit(TJSONNull.Create);
  end;
  mFiles := nil;
  if Assigned(FFiles) then
  begin
    mFiles := FFiles();
  end;
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    mResolver.Namespaces := Namespaces;
    try
      mFound := THierarchies.SymbolItemAt(mResolver, mTree, TDocumentUris.ToPath(mUri),
        TLspPositions.ReadPosition(mPositionValue), mStart);
    finally
      mOwnTree.Free;
    end;
    if not mFound then
    begin
      Exit(TJSONNull.Create);
    end;
    Result := TImpactAnalysis.ToJson(TImpactAnalysis.Analyze(mResolver, FIndex, mStart, TImpactSources.Create(mFiles,
      FReadText, FSourceOf), mOptions, ACancellation));
  finally
    mResolver.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Impact', cTexts);

end.
