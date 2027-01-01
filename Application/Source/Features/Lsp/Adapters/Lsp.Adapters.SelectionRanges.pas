/// <summary>Intelligente Auswahl (textDocument/selectionRange): zu jeder Position die Kette der umgebenden Bereiche von
/// innen nach außen, vom Bezeichner bis zur Unit.</summary>
/// <remarks>
/// Intelligente Auswahl für textDocument/selectionRange: Zu jeder Position
/// die Kette der umgebenden Bereiche von innen nach außen, z. B. Bezeichner →
/// Ausdruck → Anweisung → begin/end-Block → Methode → Klasse → Abschnitt → Datei.</remarks>
unit Lsp.Adapters.SelectionRanges;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  TLspSelectionRanges = class(TInterfacedObject, IJsonRpcFeature)
  public const
    cMethod = 'textDocument/selectionRange';
  private
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FStore: IDocumentStore;
    /// <summary>Beantwortet textDocument/selectionRange: je Position aus AParams eine Kette; JSON-null für unbekannte
    /// Dokumente.</summary>
    function HandleSelectionRange(const AParams: TJSONValue;
      const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  public
    /// <summary>Anfrage über die geöffneten Dokumente in AStore.</summary>
    constructor Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc);
    /// <summary>Registriert die Anfrage am Dispatcher.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Bereiche um AOffset, der innerste zuerst, ohne Doppelte.</summary>
    class function RangesAt(ATree: TSyntaxTree; AOffset: Integer): TArray<TTextRange>; static;
    /// <summary>SelectionRange des LSP mit parent-Kette. Der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const ARanges: TArray<TTextRange>): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.RequestCancellation,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSelectionRangesText = (FieldsTextDocumentUriAndPositions);

const
  cTexts: array[TSelectionRangesText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "positions" fehlen in ';
     En: 'Fields "textDocument.uri" and "positions" missing in '));

{$SCOPEDENUMS OFF}

// Erstes Kind, das den Bereich AStart..AEnd umschließt, sonst nil.
function ChildAround(ANode: TSyntaxNode; AStart, AEnd: Integer): TSyntaxNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if (ANode[mIndex].StartOffset <= AStart) and (AEnd <= ANode[mIndex].EndOffset) then
    begin
      Exit(ANode[mIndex]);
    end;
  end;
  Result := nil;
end;

procedure AddRange(var ARanges: TArray<TTextRange>; const ARange: TTextRange);
begin
  // Gleiche Bereiche hintereinander (z. B. Anweisung und ihr einziger Ausdruck) nur einmal.
  if (Length(ARanges) > 0) and (ARanges[High(ARanges)].StartPos = ARange.StartPos) and
    (ARanges[High(ARanges)].EndPos = ARange.EndPos) then
  begin
    Exit;
  end;
  ARanges := ARanges + [ARange];
end;

{ TLspSelectionRanges }

constructor TLspSelectionRanges.Create(const AStore: IDocumentStore; const ASourceOf: TPascalSourceFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FStore := AStore;
end;

function TLspSelectionRanges.HandleSelectionRange(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mCancellation: IPascalCancellation;
  mUri: string;
  mPositions: TJSONArray;
  mPosition: TJSONValue;
  mDocument: ITextDocument;
  mTree: TSyntaxTree;
  mShared: ISharedSyntaxTree;
  mItem: TJSONObject;
  mOffset: Integer;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONArray>('positions', mPositions)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TSelectionRangesText.FieldsTextDocumentUriAndPositions].Text + cMethod);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  // Erst in einer Variablen halten: Bei Übergabe als const würde das Objekt nie freigegeben.
  mCancellation := TRequestCancellation.Create(ACancellation);
  mShared := TSyntaxTreeCache.Get(mDocument, FSourceOf, mCancellation);
  mTree := mShared.Tree;
  ACancellation.ThrowIfCancellationRequested;
  Result := TJSONArray.Create;
  try
    for mPosition in mPositions do
    begin
      mOffset := mDocument.OffsetAt(TLspPositions.ReadPosition(mPosition));
      mItem := ToJson(RangesAt(mTree, mOffset));
      // Die Antwort braucht je Position ein Element; ohne Bereich die Position selbst.
      if mItem = nil then
      begin
        mItem := TJSONObject.Create;
        mItem.AddPair('range', TLspPositions.RangeToJson(TTextRange.Create(mDocument.PositionAt(mOffset),
          mDocument.PositionAt(mOffset))));
      end;
      TJSONArray(Result).AddElement(mItem);
    end;
  except
    Result.Free;
    raise;
  end;
