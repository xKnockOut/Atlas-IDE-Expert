/// <summary>Vorkommen hervorheben (textDocument/documentHighlight): alle Stellen der Datei, die zur selben Deklaration
/// auflösen wie der Bezeichner unter dem Cursor.</summary>
/// <remarks>
/// Vorkommen hervorheben (textDocument/documentHighlight): alle Stellen der
/// aktuellen Datei, die zur selben Deklaration auflösen wie der Bezeichner
/// unter dem Cursor.
///
/// Art je Stelle: Text bei der Deklaration selbst, Write bei schreibendem
/// Zugriff nach TIndexAccesses (Zuweisung, Laufvariable, Inc/Dec, write-Angabe
/// einer Property; dieselbe Erkennung wie im Index, #2994), sonst Read. Geprüft werden nur Bezeichner mit
/// gleichem Namen; jeder wird einzeln aufgelöst, damit gleichnamige
/// Symbole aus anderen Gültigkeitsbereichen nicht mitmarkiert werden.</remarks>
unit Lsp.DocumentHighlights;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Feature;

type
  {$SCOPEDENUMS ON}
  /// <summary>Werte wie DocumentHighlightKind des LSP.</summary>
  THighlightKind = (Text = 1, Read = 2, Write = 3);
  {$SCOPEDENUMS OFF}

  TDocumentHighlight = record
    Range: TTextRange;
    Kind: THighlightKind;
  end;

  /// <summary>Einstellungen zur Schlüsselworthervorhebung (#307) für eine Datei-URI.</summary>
  THighlightSettingsProvider = reference to function(const AUri: string): THighlightSettings;

  TLspDocumentHighlights = class(TIndexFeature)
  public const
    cMethod = 'textDocument/documentHighlight';
  private
    FNamespaces: TArray<string>;
    FSettingsFor: THighlightSettingsProvider;
    /// <summary>Beantwortet textDocument/documentHighlight (Arbeitsthread): Stellen mit Art Lesen bzw. Schreiben;
    /// JSON-null ohne Dokument oder Symbol.</summary>
    function HandleHighlight(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Vorkommen des Bezeichners an APosition in ATree der Datei AUri.</summary>
    function IdentifierHighlights(ATree: TSyntaxTree; const AUri: string; const APosition: TTextPosition;
      const ACancellation: IJsonRpcCancellationToken): TArray<TDocumentHighlight>;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Anfrage über AStore und AIndex; AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
      const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex); overload;
    /// <summary>Registriert textDocument/documentHighlight als nebenläufige Anfrage.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Vorkommen des Symbols an APosition in ATree, in Textreihenfolge.</summary>
    class function Highlights(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
      const AFileName: string; const APosition: TTextPosition;
      const ACancellation: IJsonRpcCancellationToken): TArray<TDocumentHighlight>; overload; static;
    /// <summary>Wie oben ohne Abbruch (ACancellation = nil).</summary>
    class function Highlights(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
      const AFileName: string; const APosition: TTextPosition): TArray<TDocumentHighlight>; overload; static;
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Ohne Zuweisung gelten die Vorgaben.</summary>
    property SettingsFor: THighlightSettingsProvider read FSettingsFor write FSettingsFor;
  end;

implementation

uses
  Atlas.Common.Semantics.Namespaces,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Semantics.Definitions,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.RequestCancellation,
  Lsp.KeywordHighlights,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Index.Accesses,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Names,
  Atlas.Text.PathKeys;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDocumentHighlightsText = (FieldsTextDocumentUriAndPosition);

const
  cTexts: array[TDocumentHighlightsText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen in ';
     En: 'Fields "textDocument.uri" and "position" missing in '));

{$SCOPEDENUMS OFF}

function SameTarget(const A, B: TDefinitionTarget): Boolean;
begin
  Result := TPathKeys.Same(A.FileName, B.FileName) and (A.SelectionRange.StartPos = B.SelectionRange.StartPos);
end;

/// <summary>Art des Vorkommens ATree.Tokens[AIndex] von AWanted: Deklaration, Schreiben oder Lesen.</summary>
function KindAt(ATree: TSyntaxTree; AIndex: Integer; const AWanted: TDefinitionTarget; const AFileName: string;
  const ALookup: TFlowSignatureLookup): THighlightKind;
