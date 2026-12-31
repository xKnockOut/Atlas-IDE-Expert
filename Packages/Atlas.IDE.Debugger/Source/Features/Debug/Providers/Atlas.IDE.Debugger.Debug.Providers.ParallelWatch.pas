/// <summary>Logik von „Parallel auswerten“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik von „Parallel auswerten“ für das Hosting (#3093): füllt TAtlasDebugParallelWatchLogic mit
/// TAtlasParallelTable (Root) und legt sie in TAtlasDebugParallelWatchSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.ParallelWatch;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ParallelWatch;

/// <summary>Logik von „Parallel auswerten“ aus Root.</summary>
function ParallelWatchLogic: TAtlasDebugParallelWatchLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseParallelWatchLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseParallelWatchLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Threads,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.ParallelWatch;

function ParallelWatchLogic: TAtlasDebugParallelWatchLogic;
begin
  Result.Rows :=
    function(const AStacks: TAtlasDebugThreadStacks; AColumns: Integer;
      const AFlagged: TAtlasDebugThreadSet): TAtlasParallelRows
    begin
      Result := TAtlasParallelTable.Rows(AStacks, AColumns, AFlagged);
    end;
  Result.View :=
    function(const ARows: TAtlasParallelRows; AShowAll: Boolean; const AFilter: TAtlasParallelFilter;
      const AOrder: TAtlasParallelOrder): TArray<Integer>
    begin
      Result := TAtlasParallelTable.View(ARows, AShowAll, AFilter, AOrder);
    end;
  Result.Automatic :=
    function(AThreadCount: Integer): Boolean
    begin
      Result := TAtlasParallelTable.Automatic(AThreadCount);
    end;
  Result.DeleteColumn :=
    procedure(var ARows: TAtlasParallelRows; AColumn: Integer)
    begin
      TAtlasParallelTable.DeleteColumn(ARows, AColumn);
    end;
end;

procedure UseParallelWatchLogic;
begin
  TAtlasDebugParallelWatchSlot.Use(ParallelWatchLogic);
end;

procedure ReleaseParallelWatchLogic;
begin
  TAtlasDebugParallelWatchSlot.Release;
end;

end.
