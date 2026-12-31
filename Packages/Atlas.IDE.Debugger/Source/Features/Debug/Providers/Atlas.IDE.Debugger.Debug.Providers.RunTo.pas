/// <summary>Logik von „Ausführen bis“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik von „Ausführen bis“ für das Hosting (#3093): füllt TAtlasRunToLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.RunTo mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.RunTo) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.RunTo;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.RunTo;

/// <summary>Logik aus Root.</summary>
function RunToLogic: TAtlasRunToLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseRunToLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseRunToLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.RunTo;

function RunToLogic: TAtlasRunToLogic;
begin
  Result.CodeLine :=
    function(const AText: string; ALine: Integer): Boolean
    begin
      Result := TAtlasRunTo.CodeLine(AText, ALine);
    end;
  Result.CodeOf :=
    function(AValue: string): IAtlasRunToCode
    begin
      Result := TAtlasRunToCode.Create(AValue);
    end;
  Result.ToDisable :=
    function(const AStates: TAtlasBreakpointStates; const AFileName: string; ALine: Integer): TAtlasBreakpointStates
    begin
      Result := TAtlasRunTo.ToDisable(AStates, AFileName, ALine);
    end;
  Result.Without :=
    function(const AStates, ADone: TAtlasBreakpointStates): TAtlasBreakpointStates
    begin
      Result := TAtlasRunTo.Without(AStates, ADone);
    end;
  Result.ToJson :=
    function(AValue: TAtlasRunToState): string
    begin
      Result := TAtlasRunTo.ToJson(AValue);
    end;
  Result.Parse :=
    function(const AJson: string; out AState: TAtlasRunToState): Boolean
    begin
      Result := TAtlasRunTo.Parse(AJson, AState);
    end;
end;

procedure UseRunToLogic;
begin
  TAtlasDebugRunToSlot.Use(RunToLogic);
end;

procedure ReleaseRunToLogic;
begin
  TAtlasDebugRunToSlot.Release;
end;

end.
