/// <summary>Prüfung der Merge-Risiken für den Lauf auf der Kommandozeile (--merge-risks, #3637).</summary>
/// <remarks>
/// Dieselbe Prüfung wie bei get_merge_risks (Namensprüfung und Compiler-Regeln über eine Kopie des Index), aber ohne
/// den übrigen MCP-Dienst.</remarks>
unit Mcp.Providers.MergeRiskChecks;

interface

uses
  Atlas.Common.Semantics.Impact,
  Mcp.Contract.MergeRisks,
  Mcp.Contract.TextChecks,
  Mcp.Contract.Workspace,
  Mcp.Internals.CodeTools;

type
  /// <summary>IMcpMergeRiskChecks über TMcpMergeRiskChecks mit eigenen Codewerkzeugen.</summary>
  TMcpMergeRiskChecksProvider = class(TInterfacedObject, IMcpMergeRiskChecks)
  private
    FCode: TMcpCodeTools;
    FCheck: TMcpMergeRiskCheck;
  public
    /// <summary>Prüfung über AWorkspace im Ordner ARoot mit den Compiler-Regeln aus AChecks; AImpactOptions wie
    /// TMcpServiceParts.ImpactOptionsFor.</summary>
    constructor Create(const AWorkspace: IMcpWorkspace; const AChecks: IMcpTextChecks;
      const AImpactOptions: TImpactOptionsProvider; const ARoot: string);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Check: TMcpMergeRiskCheck;
  end;

implementation

uses
  Mcp.Internals.RuleScope,
  Mcp.Internals.MergeRiskCheck,
  Mcp.Internals.WorkspaceTools;

{ TMcpMergeRiskChecksProvider }

constructor TMcpMergeRiskChecksProvider.Create(const AWorkspace: IMcpWorkspace; const AChecks: IMcpTextChecks;
  const AImpactOptions: TImpactOptionsProvider; const ARoot: string);
begin
  inherited Create;
  FCode := TMcpWorkspaceTools.NewCode(AWorkspace, AImpactOptions);
  // Ohne den MCP-Dienst setzt sie sonst niemand; die Werkzeuge nehmen sie je Aufruf aus dem Arbeitsbereich.
  FCode.Namespaces := AWorkspace.Namespaces;
  FCheck := TMcpMergeRiskChecks.CheckOf(FCode, AWorkspace.Index,
    TMcpRuleScope.Checking(AChecks, AWorkspace.Settings, ARoot));
end;

destructor TMcpMergeRiskChecksProvider.Destroy;
begin
  FCheck := nil;
  FCode.Free;
  inherited;
end;

function TMcpMergeRiskChecksProvider.Check: TMcpMergeRiskCheck;
begin
  Result := FCheck;
end;

end.
