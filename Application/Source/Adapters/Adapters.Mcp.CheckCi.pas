/// <summary>Adapter zwischen Mcp und dem Host: check_ci führt die CI-Prüfungen wie --check-ci aus.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: check_ci (#3854) fragt die CI-Prüfungen über IMcpCheckCi, der Host führt
/// sie wie --check-ci aus (TCheckCi). Erzeugt nur in Shell.* und in Tests; kennt nur den Mcp-Contract und den Host.
/// </remarks>
unit Adapters.Mcp.CheckCi;

interface

uses
  Mcp.Contract.CheckCi,
  Core.CheckCi;

type
  TMcpCheckCiAdapter = class(TInterfacedObject, IMcpCheckCi)
  private
    FHost: TCheckCiHost;
  public
    /// <summary>Adapter um den Zugang AHost für die CI-Prüfungen.</summary>
    constructor Create(const AHost: TCheckCiHost);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AHost: TCheckCiHost): IMcpCheckCi; static;
    /// <inheritdoc/>
    function Run(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
    /// <inheritdoc/>
    function GeneratedFiles(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
  end;

implementation

uses
  Atlas.Common.Findings.Output,
  Core.GeneratedFiles;

constructor TMcpCheckCiAdapter.Create(const AHost: TCheckCiHost);
begin
  inherited Create;
  FHost := AHost;
end;

class function TMcpCheckCiAdapter.New(const AHost: TCheckCiHost): IMcpCheckCi;
begin
  Result := TMcpCheckCiAdapter.Create(AHost);
end;

function TMcpCheckCiAdapter.Run(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
var
  mRequest: TCheckCiRequest;
  mResult: TCheckCiResult;
begin
  mRequest := Default(TCheckCiRequest);
  mRequest.Folder := AQuery.Root;
  mRequest.Since := AQuery.Since;
  mRequest.Packages := AQuery.Packages;
  mResult := TCheckCi.Run(mRequest, FHost);
  AFailed := mResult.ExitCode = TFindingsOutput.cExitFailure;
  if AQuery.Json then
  begin
    Result := TCheckCi.Json(mResult);
  end
  else
  begin
    Result := TCheckCi.Text(mResult);
  end;
end;

function TMcpCheckCiAdapter.GeneratedFiles(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
var
  mResult: TGeneratedFilesResult;
begin
  mResult := TGeneratedFiles.Run(AQuery.Root, AQuery.Since, FHost.Git);
  AFailed := mResult.Error <> '';
  if AQuery.Json and not AFailed then
  begin
    Result := TGeneratedFiles.Json(mResult);
  end
  else
  begin
    Result := TGeneratedFiles.Text(mResult);
  end;
end;

end.
