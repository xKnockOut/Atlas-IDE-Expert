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
  Shell.Linter,
  Shell.Mcp.Services,
  Adapters.Mcp.Workspace,
  Mcp.Contract.MergeRisks,
  Mcp.Providers.MergeRiskChecks;

class function TShellMergeRisks.Run(AGroup: TCoreWorkspaceGroup; const ARequest: TMergeRiskRequest): TMergeRiskResult;
var
  mChecks: IMcpMergeRiskChecks;
  mHost: TMergeRiskHost;
begin
  // Lebt bis nach dem Lauf: Check gilt nur so lange.
  mChecks := TMcpMergeRiskChecksProvider.Create(TMcpWorkspaceAdapter.ForGroup(AGroup),
    TMcpServices.GroupAdapters(AGroup).TextChecks, TMcpServices.ImpactOptionsFor(AGroup, ARequest.Folder),
    ARequest.Folder);
  mHost := Default(TMergeRiskHost);
  mHost.Git := TLinterShell.GitCall(AGroup.Main.Configuration.Settings.VcsGitPath, TMergeRisks.cGitTimeoutMs);
  mHost.Check := TMcpMergeRiskAdapter.CheckOf(mChecks.Check());
  Result := TMergeRisks.Run(ARequest, mHost);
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
