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
unit Lsp.Internals.SymbolHighlights;

interface

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  {$SCOPEDENUMS ON}
  /// <summary>Werte wie DocumentHighlightKind des LSP.</summary>
  THighlightKind = (Text = 1, Read = 2, Write = 3);
  {$SCOPEDENUMS OFF}

  TDocumentHighlight = record
    Range: TTextRange;
    Kind: THighlightKind;
  end;

  /// <summary>Vorkommen eines Symbols in einem Baum.</summary>
  TSymbolHighlights = class
  public
    /// <summary>Vorkommen des Symbols an APosition in ATree, in Textreihenfolge.</summary>
    class function Highlights(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
      const AFileName: string; const APosition: TTextPosition;
      const ACancellation: IJsonRpcCancellationToken): TArray<TDocumentHighlight>; overload; static;
    /// <summary>Wie oben ohne Abbruch (ACancellation = nil).</summary>
    class function Highlights(AResolver: TNameResolver; const AIndex: ISymbolIndex; ATree: TSyntaxTree;
      const AFileName: string; const APosition: TTextPosition): TArray<TDocumentHighlight>; overload; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Semantics.Definitions,
  Atlas.Common.Pascal.Contract,
  Lsp.Internals.KeywordHighlights,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Index.Accesses,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Names,
  Atlas.Text.PathKeys;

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

{ TSymbolHighlights }

class function TSymbolHighlights.Highlights(AResolver: TNameResolver; const AIndex: ISymbolIndex;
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

class function TSymbolHighlights.Highlights(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  ATree: TSyntaxTree; const AFileName: string; const APosition: TTextPosition): TArray<TDocumentHighlight>;
begin
  Result := Highlights(AResolver, AIndex, ATree, AFileName, APosition, nil);
end;

end.
