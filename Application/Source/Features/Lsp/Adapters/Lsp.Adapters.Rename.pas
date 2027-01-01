/// <summary>Umbenennen des LSP (textDocument/prepareRename und textDocument/rename, #30) über TRenames.</summary>
/// <remarks>
/// Prüfung, Stellen und Konflikte rechnet Atlas.Common.Semantics.Renames. Erschlossene Stellen, die nicht geändert
/// werden, nennt die Antwort im Feld atlasUnchanged (#1119), damit der Editor sie zum Prüfen zeigt.</remarks>
unit Lsp.Adapters.Rename;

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
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Typkommentare beim Umbenennen anpassen (#1838) je Datei.</summary>
  TRenameTypeCommentsFunc = reference to function(const AUri: string): Boolean;

  TLspRename = class(TProjectFeature, INamespaceFeature)
  public const
    cPrepareMethod = 'textDocument/prepareRename';
    cRenameMethod = 'textDocument/rename';
  private
    FNamespaces: TArray<string>;
    FSettingsFor: TReferenceSettingsProvider;
    FTypeCommentsFor: TRenameTypeCommentsFunc;
    /// <summary>Projektdateien vom Anbieter; leer ohne Anbieter.</summary>
    function ProjectFiles: TArray<string>;
    /// <summary>textDocument/prepareRename: Bereich und Platzhalter des Namens an der Stelle; null bei unbekanntem
    /// Dokument. Ist er nicht umbenennbar, EJsonRpcError mit dem Grund für den Editor.</summary>
    function HandlePrepare(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>textDocument/rename: WorkspaceEdit (changes) mit allen Stellen, dazu atlasUnchanged mit erschlossenen,
    /// nicht geänderten Stellen; null bei unbekanntem Dokument.</summary>
    function HandleRename(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Einstellungen references.* für AUri (SettingsFor oder Vorgaben).</summary>
    function SettingsOf(const AUri: string): TReferenceSettings;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Umbenennen über AStore und AIndex; AReadText und AFiles liefern Text und Dateien des Projekts,
    /// AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider); overload;
    /// <summary>Meldet prepareRename und rename als nebenläufige Anfragen an ARegistrar an.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>renameProvider für die Server-Fähigkeiten: {"prepareProvider": true}; der Aufrufer übernimmt das
    /// Objekt.</summary>
    class function Capability: TJSONObject; static;
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Einstellungen references.* je Datei; nicht gesetzt: Vorgaben.</summary>
    property SettingsFor: TReferenceSettingsProvider read FSettingsFor write FSettingsFor;
    /// <summary>Typkommentare mit umbenennen (#1838); nicht gesetzt: ja.</summary>
    property TypeCommentsFor: TRenameTypeCommentsFunc read FTypeCommentsFor write FTypeCommentsFor;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Namespaces,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Semantics.Renames,
  Atlas.Common.Semantics.RequestCancellation,
  System.SysUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRenameText = (FieldsTextDocumentUriAndPosition, FieldsTextDocumentUriPositionAnd);

const
  cTexts: array[TRenameText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen in ';
     En: 'Fields "textDocument.uri" and "position" missing in '),
    (De: 'Felder "textDocument.uri", "position" und "newName" fehlen in ';
     En: 'Fields "textDocument.uri", "position" and "newName" missing in '));

{$SCOPEDENUMS OFF}

{ TLspRename }

constructor TLspRename.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, ASourceOf, AIndex, AReadText, AFiles, AEnsureUnit);
end;

constructor TLspRename.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider);
begin
  Create(AStore, ASourceOf, AIndex, AReadText, AFiles, nil);
end;

function TLspRename.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspRename.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

procedure TLspRename.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cPrepareMethod, HandlePrepare);
  ARegistrar.RegisterConcurrentRequest(cRenameMethod, HandleRename);
end;

class function TLspRename.Capability: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('prepareProvider', TJSONBool.Create(True));
end;

function TLspRename.ProjectFiles: TArray<string>;
begin
  if Assigned(FFiles) then
  begin
    Result := FFiles();
  end
  else
  begin
    Result := nil;
  end;
end;

function TLspRename.SettingsOf(const AUri: string): TReferenceSettings;
begin
  if Assigned(FSettingsFor) then
  begin
    Result := FSettingsFor(AUri);
  end
  else
  begin
    Result := TReferenceSettings.Default;
  end;
