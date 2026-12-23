/// <summary>Komposition von --merge-risks: Prüfung und Git wie beim MCP-Werkzeug get_merge_risks.</summary>
/// <remarks>
/// Host-Rolle Shell: Komposition von --merge-risks (#3637). Dieselbe Prüfung wie bei get_merge_risks (Namensprüfung
/// und Compiler-Regeln über eine Kopie des Index) mit den Prüfregeln, Einstellungen und dem Index einer schon
/// geladenen Gruppe, Git über die Versionsverwaltung der Shell (vcs.git.path der Gruppe).</remarks>
unit Shell.Composition.MergeRisks;

interface

uses
  Core.CommandLine,
  Core.MergeRisks,
  Core.WorkspaceGroup;

type
  /// <summary>Komposition der Merge-Risiken für die Kommandozeile.</summary>
  TShellMergeRisks = class
  public
    /// <summary>Lauf nach ARequest über den fertigen Index von AGroup; Fehler stehen im Ergebnis.</summary>
    class function Run(AGroup: TCoreWorkspaceGroup; const ARequest: TMergeRiskRequest): TMergeRiskResult; static;
    /// <summary>--merge-risks: Bericht und Exit-Code (TLinterMergeRisks).</summary>
    class function CommandLine(const AOptions: TCommandLineOptions): Integer; static;
  end;

implementation

uses
  Adapters.Mcp.MergeRisks,
  Core.Linter.MergeRisks,
  Mcp.CodeTools,
  Mcp.Contract,
  Mcp.MergeRiskCheck,
  Shell.Composition.Platform,
  Shell.Linter,
  Shell.Mcp.Services;

class function TShellMergeRisks.Run(AGroup: TCoreWorkspaceGroup; const ARequest: TMergeRiskRequest): TMergeRiskResult;
var
  mCode: TMcpCodeTools;
  mHost: TMergeRiskHost;
begin
  mCode := TMcpServices.CodeTools(AGroup, ARequest.Folder);
  try
    mHost := Default(TMergeRiskHost);
    mHost.Git := TMergeRisks.ProcessGit(TShellPlatformAdapters.VcsAccess.Runner,
      TLinterShell.GitTool(AGroup.Main.Configuration.Settings.VcsGitPath));
    mHost.Check := TMcpMergeRiskAdapter.CheckOf(TMcpMergeRiskChecks.CheckOf(mCode, AGroup.Index,
      TMcpRuleScope.Checking(TMcpServices.GroupAdapters(AGroup).TextChecks, AGroup.Main.Configuration.Settings,
      ARequest.Folder)));
    Result := TMergeRisks.Run(ARequest, mHost);
  finally
    mCode.Free;
  end;
end;

class function TShellMergeRisks.CommandLine(const AOptions: TCommandLineOptions): Integer;
begin
  Result := TLinterMergeRisks.Run(AOptions, TLinterShell.Host,
    function(AGroup: TCoreWorkspaceGroup; const ARequest: TMergeRiskRequest): TMergeRiskResult
    begin
      Result := TShellMergeRisks.Run(AGroup, ARequest);
    end);
end;

end.
