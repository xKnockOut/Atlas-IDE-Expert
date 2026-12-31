/// <summary>Mitglieder in der Gliederung umordnen: wann Ziehen geht und wohin das Mitglied im Quelltext
/// kommt.</summary>
/// <remarks>
/// Mitglieder in der Gliederung umordnen (#2373) ohne VCL:
/// - CanDrag sperrt das Ziehen bei Suchtext und jeder Ordnung außer
///   Quelltextreihenfolge, weil die Liste dann nicht die Reihenfolge im
///   Quelltext zeigt.
/// - Drop beschreibt die Ablage eines Mitglieds auf einer Zeile (obere Hälfte:
///   davor, untere: dahinter), Step den Schritt mit Strg+Alt+↑/↓ zum
///   Nachbarn derselben Klasse in den gezeigten Zeilen.
/// - HintOf ist der Hinweis während des Ziehens („B hinter C verschieben ·
///   Rumpf folgt · wird public“), Arguments die Argumente von
///   atlas.server.reorderMember. Ob das Ziel in einem anderen Typ Vorfahr oder
///   Nachfahr ist, entscheidet der Server.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.ReorderPlan;

interface

uses
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Members;

type
  /// <summary>Mitglied Source vor bzw. hinter Target (Knoten); DeclarationOnly: der Rumpf bleibt stehen.</summary>
  TAtlasOutlineReorder = record
    Source: Integer;
    Target: Integer;
    After: Boolean;
    DeclarationOnly: Boolean;
  end;

  /// <summary>Stand der Gliederung für das Ziehen.</summary>
  TAtlasOutlineDragState = record
    Nodes: TAtlasOutlineNodes;
    /// <summary>Gezeigte Zeilen, Index wie in der Liste.</summary>
    Rows: TArray<TAtlasOutlineRow>;
    /// <summary>Sagt, was ein Mitglied einer Klasse ist.</summary>
    Members: IAtlasOutlineMemberPlan;
    /// <summary>Einstellung, Empfänger, Ordnung und Suchtext erlauben das Umordnen.</summary>
    CanReorder: Boolean;
  end;

  /// <summary>Umordnen AReorder ausführen.</summary>
  TAtlasOutlineReorderProc = reference to procedure(const AReorder: TAtlasOutlineReorder);

  TAtlasOutlineReorderPlan = class
  public const
    cCommand = 'atlas.server.reorderMember';
  public
    /// <summary>Darf in der Ordnung ASort mit Suchtext AFilterText gezogen werden?</summary>
    class function CanDrag(ASort: TAtlasOutlineSort; const AFilterText: string): Boolean; static;
    /// <summary>Lässt sich der Knoten ANode ziehen (Mitglied einer Klasse)?</summary>
    class function CanStart(const AState: TAtlasOutlineDragState; ANode: Integer): Boolean; static;
    /// <summary>Ablage von ASource auf der gezeigten Zeile ARow (DeclarationOnly bleibt aus); False, wenn dort kein
    /// anderes Mitglied einer Klasse steht.</summary>
    class function Drop(const AState: TAtlasOutlineDragState; ASource, ARow: Integer; AAfter: Boolean;
      out AReorder: TAtlasOutlineReorder): Boolean; static;
    /// <summary>Strg+Alt+↑ bzw. ↓ (ADown) auf der gezeigten Zeile ARow: vor den vorigen bzw. hinter den nächsten
    /// Nachbarn derselben Klasse. False ohne Nachbarn.</summary>
    class function Step(const AState: TAtlasOutlineDragState; ARow: Integer; ADown: Boolean;
      out AReorder: TAtlasOutlineReorder): Boolean; static;
    /// <summary>Hinweis während des Ziehens.</summary>
    class function HintOf(const ANodes: TAtlasOutlineNodes; const AReorder: TAtlasOutlineReorder): string; static;
    /// <summary>Argumente von atlas.server.reorderMember für die Datei AUri.</summary>
    class function Arguments(const AUri: string; const ANodes: TAtlasOutlineNodes;
      const AReorder: TAtlasOutlineReorder): string; static;
    /// <summary>Sichtbarkeit als Schlüsselwort („strict private“ …); '' bei None.</summary>
    class function VisibilityName(AVisibility: TAtlasOutlineVisibility): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Editor.Outline.Hosting.Texts;

{ TAtlasOutlineReorderPlan }

class function TAtlasOutlineReorderPlan.CanDrag(ASort: TAtlasOutlineSort; const AFilterText: string): Boolean;
begin
  Result := (ASort = TAtlasOutlineSort.Source) and (Trim(AFilterText) = '');
end;

class function TAtlasOutlineReorderPlan.CanStart(const AState: TAtlasOutlineDragState; ANode: Integer): Boolean;
begin
  Result := AState.Members.OwnerOf(AState.Nodes, ANode) >= 0;
