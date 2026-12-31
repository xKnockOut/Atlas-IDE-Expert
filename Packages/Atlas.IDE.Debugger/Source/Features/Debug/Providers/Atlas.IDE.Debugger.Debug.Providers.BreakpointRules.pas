/// <summary>Logik der Regeln an Haltepunkten für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointRules;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules;

type
  /// <summary>Setzt IAtlasBreakpointRulesLogic um.</summary>
  TAtlasBreakpointRulesLogic = class(TInterfacedObject, IAtlasBreakpointRulesLogic)
  public
    /// <inheritdoc/>
    function Decide(const ARule: TAtlasBreakpointRule; var AState: TAtlasRuleState;
      const AThread: TAtlasStopThread): TAtlasRuleDecision;
    /// <inheritdoc/>
    function Arm(const ARule: TAtlasBreakpointRule; var AState: TAtlasRuleState): Boolean;
    /// <inheritdoc/>
    function ShouldBeEnabled(const ARule: TAtlasBreakpointRule; const AState: TAtlasRuleState): Boolean;
    /// <inheritdoc/>
    function Key(const AFileName: string; ALine: Integer): string;
    /// <inheritdoc/>
    function ToJson(AValue: TAtlasBreakpointRuleList): string;
    /// <inheritdoc/>
    function Parse(const AJson: string; out ARules: TAtlasBreakpointRuleList): Boolean;
    /// <inheritdoc/>
    function IndexOf(const ARules: TAtlasBreakpointRuleList; const AFileName: string; ALine: Integer): Integer;
    /// <inheritdoc/>
    procedure Put(var ARules: TAtlasBreakpointRuleList; const ARule: TAtlasBreakpointRule);
    /// <inheritdoc/>
    function TriggeredBy(const ARule: TAtlasBreakpointRule; const AFileName: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    procedure Moved(var ARules: TAtlasBreakpointRuleList; const AFileName: string; AFromLine, AToLine: Integer);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointRules;

{ TAtlasBreakpointRulesLogic }

function TAtlasBreakpointRulesLogic.Decide(const ARule: TAtlasBreakpointRule; var AState: TAtlasRuleState;
  const AThread: TAtlasStopThread): TAtlasRuleDecision;
begin
  Result := TAtlasBreakpointRules.Decide(ARule, AState, AThread);
end;

function TAtlasBreakpointRulesLogic.Arm(const ARule: TAtlasBreakpointRule; var AState: TAtlasRuleState): Boolean;
begin
  Result := TAtlasBreakpointRules.Arm(ARule, AState);
end;

function TAtlasBreakpointRulesLogic.ShouldBeEnabled(const ARule: TAtlasBreakpointRule;
  const AState: TAtlasRuleState): Boolean;
begin
  Result := TAtlasBreakpointRules.ShouldBeEnabled(ARule, AState);
end;

function TAtlasBreakpointRulesLogic.Key(const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasBreakpointRules.Key(AFileName, ALine);
end;

function TAtlasBreakpointRulesLogic.ToJson(AValue: TAtlasBreakpointRuleList): string;
begin
  Result := TAtlasBreakpointRules.ToJson(AValue);
end;

function TAtlasBreakpointRulesLogic.Parse(const AJson: string; out ARules: TAtlasBreakpointRuleList): Boolean;
begin
  Result := TAtlasBreakpointRules.Parse(AJson, ARules);
end;

function TAtlasBreakpointRulesLogic.IndexOf(const ARules: TAtlasBreakpointRuleList; const AFileName: string;
  ALine: Integer): Integer;
begin
  Result := TAtlasBreakpointRules.IndexOf(ARules, AFileName, ALine);
end;

procedure TAtlasBreakpointRulesLogic.Put(var ARules: TAtlasBreakpointRuleList; const ARule: TAtlasBreakpointRule);
begin
  TAtlasBreakpointRules.Put(ARules, ARule);
end;

function TAtlasBreakpointRulesLogic.TriggeredBy(const ARule: TAtlasBreakpointRule; const AFileName: string;
  ALine: Integer): Boolean;
begin
  Result := TAtlasBreakpointRules.TriggeredBy(ARule, AFileName, ALine);
end;

procedure TAtlasBreakpointRulesLogic.Moved(var ARules: TAtlasBreakpointRuleList; const AFileName: string;
  AFromLine, AToLine: Integer);
begin
  TAtlasBreakpointRules.Moved(ARules, AFileName, AFromLine, AToLine);
end;

end.
