/// <summary>Befehle auf mehrere Issues am Anbieter GitHub (#3804).</summary>
/// <remarks>
/// Vorfahr von TAtlasGitHubTracker (Atlas.IDE.Tracker.Issues.Providers.GitHub)
/// wie Atlas.IDE.Tracker.Issues.Internals.GitHubQueryParts: Supports findet die
/// Schnittstelle am Anbieter, ohne dass dessen Klasse weiterwächst. Die Arbeit
/// machen TAtlasGitHubCommandCheck und TAtlasGitHubCommandRun.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubBulkParts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Internals.GitHubQueryParts;

type
  /// <summary>Abfragen und Befehle bei GitHub; zustandslos.</summary>
  TAtlasGitHubBulkParts = class(TAtlasGitHubQueryParts, IAtlasTrackerBulkCommands)
  public
    { IAtlasTrackerBulkCommands }
    /// <inheritdoc/>
    function CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; const ACommand: string;
      ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function RunCommand(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandCheck,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandRun;

{ TAtlasGitHubBulkParts }

function TAtlasGitHubBulkParts.CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>;
  const ACommand: string; ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubCommandCheck.Check(ACall, AKeys, ACommand, ACaret, ACheck, AError);
end;

function TAtlasGitHubBulkParts.RunCommand(const ACall: TAtlasTrackerCall; const AKey,
  ACommand: string): TAtlasBulkItem;
begin
  Result := TAtlasGitHubCommandRun.Run(ACall, AKey, ACommand);
end;

end.
