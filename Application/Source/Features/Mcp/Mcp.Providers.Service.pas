/// <summary>Der MCP-Dienst für den Host: legt den Lauf an und meldet die Methoden am Dispatcher an.</summary>
/// <remarks>Setzt IMcpService um; Werkzeuge, Prompts und Statistik stehen in Mcp.Internals.Runtime.</remarks>
unit Mcp.Providers.Service;

interface

uses
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.JsonRpc.Outgoing,
  Atlas.Common.Semantics.Impact,
  Mcp.Contract.Host,
  Mcp.Contract.Service,
  Mcp.Internals.Runtime;

type
  /// <summary>Technische Umgebung des Dienstes aus Atlas.Common.</summary>
  TMcpServiceParts = record
    /// <summary>Bekommt die Methoden des Protokolls; gehört dem Aufrufer.</summary>
    Dispatcher: TJsonRpcDispatcher;
    /// <summary>Eigene Anfragen an den Client (elicitation/create, #2620); nil = keine.</summary>
    Outgoing: IJsonRpcOutgoing;
    /// <summary>Uses-Graph der Projekte (#64); gehört dem Aufrufer.</summary>
    UsesGraph: TUsesGraphService;
    /// <summary>Optionen der Auswirkungsanalyse (#1120) je Datei.</summary>
    ImpactOptionsFor: TImpactOptionsProvider;
  end;

  /// <summary>IMcpService über TMcpRuntime.</summary>
  TMcpServiceProvider = class(TInterfacedObject, IMcpService)
  private
    FRuntime: TMcpRuntime;
  public
    /// <summary>Legt Server, Werkzeuge und Prompts über AHost an und meldet sie an AParts.Dispatcher an. Der Dispatcher
    /// darf nach der Freigabe des Dienstes keine Anfragen mehr ausführen.</summary>
    constructor Create(const AHost: TMcpHost; const AParts: TMcpServiceParts);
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

constructor TMcpServiceProvider.Create(const AHost: TMcpHost; const AParts: TMcpServiceParts);
begin
  inherited Create;
  FRuntime := TMcpRuntime.Create(AHost, AParts.UsesGraph, AParts.ImpactOptionsFor);
  FRuntime.Server.Outgoing := AParts.Outgoing;
  FRuntime.Server.Attach(AParts.Dispatcher);
end;

destructor TMcpServiceProvider.Destroy;
begin
  FRuntime.Free;
  inherited;
end;

function TMcpServiceProvider.StatisticsJson: string;
var
  mJson: TJSONObject;
begin
  Result := '';
  if FRuntime.Statistics = nil then
  begin
    Exit;
  end;
  mJson := FRuntime.Statistics.Snapshot.ToJson;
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
