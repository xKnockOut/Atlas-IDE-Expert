/// <summary>Parameterhilfe (textDocument/signatureHelp): alle Überladungen der aufgerufenen Routine mit aktivem
/// Parameter, ///-Dokumentation, Formatplatzhaltern und erlaubten Werten.</summary>
/// <remarks>Die Auswertung selbst steht in Lsp.Internals.SignatureHelp.</remarks>
unit Lsp.Adapters.SignatureHelp;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.SignatureHelp,
  Lsp.Contract.Editor,
  Atlas.Common.Semantics.Feature,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Formatroutinen je Dokument, siehe Lsp.Internals.SignatureHelp.</summary>
  TFormatRoutinesFunc = Lsp.Internals.SignatureHelp.TFormatRoutinesFunc;

  TLspSignatureHelp = class(TIndexFeature, INamespaceFeature)
  public const
    cMethod = 'textDocument/signatureHelp';
  private
    FReadText: TDocumentReadText;
    FNamespaces: TArray<string>;
    FFormatRoutinesFor: TFormatRoutinesFunc;
    FSettingsFor: TLspSettingsFunc;
    /// <summary>Beantwortet textDocument/signatureHelp (Arbeitsthread): Signaturen an der Position aus AParams;
    /// JSON-null ohne Dokument oder Aufruf.</summary>
    function Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  private
    /// <summary>Unter TSharedNamespaces gelesen und ersetzt: Die Komposition setzt sie
    /// beim Laden eines Projekts, Anfragen lesen sie in Worker-Threads.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Ersetzt die Namespaces unter TSharedNamespaces; laufende Anfragen behalten ihren gelesenen
    /// Stand.</summary>
    procedure SetNamespaces(const AValue: TArray<string>);
  public
    /// <summary>Parameterhilfe über AStore und AIndex; AReadText liest andere Dateien, AEnsureUnit lädt fehlende Units
    /// nach.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText;
      const AEnsureUnit: TEnsureUnitFunc); overload;
    /// <summary>Wie oben mit AEnsureUnit = nil.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText); overload;
    /// <summary>Registriert textDocument/signatureHelp als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>signatureHelpProvider mit ( und , als Auslöser.</summary>
    class function Capability: TJSONObject; static;
    /// <summary>Unit-Namespaces des Projekts (DCC_Namespace) für die Namensauflösung.</summary>
    property Namespaces: TArray<string> read GetNamespaces write SetNamespaces;
    /// <summary>Formatroutinen je Dokument (#451); ohne gelten die eingebauten.</summary>
    property FormatRoutinesFor: TFormatRoutinesFunc read FFormatRoutinesFor write FFormatRoutinesFor;
    /// <summary>Einstellungen je Dokument (hints.xmlDocAtBody, #2426); ohne gilt die Vorgabe.</summary>
    property SettingsFor: TLspSettingsFunc read FSettingsFor write FSettingsFor;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Semantics.Namespaces,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.RequestCancellation,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Hints.Settings;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSignatureHelpText = (FieldsTextDocumentUriAndPosition);

const
  cTexts: array[TSignatureHelpText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen'; En: 'Fields "textDocument.uri" and "position" missing'));

{ TLspSignatureHelp }

constructor TLspSignatureHelp.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText; const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create(AStore, ASourceOf, AIndex, AEnsureUnit);
  FReadText := AReadText;
end;

constructor TLspSignatureHelp.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText);
begin
  Create(AStore, ASourceOf, AIndex, AReadText, nil);
end;

function TLspSignatureHelp.GetNamespaces: TArray<string>;
begin
  Result := TSharedNamespaces.Read(FNamespaces);
end;

procedure TLspSignatureHelp.SetNamespaces(const AValue: TArray<string>);
begin
  TSharedNamespaces.Write(FNamespaces, AValue);
end;

function TLspSignatureHelp.Handle(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mPositionValue: TJSONValue;
  mDocument: ITextDocument;
  mTree: TSyntaxTree;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mHelp: TSignatureHelp;
  mRequest: TSignatureHelpRequest;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TSignatureHelpText.FieldsTextDocumentUriAndPosition].Text);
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
    mRequest := TSignatureHelpRequest.Create(mResolver, FIndex, mTree, mDocument.Text, TDocumentUris.ToPath(mUri),
      FReadText);
    if Assigned(FFormatRoutinesFor) then
    begin
      mRequest.Routines := FFormatRoutinesFor(mUri);
    end;
    if Assigned(FSettingsFor) then
    begin
      mRequest.XmlDocAtBody := THintSettings.From(FSettingsFor(mUri)).XmlDocAtBody;
    end;
    mHelp := TSignatureHelps.HelpAt(mRequest, TLspPositions.ReadPosition(mPositionValue));
  finally
    mResolver.Free;
  end;
  Result := TSignatureHelps.ToJson(mHelp);
end;

procedure TLspSignatureHelp.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, Handle);
end;

class function TLspSignatureHelp.Capability: TJSONObject;
var
  mTriggers, mRetriggers: TJSONArray;
begin
  mTriggers := TJSONArray.Create;
  mTriggers.Add('(');
  mTriggers.Add(',');
  mRetriggers := TJSONArray.Create;
  mRetriggers.Add(')');
  Result := TJSONObject.Create;
  Result.AddPair('triggerCharacters', mTriggers);
  Result.AddPair('retriggerCharacters', mRetriggers);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.SignatureHelp', cTexts);

end.
