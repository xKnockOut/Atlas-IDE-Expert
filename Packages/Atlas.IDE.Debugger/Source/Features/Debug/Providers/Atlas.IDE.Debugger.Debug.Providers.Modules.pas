/// <summary>Logik der Module für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs Modules für das Hosting (#3093): füllt TAtlasDebugModulesLogic aus Root und legt sie in
/// TAtlasDebugModulesSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Modules;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Modules;

/// <summary>Logik aus Root.</summary>
function ModulesLogic: TAtlasDebugModulesLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseModulesLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseModulesLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.Modules;

function ModulesLogic: TAtlasDebugModulesLogic;
begin
  Result.ResolveModule :=
    function(const AMessage: string; const AFrames: TAtlasDebugFrames; const AModules: TAtlasDebugModuleList;
      const AEnvironment: TAtlasDebugModuleEnvironment): TAtlasDebugFaultModule
    begin
      Result := TAtlasDebugModuleMap.Resolve(AMessage, AFrames, AModules, AEnvironment);
    end;
end;

procedure UseModulesLogic;
begin
  TAtlasDebugModulesSlot.Use(ModulesLogic);
end;

procedure ReleaseModulesLogic;
begin
  TAtlasDebugModulesSlot.Release;
end;

end.
