/// <summary>Ausdrücke in allen Threads auswerten ohne VCL und Open Tools API: die Tabelle von „Parallel
/// auswerten“.</summary>
/// <remarks>
/// Ausdrücke in allen Threads auswerten (#866), ohne VCL und Open Tools API: die Tabelle des Fensters
/// „Parallel auswerten“.
///   - Zeilen sind Threads (Kennung, Name, Ort des obersten eigenen Rahmens #578), Spalten die Ausdrücke. Spalte 0 ist
///     der Thread, Spalte 1 der Ort, ab Spalte 2 folgen die Ausdrücke (cFirstValue).
///   - Ein Wert, der sich im Thread nicht auswerten lässt (unbekannter Bezeichner), steht als „–“ da.
///   - Threads ohne eigenen Rahmen (Pool im Leerlauf, Systemthreads) sind ausgeblendet, außer AShowAll.
///   - Filter je Spalte: Zeilen, deren Text in der Spalte den Filtertext enthält (ohne Groß-/Kleinschreibung).
///   - Markierte Threads (#852) stehen oben; darunter nach der gewählten Spalte, Zahlen nach Wert, sonst nach Text;
///     bei Gleichstand bleibt die Reihenfolge der IDE.
///   - Ab TAtlasParallelWatch.cAutoLimit Threads wertet Atlas erst auf Knopfdruck aus.
///   - Zellen, Zeilen, Filter, Reihenfolge und Spalten stehen in Atlas.IDE.Debugger.Debug.Contract.ParallelWatch.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ParallelWatch;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Contract.ParallelWatch;

type
  /// <summary>Tabelle von „Parallel auswerten“ (siehe Kopf).</summary>
  TAtlasParallelTable = record
  public
    /// <summary>Zeilen aus AStacks mit AColumns offenen Zellen; AFlagged: markierte Threads (#852).</summary>
    class function Rows(const AStacks: TAtlasDebugThreadStacks; AColumns: Integer;
      const AFlagged: TAtlasDebugThreadSet): TAtlasParallelRows; static;
    /// <summary>Indizes in ARows, die angezeigt werden, in der Reihenfolge der Anzeige (siehe Kopf).</summary>
    class function View(const ARows: TAtlasParallelRows; AShowAll: Boolean; const AFilter: TAtlasParallelFilter;
      const AOrder: TAtlasParallelOrder): TArray<Integer>; static;
    /// <summary>Wird bei AThreadCount Threads von selbst ausgewertet?</summary>
    class function Automatic(AThreadCount: Integer): Boolean; static;
    /// <summary>Vergleich zweier Texte einer Spalte: Zahlen nach Wert und vor Text, sonst ohne Groß-/Kleinschreibung.
    /// </summary>
    class function CompareText(const A, B: string): Integer; static;
    /// <summary>Spalte ohne die Zellen von AColumn (Ausdruck entfernt); Index ab 0 unter den Ausdrücken.</summary>
    class procedure DeleteColumn(var ARows: TAtlasParallelRows; AColumn: Integer); static;
    /// <summary>Spalte AColumn (siehe Kopf) nach dem Wechsel der Ausdrücke von AOld zu ANew: folgt ihrem Ausdruck; -1,
    /// wenn er entfernt wurde. Bei gleicher Zahl gilt ein fehlender Ausdruck als umbenannt, die Spalte bleibt.
    /// </summary>
    class function MovedColumn(AColumn: Integer; const AOld, ANew: TArray<string>): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.Threads;

{ TAtlasParallelTable }

/// <summary>„Routine (Datei.pas:42)“ des Rahmens AFrame.</summary>
function PlaceOf(const AFrame: TAtlasDebugFrame): string;
begin
  Result := TAtlasDebugCallStack.RoutineOf(AFrame.Header);
  if AFrame.HasSource then
  begin
    // Pfade der IDE mit \ oder /, auch unter Linux in den Tests.
    Result := Result + ' (' + Copy(AFrame.FileName, LastDelimiter('\/', AFrame.FileName) + 1, MaxInt) + ':' +
      IntToStr(AFrame.Line) + ')';
  end;
end;

class function TAtlasParallelTable.Rows(const AStacks: TAtlasDebugThreadStacks; AColumns: Integer;
  const AFlagged: TAtlasDebugThreadSet): TAtlasParallelRows;
var
  mIndex, mFrame: Integer;
  mRow: TAtlasParallelRow;
