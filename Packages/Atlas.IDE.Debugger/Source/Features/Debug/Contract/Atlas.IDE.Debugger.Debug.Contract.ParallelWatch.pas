/// <summary>Vertrag von „Parallel auswerten“: Zellen, Zeilen, Filter, Reihenfolge, Spalten und Logik.</summary>
/// <remarks>
/// Vertrag von „Parallel auswerten“ (#866, #3093): Zellen, Zeilen, Filter und Reihenfolge der Tabelle, die Spalten und
/// die Logik, die das Hosting über TAtlasDebugLogic.ValueLogic.ParallelWatch erreicht (gefüllt aus
/// Atlas.IDE.Debugger.Debug.Internals.ParallelWatch).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.ParallelWatch;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Threads;

type
  {$SCOPEDENUMS ON}
  TAtlasParallelCellState = (Pending, Value, Invalid);
  {$SCOPEDENUMS OFF}

  TAtlasParallelCell = record
    State: TAtlasParallelCellState;
    /// <summary>Wert; bei Invalid die Meldung des Debuggers (für den Hinweis), angezeigt wird „–“.</summary>
    Text: string;
    /// <summary>Zelle mit dem Ergebnis AText; AOk False bei einem Fehler der Auswertung.</summary>
    class function Create(AOk: Boolean; const AText: string): TAtlasParallelCell; static;
    /// <summary>Text in der Tabelle: Wert, „–“ oder '' solange offen.</summary>
    function Shown: string;
  end;

  TAtlasParallelRow = record
    /// <summary>Index in der Stapelliste der IDE.</summary>
    Thread: Integer;
    ThreadId: Cardinal;
    Name: string;
    /// <summary>Rahmen, in dem ausgewertet wird: oberster eigener, sonst oberster mit Quelltext ('' ohne).</summary>
    FileName: string;
    /// <summary>1-basiert; 0 ohne.</summary>
    Line: Integer;
    /// <summary>„Routine (Datei.pas:42)“; ohne Quelltext die Routine des obersten Rahmens.</summary>
    Place: string;
    HasOwn: Boolean;
    Flagged: Boolean;
    Cells: TArray<TAtlasParallelCell>;
    /// <summary>Text der Spalte AColumn (siehe Kopf).</summary>
    function ColumnText(AColumn: Integer): string;
  end;

  TAtlasParallelRows = TArray<TAtlasParallelRow>;

  TAtlasParallelFilter = record
    /// <summary>Spalte (siehe Kopf); -1 ohne Filter.</summary>
    Column: Integer;
    Text: string;
    /// <summary>Filter, der jede Zeile durchlässt.</summary>
    class function None: TAtlasParallelFilter; static;
    /// <summary>Filtert der Filter überhaupt?</summary>
    function Active: Boolean;
    /// <summary>Lässt der Filter die Zeile ARow durch?</summary>
    function Matches(const ARow: TAtlasParallelRow): Boolean;
  end;

  TAtlasParallelOrder = record
    /// <summary>Spalte (siehe Kopf); -1: Reihenfolge der IDE.</summary>
    Column: Integer;
    Descending: Boolean;
    /// <summary>Reihenfolge der Threads ohne Sortierung.</summary>
    class function None: TAtlasParallelOrder; static;
    /// <summary>Klick auf AColumn: dieselbe Spalte kehrt die Richtung um, eine andere sortiert aufsteigend.</summary>
    function Toggled(AColumn: Integer): TAtlasParallelOrder;
  end;

  /// <summary>Spalten der Tabelle: 0 Thread, 1 Ort, ab cFirstValue die Ausdrücke.</summary>
  TAtlasParallelWatch = record
  public const
    cThreadColumn = 0;
    cPlaceColumn = 1;
    cFirstValue = 2;
    /// <summary>Ab so vielen Threads erst auf Knopfdruck auswerten.</summary>
    cAutoLimit = 32;
    cInvalidText = '–';
  end;

  /// <summary>Logik von „Parallel auswerten“ für das Hosting.</summary>
  IAtlasDebugParallelWatchLogic = interface
    ['{E25B94EA-FE70-4C1E-B421-6B9FF176DCF6}']
    /// <summary>Zeilen aus AStacks mit AColumns offenen Zellen; AFlagged: markierte Threads (#852).</summary>
    function Rows(const AStacks: TAtlasDebugThreadStacks; AColumns: Integer;
      const AFlagged: TAtlasDebugThreadSet): TAtlasParallelRows;
    /// <summary>Indizes in ARows, die angezeigt werden, in der Reihenfolge der Anzeige.</summary>
    function View(const ARows: TAtlasParallelRows; AShowAll: Boolean; const AFilter: TAtlasParallelFilter;
      const AOrder: TAtlasParallelOrder): TArray<Integer>;
    /// <summary>Wird bei so vielen Threads von selbst ausgewertet?</summary>
    function Automatic(AThreadCount: Integer): Boolean;
    /// <summary>Zellen der Spalte AColumn (Index unter den Ausdrücken) entfernen.</summary>
    procedure DeleteColumn(var ARows: TAtlasParallelRows; AColumn: Integer);
    /// <summary>Spalte AColumn (siehe Kopf) nach dem Wechsel der Ausdrücke von AOld zu ANew: folgt ihrem Ausdruck; -1,
    /// wenn er entfernt wurde. Bei gleicher Zahl gilt ein fehlender Ausdruck als umbenannt, die Spalte bleibt.
    /// </summary>
    function MovedColumn(AColumn: Integer; const AOld, ANew: TArray<string>): Integer;
  end;

