/// <summary>Adapter zwischen Mcp und dem Host: find_breaking_commit sucht mit Git und der Probe des Hosts.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: find_breaking_commit (#3932) sucht über IMcpBreakingCommits, der Host führt
/// die Suche mit Git aus (TBreakingCommits). Die Probe (Bauen und Testen je Stand) und der Abbruch kommen mit der
/// Anfrage und werden hier übersetzt; die geänderten Symbole des Verursachers sucht der Host im Index des
/// Arbeitsbereichs. Erzeugt nur in Shell.* und in Tests; kennt nur die Mcp-Contracts und den Host.</remarks>
unit Adapters.Mcp.BreakingCommit;

interface

uses
  Atlas.Common.Semantics.Impact,
  Mcp.Contract.BreakingCommit,
  Mcp.Contract.Workspace,
  Core.GitCall,
  Core.BreakingCommit;

type
  /// <summary>Suche nach dem brechenden Commit für das MCP-Werkzeug.</summary>
  TMcpBreakingCommitAdapter = class(TInterfacedObject, IMcpBreakingCommits)
  private
    /// <summary>Zugänge für jede Anfrage; Probe und Abbruch bringt sie selbst mit.</summary>
    FHost: TBreakingCommitHost;
  public
    /// <summary>Adapter um den Zugang AHost zu Git und Probe.</summary>
    constructor Create(const AHost: TBreakingCommitHost);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AHost: TBreakingCommitHost): IMcpBreakingCommits; static;
    /// <summary>Host mit AGit und einem neuen Worktree-Ordner im temporären Verzeichnis je Lauf; die Probe bringt
    /// erst die Anfrage mit.</summary>
    class function GitHost(const AGit: TGitCall): TBreakingCommitHost; static;
    /// <summary>Wie GitHost, dazu die geänderten Symbole des Verursachers aus dem Index von AWorkspace mit den
    /// Optionen der Auswirkungsanalyse AImpactOptions; ohne Symbole, wenn tests.affected aus ist.</summary>
    class function WorkspaceHost(const AGit: TGitCall; const AWorkspace: IMcpWorkspace;
      const AImpactOptions: TImpactOptionsProvider): TBreakingCommitHost; static;
    /// <inheritdoc/>
    function Run(const AQuery: TMcpBreakingCommitQuery; out AFailed: Boolean): string;
  end;

implementation

uses
  Adapters.Mcp.Workspace,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Testing.AffectedTests.Types,
  Mcp.Contract.TestStates,
  Core.AffectedTests,
  Core.BreakingCommit.Search,
  Core.BreakingCommit.Symbols,
  Core.TemporaryWorktree,
  Adapters.Mcp.AffectedTests,
  Atlas.Common.Testing.Settings;

const
  /// <summary>Anfang des Ordnernamens eines Worktrees im temporären Verzeichnis.</summary>
  cWorktreePrefix = 'atlas-breaking-commit-';

constructor TMcpBreakingCommitAdapter.Create(const AHost: TBreakingCommitHost);
begin
  inherited Create;
  FHost := AHost;
end;

class function TMcpBreakingCommitAdapter.New(const AHost: TBreakingCommitHost): IMcpBreakingCommits;
begin
  Result := TMcpBreakingCommitAdapter.Create(AHost);
end;

class function TMcpBreakingCommitAdapter.GitHost(const AGit: TGitCall): TBreakingCommitHost;
begin
  Result := Default(TBreakingCommitHost);
  Result.Git := AGit;
  Result.Worktree :=
    function: string
    begin
      Result := TTemporaryWorktree.NewFolder(cWorktreePrefix);
    end;
end;

/// <summary>Symbole, die ACommit geändert hat und die ATests erreichen, aus dem Index von AWorkspace.</summary>
function ChangedSymbols(const AGit: TGitCall; const AWorkspace: IMcpWorkspace;
  const AImpactOptions: TImpactOptionsProvider; const ARoot, ACommit: string; const ATests: TArray<string>):
  TArray<TBreakingCommitSymbol>;
var
  mSources: TBreakingCommitSymbolSources;
  mRequest: TAffectedRequest;
  mResolver: TNameResolver;
