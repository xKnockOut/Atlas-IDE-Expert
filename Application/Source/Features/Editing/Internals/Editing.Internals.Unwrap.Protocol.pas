/// <summary>„Umschließung entfernen“ über das Protokoll: Befehl atlas.server.unwrap.</summary>
/// <remarks>
/// „Umschließung entfernen“ über das Protokoll (#657): Befehl
/// atlas.server.unwrap [uri, position, Einrückungsbreite?] liefert die
/// umschließenden Konstrukte am Cursor mit ihren Varianten:
///   {"candidates": [{"kind": "tryFinally", "range": …, "note": "loopVariable",
///     "noteText": "I", "variants": [{"kind": "keepFinally", "branch": 0,
///     "edits": [{"range": …, "newText": …}], "keep": [range …],
///     "remove": [range …]}]}]}
/// Die Edits einer Variante sind ein Rückgängig-Schritt im Plugin. Bei with
/// stammen sie aus „with auflösen“ (#50) mit der Namensauflösung des Servers;
/// ist das nicht eindeutig, trägt der Eintrag note "withUnresolved" mit dem
/// Grund und keine Varianten.</remarks>
unit Editing.Internals.Unwrap.Protocol;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.Unwrap,
  Editing.Internals.Refactorings;

type
  TUnwrapProtocol = class
  public const
    cCommand = 'atlas.server.unwrap';
  public
    /// <summary>Konstrukte an APosition als JSON; AIndentWidth &lt;= 0 = Breite aus dem Formatierstil. EJsonRpcError,
    /// solange AText Merge-Konflikte enthält. Der Aufrufer übernimmt das Objekt.</summary>
    class function Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AText: string;
      const APosition: TTextPosition; const AContext: TRefactoringContext; AIndentWidth: Integer): TJSONObject;
      static;
    /// <summary>Antwort mit den Kandidaten, ihren Varianten, Edits und Hinweisen als JSON; der Aufrufer übernimmt das
    /// Objekt.</summary>
    class function ToJson(const ACandidates: TArray<TUnwrapCandidate>): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.ConflictGuard,
  Editing.Internals.WithResolution,
  Atlas.Common.JsonRpc.Positions;

{ TUnwrapProtocol }

class function TUnwrapProtocol.Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AText: string;
  const APosition: TTextPosition; const AContext: TRefactoringContext; AIndentWidth: Integer): TJSONObject;
var
  mOptions: TUnwrapOptions;
  mText: string;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mContext: TRefactoringContext;
  mReason: string;
begin
  // Das Konstrukt reicht leicht über einen Konfliktblock, von dem der Baum nur eine Fassung kennt.
  if TConflictGuard.Blocks(AText, mReason) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, mReason);
  end;
  mOptions := TUnwrapOptions.Default;
  mOptions.IndentWidth := AIndentWidth;
  if mOptions.IndentWidth <= 0 then
  begin
    mOptions.IndentWidth := AContext.Style.IndentSize;
  end;
  mText := AText;
  mTree := ATree;
  mResolver := AResolver;
  mContext := AContext;
  if mResolver <> nil then
  begin
    mOptions.ResolveWith :=
      function(AWith: TSyntaxNode; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean
      var
        Resolved: TWithResolved;
      begin
        Result := TWithResolution.Resolve(mText, mTree, AWith, TEditingRefactorings.WithLookup(mResolver, mTree,
          mContext.FileName), TEditingRefactorings.ExtractOptions(mContext), Resolved);
        AEdits := Resolved.Action.Edits;
        AReason := Resolved.Reason;
      end;
  end;
  Result := ToJson(TUnwrap.Candidates(AText, ATree, APosition, mOptions));
end;

class function TUnwrapProtocol.ToJson(const ACandidates: TArray<TUnwrapCandidate>): TJSONObject;
var
  mCandidates, mVariants: TJSONArray;
  mCandidate: TUnwrapCandidate;
  mChoice: TUnwrapVariant;
  mItem, mVariantItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  mCandidates := TJSONArray.Create;
  Result.AddPair('candidates', mCandidates);
  for mCandidate in ACandidates do
  begin
    mItem := TJSONObject.Create;
    mCandidates.AddElement(mItem);
    mItem.AddPair('kind', TUnwrap.KindName(mCandidate.Kind));
    mItem.AddPair('range', TLspPositions.RangeToJson(mCandidate.Range));
    mItem.AddPair('note', TUnwrap.NoteName(mCandidate.Note));
    mItem.AddPair('noteText', mCandidate.NoteText);
    mVariants := TJSONArray.Create;
    mItem.AddPair('variants', mVariants);
    for mChoice in mCandidate.Variants do
    begin
      mVariantItem := TJSONObject.Create;
      mVariants.AddElement(mVariantItem);
      mVariantItem.AddPair('kind', TUnwrap.VariantName(mChoice.Kind));
      mVariantItem.AddPair('branch', TJSONNumber.Create(mChoice.Branch));
      mVariantItem.AddPair('edits', TLspPositions.EditsToJson(mChoice.Edits));
      mVariantItem.AddPair('keep', TLspPositions.RangesToJson(mChoice.Keep));
      mVariantItem.AddPair('remove', TLspPositions.RangesToJson(mChoice.Remove));
    end;
  end;
end;

end.
