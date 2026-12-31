/// <summary>Logik der zerlegten Bedingung am Halt für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik des Bereichs ConditionBreakdown (#3927) für das Hosting: füllt TAtlasDebugConditionLogic aus der Root und legt
/// sie in TAtlasDebugConditionSlot ab (Atlas.IDE.Debugger.Debug.Hosting.StopsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.ConditionBreakdown;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown;

/// <summary>Logik aus Root.</summary>
function ConditionBreakdownLogic: TAtlasDebugConditionLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseConditionBreakdownLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseConditionBreakdownLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.ConditionBreakdown;

function ConditionBreakdownLogic: TAtlasDebugConditionLogic;
begin
  Result.NewBreakdown :=
    function: IAtlasConditionBreakdown
    begin
      Result := TAtlasConditionBreakdown.Create;
    end;
  Result.Arguments :=
    function(const AUri: string; ALine: Integer): string
    begin
      Result := TAtlasConditionBreakdown.Arguments(AUri, ALine);
    end;
  Result.ReadAnswer :=
    function(const AText: string; out ACondition: TAtlasCondition): Boolean
    begin
      Result := TAtlasConditionBreakdown.ReadAnswer(AText, ACondition);
    end;
end;

procedure UseConditionBreakdownLogic;
begin
  TAtlasDebugConditionSlot.Use(ConditionBreakdownLogic);
end;

procedure ReleaseConditionBreakdownLogic;
begin
  TAtlasDebugConditionSlot.Release;
end;

end.
