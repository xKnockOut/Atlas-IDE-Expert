/// <summary>Richtet die Fassungen eines Konfliktblocks für den Vergleich nebeneinander aus.</summary>
/// <remarks>
/// Vergleich der Fassungen eines Merge-Konflikts (#1892): mit Basis (Dreiwege) stehen eigene und andere Fassung neben
/// der Basiszeile, aus der sie entstanden sind; ohne Basis stehen beide direkt nebeneinander. Eingefügte Zeilen
/// bekommen gegenüber eine Lücke.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Rows;

interface

uses
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Richtet die Fassungen eines Blocks zeilenweise aneinander aus.</summary>
  TAtlasConflictRows = class
  public
    /// <summary>Zeilen zu ABlock von oben nach unten.</summary>
    class function Align(const ABlock: TConflictBlock): TArray<TAtlasConflictRow>; static;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Diff;

type
  /// <summary>Eine Fassung, auf die Zeilen der Grundlage verteilt.</summary>
  TAlignedSide = record
    /// <summary>Je Zeile der Grundlage die Zeile dieser Fassung oder eine Lücke.</summary>
    Cells: TArray<TAtlasConflictCell>;
    /// <summary>Je Zeile der Grundlage (und einmal dahinter) die davor eingefügten Zeilen.</summary>
    Inserted: TArray<TArray<string>>;
  end;

/// <summary>Zelle mit AText; AChanged: weicht von der Grundlage ab.</summary>
function CellOf(const AText: string; AChanged: Boolean): TAtlasConflictCell;
begin
  Result.Has := True;
  Result.Text := AText;
  Result.Changed := AChanged;
end;

/// <summary>ASide auf die Zeilen von AGround verteilt.</summary>
function Distributed(const AGround, ASide: TArray<string>): TAlignedSide;
var
  mHunk: TTextLineHunk;
  mIndex, mBehind: Integer;
begin
  Result := Default(TAlignedSide);
  SetLength(Result.Cells, Length(AGround));
  SetLength(Result.Inserted, Length(AGround) + 1);
  for mIndex := 0 to High(AGround) do
  begin
    Result.Cells[mIndex] := CellOf(AGround[mIndex], False);
  end;
  for mHunk in TTextDiff.Hunks(AGround, ASide) do
  begin
    mBehind := mHunk.OldStart + mHunk.OldCount;
    for mIndex := 0 to Max(mHunk.OldCount, mHunk.NewCount) - 1 do
    begin
      if mIndex >= mHunk.OldCount then
      begin
        Result.Inserted[mBehind] := Result.Inserted[mBehind] + [ASide[mHunk.NewStart + mIndex]];
      end
      else if mIndex >= mHunk.NewCount then
      begin
        Result.Cells[mHunk.OldStart + mIndex] := Default(TAtlasConflictCell);
      end
      else
      begin
        Result.Cells[mHunk.OldStart + mIndex] := CellOf(ASide[mHunk.NewStart + mIndex], True);
      end;
    end;
  end;
end;

/// <summary>Zeile AIndex der eingefügten Zeilen ALines; dahinter eine Lücke.</summary>
function InsertedCell(const ALines: TArray<string>; AIndex: Integer): TAtlasConflictCell;
begin
  Result := Default(TAtlasConflictCell);
  if AIndex <= High(ALines) then
  begin
    Result := CellOf(ALines[AIndex], True);
  end;
end;

/// <summary>Zeilen für die vor einer Zeile der Grundlage eingefügten Zeilen beider Fassungen.</summary>
function InsertedRows(const AMine, ATheirs: TArray<string>): TArray<TAtlasConflictRow>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Max(Length(AMine), Length(ATheirs)));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Mine := InsertedCell(AMine, mIndex);
    Result[mIndex].Base := Default(TAtlasConflictCell);
    Result[mIndex].Theirs := InsertedCell(ATheirs, mIndex);
  end;
end;

{ TAtlasConflictRows }

class function TAtlasConflictRows.Align(const ABlock: TConflictBlock): TArray<TAtlasConflictRow>;
var
  mGround: TArray<string>;
  mMine, mTheirs: TAlignedSide;
  mRow: TAtlasConflictRow;
  mIndex: Integer;
  mHasBase: Boolean;
begin
  mHasBase := ABlock.BaseLine >= 0;
  // Ohne Basis ist die eigene Fassung die Grundlage.
  mGround := ABlock.Mine;
  if mHasBase then
  begin
    mGround := ABlock.Base;
  end;
  mMine := Distributed(mGround, ABlock.Mine);
  mTheirs := Distributed(mGround, ABlock.Theirs);
  Result := InsertedRows(mMine.Inserted[0], mTheirs.Inserted[0]);
  for mIndex := 0 to High(mGround) do
  begin
    mRow := Default(TAtlasConflictRow);
    mRow.Mine := mMine.Cells[mIndex];
    mRow.Theirs := mTheirs.Cells[mIndex];
    if mHasBase then
    begin
      mRow.Base := CellOf(mGround[mIndex], False);
    end
    else
    begin
      mRow.Mine.Changed := not mRow.Theirs.Has or mRow.Theirs.Changed;
    end;
    Result := Result + [mRow] + InsertedRows(mMine.Inserted[mIndex + 1], mTheirs.Inserted[mIndex + 1]);
  end;
end;

end.
