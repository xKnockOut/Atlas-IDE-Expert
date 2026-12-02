unit Atlas.IDE.Debugger.Debug.Composition.Session;

// Logik der Debug-Sitzung für das Hosting (#3093): füllt TAtlasDebugSessionLogic mit TAtlasDebugPhases (Root)
// und legt sie in TAtlasDebugSessionSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Session;

/// <summary>Logik aus Root.</summary>
function SessionLogic: TAtlasDebugSessionLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseSessionLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseSessionLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Phases;

function SessionLogic: TAtlasDebugSessionLogic;
begin
  Result.NewPhases :=
    function(const ATarget: IAtlasDebugTarget): IAtlasDebugPhases
    begin
      Result := TAtlasDebugPhases.Create(ATarget);
    end;
end;

procedure UseSessionLogic;
begin
  TAtlasDebugSessionSlot.Use(SessionLogic);
end;

procedure ReleaseSessionLogic;
begin
  TAtlasDebugSessionSlot.Release;
end;

end.
