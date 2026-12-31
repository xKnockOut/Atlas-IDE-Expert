/// <summary>Marken geänderter Einträge und Zeilen „Zeilen gelöscht“ in der Liste der Gliederung.</summary>
/// <remarks>
/// Was geändert ist, sagt IAtlasOutlineChangePlan (#2576). Gelöschte Zeilen eines Typs außerhalb seiner Mitglieder
/// bekommen nach seinen eigenen Mitgliedern die Zeile „Zeilen gelöscht (n)“.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.ChangeRows;

interface

uses
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Changes,
  Atlas.IDE.Editor.Outline.Hosting.ExtraRows;

type
  /// <summary>Überträgt die Änderungen einer Gliederung auf ihre Zeilen.</summary>
  TAtlasOutlineChangeRows = class
  public
    /// <summary>Trägt die Marken aus ASet in die Einträge der Zeilen ARows ein; Verweise und Zeilen ohne Knoten
    /// bleiben ohne Punkt.</summary>
    class procedure Mark(const ARows: TArray<TAtlasOutlineRow>; const ASet: TAtlasOutlineChangeSet); static;
    /// <summary>ARows mit Marken und den Zeilen „Zeilen gelöscht (n)“ unter ihren Typen; deren Beschreibungen kommen
    /// zu AExtras dazu.</summary>
    class function Build(const ARows: TArray<TAtlasOutlineRow>; const ASet: TAtlasOutlineChangeSet;
      var AExtras: TAtlasOutlineExtraRows): TArray<TAtlasOutlineRow>; static;
    /// <summary>Zeigt die Liste mit beiden Ständen dieselben Zeilen, höchstens mit anderen Punkten? AOnlyChanged: Der
    /// Filter „Nur geänderte“ gilt.</summary>
    class function SameRows(const ALeft, ARight: TAtlasOutlineChangeSet; AOnlyChanged: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Editor.Outline.Hosting.Texts;

const
  /// <summary>Punkt der Zeile je Stand des Eintrags.</summary>
  cChanges: array[TAtlasOutlineNodeChange] of TAtlasOutlineChange = (TAtlasOutlineChange.None,
    TAtlasOutlineChange.Added, TAtlasOutlineChange.Modified);

{ TAtlasOutlineChangeRows }

class procedure TAtlasOutlineChangeRows.Mark(const ARows: TArray<TAtlasOutlineRow>;
  const ASet: TAtlasOutlineChangeSet);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ARows) do
  begin
    ARows[mIndex].Change := TAtlasOutlineChange.None;
    if (ARows[mIndex].Kind = TAtlasOutlineRowKind.Node) and (ARows[mIndex].Node <= High(ASet.Marks)) then
    begin
      ARows[mIndex].Change := cChanges[ASet.Marks[ARows[mIndex].Node]];
    end;
  end;
end;

/// <summary>Beschreibung der Zeile „Zeilen gelöscht (n)“ unter dem Typ ATypeNode.</summary>
function DeletedExtra(ATypeNode, ACount: Integer): TAtlasOutlineExtraRow;
begin
  Result := Default(TAtlasOutlineExtraRow);
  Result.Style := TAtlasOutlineExtraStyle.Deleted;
  Result.Text := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDeletedLines, [ACount]);
  Result.TypeNode := ATypeNode;
end;

/// <summary>Stelle hinter den eigenen Mitgliedern des Typs in Zeile AIndex, vor seinen geerbten Zeilen.</summary>
function BehindMembers(ARows: TList<TAtlasOutlineRow>; AIndex: Integer): Integer;
begin
  Result := AIndex + 1;
  while (Result < ARows.Count) and (ARows[Result].Depth > ARows[AIndex].Depth) and
    not ((ARows[Result].Kind = TAtlasOutlineRowKind.Extra) and (ARows[Result].Node = ARows[AIndex].Node)) do
  begin
    Inc(Result);
  end;
end;

class function TAtlasOutlineChangeRows.Build(const ARows: TArray<TAtlasOutlineRow>;
  const ASet: TAtlasOutlineChangeSet; var AExtras: TAtlasOutlineExtraRows): TArray<TAtlasOutlineRow>;
var
  mRows: TList<TAtlasOutlineRow>;
  mRow: TAtlasOutlineRow;
  mIndex: Integer;
begin
  mRows := TList<TAtlasOutlineRow>.Create;
  try
    mRows.AddRange(ARows);
    // Von unten: Ein verschachtelter Typ am Ende seines Typs bekommt seinen Hinweis vor diesem.
    for mIndex := High(ARows) downto 0 do
    begin
      mRow := ARows[mIndex];
      if (mRow.Kind <> TAtlasOutlineRowKind.Node) or (mRow.Node > High(ASet.Deleted)) or
        (ASet.Deleted[mRow.Node] = 0) then
      begin
        Continue;
      end;
      AExtras := AExtras + [DeletedExtra(mRow.Node, ASet.Deleted[mRow.Node])];
      mRow.Kind := TAtlasOutlineRowKind.Extra;
      mRow.Extra := High(AExtras);
      mRow.Depth := mRow.Depth + 1;
      mRow.Matched := True;
      mRows.Insert(BehindMembers(mRows, mIndex), mRow);
    end;
    Result := mRows.ToArray;
  finally
    mRows.Free;
  end;
  Mark(Result, ASet);
end;

class function TAtlasOutlineChangeRows.SameRows(const ALeft, ARight: TAtlasOutlineChangeSet;
  AOnlyChanged: Boolean): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft.Marks) = Length(ARight.Marks);
  mIndex := 0;
  while Result and (mIndex <= High(ALeft.Marks)) do
  begin
    Result := (ALeft.Deleted[mIndex] = ARight.Deleted[mIndex]) and (not AOnlyChanged or
      (ALeft.Own[mIndex] = ARight.Own[mIndex]));
    Inc(mIndex);
  end;
end;

end.
