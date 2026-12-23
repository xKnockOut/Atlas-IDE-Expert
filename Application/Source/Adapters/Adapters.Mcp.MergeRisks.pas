/// <summary>Adapter zwischen Mcp und dem Host: get_merge_risks führt probeweise mit Git zusammen und prüft jeden
/// Stand.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: get_merge_risks (#3637) fragt über IMcpMergeRisks, der Host führt probeweise
/// mit Git zusammen (TMergeRisks) und prüft jeden Stand mit der Prüfung aus Mcp. Erzeugt nur in Shell.* und in Tests;
/// kennt nur den Mcp-Contract und den Host. Ohne Ziel gilt der Hauptbranch des Arbeitsordners aus .atlas bzw.
/// vcs.projects.
/// CheckOf nutzt auch die Kommandozeile (Shell.Composition.MergeRisks).</remarks>
unit Adapters.Mcp.MergeRisks;

interface

uses
  Mcp.Contract.MergeRisks,
  Core.CheckCi,
  Core.MergeRisks;

type
  /// <summary>IMcpMergeRisks über TMergeRisks (Core) und den Git-Zugang des Hosts.</summary>
  TMcpMergeRiskAdapter = class(TInterfacedObject, IMcpMergeRisks)
  private
    FGit: TCheckCiGit;
  public
    /// <summary>Adapter um den Git-Zugang AGit.</summary>
    constructor Create(const AGit: TCheckCiGit);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AGit: TCheckCiGit): IMcpMergeRisks; static;
    /// <summary>Prüfung des Hosts über die Prüfung aus Mcp; nil ohne ACheck.</summary>
    class function CheckOf(const ACheck: TMcpMergeRiskCheck): TMergeRiskCheck; static;
    /// <inheritdoc/>
    function Run(const AQuery: TMcpMergeRiskQuery; const ACheck: TMcpMergeRiskCheck; out AFailed: Boolean): string;
  end;

implementation

uses
  Core.VcsProjects;

constructor TMcpMergeRiskAdapter.Create(const AGit: TCheckCiGit);
begin
  inherited Create;
  FGit := AGit;
end;

class function TMcpMergeRiskAdapter.New(const AGit: TCheckCiGit): IMcpMergeRisks;
begin
  Result := TMcpMergeRiskAdapter.Create(AGit);
end;

class function TMcpMergeRiskAdapter.CheckOf(const ACheck: TMcpMergeRiskCheck): TMergeRiskCheck;
begin
  if not Assigned(ACheck) then
  begin
    Exit(nil);
  end;
  Result :=
    function(const AUnits: TArray<TMergeRiskUnit>; out AFindings: TArray<TMergeRiskFinding>): Boolean
    var
      mUnits: TArray<TMcpMergeRiskUnit>;
      mFindings: TArray<TMcpMergeRiskFinding>;
      mIndex: Integer;
    begin
      SetLength(mUnits, Length(AUnits));
      for mIndex := 0 to High(AUnits) do
      begin
        mUnits[mIndex].Path := AUnits[mIndex].Path;
        mUnits[mIndex].FileName := AUnits[mIndex].FileName;
        mUnits[mIndex].Text := AUnits[mIndex].Text;
        mUnits[mIndex].Missing := AUnits[mIndex].Missing;
      end;
      Result := ACheck(mUnits, mFindings);
      SetLength(AFindings, Length(mFindings));
      for mIndex := 0 to High(mFindings) do
      begin
        AFindings[mIndex] := Default(TMergeRiskFinding);
        AFindings[mIndex].Path := mFindings[mIndex].Path;
        AFindings[mIndex].Line := mFindings[mIndex].Line;
        AFindings[mIndex].Rule := mFindings[mIndex].Rule;
        AFindings[mIndex].Name := mFindings[mIndex].Name;
        AFindings[mIndex].Message := mFindings[mIndex].Message;
        AFindings[mIndex].Related := mFindings[mIndex].Related;
      end;
    end;
end;

function TMcpMergeRiskAdapter.Run(const AQuery: TMcpMergeRiskQuery; const ACheck: TMcpMergeRiskCheck;
  out AFailed: Boolean): string;
var
  mRequest: TMergeRiskRequest;
  mHost: TMergeRiskHost;
  mResult: TMergeRiskResult;
begin
  mRequest := Default(TMergeRiskRequest);
  mRequest.Folder := AQuery.Root;
  mRequest.Branch := AQuery.Branch;
  mRequest.Target := AQuery.Target;
  mRequest.MainBranch := TCoreVcsProjects.MainBranchFor(AQuery.Projects, AQuery.Root);
  mRequest.Depth := AQuery.Depth;
  mHost := Default(TMergeRiskHost);
  mHost.Git := FGit;
  mHost.Check := CheckOf(ACheck);
  mResult := TMergeRisks.Run(mRequest, mHost);
  AFailed := mResult.Status = TMergeRiskStatus.Failed;
  if AQuery.Json and not AFailed then
  begin
    Result := TMergeRisks.Json(mResult);
  end
  else
  begin
    Result := TMergeRisks.Text(mResult);
  end;
end;

end.
