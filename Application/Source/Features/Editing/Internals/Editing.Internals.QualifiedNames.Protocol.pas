/// <summary>Befehl atlas.server.qualifiedName: voll qualifizierter Name des Symbols unter dem Cursor (#128).</summary>
/// <remarks>LSP hat keinen Zugriff auf die Zwischenablage: Der Befehl liefert den Namen als String, das Kopieren
/// übernimmt der Client. Den Namen bildet Atlas.Common.Semantics.QualifiedNames.</remarks>
unit Editing.Internals.QualifiedNames.Protocol;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract;

type
  /// <summary>Befehl atlas.server.qualifiedName.</summary>
  TQualifiedNamesProtocol = class
  public const
    cCommand = 'atlas.server.qualifiedName';
  public
    /// <summary>Befehl atlas.server.qualifiedName mit den Argumenten URI, Position {line, character} und
    /// optional true für Parametertypen. Ergebnis ist der Name als String; EJsonRpcError ohne Symbol.</summary>
    class function Execute(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc; const AIndex: ISymbolIndex;
      const AEnsureUnit: TEnsureUnitFunc; const ANamespaces: TArray<string>; const AArguments: TJSONArray): TJSONValue;
      static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.QualifiedNames,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TQualifiedNamesProtocolText = (URIAndPositionExpected, DocumentIsNotOpen);

const
  cTexts: array[TQualifiedNamesProtocolText] of TAtlasText = (
    (De: 'Erwartet werden URI und Position'; En: 'URI and position expected'),
    (De: 'Dokument ist nicht geöffnet: '; En: 'Document is not open: '));

{$SCOPEDENUMS OFF}

{ TQualifiedNamesProtocol }

class function TQualifiedNamesProtocol.Execute(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc;
  const AIndex: ISymbolIndex;
  const AEnsureUnit: TEnsureUnitFunc; const ANamespaces: TArray<string>; const AArguments: TJSONArray): TJSONValue;
var
  mUri, mName, mError: string;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mWithParameters: Boolean;
begin
  if (AArguments = nil) or (AArguments.Count < 2) or not (AArguments.Items[0] is TJSONString) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TQualifiedNamesProtocolText.URIAndPositionExpected].Text);
  end;
  mUri := AArguments.Items[0].Value;
  mWithParameters := (AArguments.Count > 2) and (AArguments.Items[2] is TJSONBool) and
    TJSONBool(AArguments.Items[2]).AsBoolean;
  if not AStore.TryGet(mUri, mDocument) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TQualifiedNamesProtocolText.DocumentIsNotOpen].Text + mUri);
  end;
  mShared := TSyntaxTreeCache.Get(mDocument, ASourceOf);
  mResolver := TNameResolver.Create(AIndex, AEnsureUnit);
  try
    mResolver.Namespaces := ANamespaces;
    if not TQualifiedNames.At(mResolver, AIndex, mShared.Tree, TQualifiedNameRequest.Create(TDocumentUris.ToPath(mUri),
      TLspPositions.ReadPosition(AArguments.Items[1]), mWithParameters), mName, mError) then
    begin
      raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
    end;
  finally
    mResolver.Free;
  end;
  Result := TJSONString.Create(mName);
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.QualifiedNames.Protocol', cTexts);

end.
