unit Atlas.IDE.Debugger.Debug.Composition.Elapsed;

// Logik des Bereichs Elapsed für das Hosting (#3093): füllt TAtlasDebugElapsedLogic aus Root und legt sie in
// TAtlasDebugElapsedSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Elapsed;

/// <summary>Logik aus Root.</summary>
function ElapsedLogic: TAtlasDebugElapsedLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseElapsedLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseElapsedLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Elapsed;

function ElapsedLogic: TAtlasDebugElapsedLogic;
begin
  Result.NewElapsed :=
    function: IAtlasElapsed
    begin
      Result := TAtlasElapsed.Create;
    end;
  Result.ElapsedHistoryLine :=
    function(const AEntry: TAtlasElapsedEntry): string
    begin
      Result := TAtlasElapsed.HistoryLine(AEntry);
    end;
end;

procedure UseElapsedLogic;
begin
  TAtlasDebugElapsedSlot.Use(ElapsedLogic);
end;

procedure ReleaseElapsedLogic;
begin
  TAtlasDebugElapsedSlot.Release;
end;

end.