begin
  Result := nil;
  SetLength(Result, Length(AStacks));
  for mIndex := 0 to High(AStacks) do
  begin
    mRow := Default(TAtlasParallelRow);
    mRow.Thread := mIndex;
    mRow.ThreadId := AStacks[mIndex].ThreadId;
    mRow.Name := AStacks[mIndex].Name;
    mRow.HasOwn := AStacks[mIndex].FirstOwn >= 0;
    mRow.Flagged := AFlagged.Contains(mRow.ThreadId);
    mFrame := AStacks[mIndex].JumpFrame;
    if mFrame >= 0 then
    begin
      mRow.FileName := AStacks[mIndex].Frames[mFrame].FileName;
      mRow.Line := AStacks[mIndex].Frames[mFrame].Line;
      mRow.Place := PlaceOf(AStacks[mIndex].Frames[mFrame]);
    end
    else if AStacks[mIndex].Frames <> nil then
    begin
      mRow.Place := PlaceOf(AStacks[mIndex].Frames[0]);
    end;
    SetLength(mRow.Cells, AColumns);
    Result[mIndex] := mRow;
  end;
end;

/// <summary>Steht ARows[A] in der Anzeige vor ARows[B]? Markierte zuerst, dann AOrder, dann Reihenfolge der IDE.
/// </summary>
function Before(const ARows: TAtlasParallelRows; A, B: Integer; const AOrder: TAtlasParallelOrder): Boolean;
var
  mCompare: Integer;
begin
  if ARows[A].Flagged <> ARows[B].Flagged then
  begin
    Exit(ARows[A].Flagged);
  end;
  mCompare := 0;
  if AOrder.Column >= 0 then
  begin
    mCompare := TAtlasParallelTable.CompareText(ARows[A].ColumnText(AOrder.Column),
      ARows[B].ColumnText(AOrder.Column));
    if AOrder.Descending then
    begin
      mCompare := -mCompare;
    end;
  end;
  if mCompare = 0 then
  begin
    mCompare := ARows[A].Thread - ARows[B].Thread;
  end;
  Result := mCompare < 0;
end;

class function TAtlasParallelTable.View(const ARows: TAtlasParallelRows; AShowAll: Boolean;
  const AFilter: TAtlasParallelFilter; const AOrder: TAtlasParallelOrder): TArray<Integer>;
var
  mIndex, mAt, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARows));
  mCount := 0;
  for mIndex := 0 to High(ARows) do
  begin
    if (AShowAll or ARows[mIndex].HasOwn) and AFilter.Matches(ARows[mIndex]) then
    begin
      // Einfügen an der richtigen Stelle; die Liste ist klein.
      mAt := mCount;
      while (mAt > 0) and Before(ARows, mIndex, Result[mAt - 1], AOrder) do
      begin
        Result[mAt] := Result[mAt - 1];
        Dec(mAt);
      end;
      Result[mAt] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasParallelTable.Automatic(AThreadCount: Integer): Boolean;
begin
  Result := AThreadCount < TAtlasParallelWatch.cAutoLimit;
end;

class function TAtlasParallelTable.CompareText(const A, B: string): Integer;
var
  mA, mB: Double;
  mNumberA, mNumberB: Boolean;
begin
  mNumberA := TryStrToFloat(Trim(A), mA, TFormatSettings.Invariant);
  mNumberB := TryStrToFloat(Trim(B), mB, TFormatSettings.Invariant);
  if mNumberA and mNumberB then
  begin
    Result := 0;
    if mA < mB then
    begin
      Result := -1;
    end
    else if mA > mB then
    begin
      Result := 1;
    end;
  end
  else if mNumberA <> mNumberB then
  begin
    Result := Ord(mNumberB) - Ord(mNumberA);
  end
  else
  begin
    Result := System.SysUtils.CompareText(A, B);
  end;
end;

class procedure TAtlasParallelTable.DeleteColumn(var ARows: TAtlasParallelRows; AColumn: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ARows) do
  begin
    if (AColumn >= 0) and (AColumn <= High(ARows[mIndex].Cells)) then
    begin
      Delete(ARows[mIndex].Cells, AColumn, 1);
    end;
  end;
end;

class function TAtlasParallelTable.MovedColumn(AColumn: Integer; const AOld, ANew: TArray<string>): Integer;
var
  mOld, mIndex: Integer;
begin
  Result := AColumn;
  mOld := AColumn - TAtlasParallelWatch.cFirstValue;
  if mOld < 0 then
  begin
    // Thread, Ort oder keine Spalte.
    Exit;
  end;
  Result := -1;
  if mOld > High(AOld) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ANew) do
  begin
    if ANew[mIndex] = AOld[mOld] then
    begin
      Exit(mIndex + TAtlasParallelWatch.cFirstValue);
    end;
  end;
  if Length(ANew) = Length(AOld) then
  begin
    Result := AColumn;
  end;
end;

end.