begin
  Result := nil;
  if not TTestsSettings.From(AWorkspace.Settings).Affected then
  begin
    Exit;
  end;
  mResolver := TNameResolver.Create(AWorkspace.Index, AWorkspace.UnitLoader());
  try
    mResolver.Namespaces := AWorkspace.Namespaces;
    mSources.Git := AGit;
    mSources.Current := TCoreAffectedSources.New(mResolver, AWorkspace.Index,
      TCoreAffectedTests.FileReader(AWorkspace.Encodings),
      TMcpWorkspaceAdapter.SourceOf(AWorkspace));
    mRequest := TMcpAffectedTestsAdapter.RequestOf(AWorkspace, AImpactOptions, mSources.Current.ReadText);
    mSources.Files := mRequest.Files;
    mSources.Options := mRequest.Options;
    // Die Suche hat Minuten gedauert; der weiteste Weg kostet dagegen wenig.
    mSources.Options.Depth := TImpactAnalysis.cMaxDepth;
    Result := TBreakingCommitSymbolSearch.Find(mSources, ARoot, ACommit, ATests);
  finally
    mResolver.Free;
  end;
end;

class function TMcpBreakingCommitAdapter.WorkspaceHost(const AGit: TGitCall; const AWorkspace: IMcpWorkspace;
  const AImpactOptions: TImpactOptionsProvider): TBreakingCommitHost;
begin
  Result := GitHost(AGit);
  Result.Symbols :=
    function(const ARoot, ACommit: string; const ATests: TArray<string>): TArray<TBreakingCommitSymbol>
    begin
      Result := ChangedSymbols(AGit, AWorkspace, AImpactOptions, ARoot, ACommit, ATests);
    end;
end;

/// <summary>Probe der Anfrage als Probe des Hosts; nil bleibt nil.</summary>
function ProbeOf(const AProbe: TMcpTestStateProbe): TBreakingCommitProbe;
const
  /// <summary>Ergebnis der Probe als Ergebnis des Hosts; Unbekanntes wird übersprungen.</summary>
  cOutcomes: array[TMcpTestOutcome] of TBreakingCommitOutcome = (TBreakingCommitOutcome.Good,
    TBreakingCommitOutcome.Bad, TBreakingCommitOutcome.Skipped);
var
  mProbe: TMcpTestStateProbe;
begin
  Result := nil;
  if not Assigned(AProbe) then
  begin
    Exit;
  end;
  mProbe := AProbe;
  Result :=
    function(const AState: TBreakingCommitState; out ADetail: string): TBreakingCommitOutcome
    var
      mState: TMcpTestState;
    begin
      mState.Folder := AState.Worktree;
      mState.Origin := AState.Root;
      mState.Tests := AState.Tests;
      Result := cOutcomes[mProbe(mState, ADetail)];
    end;
end;

function TMcpBreakingCommitAdapter.Run(const AQuery: TMcpBreakingCommitQuery; out AFailed: Boolean): string;
var
  mRequest: TBreakingCommitRequest;
  mHost: TBreakingCommitHost;
  mResult: TBreakingCommitResult;
begin
  mRequest := Default(TBreakingCommitRequest);
  mRequest.Folder := AQuery.Root;
  mRequest.Tests := AQuery.Tests;
  mRequest.Good := AQuery.Good;
  mRequest.Bad := AQuery.Bad;
  mRequest.Project := AQuery.Project;
  mRequest.MaxSteps := AQuery.MaxSteps;
  mRequest.DryRun := AQuery.DryRun;
  mRequest.StepSeconds := AQuery.StepSeconds;
  mHost := FHost;
  mHost.Probe := ProbeOf(AQuery.Probe);
  mHost.Cancelled := AQuery.Cancelled;
  mHost.Progress := AQuery.Progress;
  mResult := TBreakingCommits.Run(mRequest, mHost);
  AFailed := mResult.Status = TBreakingCommitStatus.Failed;
  if AQuery.Json and not AFailed then
  begin
    Result := TBreakingCommits.Json(mResult);
  end
  else
  begin
    Result := TBreakingCommits.Text(mResult);
  end;
end;

end.
