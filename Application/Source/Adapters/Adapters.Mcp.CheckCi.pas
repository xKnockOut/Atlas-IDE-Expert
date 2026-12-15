unit Adapters.Mcp.CheckCi;

// Host-Adapter zwischen Mcp und dem Host: check_ci (#3854) fragt die CI-Prüfungen über IMcpCheckCi, der Host führt
// sie wie --check-ci aus (TCheckCi). Erzeugt nur in Shell.* und in Tests; kennt nur den Mcp-Contract und den Host.

interface

uses
  Mcp.Contract.CheckCi,
  Core.CheckCi;

type
  TMcpCheckCiAdapter = class(TInterfacedObject, IMcpCheckCi)
  private
    FHost: TCheckCiHost;
  public
    constructor Create(const AHost: TCheckCiHost);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AHost: TCheckCiHost): IMcpCheckCi; static;
    function Run(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
  end;

implementation

uses
  Atlas.Common.Findings.Output;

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

end.
