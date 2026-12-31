/// <summary>Logik des Neustarts für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Neustarts (#872) für das Hosting (#3093): füllt TAtlasDebugRestartLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.Restart (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Restart;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Restart;

/// <summary>Logik aus Root.</summary>
function RestartLogic: TAtlasDebugRestartLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseRestartLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseRestartLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Internals.Restart;

function RestartLogic: TAtlasDebugRestartLogic;
begin
  Result.NewRun :=
    function(ARunning, AChanged: Boolean): IAtlasRestartRun
    begin
      Result := TAtlasRestartRun.Create(ARunning, AChanged);
    end;
  Result.KeyOf :=
    function(const AFileName: string; ALine: Integer): string
    begin
      Result := TAtlasRestartBreakpoints.KeyOf(AFileName, ALine);
    end;
  Result.ToReenable :=
    function(const AEnabledAtStart, ANowDisabled: TArray<string>): TArray<string>
    begin
      Result := TAtlasRestartBreakpoints.ToReenable(AEnabledAtStart, ANowDisabled);
    end;
end;

procedure UseRestartLogic;
begin
  TAtlasDebugRestartSlot.Use(RestartLogic);
end;

procedure ReleaseRestartLogic;
begin
  TAtlasDebugRestartSlot.Release;
end;

end.
