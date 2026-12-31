/// <summary>Logik von „Parallel auswerten“ für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.ParallelWatch;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Contract.Threads;

type
  /// <summary>Setzt IAtlasDebugParallelWatchLogic um.</summary>
  TAtlasDebugParallelWatchLogic = class(TInterfacedObject, IAtlasDebugParallelWatchLogic)
  public
    /// <inheritdoc/>
    function Rows(const AStacks: TAtlasDebugThreadStacks; AColumns: Integer;
      const AFlagged: TAtlasDebugThreadSet): TAtlasParallelRows;
    /// <inheritdoc/>
    function View(const ARows: TAtlasParallelRows; AShowAll: Boolean; const AFilter: TAtlasParallelFilter;
      const AOrder: TAtlasParallelOrder): TArray<Integer>;
    /// <inheritdoc/>
    function Automatic(AThreadCount: Integer): Boolean;
    /// <inheritdoc/>
    procedure DeleteColumn(var ARows: TAtlasParallelRows; AColumn: Integer);
    /// <inheritdoc/>
    function MovedColumn(AColumn: Integer; const AOld, ANew: TArray<string>): Integer;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.ParallelWatch;

{ TAtlasDebugParallelWatchLogic }

function TAtlasDebugParallelWatchLogic.Rows(const AStacks: TAtlasDebugThreadStacks; AColumns: Integer;
  const AFlagged: TAtlasDebugThreadSet): TAtlasParallelRows;
begin
  Result := TAtlasParallelTable.Rows(AStacks, AColumns, AFlagged);
end;

function TAtlasDebugParallelWatchLogic.View(const ARows: TAtlasParallelRows; AShowAll: Boolean;
  const AFilter: TAtlasParallelFilter; const AOrder: TAtlasParallelOrder): TArray<Integer>;
begin
  Result := TAtlasParallelTable.View(ARows, AShowAll, AFilter, AOrder);
end;

function TAtlasDebugParallelWatchLogic.Automatic(AThreadCount: Integer): Boolean;
begin
  Result := TAtlasParallelTable.Automatic(AThreadCount);
end;

procedure TAtlasDebugParallelWatchLogic.DeleteColumn(var ARows: TAtlasParallelRows; AColumn: Integer);
begin
  TAtlasParallelTable.DeleteColumn(ARows, AColumn);
end;

function TAtlasDebugParallelWatchLogic.MovedColumn(AColumn: Integer; const AOld, ANew: TArray<string>): Integer;
begin
  Result := TAtlasParallelTable.MovedColumn(AColumn, AOld, ANew);
end;

end.