end;

/// <summary>Token unter dem Cursor AOffset, auch Kommentare und Strings. Zwischen zwei Token gewinnt das rechte,
/// außer es ist ein Satzzeichen wie ";".</summary>
function TokenAt(ATree: TSyntaxTree; AOffset: Integer; out ABest: TPascalToken): Boolean;
var
  mToken: TPascalToken;
begin
  ABest := Default(TPascalToken);
  Result := False;
  for mToken in ATree.Tokens do
  begin
    if mToken.Offset > AOffset then
    begin
      Break;
    end;
    if AOffset < mToken.Offset + Length(mToken.Text) then
    begin
      if not (Result and (mToken.Kind = TPascalTokenKind.Symbol) and (ABest.Kind <> TPascalTokenKind.Symbol)) then
      begin
        ABest := mToken;
      end;
      Exit(True);
    end;
    if AOffset = mToken.Offset + Length(mToken.Text) then
    begin
      ABest := mToken;
      Result := True;
    end;
  end;
end;

/// <summary>Pfad von der Wurzel zum innersten Knoten, der AStart bis AEnd umschließt.</summary>
function PathTo(ATree: TSyntaxTree; AStart, AEnd: Integer): TArray<TSyntaxNode>;
var
  mPath: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  mPath := TList<TSyntaxNode>.Create;
  try
    mNode := ATree.Root;
    while mNode <> nil do
    begin
      mPath.Add(mNode);
      mNode := ChildAround(mNode, AStart, AEnd);
    end;
    Result := mPath.ToArray;
  finally
    mPath.Free;
  end;
end;

procedure TLspSelectionRanges.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  // Nebenläufig: Parsen großer Dateien blockiert die Nachrichtenschleife nicht.
  ARegistrar.RegisterConcurrentRequest(cMethod, HandleSelectionRange);
end;

class function TLspSelectionRanges.RangesAt(ATree: TSyntaxTree; AOffset: Integer): TArray<TTextRange>;
var
  mBest: TPascalToken;
  mPath: TArray<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex, mInnerStart, mInnerEnd: Integer;
begin
  Result := nil;
  mInnerStart := AOffset;
  mInnerEnd := AOffset;
  // Innerster Bereich: das Token unter dem Cursor.
  if TokenAt(ATree, AOffset, mBest) then
  begin
    AddRange(Result, TTextRange.Create(mBest.StartPos, mBest.EndPos));
    mInnerStart := mBest.Offset;
    mInnerEnd := mBest.Offset + Length(mBest.Text);
  end;
  mPath := PathTo(ATree, mInnerStart, mInnerEnd);
  for mIndex := High(mPath) downto 0 do
  begin
    mNode := mPath[mIndex];
    // Jeder Bereich muss den inneren umschließen (z. B. nicht bei Cursor vor dem ersten Token).
    if (mNode.StartOffset <= mInnerStart) and (mNode.EndOffset >= mInnerEnd) then
    begin
      AddRange(Result, TTextRange.Create(mNode.StartPos, mNode.EndPos));
      mInnerStart := mNode.StartOffset;
      mInnerEnd := mNode.EndOffset;
    end;
  end;
end;

class function TLspSelectionRanges.ToJson(const ARanges: TArray<TTextRange>): TJSONObject;
var
  mIndex: Integer;
  mItem: TJSONObject;
begin
  Result := nil;
  for mIndex := High(ARanges) downto 0 do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('range', TLspPositions.RangeToJson(ARanges[mIndex]));
    if Result <> nil then
    begin
      mItem.AddPair('parent', Result);
    end;
    Result := mItem;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.SelectionRanges', cTexts);

end.