begin
  if TPathKeys.Same(AWanted.FileName, AFileName) and
    (AWanted.SelectionRange.StartPos = ATree.Tokens[AIndex].StartPos) then
  begin
    Exit(THighlightKind.Text);
  end;
  Result := THighlightKind.Read;
  if TIndexAccesses.At(ATree, AIndex, ALookup) = TIndexAccess.Write then
  begin
    Result := THighlightKind.Write;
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

{ TLspDocumentHighlights }

constructor TLspDocumentHighlights.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
  const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, AIndex, AEnsureUnit);
end;

constructor TLspDocumentHighlights.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex);
begin
  Create(AStore, AIndex, nil);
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
  mShared := TSyntaxTreeCache.Get(mDocument, mCancellation);
  ACancellation.ThrowIfCancellationRequested;
  // Zuerst zusammengehörige Schlüsselwörter (#307), sonst Bezeichner.
  mSettings := THighlightSettings.Default;
  if Assigned(FSettingsFor) then
  begin
    mSettings := FSettingsFor(mUri);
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
    Result := Highlights(mResolver, FIndex, ATree, TDocumentUris.ToPath(AUri), APosition, ACancellation);
  finally
    mResolver.Free;
  end;
end;

procedure TLspDocumentHighlights.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  ADispatcher.RegisterConcurrentRequest(cMethod, HandleHighlight);
end;

class function TLspDocumentHighlights.Highlights(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  ATree: TSyntaxTree; const AFileName: string; const APosition: TTextPosition;
  const ACancellation: IJsonRpcCancellationToken): TArray<TDocumentHighlight>;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
  mName: string;
  mWanted, mCandidate: TArray<TDefinitionTarget>;
  mHighlight: TDocumentHighlight;
  mFound: TList<TDocumentHighlight>;
  mLookup: TFlowSignatureLookup;
begin
  Result := nil;
  mTokens := ATree.Tokens;
  mIndex := IdentifierAt(mTokens, APosition);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mFound := TList<TDocumentHighlight>.Create;
  // Den Baum einmal auswerten statt je Vorkommen.
  AResolver.PinTree(ATree, AFileName);
  try
    mWanted := TDefinitions.Targets(AResolver, AIndex, ATree, AFileName, APosition, True);
    if Length(mWanted) = 0 then
    begin
      Exit;
    end;
    mName := TTextNames.WithoutAmpersand(mTokens[mIndex].Text);
    mLookup := TFlowSignatures.FromTree(ATree.Root);
    for mIndex := 0 to High(mTokens) do
    begin
      if (mTokens[mIndex].Kind <> TPascalTokenKind.Identifier) or
        not SameText(TTextNames.WithoutAmpersand(mTokens[mIndex].Text), mName) then
      begin
        Continue;
      end;
      if ACancellation <> nil then
      begin
        ACancellation.ThrowIfCancellationRequested;
      end;
      mCandidate := TDefinitions.Targets(AResolver, AIndex, ATree, AFileName, mTokens[mIndex].StartPos, True);
      if (Length(mCandidate) = 0) or not SameTarget(mCandidate[0], mWanted[0]) then
      begin
        Continue;
      end;
      mHighlight.Range := TTextRange.Create(mTokens[mIndex].StartPos, mTokens[mIndex].EndPos);
      mHighlight.Kind := KindAt(ATree, mIndex, mWanted[0], AFileName, mLookup);
      // Liste statt Result := Result + [...].
      mFound.Add(mHighlight);
    end;
    Result := mFound.ToArray;
  finally
    AResolver.UnpinTree;
    mFound.Free;
  end;
end;

class function TLspDocumentHighlights.Highlights(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  ATree: TSyntaxTree; const AFileName: string; const APosition: TTextPosition): TArray<TDocumentHighlight>;
begin
  Result := Highlights(AResolver, AIndex, ATree, AFileName, APosition, nil);
end;

initialization
  TAtlasTextTables.Add('Lsp.DocumentHighlights', cTexts);

end.
