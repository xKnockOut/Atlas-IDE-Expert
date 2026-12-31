/// <summary>Logik des Debug-Sitzung für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Debug-Sitzung für das Hosting (#3093): füllt TAtlasDebugSessionLogic mit TAtlasDebugPhases (Root)
/// und legt sie in TAtlasDebugSessionSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Session;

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
  Atlas.IDE.Debugger.Debug.Internals.Phases;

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
