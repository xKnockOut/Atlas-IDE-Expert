/// <summary>„Sichtbarkeit anheben“ und „Eigenschaft anlegen“ über das Protokoll (#2108).</summary>
/// <remarks>
///   - Code-Aktionen „Sichtbarkeit von X auf protected/public anheben“ auf der
///     Deklaration eines Mitglieds (refactoring.raiseVisibility).
///   - Befehl atlas.server.memberActions [uri, position, name]: die Aktionen
///     für ein Mitglied, das die Vervollständigung als nicht sichtbar meldet,
///     als Code-Aktionen mit WorkspaceEdit für die Datei der Deklaration; zuerst
///     „Eigenschaft anlegen“ (nur bei Feldern), dann „Sichtbarkeit anheben“. Die
///     Datei muss nicht im Editor geöffnet sein.
/// Die Änderungen selbst liefert Editing.Internals.RaiseVisibility.</remarks>
unit Editing.Internals.RaiseVisibility.Protocol;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  TRaiseVisibilityProtocol = class
  public const
    cCommand = 'atlas.server.memberActions';
  public
    /// <summary>Code-Aktionen „Sichtbarkeit anheben“ für das Mitglied an ARange.StartPos als JSON; der Aufrufer
    /// übernimmt die Objekte.</summary>
    class function Actions(const AUri, AText: string; ATree: TSyntaxTree; const ARange: TTextRange):
      TArray<TJSONObject>; static;
    /// <summary>Alle Aktionen für das Mitglied AName, dessen Deklaration an APosition in AText steht, als
    /// JSON-Array von Code-Aktionen; leer, wenn es keine gibt. Aktionen, die einen Merge-Konflikt berühren, fehlen.
    /// Parst AText selbst. Der Aufrufer übernimmt das Array.</summary>
    class function Execute(const AUri, AText: string; const ASourceOf: TPascalSourceFunc;
      const APosition: TTextPosition; const AName: string):
      TJSONArray; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443),
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.CodeActions.Contract,
  Editing.Internals.RaiseVisibility,
  Atlas.Common.CodeActions.Json;

{ TRaiseVisibilityProtocol }

class function TRaiseVisibilityProtocol.Actions(const AUri, AText: string; ATree: TSyntaxTree;
  const ARange: TTextRange): TArray<TJSONObject>;
var
  mAction: TCodeAction;
begin
  Result := nil;
  for mAction in TRaiseVisibility.Actions(AText, ATree, ARange.StartPos, '', False) do
  begin
    Result := Result + [TCodeActionsJson.ActionToJson(AUri, mAction)];
  end;
end;

class function TRaiseVisibilityProtocol.Execute(const AUri, AText: string; const ASourceOf: TPascalSourceFunc;
  const APosition: TTextPosition;
  const AName: string): TJSONArray;
var
  mTree: TSyntaxTree;
  mAction: TCodeAction;
  mConflicts: TArray<TTextRange>;
begin
  mConflicts := TConflictGuard.Areas(AText);
  Result := TJSONArray.Create;
  mTree := TSyntaxTreeCache.ParseFile(TDocumentUris.PathOrSelf(AUri), AText, ASourceOf);
  try
    for mAction in TRaiseVisibility.Actions(AText, mTree, APosition, AName, True) do
    begin
      if not TConflictGuard.Touches(mConflicts, mAction.Edits) then
      begin
        Result.AddElement(TCodeActionsJson.ActionToJson(AUri, mAction));
      end;
    end;
  finally
    mTree.Free;
  end;
end;

end.
