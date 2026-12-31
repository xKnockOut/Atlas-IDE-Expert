/// <summary>Richtet die Fassungen eines Konfliktblocks für den Vergleich nebeneinander aus.</summary>
/// <remarks>
/// Vergleich der Fassungen eines Merge-Konflikts (#1892): mit Basis (Dreiwege) stehen eigene und andere Fassung neben
/// der Basiszeile, aus der sie entstanden sind; ohne Basis stehen beide direkt nebeneinander. Eingefügte Zeilen
/// bekommen gegenüber eine Lücke.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Internals.Rows;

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
  mIndex: Integer;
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
    if mHunk.NewCount > mHunk.OldCount then
    begin
      Result.Inserted[mHunk.OldStart + mHunk.OldCount] := Copy(ASide, mHunk.NewStart + mHunk.OldCount,
        mHunk.NewCount - mHunk.OldCount);
    end;
    for mIndex := 0 to mHunk.OldCount - 1 do
    begin
      if mIndex >= mHunk.NewCount then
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

/// <summary>Legt ARows ab Stelle ANext in ATarget ab und zählt ANext weiter; ATarget hat dafür Platz.</summary>
procedure Put(const ARows: TArray<TAtlasConflictRow>; const ATarget: TArray<TAtlasConflictRow>; var ANext: Integer);
var
  mRow: TAtlasConflictRow;
begin
  for mRow in ARows do
  begin
    ATarget[ANext] := mRow;
    Inc(ANext);
  end;
end;

/// <summary>Zeilen des Vergleichs: je Zeile der Grundlage eine und an jeder Stelle die längere Einfügung.</summary>
function RowCount(const AMine, ATheirs: TAlignedSide): Integer;
var
  mIndex: Integer;
begin
  Result := Length(AMine.Cells);
  for mIndex := 0 to High(AMine.Inserted) do
  begin
    Inc(Result, Max(Length(AMine.Inserted[mIndex]), Length(ATheirs.Inserted[mIndex])));
  end;
end;

{ TAtlasConflictRows }

class function TAtlasConflictRows.Align(const ABlock: TConflictBlock): TArray<TAtlasConflictRow>;
var
  mGround: TArray<string>;
  mMine, mTheirs: TAlignedSide;
  mRow: TAtlasConflictRow;
  mIndex, mNext: Integer;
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
  // In einem Stück anlegen: Ist eine Datei neu formatiert, hat der Block leicht zehntausend Zeilen.
  Result := nil;
  SetLength(Result, RowCount(mMine, mTheirs));
  mNext := 0;
  Put(InsertedRows(mMine.Inserted[0], mTheirs.Inserted[0]), Result, mNext);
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
    Result[mNext] := mRow;
    Inc(mNext);
    Put(InsertedRows(mMine.Inserted[mIndex + 1], mTheirs.Inserted[mIndex + 1]), Result, mNext);
  end;
end;

end.