end;

/// <summary>Knoten der gezeigten Zeile ARow, wenn sie einen Eintrag (keinen Verweis, keine Kopfzeile) zeigt; -1
/// sonst.</summary>
function NodeOfRow(const ARows: TArray<TAtlasOutlineRow>; ARow: Integer): Integer;
begin
  Result := -1;
  if (ARow >= 0) and (ARow <= High(ARows)) and (ARows[ARow].Kind = TAtlasOutlineRowKind.Node) then
  begin
    Result := ARows[ARow].Node;
  end;
end;

class function TAtlasOutlineReorderPlan.Drop(const AState: TAtlasOutlineDragState; ASource, ARow: Integer;
  AAfter: Boolean; out AReorder: TAtlasOutlineReorder): Boolean;
var
  mTarget: Integer;
begin
  AReorder := Default(TAtlasOutlineReorder);
  mTarget := NodeOfRow(AState.Rows, ARow);
  Result := CanStart(AState, ASource) and CanStart(AState, mTarget) and (mTarget <> ASource);
  if Result then
  begin
    AReorder.Source := ASource;
    AReorder.Target := mTarget;
    AReorder.After := AAfter;
  end;
end;

class function TAtlasOutlineReorderPlan.Step(const AState: TAtlasOutlineDragState; ARow: Integer; ADown: Boolean;
  out AReorder: TAtlasOutlineReorder): Boolean;
var
  mSource, mOwner, mRow, mDelta, mNode: Integer;
begin
  AReorder := Default(TAtlasOutlineReorder);
  Result := False;
  mSource := NodeOfRow(AState.Rows, ARow);
  mOwner := AState.Members.OwnerOf(AState.Nodes, mSource);
  if mOwner < 0 then
  begin
    Exit;
  end;
  mDelta := 1;
  if not ADown then
  begin
    mDelta := -1;
  end;
  mRow := ARow + mDelta;
  while (mRow >= 0) and (mRow <= High(AState.Rows)) do
  begin
    mNode := NodeOfRow(AState.Rows, mRow);
    if mNode = mOwner then
    begin
      Exit;
    end;
    if AState.Members.OwnerOf(AState.Nodes, mNode) = mOwner then
    begin
      AReorder.Source := mSource;
      AReorder.Target := mNode;
      AReorder.After := ADown;
      Exit(True);
    end;
    Inc(mRow, mDelta);
  end;
end;

class function TAtlasOutlineReorderPlan.HintOf(const ANodes: TAtlasOutlineNodes;
  const AReorder: TAtlasOutlineReorder): string;
var
  mSource, mTarget: TAtlasOutlineNode;
begin
  mSource := ANodes[AReorder.Source];
  mTarget := ANodes[AReorder.Target];
  if mSource.Parent <> mTarget.Parent then
  begin
    Result := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDragOtherType,
      [mSource.Name, ANodes[mTarget.Parent].Name]);
    Exit;
  end;
  if AReorder.After then
  begin
    Result := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDragAfter, [mSource.Name, mTarget.Name]);
  end
  else
  begin
    Result := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDragBefore,
      [mSource.Name, mTarget.Name]);
  end;
  if AReorder.DeclarationOnly then
  begin
    Result := Result + TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineDragDeclarationOnly);
  end
  else if mSource.Body >= 0 then
  begin
    Result := Result + TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineDragBody);
  end;
  if mSource.Visibility <> mTarget.Visibility then
  begin
    Result := Result + TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDragVisibility,
      [VisibilityName(mTarget.Visibility)]);
  end;
end;

/// <summary>Position {line, character} des Namens von ANode.</summary>
function PositionOf(const ANode: TAtlasOutlineNode): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('line', TJSONNumber.Create(ANode.NameLine));
  Result.AddPair('character', TJSONNumber.Create(ANode.NameCharacter));
end;

class function TAtlasOutlineReorderPlan.Arguments(const AUri: string; const ANodes: TAtlasOutlineNodes;
  const AReorder: TAtlasOutlineReorder): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(AUri);
    mArguments.AddElement(PositionOf(ANodes[AReorder.Source]));
    mArguments.AddElement(PositionOf(ANodes[AReorder.Target]));
    mOptions := TJSONObject.Create;
    mOptions.AddPair('after', TJSONBool.Create(AReorder.After));
    mOptions.AddPair('declarationOnly', TJSONBool.Create(AReorder.DeclarationOnly));
    mArguments.AddElement(mOptions);
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

class function TAtlasOutlineReorderPlan.VisibilityName(AVisibility: TAtlasOutlineVisibility): string;
begin
  Result := TAtlasOutline.cVisibilityNames[AVisibility];
end;

end.
