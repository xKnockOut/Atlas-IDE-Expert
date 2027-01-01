/// <summary>Typ- und Aufrufhierarchie des LSP über THierarchies.</summary>
/// <remarks>
///   - textDocument/prepareTypeHierarchy, typeHierarchy/supertypes, typeHierarchy/subtypes
///   - textDocument/prepareCallHierarchy, callHierarchy/incomingCalls, callHierarchy/outgoingCalls
/// Die Elemente rechnet Atlas.Common.Semantics.Hierarchies. Eingehende Aufrufe tragen ihre Einstufung im Feld
/// atlasConfidence (#1119), Aufrufe über Interface oder virtuelle Methode das Feld atlasDispatch (#1122).
/// Der Editor schickt das Element zurück; es wird über Datei, Name und Position der Deklaration
/// wiedergefunden.</remarks>
unit Lsp.Adapters.Hierarchies;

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
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Common.Semantics.Contract;

type
  TLspHierarchies = class(TProjectFeature, INamespaceFeature)
  public const
    cPrepareTypeMethod = 'textDocument/prepareTypeHierarchy';
    cSupertypesMethod = 'typeHierarchy/supertypes';
    cSubtypesMethod = 'typeHierarchy/subtypes';
    cPrepareCallMethod = 'textDocument/prepareCallHierarchy';
    cIncomingMethod = 'callHierarchy/incomingCalls';
    cOutgoingMethod = 'callHierarchy/outgoingCalls';
  private
    FNamespaces: TArray<string>;
    FSettingsFor: TReferenceSettingsProvider;
    /// <summary>Element an der Stelle aus AParams (textDocument.uri, position): Routine bei ACall, sonst Typ. null bei
    /// unbekanntem Dokument oder ohne Treffer; ungültige Parameter lösen EJsonRpcError aus.</summary>
    function Prepare(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken;
      ACall: Boolean): TJSONValue;
    /// <summary>textDocument/prepareTypeHierarchy: Typ an der Stelle als Array mit einem Element oder null.</summary>
    function HandlePrepareType(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>typeHierarchy/supertypes: direkte Vorfahren und Interfaces des Elements item.</summary>
    function HandleSupertypes(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>typeHierarchy/subtypes: direkte Nachfahren des Elements item aus dem Index.</summary>
    function HandleSubtypes(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>textDocument/prepareCallHierarchy: Routine an der Stelle als Array mit einem Element oder
    /// null.</summary>
    function HandlePrepareCall(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>callHierarchy/incomingCalls: Aufrufer des Elements item in den Projektdateien, nach den Einstellungen
    /// references.* seiner Datei.</summary>
    function HandleIncoming(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>callHierarchy/outgoingCalls: Aufrufe aus dem Rumpf des Elements item, mit Kennzeichnung von Interface-
    /// und virtuellen Aufrufen.</summary>
    function HandleOutgoing(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Hierarchien über AStore und AIndex; AReadText und AFiles liefern Text und Dateien des Projekts,
    /// AEnsureUnit lädt fehlende Units nach.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText;
      const AFiles: TReferenceFilesProvider); overload;
    /// <summary>Meldet die sechs Anfragen der Typ- und Aufrufhierarchie als nebenläufige Anfragen an ARegistrar
    /// an.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Liest ein TypeHierarchyItem bzw. CallHierarchyItem (name, uri, range, selectionRange, data); False,
    /// wenn ein Pflichtfeld fehlt. Ohne gültige Symbolart gilt Routine.</summary>
    class function ItemFromJson(const AValue: TJSONValue; out AItem: THierarchyItem): Boolean; static;
    /// <summary>CallHierarchyIncomingCall[] (AKey 'from') bzw. OutgoingCall[] (AKey 'to').</summary>
    class function CallsToJson(const ACalls: TArray<THierarchyCall>; const AKey: string): TJSONArray; static;
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Einstellungen references.* je Datei; nicht gesetzt: Vorgaben.</summary>
    property SettingsFor: TReferenceSettingsProvider read FSettingsFor write FSettingsFor;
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
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Semantics.RequestCancellation;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  THierarchiesText = (FieldItemMissingOrIncomplete, FieldsTextDocumentUriAndPosition);

const
  cTexts: array[THierarchiesText] of TAtlasText = (
    (De: 'Feld "item" fehlt oder ist unvollständig'; En: 'Field "item" missing or incomplete'),
    (De: 'Felder "textDocument.uri" und "position" fehlen'; En: 'Fields "textDocument.uri" and "position" missing'));

{$SCOPEDENUMS OFF}

{ TLspHierarchies }

constructor TLspHierarchies.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, ASourceOf, AIndex, AReadText, AFiles, AEnsureUnit);
end;

constructor TLspHierarchies.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const AFiles: TReferenceFilesProvider);
begin
  Create(AStore, ASourceOf, AIndex, AReadText, AFiles, nil);
end;

function TLspHierarchies.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspHierarchies.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

procedure TLspHierarchies.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cPrepareTypeMethod, HandlePrepareType);
  ARegistrar.RegisterConcurrentRequest(cSupertypesMethod, HandleSupertypes);
  ARegistrar.RegisterConcurrentRequest(cSubtypesMethod, HandleSubtypes);
  ARegistrar.RegisterConcurrentRequest(cPrepareCallMethod, HandlePrepareCall);
  ARegistrar.RegisterConcurrentRequest(cIncomingMethod, HandleIncoming);
  ARegistrar.RegisterConcurrentRequest(cOutgoingMethod, HandleOutgoing);
end;

function ItemsToJson(const AItems: TArray<THierarchyItem>): TJSONArray;
var
  mItem: THierarchyItem;
begin
  Result := TJSONArray.Create;
  for mItem in AItems do
  begin
    Result.AddElement(THierarchies.ItemToJson(mItem));
  end;
end;

function ReadItem(const AParams: TJSONValue): THierarchyItem;
var
  mValue: TJSONValue;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<TJSONValue>('item', mValue) and
    TLspHierarchies.ItemFromJson(mValue, Result)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[THierarchiesText.FieldItemMissingOrIncomplete].Text);
  end;
end;

function NewResolver(const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc;
  const ANamespaces: TArray<string>): TNameResolver;
begin
  Result := TNameResolver.Create(AIndex, AEnsureUnit);
  Result.Namespaces := ANamespaces;
end;

function TLspHierarchies.Prepare(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken;
  ACall: Boolean): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mPositionValue: TJSONValue;
  mDocument: ITextDocument;
  mTree: TSyntaxTree;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mItem: THierarchyItem;
  mFound: Boolean;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[THierarchiesText.FieldsTextDocumentUriAndPosition].Text);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, FSourceOf, mCancellation);
  mTree := mShared.Tree;
  ACancellation.ThrowIfCancellationRequested;
  mResolver := NewResolver(FIndex, FEnsureUnit, Namespaces);
  try
    if ACall then
    begin
      mFound := THierarchies.CallItemAt(mResolver, mTree, TDocumentUris.ToPath(mUri),
        TLspPositions.ReadPosition(mPositionValue), mItem);
    end
    else
    begin
      mFound := THierarchies.TypeItemAt(mResolver, mTree, TDocumentUris.ToPath(mUri),
        TLspPositions.ReadPosition(mPositionValue), mItem);
    end;
  finally
    mResolver.Free;
  end;
  if not mFound then
  begin
    Exit(TJSONNull.Create);
  end;
  Result := TJSONArray.Create;
  TJSONArray(Result).AddElement(THierarchies.ItemToJson(mItem));
