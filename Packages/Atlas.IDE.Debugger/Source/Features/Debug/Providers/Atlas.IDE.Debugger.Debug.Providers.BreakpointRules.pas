/// <summary>Logik der Regeln an Haltepunkten für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Regeln an Haltepunkten für das Hosting (#3093): füllt TAtlasBreakpointRulesLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.BreakpointRules mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.BreakpointRules) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointRules;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules;

/// <summary>Logik aus Root.</summary>
function BreakpointRulesLogic: TAtlasBreakpointRulesLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseBreakpointRulesLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseBreakpointRulesLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointRules;

function BreakpointRulesLogic: TAtlasBreakpointRulesLogic;
begin
  Result.Decide :=
    function(const ARule: TAtlasBreakpointRule; var AState: TAtlasRuleState;
      const AThread: TAtlasStopThread): TAtlasRuleDecision
    begin
      Result := TAtlasBreakpointRules.Decide(ARule, AState, AThread);
    end;
  Result.Arm :=
    function(const ARule: TAtlasBreakpointRule; var AState: TAtlasRuleState): Boolean
    begin
      Result := TAtlasBreakpointRules.Arm(ARule, AState);
    end;
  Result.ShouldBeEnabled :=
    function(const ARule: TAtlasBreakpointRule; const AState: TAtlasRuleState): Boolean
    begin
      Result := TAtlasBreakpointRules.ShouldBeEnabled(ARule, AState);
    end;
  Result.Key :=
    function(const AFileName: string; ALine: Integer): string
    begin
      Result := TAtlasBreakpointRules.Key(AFileName, ALine);
    end;
  Result.ToJson :=
    function(AValue: TAtlasBreakpointRuleList): string
    begin
      Result := TAtlasBreakpointRules.ToJson(AValue);
    end;
  Result.Parse :=
    function(const AJson: string; out ARules: TAtlasBreakpointRuleList): Boolean
    begin
      Result := TAtlasBreakpointRules.Parse(AJson, ARules);
    end;
  Result.IndexOf :=
    function(const ARules: TAtlasBreakpointRuleList; const AFileName: string; ALine: Integer): Integer
    begin
      Result := TAtlasBreakpointRules.IndexOf(ARules, AFileName, ALine);
    end;
  Result.Put :=
    procedure(var ARules: TAtlasBreakpointRuleList; const ARule: TAtlasBreakpointRule)
    begin
      TAtlasBreakpointRules.Put(ARules, ARule);
    end;
  Result.TriggeredBy :=
    function(const ARule: TAtlasBreakpointRule; const AFileName: string; ALine: Integer): Boolean
    begin
      Result := TAtlasBreakpointRules.TriggeredBy(ARule, AFileName, ALine);
    end;
  Result.Moved :=
    procedure(var ARules: TAtlasBreakpointRuleList; const AFileName: string; AFromLine, AToLine: Integer)
    begin
      TAtlasBreakpointRules.Moved(ARules, AFileName, AFromLine, AToLine);
    end;
end;

procedure UseBreakpointRulesLogic;
begin
  TAtlasDebugBreakpointRulesSlot.Use(BreakpointRulesLogic);
end;

procedure ReleaseBreakpointRulesLogic;
begin
  TAtlasDebugBreakpointRulesSlot.Release;
end;

end.
