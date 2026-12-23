/// <summary>Adapter zwischen Mcp und Rules: Regelkatalog für search_atlas_docs und explain_compiler_message.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und Rules: search_atlas_docs und explain_compiler_message lesen den Regelkatalog über
/// IMcpRuleDocs, Rules bietet ihn über IRuleDocs an. Erzeugt nur in Shell.Composition.*; kennt nur die beiden
/// Contracts.</remarks>
unit Adapters.Mcp.RuleDocs;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Mcp.Contract.RuleDocs,
  Rules.Contract.Api;

type
  TMcpRuleDocsAdapter = class(TInterfacedObject, IMcpRuleDocs)
  private
    FDocs: IRuleDocs;
  public
    /// <summary>Adapter um den Regelkatalog ADocs.</summary>
    constructor Create(const ADocs: IRuleDocs);
    /// <inheritdoc/>
    function Rules(const ALanguage: string): TArray<TFindingRuleInfo>;
    /// <inheritdoc/>
    function State(const ARuleId: string; const ASettings: TServerSettings): TFindingRuleState;
    /// <inheritdoc/>
    function RuleOn(const ARuleId: string; const ASettings: TServerSettings; const ARelativePath: string): Boolean;
  end;

implementation

{ TMcpRuleDocsAdapter }

constructor TMcpRuleDocsAdapter.Create(const ADocs: IRuleDocs);
begin
  inherited Create;
  FDocs := ADocs;
end;

function TMcpRuleDocsAdapter.Rules(const ALanguage: string): TArray<TFindingRuleInfo>;
begin
  Result := FDocs.Rules(ALanguage);
end;

function TMcpRuleDocsAdapter.State(const ARuleId: string; const ASettings: TServerSettings): TFindingRuleState;
begin
  Result := FDocs.State(ARuleId, ASettings);
end;

function TMcpRuleDocsAdapter.RuleOn(const ARuleId: string; const ASettings: TServerSettings;
  const ARelativePath: string): Boolean;
begin
  Result := FDocs.RuleOn(ARuleId, ASettings, ARelativePath);
end;

end.
