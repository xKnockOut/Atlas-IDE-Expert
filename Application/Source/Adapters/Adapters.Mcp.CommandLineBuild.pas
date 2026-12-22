/// <summary>Adapter zwischen Mcp und dem Host: Projekte mit dem Kommandozeilen-Compiler bauen.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: find_breaking_commit (#3932) baut je Stand über IMcpCommandLineBuilds, der
/// Host mit dcc32/dcc64 (TProjectBuilds). Erzeugt nur in Shell.* und in Tests; kennt nur den Mcp-Contract und den
/// Host.</remarks>
unit Adapters.Mcp.CommandLineBuild;

interface

uses
  Mcp.Contract.TestStates,
  Core.ProjectBuild;

type
  /// <summary>IMcpCommandLineBuilds über TProjectBuilds.</summary>
  TMcpCommandLineBuildAdapter = class(TInterfacedObject, IMcpCommandLineBuilds)
  private
    /// <summary>Zugang zu Installationen und Prozessen.</summary>
    FHost: TProjectBuildHost;
  public
    /// <summary>Adapter um den Zugang AHost zu Installationen und Prozessen.</summary>
    constructor Create(const AHost: TProjectBuildHost);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AHost: TProjectBuildHost): IMcpCommandLineBuilds; static;
    /// <inheritdoc/>
    function Build(const ARequest: TMcpCommandLineBuildRequest): TMcpCommandLineBuild;
  end;

implementation

constructor TMcpCommandLineBuildAdapter.Create(const AHost: TProjectBuildHost);
begin
  inherited Create;
  FHost := AHost;
end;

class function TMcpCommandLineBuildAdapter.New(const AHost: TProjectBuildHost): IMcpCommandLineBuilds;
begin
  Result := TMcpCommandLineBuildAdapter.Create(AHost);
end;

function TMcpCommandLineBuildAdapter.Build(const ARequest: TMcpCommandLineBuildRequest): TMcpCommandLineBuild;
var
  mRequest: TProjectBuildRequest;
  mResult: TProjectBuildResult;
begin
  mRequest.Project := ARequest.Project;
  mRequest.Configuration := ARequest.Configuration;
  mRequest.Platform := ARequest.Platform;
  mRequest.OutputDir := ARequest.OutputDir;
  mRequest.Folder := ARequest.Folder;
  mRequest.Origin := ARequest.Origin;
  mRequest.Full := ARequest.Full;
  mRequest.Cancelled := ARequest.Cancelled;
  mResult := TProjectBuilds.Run(mRequest, FHost);
  Result.Usable := mResult.Usable;
  Result.Success := mResult.Success;
  Result.Messages := mResult.Messages;
  Result.RepositorySources := mResult.RepositorySources;
end;

end.