implementation

{ TAtlasParallelCell }

class function TAtlasParallelCell.Create(AOk: Boolean; const AText: string): TAtlasParallelCell;
begin
  Result := Default(TAtlasParallelCell);
  Result.Text := AText;
  Result.State := TAtlasParallelCellState.Invalid;
  if AOk then
  begin
    Result.State := TAtlasParallelCellState.Value;
  end;
end;

function TAtlasParallelCell.Shown: string;
begin
  case State of
    TAtlasParallelCellState.Value:
      Result := Text;
    TAtlasParallelCellState.Invalid:
      Result := TAtlasParallelWatch.cInvalidText;
  else
    Result := '';
  end;
end;

{ TAtlasParallelRow }

function TAtlasParallelRow.ColumnText(AColumn: Integer): string;
begin
  Result := '';
  if AColumn = TAtlasParallelWatch.cThreadColumn then
  begin
    Result := Name;
    if Result = '' then
    begin
      Result := IntToStr(ThreadId);
    end;
  end
  else if AColumn = TAtlasParallelWatch.cPlaceColumn then
  begin
    Result := Place;
  end
  else if (AColumn >= TAtlasParallelWatch.cFirstValue) and
    (AColumn - TAtlasParallelWatch.cFirstValue <= High(Cells)) then
  begin
    Result := Cells[AColumn - TAtlasParallelWatch.cFirstValue].Shown;
  end;
end;

{ TAtlasParallelFilter }

class function TAtlasParallelFilter.None: TAtlasParallelFilter;
begin
  Result := Default(TAtlasParallelFilter);
  Result.Column := -1;
end;

function TAtlasParallelFilter.Active: Boolean;
begin
  Result := (Column >= 0) and (Trim(Text) <> '');
end;

function TAtlasParallelFilter.Matches(const ARow: TAtlasParallelRow): Boolean;
begin
  Result := not Active or (Pos(LowerCase(Trim(Text)), LowerCase(ARow.ColumnText(Column))) > 0);
end;

{ TAtlasParallelOrder }

class function TAtlasParallelOrder.None: TAtlasParallelOrder;
begin
  Result := Default(TAtlasParallelOrder);
  Result.Column := -1;
end;

function TAtlasParallelOrder.Toggled(AColumn: Integer): TAtlasParallelOrder;
begin
  Result := Default(TAtlasParallelOrder);
  Result.Column := AColumn;
  Result.Descending := (AColumn = Column) and not Descending;
end;

end.
