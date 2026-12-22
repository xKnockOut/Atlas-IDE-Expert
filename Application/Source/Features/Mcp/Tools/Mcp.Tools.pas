/// <summary>Meldet alle MCP-Werkzeuge in der Reihenfolge von tools/list an.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), meldet alle Werkzeuge in der Reihenfolge von tools/list an.</remarks>
unit Mcp.Tools;

interface

uses
  Mcp.Tools.Context;

/// <summary>Meldet alle Werkzeuge mit Kontext an; CheckSource kommt aus AContext.Workspace.</summary>
procedure RegisterContextTools(const AContext: TMcpToolContext);

implementation

uses
  Mcp.Tools.Navigation,
  Mcp.Tools.BuildTest,
  Mcp.Tools.Debug,
  Mcp.Tools.IdeContext,
  Mcp.Tools.Question,
  Mcp.Tools.Report,
  Mcp.Tools.Check,
  Mcp.Tools.Architecture,
  Mcp.Tools.Editing,
  Mcp.Tools.Project,
  Mcp.Tools.IndexCoverage,
  Mcp.Tools.TestCoverage,
  Mcp.Tools.UnitSources,
  Mcp.Tools.ConditionalSymbols,
  Mcp.Tools.Change,
  Mcp.Tools.Sbom,
  Mcp.Tools.FileFormat,
  Mcp.Tools.CheckCi,
  Mcp.Tools.BreakingChange,
  Mcp.Tools.Corpus,
  Mcp.Tools.BreakingCommit,
  Mcp.Tools.MergeRisks,
  Mcp.Tools.History,
  Mcp.Tools.Issue,
  Mcp.Tools.Notes;

procedure RegisterContextTools(const AContext: TMcpToolContext);
var
  mContext: TMcpToolContext;
begin
  mContext := AContext;
  // Symbole und Include-Dateien der Gruppe wie im Server (#860).
  mContext.CheckSource := CheckSourceOf(mContext.Workspace);
  RegisterNavigationTools(mContext);
  RegisterBuildTestTools(mContext);
  RegisterDebugTools(mContext);
  RegisterIdeContextTools(mContext);
  RegisterQuestionTools(mContext);
  RegisterReportTools(mContext);
  RegisterCheckTools(mContext);
  RegisterArchitectureTools(mContext);
  RegisterEditingTools(mContext);
  RegisterDeadCodeTools(mContext);
  RegisterDocCoverageTools(mContext);
  RegisterIndexCoverageTools(mContext);
  RegisterTestCoverageTool(mContext);
  RegisterMeasureCoverageTool(mContext);
  RegisterUnitSourcesTools(mContext);
  RegisterConditionalSymbolsTools(mContext);
  RegisterAffectedTestsTool(mContext);
  RegisterCommitMessageTool(mContext);
  RegisterSbomTool(mContext);
  RegisterFileFormatTool(mContext);
  RegisterCheckCiTool(mContext);
  RegisterCorpusTool(mContext);
  RegisterBreakingCommitTool(mContext);
  RegisterBreakingChangeTool(mContext);
  RegisterMergeRisksTool(mContext);
  RegisterQueryTools(mContext);
  RegisterHotspotTools(mContext);
  RegisterSymbolHistoryTool(mContext);
  RegisterTextHistoryTool(mContext);
  RegisterStatusTools(mContext);
  RegisterIssueTools(mContext);
  RegisterNotesTool(mContext);
end;

end.
