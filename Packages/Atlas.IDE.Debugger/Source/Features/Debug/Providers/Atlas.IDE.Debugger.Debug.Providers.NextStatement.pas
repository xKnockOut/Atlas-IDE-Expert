/// <summary>Logik der nächsten Anweisung für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der nächsten Anweisung für das Hosting (#3093): füllt TAtlasNextStatementLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.NextStatement mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.NextStatement) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.NextStatement;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.NextStatement;

/// <summary>Logik aus Root.</summary>
function NextStatementLogic: TAtlasNextStatementLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseNextStatementLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseNextStatementLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.NextStatement;

function NextStatementLogic: TAtlasNextStatementLogic;
begin
  Result.NewCheck :=
    function(AValue: string): IAtlasNextStatementCheck
    begin
      Result := TAtlasNextStatement.Create(AValue);
    end;
  Result.Effect :=
    function(AFrom, ATo: Integer; out AFirst, ALast: Integer): TAtlasNextStatementEffect
    begin
      Result := TAtlasNextStatement.Effect(AFrom, ATo, AFirst, ALast);
    end;
  Result.FindAddress :=
    function(AAddress: UInt64; const ATarget: TAtlasNextStatementTarget; const ALineAt: TAtlasLineAtAddress;
      out AFound: UInt64): Boolean
    begin
      Result := TAtlasNextStatement.FindAddress(AAddress, ATarget, ALineAt, AFound);
    end;
end;

procedure UseNextStatementLogic;
begin
  TAtlasDebugNextStatementSlot.Use(NextStatementLogic);
end;

procedure ReleaseNextStatementLogic;
begin
  TAtlasDebugNextStatementSlot.Release;
end;

end.
