/// <summary>Meldet alle MCP-Werkzeuge in der Reihenfolge von tools/list an.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), meldet alle Werkzeuge in der Reihenfolge von tools/list an.</remarks>
unit Mcp.Internals.Tools;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>Meldet alle Werkzeuge mit Kontext an; CheckSource kommt aus AContext.Workspace.</summary>
procedure RegisterContextTools(const AContext: TMcpToolContext);

implementation

uses
  Mcp.Internals.Tools.Navigation,
  Mcp.Internals.Tools.BuildTest,
  Mcp.Internals.Tools.Debug,
  Mcp.Internals.Tools.IdeContext,
  Mcp.Internals.Tools.Question,
  Mcp.Internals.Tools.Report,
  Mcp.Internals.Tools.Check,
  Mcp.Internals.Tools.Architecture,
  Mcp.Internals.Tools.Editing,
  Mcp.Internals.Tools.Project,
  Mcp.Internals.Tools.IndexCoverage,
  Mcp.Internals.Tools.TestCoverage,
  Mcp.Internals.Tools.UnitSources,
  Mcp.Internals.Tools.ConditionalSymbols,
  Mcp.Internals.Tools.Change,
  Mcp.Internals.Tools.Sbom,
  Mcp.Internals.Tools.FileFormat,
  Mcp.Internals.Tools.CheckCi,
  Mcp.Internals.Tools.BreakingChange,
  Mcp.Internals.Tools.Corpus,
  Mcp.Internals.Tools.BreakingCommit,
  Mcp.Internals.Tools.MergeRisks,
  Mcp.Internals.Tools.History,
  Mcp.Internals.Tools.Issue,
  Mcp.Internals.Tools.Notes;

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
