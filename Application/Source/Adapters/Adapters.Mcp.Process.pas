/// <summary>Adapter zwischen Mcp und dem Host: Prozesse und Ordnersignale für die MCP-Werkzeuge aus der Plattform des
/// Servers.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: Die MCP-Werkzeuge fragen Prozesse und Ordnersignale über IMcpProcessHost,
/// der Host beantwortet sie mit seiner Plattform (Framework.Server). Erzeugt nur in Shell.* und in Tests; kennt nur den
/// Contract und die Plattform.</remarks>
unit Adapters.Mcp.Process;

interface

uses
  System.SysUtils,
  Mcp.Contract.Process;

type
  TMcpProcessAdapter = class(TInterfacedObject, IMcpProcessHost)
  public
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New: IMcpProcessHost; static;
    /// <inheritdoc/>
    function Running(APid: Cardinal): Boolean;
    /// <inheritdoc/>
    function CurrentProcessId: Cardinal;
    /// <inheritdoc/>
    function FolderWait(const AFolder: string; APollMs, ASafetyMs: Cardinal): TProc;
  end;

implementation

uses
  Framework.Server;

class function TMcpProcessAdapter.New: IMcpProcessHost;
begin
  Result := TMcpProcessAdapter.Create;
end;

function TMcpProcessAdapter.Running(APid: Cardinal): Boolean;
begin
  Result := TProcessInstances.Running(APid);
end;

function TMcpProcessAdapter.CurrentProcessId: Cardinal;
begin
  Result := TServerPlatform.CurrentProcessId;
end;

function TMcpProcessAdapter.FolderWait(const AFolder: string; APollMs, ASafetyMs: Cardinal): TProc;
begin
  Result := TServerPlatform.FolderWait(AFolder, APollMs, ASafetyMs);
end;

end.
