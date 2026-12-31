/// <summary>Logik der Prüfung der Haltepunkte für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Prüfung der Haltepunkte für das Hosting (#3093): füllt TAtlasBreakpointCheckLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.BreakpointCheck) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointCheck;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck;

/// <summary>Logik aus Root.</summary>
function BreakpointCheckLogic: TAtlasBreakpointCheckLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseBreakpointCheckLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseBreakpointCheckLogic;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointCheck;

function BreakpointCheckLogic: TAtlasBreakpointCheckLogic;
begin
  Result.Arguments :=
    function(AValue: TAtlasBreakpointSpots): string
    begin
      Result := TAtlasBreakpointCheck.Arguments(AValue);
    end;
  Result.ReadAnswer :=
    function(AJson: TJSONValue; const ASpots: TAtlasBreakpointSpots; out AProblems: TAtlasBreakpointProblems): Boolean
    begin
      Result := TAtlasBreakpointCheck.ReadAnswer(AJson, ASpots, AProblems);
    end;
  Result.NotInProject :=
    function(const AFileName, ALaunchFolder: string; AInLaunched, AInOther: Boolean): Boolean
    begin
      Result := TAtlasBreakpointCheck.NotInProject(AFileName, ALaunchFolder, AInLaunched, AInOther);
    end;
  Result.NotInProjectProblem :=
    function(AValue: TAtlasBreakpointSpot): TAtlasBreakpointProblem
    begin
      Result := TAtlasBreakpointCheck.NotInProjectProblem(AValue);
    end;
  Result.Sorted :=
    function(AValue: TAtlasBreakpointProblems): TAtlasBreakpointProblems
    begin
      Result := TAtlasBreakpointCheck.Sorted(AValue);
    end;
  Result.Movable :=
    function(AValue: TAtlasBreakpointProblems): Integer
    begin
      Result := TAtlasBreakpointCheck.Movable(AValue);
    end;
end;

procedure UseBreakpointCheckLogic;
begin
  TAtlasDebugBreakpointCheckSlot.Use(BreakpointCheckLogic);
end;

procedure ReleaseBreakpointCheckLogic;
begin
  TAtlasDebugBreakpointCheckSlot.Release;
end;

end.
