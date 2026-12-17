unit Adapters.Mcp.CoverageMeasure;

// Host-Adapter zwischen Mcp und dem Host: measure_test_coverage (#4052) fragt über IMcpCoverageMeasure, der Host
// startet Tools/Linux/Measure-Coverage.sh im Hintergrund und liest seinen Stand (TCoverageMeasure). Erzeugt nur in
// Shell.* und in Tests; kennt nur den Mcp-Contract und den Host.

interface

uses
  Mcp.Contract.CoverageMeasure,
  Core.CoverageMeasure;

type
  TMcpCoverageMeasureAdapter = class(TInterfacedObject, IMcpCoverageMeasure)
  private
    FHost: TCoverageMeasureHost;
  public
    constructor Create(const AHost: TCoverageMeasureHost);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AHost: TCoverageMeasureHost): IMcpCoverageMeasure; static;
    function Run(const AQuery: TMcpCoverageMeasureQuery; out AFailed: Boolean): string;
  end;

implementation

constructor TMcpCoverageMeasureAdapter.Create(const AHost: TCoverageMeasureHost);
begin
  inherited Create;
  FHost := AHost;
end;

class function TMcpCoverageMeasureAdapter.New(const AHost: TCoverageMeasureHost): IMcpCoverageMeasure;
begin
  Result := TMcpCoverageMeasureAdapter.Create(AHost);
end;

function TMcpCoverageMeasureAdapter.Run(const AQuery: TMcpCoverageMeasureQuery; out AFailed: Boolean): string;
var
  mRequest: TCoverageMeasureRequest;
begin
  mRequest := Default(TCoverageMeasureRequest);
  mRequest.Root := AQuery.Root;
  mRequest.Area := AQuery.Area;
  mRequest.Tests := AQuery.Tests;
  mRequest.TimeoutMinutes := AQuery.TimeoutMinutes;
  mRequest.StatusOnly := AQuery.StatusOnly;
  mRequest.Json := AQuery.Json;
  Result := TCoverageMeasure.Run(mRequest, FHost, AFailed);
end;

end.
