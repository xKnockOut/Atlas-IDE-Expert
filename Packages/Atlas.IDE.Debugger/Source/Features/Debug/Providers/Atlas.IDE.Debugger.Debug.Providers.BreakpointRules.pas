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
    function NewSession(const AFolder: string): IAtlasBreakpointRuleSession;
    /// <inheritdoc/>
    function TriggeredBy(const ARule: TAtlasBreakpointRule; const AFileName: string; ALine: Integer): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointRuleSession;

{ TAtlasBreakpointRulesLogic }

function TAtlasBreakpointRulesLogic.NewSession(const AFolder: string): IAtlasBreakpointRuleSession;
begin
  Result := TAtlasBreakpointRuleSession.Create(AFolder);
end;

function TAtlasBreakpointRulesLogic.TriggeredBy(const ARule: TAtlasBreakpointRule; const AFileName: string;
  ALine: Integer): Boolean;
begin
  Result := TAtlasBreakpointRules.TriggeredBy(ARule, AFileName, ALine);
end;

end.