end;

function TLspRename.HandlePrepare(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mPositionValue: TJSONValue;
  mDocument: ITextDocument;
  mTree: TSyntaxTree;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mChecked: TRenameCheck;
  mFiles: TArray<string>;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TRenameText.FieldsTextDocumentUriAndPosition].Text + cPrepareMethod);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  mFiles := ProjectFiles;
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, FSourceOf, mCancellation);
  mTree := mShared.Tree;
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    mResolver.Namespaces := Namespaces;
    mChecked := TRenames.Check(mResolver, FIndex, mTree, TDocumentUris.ToPath(mUri),
      TLspPositions.ReadPosition(mPositionValue), mFiles);
  finally
    mResolver.Free;
  end;
  // Der Editor zeigt die Fehlermeldung an.
  if mChecked.Error <> '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, mChecked.Error);
  end;
  Result := TJSONObject.Create;
  TJSONObject(Result).AddPair('range', TLspPositions.RangeToJson(mChecked.Range));
  TJSONObject(Result).AddPair('placeholder', mChecked.Name);
end;

/// <summary>Ersetzungen je Datei als "changes" einer WorkspaceEdit.</summary>
function ChangesJson(const AEdits: TArray<TRenameEdit>): TJSONObject;
var
  mEdit: TRenameEdit;
  mUri: string;
  mList: TJSONArray;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    for mEdit in AEdits do
    begin
      mUri := TDocumentUris.FromPath(mEdit.FileName);
      mList := Result.GetValue(mUri) as TJSONArray;
      if mList = nil then
      begin
        mList := TJSONArray.Create;
        Result.AddPair(mUri, mList);
      end;
      mItem := TJSONObject.Create;
      mItem.AddPair('range', TLspPositions.RangeToJson(mEdit.Range));
      mItem.AddPair('newText', mEdit.NewText);
      mList.AddElement(mItem);
    end;
  except
    Result.Free;
    raise;
  end;
end;

/// <summary>Erschlossene Stellen, die nicht geändert werden (Erweiterung atlasUnchanged, #1119).</summary>
function UnchangedJson(const AUnchanged: TArray<TReferenceLocation>): TJSONArray;
var
  mLocation: TReferenceLocation;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mLocation in AUnchanged do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('uri', TDocumentUris.FromPath(mLocation.FileName));
    mItem.AddPair('range', TLspPositions.RangeToJson(mLocation.Range));
    mItem.AddPair('atlasConfidence', mLocation.Confidence.ToJson);
  end;
end;

function TLspRename.HandleRename(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mUri, mNewName: string;
  mPosition: TJSONValue;
  mDocument: ITextDocument;
  mCancellation: IPascalCancellation;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mFound: TArray<TRenameEdit>;
  mUnchanged: TArray<TReferenceLocation>;
  mRequest: TRenameRequest;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPosition) and
    TJSONObject(AParams).TryGetValue<string>('newName', mNewName)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TRenameText.FieldsTextDocumentUriPositionAnd].Text + cRenameMethod);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  // In einer Variablen: Als const-Argument würde das Objekt nie gezählt und bliebe liegen.
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, FSourceOf, mCancellation);
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    mResolver.Namespaces := Namespaces;
    mRequest := TRenameRequest.Create(Trim(mNewName), True, SettingsOf(mUri), ACancellation);
    mRequest.TypeComments := not Assigned(FTypeCommentsFor) or FTypeCommentsFor(mUri);
    mFound := TRenames.Edits(mResolver, FIndex, mShared.Tree, TReferenceSearch.Create(TDocumentUris.ToPath(mUri),
      TLspPositions.ReadPosition(mPosition), True, ProjectFiles, FReadText, FSourceOf), mRequest, mUnchanged);
  finally
    mResolver.Free;
  end;
  Result := TJSONObject.Create;
  TJSONObject(Result).AddPair('changes', ChangesJson(mFound));
  // Editoren ohne Kenntnis der Erweiterung übergehen atlasUnchanged.
  if Length(mUnchanged) > 0 then
  begin
    TJSONObject(Result).AddPair('atlasUnchanged', UnchangedJson(mUnchanged));
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Rename', cTexts);

end.
