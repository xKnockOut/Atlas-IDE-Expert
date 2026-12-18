/// <summary>Adapter zwischen Mcp und dem Host: find_breaking_commit sucht mit Git und der Probe des Hosts.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: find_breaking_commit (#3932) sucht über IMcpBreakingCommits, der Host führt
/// die Suche mit Git und seiner Probe aus (TBreakingCommits). Erzeugt nur in Shell.* und in Tests; kennt nur den
/// Mcp-Contract und den Host.</remarks>
unit Adapters.Mcp.BreakingCommit;

interface

uses
  Mcp.Contract.BreakingCommit,
  Core.CheckCi,
  Core.BreakingCommit;

type
  TMcpBreakingCommitAdapter = class(TInterfacedObject, IMcpBreakingCommits)
  private
    FHost: TBreakingCommitHost;
  public
    /// <summary>Adapter um den Zugang AHost zu Git und Probe.</summary>
    constructor Create(const AHost: TBreakingCommitHost);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AHost: TBreakingCommitHost): IMcpBreakingCommits; static;
    /// <summary>Host mit AGit und einem neuen Worktree-Ordner im temporären Verzeichnis je Lauf; ohne Probe (Bauen
    /// und Testen je Stand), also nur dryRun.</summary>
    class function GitHost(const AGit: TCheckCiGit): TBreakingCommitHost; static;
    /// <inheritdoc/>
    function Run(const AQuery: TMcpBreakingCommitQuery; out AFailed: Boolean): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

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

class function TMcpBreakingCommitAdapter.GitHost(const AGit: TCheckCiGit): TBreakingCommitHost;
begin
  Result := Default(TBreakingCommitHost);
  Result.Git := AGit;
  Result.Worktree :=
    function: string
    begin
      // git worktree add legt den Ordner selbst an; er darf noch nicht bestehen.
      Result := TPath.Combine(TPath.GetTempPath, cWorktreePrefix + TGUID.NewGuid.ToString.Trim(['{', '}']));
    end;
end;

function TMcpBreakingCommitAdapter.Run(const AQuery: TMcpBreakingCommitQuery; out AFailed: Boolean): string;
var
  mRequest: TBreakingCommitRequest;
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
  mResult := TBreakingCommits.Run(mRequest, FHost);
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
