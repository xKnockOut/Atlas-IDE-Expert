/// <summary>Vergleich zweier Stände einer Unit nach Klassen und Methoden als JSON für den Atlas-Vergleich (#2055).
/// </summary>
/// <remarks>
/// Teil "tree" der Antwort von atlas.server.compareUnits, wenn die Argumente "tree": true enthalten:
///   {"parsed": true, "entries": [{"state": same, moved, changed, added, removed oder renamed, "move": up oder down,
///   "kind": uses, type, field, routine, property, value, section oder rest, "owner": Typ, "name", "oldName", "place":
///   interface, implementation oder Sichtbarkeit, "oldPlace", "old": [von, bis, …], "new": [von, bis, …]}]}
/// Zeilen ab 1, je Block zwei Zahlen. Leere Texte und Listen fehlen. Lässt sich ein Stand nicht zerlegen, ist parsed
/// false; "side" (old oder new) und "line" nennen dann den ersten Syntaxfehler.
/// Den Zeilenvergleich eines Eintrags rechnet das Plugin aus seinen Texten.</remarks>
unit Lsp.VersionTree;

interface

uses
  System.JSON;

type
  /// <summary>Antwort des Servers zum Vergleichsbaum einer Unit.</summary>
  TLspVersionTree = class
  public
    /// <summary>Vergleicht AOldText mit ANewText; der Aufrufer übernimmt das Objekt.</summary>
    class function Compare(const AOldText, ANewText: string): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.History.PartMatching,
  Atlas.Common.History.StructuredDiff,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.History.StructuredTree,
  Atlas.Text.Json;

const
  cOld = 'old';
  cNew = 'new';
  /// <summary>Namen der Zustände in der Antwort.</summary>
  cStates: array[TStructuredState] of string = ('same', 'moved', 'changed', 'added', 'removed', 'renamed');
  /// <summary>Namen der Richtungen; '' fehlt in der Antwort.</summary>
  cMoves: array[TPartMove] of string = ('', 'up', 'down');
  /// <summary>Namen der Arten in der Antwort.</summary>
  cKinds: array[TStructuredPartKind] of string = ('uses', 'type', 'field', 'routine', 'property', 'value', 'section',
    'rest');

/// <summary>Setzt die Zeilenblöcke ALines ab 1 als AName; ohne Blöcke fehlt der Eintrag.</summary>
procedure AddLines(AObject: TJSONObject; const AName: string; const ALines: TArray<TStructuredLines>);
var
  mArray: TJSONArray;
  mBlock: TStructuredLines;
begin
  if Length(ALines) = 0 then
  begin
    Exit;
  end;
  mArray := TJSONArray.Create;
  AObject.AddPair(AName, mArray);
  for mBlock in ALines do
  begin
    mArray.Add(mBlock.First + 1);
    mArray.Add(mBlock.Last + 1);
  end;
end;

/// <summary>Eintrag der Antwort zu ANode.</summary>
function NodeJson(const ANode: TStructuredNode): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'state', cStates[ANode.State]);
  TJsonBuild.AddText(Result, 'move', cMoves[ANode.Move]);
  TJsonBuild.AddText(Result, 'kind', cKinds[ANode.Kind]);
  TJsonBuild.AddText(Result, 'owner', ANode.Owner);
  TJsonBuild.AddText(Result, 'name', ANode.Name);
  TJsonBuild.AddText(Result, 'oldName', ANode.OldName);
  TJsonBuild.AddText(Result, 'place', ANode.Place);
  TJsonBuild.AddText(Result, 'oldPlace', ANode.OldPlace);
  AddLines(Result, cOld, ANode.OldLines);
  AddLines(Result, cNew, ANode.NewLines);
end;

{ TLspVersionTree }

class function TLspVersionTree.Compare(const AOldText, ANewText: string): TJSONObject;
var
  mTree: TStructuredTreeResult;
  mEntries: TJSONArray;
  mNode: TStructuredNode;
  mSide: string;
begin
  mTree := TStructuredTree.Compare(AOldText, ANewText);
  Result := TJSONObject.Create;
  Result.AddPair('parsed', TJSONBool.Create(mTree.Parsed));
  if not mTree.Parsed then
  begin
    mSide := cNew;
    if mTree.OldFailed then
    begin
      mSide := cOld;
    end;
    TJsonBuild.AddText(Result, 'side', mSide);
    TJsonBuild.AddNumber(Result, 'line', mTree.FailedLine + 1);
    Exit;
  end;
  mEntries := TJSONArray.Create;
  Result.AddPair('entries', mEntries);
  for mNode in mTree.Nodes do
  begin
    mEntries.AddElement(NodeJson(mNode));
  end;
end;

end.
