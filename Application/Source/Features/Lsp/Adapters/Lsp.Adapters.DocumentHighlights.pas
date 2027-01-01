/// <summary>Vorkommen hervorheben (textDocument/documentHighlight): alle Stellen der Datei, die zur selben Deklaration
/// auflösen wie der Bezeichner unter dem Cursor.</summary>
/// <remarks>Die Auswertung selbst steht in Lsp.Internals.SymbolHighlights.</remarks>
unit Lsp.Adapters.DocumentHighlights;

interface

uses
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Feature,
  Atlas.Common.Semantics.Contract,
  Lsp.Contract.Editor,
  Lsp.Internals.SymbolHighlights;

type
  TLspDocumentHighlights = class(TIndexFeature, INamespaceFeature)
  public const
    cMethod = 'textDocument/documentHighlight';
  private
    FNamespaces: TArray<string>;
    FSettingsFor: TLspSettingsFunc;
    /// <summary>Beantwortet textDocument/documentHighlight (Arbeitsthread): Stellen mit Art Lesen bzw. Schreiben;
    /// JSON-null ohne Dokument oder Symbol.</summary>
    function HandleHighlight(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Vorkommen des Bezeichners an APosition in ATree der Datei AUri.</summary>
    function IdentifierHighlights(ATree: TSyntaxTree; const AUri: string; const APosition: TTextPosition;
      const ACancellation: IJsonRpcCancellationToken): TArray<TDocumentHighlight>;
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
    /// <summary>Registriert textDocument/documentHighlight als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Ohne Zuweisung gelten die Vorgaben.</summary>
    property SettingsFor: TLspSettingsFunc read FSettingsFor write FSettingsFor;
  end;

implementation

uses
  Atlas.Common.Semantics.Namespaces,
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.RequestCancellation,
  Lsp.Internals.KeywordHighlights,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.Highlight.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDocumentHighlightsText = (FieldsTextDocumentUriAndPosition);

const
  cTexts: array[TDocumentHighlightsText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen in ';
     En: 'Fields "textDocument.uri" and "position" missing in '));

{$SCOPEDENUMS OFF}

function HighlightsJson(const AFound: TArray<TDocumentHighlight>): TJSONArray;
var
  mHighlight: TDocumentHighlight;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mHighlight in AFound do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('range', TLspPositions.RangeToJson(mHighlight.Range));
    mItem.AddPair('kind', TJSONNumber.Create(Ord(mHighlight.Kind)));
    Result.AddElement(mItem);
  end;
end;

/// <summary>Zusammengehörige Schlüsselwörter als Vorkommen der Art Text.</summary>
function KeywordFound(const ARanges: TArray<TTextRange>): TArray<TDocumentHighlight>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ARanges));
  for mIndex := 0 to High(ARanges) do
  begin
    Result[mIndex].Range := ARanges[mIndex];
    Result[mIndex].Kind := THighlightKind.Text;
  end;
end;

{ TLspDocumentHighlights }

constructor TLspDocumentHighlights.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, ASourceOf, AIndex, AEnsureUnit);
end;

constructor TLspDocumentHighlights.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex);
begin
  Create(AStore, ASourceOf, AIndex, nil);
end;

function TLspDocumentHighlights.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspDocumentHighlights.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

function TLspDocumentHighlights.HandleHighlight(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mPositionValue: TJSONValue;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mFound: TArray<TDocumentHighlight>;
  mSettings: THighlightSettings;
  mRanges: TArray<TTextRange>;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TDocumentHighlightsText.FieldsTextDocumentUriAndPosition].Text + cMethod);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  // Erst in einer Variablen halten: Bei Übergabe als const würde das Objekt nie freigegeben.
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, FSourceOf, mCancellation);
  ACancellation.ThrowIfCancellationRequested;
  // Zuerst zusammengehörige Schlüsselwörter (#307), sonst Bezeichner.
  mSettings := THighlightSettings.Default;
  if Assigned(FSettingsFor) then
  begin
    mSettings := THighlightSettings.From(FSettingsFor(mUri));
  end;
  if TKeywordHighlights.Find(mShared.Tree, TLspPositions.ReadPosition(mPositionValue), mSettings, mRanges) then
  begin
    mFound := KeywordFound(mRanges);
  end
  else
  begin
    mFound := IdentifierHighlights(mShared.Tree, mUri, TLspPositions.ReadPosition(mPositionValue), ACancellation);
  end;
  Result := HighlightsJson(mFound);
end;

function TLspDocumentHighlights.IdentifierHighlights(ATree: TSyntaxTree; const AUri: string;
  const APosition: TTextPosition; const ACancellation: IJsonRpcCancellationToken): TArray<TDocumentHighlight>;
var
  mResolver: TNameResolver;
begin
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    mResolver.Namespaces := Namespaces;
    Result := TSymbolHighlights.Highlights(mResolver, FIndex, ATree, TDocumentUris.ToPath(AUri), APosition,
      ACancellation);
  finally
    mResolver.Free;
  end;
end;

procedure TLspDocumentHighlights.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, HandleHighlight);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.DocumentHighlights', cTexts);

end.
