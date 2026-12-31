/// <summary>Logik der Logpunkte für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Logpunkte für das Hosting (#3093): füllt TAtlasLogpointLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.Logpoint mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.Logpoint) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Logpoint;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Logpoint;

/// <summary>Logik aus Root.</summary>
function LogpointLogic: TAtlasLogpointLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseLogpointLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseLogpointLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.Logpoint;

function LogpointLogic: TAtlasLogpointLogic;
begin
  Result.Parse :=
    function(AValue: string): TAtlasLogpointTemplate
    begin
      Result := TAtlasLogpoints.Parse(AValue);
    end;
  Result.Build :=
    function(const ATemplate: TAtlasLogpointTemplate; const APrefix, APlace, ACondition: string;
      APassCount: Integer): TAtlasLogpointPlan
    begin
      Result := TAtlasLogpoints.Build(ATemplate, APrefix, APlace, ACondition, APassCount);
    end;
  Result.NewMerger :=
    function(AValue: string): IAtlasLogpointMerger
    begin
      Result := TAtlasLogpointMerger.Create(AValue);
    end;
end;

procedure UseLogpointLogic;
begin
  TAtlasDebugLogpointSlot.Use(LogpointLogic);
end;

procedure ReleaseLogpointLogic;
begin
  TAtlasDebugLogpointSlot.Release;
end;

end.
