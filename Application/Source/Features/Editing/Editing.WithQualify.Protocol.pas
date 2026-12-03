unit Editing.WithQualify.Protocol;

// atlas/qualifyWithExpression (Strg+F7 im Fenster „Auswerten“): textDocument,
// position (erstes Zeichen des Ausdrucks, Zeile und Zeichen ab 0) und
// expression. Antwort {"expression": …}: der Ausdruck mit vorangestellter
// with-Variable bzw. unverändert, wenn er zu keiner gehört, es nicht eindeutig
// ist oder das Dokument fehlt. Die Logik liegt in Editing.WithQualify, ob ein
// Name zu einem with gehört, sagt die Namensauflösung.

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Editing.WithQualify;

type
  TWithQualifyProtocol = class
  public const
    cMethod = 'atlas/qualifyWithExpression';
  private
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FEnsureUnit: TEnsureUnitFunc;
    function Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  public
    constructor Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex; const AEnsureUnit: TEnsureUnitFunc);
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Herkunft eines Namens über AResolver (with-Mitglieder in ATree der Datei AFileName).</summary>
    class function Lookup(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string): TWithMemberFunc;
      static;
    /// <summary>AExpression an AOffset ergänzt; ohne AResolver unverändert.</summary>
    class function Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText, AExpression: string;
      AOffset: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.RequestCancellation,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Localization.Texts,
  Editing.WithResolution;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TWithQualifyProtocolText = (FieldsMissing);

const
  cTexts: array[TWithQualifyProtocolText] of TAtlasText = (
    (De: 'Felder "textDocument.uri", "position" und "expression" fehlen in ';
     En: 'Fields "textDocument.uri", "position" and "expression" missing in '));

{$SCOPEDENUMS OFF}

{ TWithQualifyProtocol }

constructor TWithQualifyProtocol.Create(const AStore: IDocumentStore; const AIndex: ISymbolIndex;
  const AEnsureUnit: TEnsureUnitFunc);
begin
  inherited Create;
  FStore := AStore;
  FIndex := AIndex;
  FEnsureUnit := AEnsureUnit;
end;

/// <summary>Antwort {"expression": AExpression}.</summary>
function Answer(const AExpression: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('expression', AExpression);
end;

function TWithQualifyProtocol.Handle(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri, mExpression: string;
  mPositionValue: TJSONValue;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mResolver: TNameResolver;
  mQualified: string;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue) and
    TJSONObject(AParams).TryGetValue<string>('expression', mExpression)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TWithQualifyProtocolText.FieldsMissing].Text + cMethod);
  end;
  if (FIndex = nil) or not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(Answer(Trim(mExpression)));
  end;
  // Erst in einer Variablen halten: Bei Übergabe als const würde das Objekt nie freigegeben.
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, mCancellation);
  ACancellation.ThrowIfCancellationRequested;
  mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
  try
    mQualified := Execute(mResolver, mShared.Tree, TDocumentUris.ToPath(mUri), mDocument.Text, mExpression,
      mDocument.OffsetAt(TLspPositions.ReadPosition(mPositionValue)));
  finally
    mResolver.Free;
  end;
  ACancellation.ThrowIfCancellationRequested;
  Result := Answer(mQualified);
end;

procedure TWithQualifyProtocol.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  ADispatcher.RegisterConcurrentRequest(cMethod, Handle);
end;

class function TWithQualifyProtocol.Lookup(AResolver: TNameResolver; ATree: TSyntaxTree;
  const AFileName: string): TWithMemberFunc;
var
  mFileName: string;
begin
  mFileName := AFileName;
  Result :=
    function(const AName: string; AOffset: Integer; out AStatement: TSyntaxNode; out AElement: Integer): TWithOwner
    var
      mWith: TResolvedWithMember;
    begin
      AStatement := nil;
      AElement := -1;
      if AResolver.Queries.WithMember(ATree, mFileName, AName, AOffset, mWith) then
      begin
        AStatement := mWith.Statement;
        AElement := mWith.Element;
        Result := TWithOwner.Element;
      end
      else if mWith.Unknown then
      begin
        Result := TWithOwner.Unknown;
      end
      else
      begin
        Result := TWithOwner.Other;
      end;
    end;
end;

class function TWithQualifyProtocol.Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText,
  AExpression: string; AOffset: Integer): string;
begin
  if AResolver = nil then
  begin
    Exit(Trim(AExpression));
  end;
  Result := TWithQualify.Qualify(ATree, AText, AExpression, AOffset, Lookup(AResolver, ATree, AFileName));
end;

end.
