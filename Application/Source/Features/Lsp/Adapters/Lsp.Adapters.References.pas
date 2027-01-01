/// <summary>Referenzsuche (textDocument/references, #29) über TReferences, mit der Einstufung je Stelle
/// (atlasConfidence) und der Art des Zugriffs (atlasAccess).</summary>
/// <remarks>
/// Referenzsuche (textDocument/references, #29): beantwortet die Anfrage über
/// TReferences (Atlas.Common.Semantics.References) und nennt die Einstufung je
/// Stelle im Feld atlasConfidence, die Art (read, write, call, address, type,
/// unknown; #2994) im Feld atlasAccess.</remarks>
unit Lsp.Adapters.References;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.InactiveRegions,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Feature,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract;

type
  TLspReferences = class(TProjectFeature, INamespaceFeature)
  public const
    cMethod = 'textDocument/references';
  private
    FNamespaces: TArray<string>;
    FSettingsFor: TReferenceSettingsProvider;
    /// <summary>Beantwortet textDocument/references (Arbeitsthread): Stellen zum Symbol an der Position aus AParams,
    /// mit Deklaration nach includeDeclaration; JSON-null ohne Dokument.</summary>
    function HandleReferences(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Referenzsuche über AStore und AIndex; AReadText und AFiles liefern Text und Dateien des Projekts,
    /// AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider); overload;
    /// <summary>Registriert textDocument/references als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Einstellungen references.* je Datei; nicht gesetzt: Vorgaben.</summary>
    property SettingsFor: TReferenceSettingsProvider read FSettingsFor write FSettingsFor;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Namespaces,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Semantics.RequestCancellation,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Index.Accesses,
  Atlas.Common.Semantics.References.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TReferencesText = (FieldsTextDocumentUriAndPosition);

const
  cTexts: array[TReferencesText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen in ';
     En: 'Fields "textDocument.uri" and "position" missing in '));

{$SCOPEDENUMS OFF}

{ TLspReferences }

constructor TLspReferences.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, ASourceOf, AIndex, AReadText, AFiles, AEnsureUnit);
end;

constructor TLspReferences.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider);
begin
  Create(AStore, ASourceOf, AIndex, AReadText, AFiles, nil);
end;

function TLspReferences.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspReferences.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

procedure TLspReferences.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, HandleReferences);
end;

/// <summary>Antwort auf textDocument/references zu AFound.</summary>
function LocationsJson(const AFound: TArray<TReferenceLocation>): TJSONArray;
var
  mLocation: TReferenceLocation;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mLocation in AFound do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('uri', TDocumentUris.FromPath(mLocation.FileName));
    mItem.AddPair('range', TLspPositions.RangeToJson(mLocation.Range));
    // Erweiterung (#1119): sicher oder erschlossen mit Grund; Editoren ohne Kenntnis übergehen das Feld.
    mItem.AddPair('atlasConfidence', mLocation.Confidence.ToJson);
    // Erweiterung (#2994): Art des Zugriffs.
    mItem.AddPair('atlasAccess', TIndexAccesses.Name(mLocation.Access));
    Result.AddElement(mItem);
  end;
end;

function TLspReferences.HandleReferences(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mPositionValue: TJSONValue;
  mIncludeDeclaration: Boolean;
  mTree, mOwnTree: TSyntaxTree;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mFiles: TArray<string>;
  mFound: TArray<TReferenceLocation>;
  mSettings: TReferenceSettings;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TReferencesText.FieldsTextDocumentUriAndPosition].Text + cMethod);
  end;
  if not TJSONObject(AParams).TryGetValue<Boolean>('context.includeDeclaration', mIncludeDeclaration) then
  begin
    mIncludeDeclaration := True;
  end;
  // Erst in einer Variablen halten: Bei Übergabe als const würde das Objekt nie freigegeben.
  mCancellation := TRequestCancellation.Create(ACancellation);
  mTree := ReferenceTreeOf(FStore, FReadText, FSourceOf, mUri, mCancellation, mShared, mOwnTree);
  if mTree = nil then
  begin
    Exit(TJSONNull.Create);
  end;
  try
    mFiles := nil;
    if Assigned(FFiles) then
    begin
      mFiles := FFiles();
    end;
    ACancellation.ThrowIfCancellationRequested;
    mSettings := TReferenceSettings.Default;
    if Assigned(FSettingsFor) then
    begin
      mSettings := FSettingsFor(mUri);
    end;
    mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
    try
      mResolver.Namespaces := Namespaces;
      mFound := TReferences.Find(mResolver, FIndex, mTree, TReferenceSearch.Create(TDocumentUris.ToPath(mUri),
        TLspPositions.ReadPosition(mPositionValue), mIncludeDeclaration, mFiles, FReadText, FSourceOf), mSettings,
        ACancellation);
    finally
      mResolver.Free;
    end;
  finally
    mOwnTree.Free;
  end;
  Result := LocationsJson(mFound);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.References', cTexts);

end.
