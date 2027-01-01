/// <summary>Gehe zu Implementierung (textDocument/implementation): Überschreibungen und Implementierer virtueller,
/// abstrakter und Interface-Methoden, Nachfahren von Typen.</summary>
/// <remarks>
/// Gehe zu Implementierung (textDocument/implementation); die Ziele rechnet
/// Atlas.Common.Semantics.Implementations:
///   - bei virtuellen, abstrakten und Interface-Methoden alle Rümpfe in den Nachfahren
///     (bei Klassenmethoden mit Rumpf auch den eigenen), samt Methodenzuordnungen und
///     Delegation über implements (TImplementationSites, #2635),
///   - bei Klassen und Interfaces alle Nachfahren bzw. implementierenden Klassen,
///   - auf "inherited" den Rumpf der aufgerufenen Methode im Vorfahren
///     (bei "inherited;" ohne Namen die gleichnamige Methode).</remarks>
unit Lsp.Adapters.Implementations;

interface

uses
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Feature,
  Atlas.Common.Semantics.Contract;

type
  TLspImplementations = class(TIndexFeature, INamespaceFeature)
  public const
    cMethod = 'textDocument/implementation';
  private
    FNamespaces: TArray<string>;
    /// <summary>Beantwortet textDocument/implementation (Arbeitsthread): Ziele an der Position aus AParams als
    /// Location[] (leer ohne Treffer); JSON-null ohne Dokument.</summary>
    function Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Anfrage über AStore und AIndex; AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex);
      overload;
    /// <summary>Registriert textDocument/implementation als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Namespaces,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.RequestCancellation,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.DefinitionLinks,
  Atlas.Common.Semantics.Implementations,
  System.SysUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TImplementationsText = (FieldsTextDocumentUriAndPosition);

const
  cTexts: array[TImplementationsText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen'; En: 'Fields "textDocument.uri" and "position" missing'));

{$SCOPEDENUMS OFF}

{ TLspImplementations }

constructor TLspImplementations.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, ASourceOf, AIndex, AEnsureUnit);
end;

constructor TLspImplementations.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex);
begin
  Create(AStore, ASourceOf, AIndex, nil);
end;

function TLspImplementations.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspImplementations.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

function TLspImplementations.Handle(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mPositionValue: TJSONValue;
  mDocument: ITextDocument;
  mTree: TSyntaxTree;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TImplementationsText.FieldsTextDocumentUriAndPosition].Text);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, FSourceOf, mCancellation);
  mTree := mShared.Tree;
  ACancellation.ThrowIfCancellationRequested;
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    mResolver.Namespaces := Namespaces;
    Result := TDefinitionLinks.ToJson(TImplementations.Targets(mResolver, FIndex, mTree, TDocumentUris.ToPath(mUri),
      TLspPositions.ReadPosition(mPositionValue)));
  finally
    mResolver.Free;
  end;
end;

procedure TLspImplementations.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, Handle);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Implementations', cTexts);

end.
