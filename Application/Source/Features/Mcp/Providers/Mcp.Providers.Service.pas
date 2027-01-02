/// <summary>Der MCP-Dienst für den Host: legt den Lauf an und meldet die Methoden am Dispatcher an.</summary>
/// <remarks>Setzt IMcpService um; Werkzeuge, Prompts und Statistik stehen in Mcp.Internals.Runtime.</remarks>
unit Mcp.Providers.Service;

interface

uses
  Atlas.Common.JsonRpc.Contract,
  Mcp.Contract.Host,
  Mcp.Contract.Service,
  Mcp.Internals.Runtime;

type
  /// <summary>IMcpService über TMcpRuntime.</summary>
  TMcpServiceProvider = class(TInterfacedObject, IMcpService)
  private
    FRuntime: TMcpRuntime;
  public
    /// <summary>Legt Server, Werkzeuge und Prompts über AHost an und meldet die Methoden des Protokolls bei ARegistrar
    /// an. Der Verteiler dahinter darf nach der Freigabe des Dienstes keine Anfragen mehr ausführen.</summary>
    constructor Create(const AHost: TMcpHost; const ARegistrar: IJsonRpcRegistrar);
    destructor Destroy; override;
    /// <inheritdoc/>
    function StatisticsJson: string;
    /// <inheritdoc/>
    function FinishStatistics(const AStatusFolder: string; APid: Cardinal): TMcpSessionSummary;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.McpStatistics,
  Mcp.Internals.Statistics,
  Mcp.Internals.StatisticsHistory;

{ TMcpServiceProvider }

constructor TMcpServiceProvider.Create(const AHost: TMcpHost; const ARegistrar: IJsonRpcRegistrar);
begin
  inherited Create;
  FRuntime := TMcpRuntime.Create(AHost);
  FRuntime.Server.Attach(ARegistrar);
end;

destructor TMcpServiceProvider.Destroy;
begin
  FRuntime.Free;
  inherited;
end;

function TMcpServiceProvider.StatisticsJson: string;
var
  mJson: TJSONObject;
  mStatistics: TMcpStatistics;
begin
  Result := '';
  // Einmal lesen: Das Laden im Hintergrund kann mcp.statistics dazwischen abschalten.
  mStatistics := FRuntime.Statistics;
  if mStatistics = nil then
  begin
    Exit;
  end;
  mJson := mStatistics.Snapshot.ToJson;
  try
    Result := mJson.ToJSON([]);
  finally
    mJson.Free;
  end;
end;

function TMcpServiceProvider.FinishStatistics(const AStatusFolder: string; APid: Cardinal): TMcpSessionSummary;
var
  mStatistics: TMcpStatistics;
  mSession: TMcpSessionStatistics;
begin
  Result := Default(TMcpSessionSummary);
  mStatistics := FRuntime.ReleaseStatistics;
  if mStatistics = nil then
  begin
    Exit;
  end;
  mSession := mStatistics.Snapshot;
  mStatistics.Free;
  Result.Counted := True;
  Result.Calls := mSession.TotalCalls;
  Result.Errors := mSession.TotalErrors;
  Result.Written := TMcpStatisticsHistory.Append(TMcpStatisticsHistory.FileIn(AStatusFolder), mSession, APid, Now);
end;

end.