end;

function TLspHierarchies.HandlePrepareType(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
begin
  Result := Prepare(AParams, ACancellation, False);
end;

function TLspHierarchies.HandlePrepareCall(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
begin
  Result := Prepare(AParams, ACancellation, True);
end;

function TLspHierarchies.HandleSupertypes(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mResolver: TNameResolver;
begin
  mResolver := NewResolver(FIndex, FEnsureUnit, Namespaces);
  try
    Result := ItemsToJson(THierarchies.Supertypes(mResolver, ReadItem(AParams), FReadText));
  finally
    mResolver.Free;
  end;
end;

function TLspHierarchies.HandleSubtypes(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
begin
  Result := ItemsToJson(THierarchies.Subtypes(FIndex, ReadItem(AParams)));
end;

function TLspHierarchies.HandleIncoming(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mResolver: TNameResolver;
  mFiles: TArray<string>;
  mItem: THierarchyItem;
  mSettings: TReferenceSettings;
begin
  if Assigned(FFiles) then
  begin
    mFiles := FFiles();
  end
  else
  begin
    mFiles := nil;
  end;
  mItem := ReadItem(AParams);
  if Assigned(FSettingsFor) then
  begin
    mSettings := FSettingsFor(TDocumentUris.FromPath(mItem.FileName));
  end
  else
  begin
    mSettings := TReferenceSettings.Default;
  end;
  mResolver := NewResolver(FIndex, FEnsureUnit, Namespaces);
  try
    Result := CallsToJson(THierarchies.IncomingCalls(THierarchyCallSource.Create(mResolver, FIndex, FReadText,
      FSourceOf, ACancellation), mItem, mFiles, mSettings), 'from');
  finally
    mResolver.Free;
  end;
end;

function TLspHierarchies.HandleOutgoing(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mResolver: TNameResolver;
begin
  mResolver := NewResolver(FIndex, FEnsureUnit, Namespaces);
  try
    Result := CallsToJson(THierarchies.OutgoingCalls(THierarchyCallSource.Create(mResolver, FIndex, FReadText,
      FSourceOf, ACancellation), ReadItem(AParams)), 'to');
  finally
    mResolver.Free;
  end;
end;

class function TLspHierarchies.ItemFromJson(const AValue: TJSONValue; out AItem: THierarchyItem): Boolean;
var
  mItem: TJSONObject;
  mUri: string;
  mRangeValue, mSelectionValue: TJSONValue;
  mKind: Integer;
begin
  AItem := Default(THierarchyItem);
  Result := (AValue is TJSONObject) and TJSONObject(AValue).TryGetValue<string>('name', AItem.Name) and
    TJSONObject(AValue).TryGetValue<string>('uri', mUri) and
    TJSONObject(AValue).TryGetValue<TJSONValue>('range', mRangeValue) and
    TJSONObject(AValue).TryGetValue<TJSONValue>('selectionRange', mSelectionValue);
  if not Result then
  begin
    Exit;
  end;
  mItem := TJSONObject(AValue);
  AItem.FileName := TDocumentUris.ToPath(mUri);
  AItem.Range := TLspPositions.ReadRange(mRangeValue);
  AItem.SelectionRange := TLspPositions.ReadRange(mSelectionValue);
  if not mItem.TryGetValue<string>('data.container', AItem.Container) then
  begin
    AItem.Container := '';
  end;
  if mItem.TryGetValue<Integer>('data.symbolKind', mKind) and (mKind >= Ord(Low(TIndexSymbolKind))) and
    (mKind <= Ord(High(TIndexSymbolKind))) then
  begin
    AItem.SymbolKind := TIndexSymbolKind(mKind);
  end
  else
  begin
    AItem.SymbolKind := TIndexSymbolKind.Routine;
  end;
end;

class function TLspHierarchies.CallsToJson(const ACalls: TArray<THierarchyCall>; const AKey: string): TJSONArray;
var
  mCall: THierarchyCall;
  mEntry, mDispatch: TJSONObject;
  mRanges: TJSONArray;
  mRange: TTextRange;
begin
  Result := TJSONArray.Create;
  for mCall in ACalls do
  begin
    mEntry := TJSONObject.Create;
    Result.AddElement(mEntry);
    mEntry.AddPair(AKey, THierarchies.ItemToJson(mCall.Item));
    mRanges := TJSONArray.Create;
    mEntry.AddPair('fromRanges', mRanges);
    for mRange in mCall.Ranges do
    begin
      mRanges.AddElement(TLspPositions.RangeToJson(mRange));
    end;
    // Erweiterung (#1119); Editoren ohne Kenntnis übergehen das Feld.
    mEntry.AddPair('atlasConfidence', mCall.Confidence.ToJson);
    // Erweiterung (#1122): Aufruf über Interface bzw. virtuelle Methode mit der Zahl der Umsetzungen.
    if mCall.Dispatch <> TReferenceReason.None then
    begin
      mDispatch := TJSONObject.Create;
      mDispatch.AddPair('kind', TReferenceConfidence.NameOfReason(mCall.Dispatch));
      mDispatch.AddPair('implementations', TJSONNumber.Create(mCall.Implementations));
      mEntry.AddPair('atlasDispatch', mDispatch);
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Hierarchies', cTexts);

end.
