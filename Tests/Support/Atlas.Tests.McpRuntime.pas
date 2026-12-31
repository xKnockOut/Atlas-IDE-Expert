unit Atlas.Tests.McpRuntime;

// Testhilfe: MCP-Lauf (Server mit allen Werkzeugen) über den Diensten der Shell, wie ihn der MCP-Modus anlegt.

interface

uses
  Mcp.Contract.Host,
  Mcp.Internals.Runtime,
  Shell.Mcp.Services;

type
  /// <summary>Legt MCP-Läufe über TMcpServices an.</summary>
  TTestMcpRuntime = record
  public
    /// <summary>Lauf ohne Rückrufe und refactor; gehört dem Aufrufer, vor AServices freigeben.</summary>
    class function New(const AServices: TMcpServices): TMcpRuntime; static;
    /// <summary>Lauf mit der Umgebung AHost; gehört dem Aufrufer, vor AServices freigeben.</summary>
    class function Over(const AServices: TMcpServices; const AHost: TMcpHost): TMcpRuntime; static;
  end;

implementation

{ TTestMcpRuntime }

class function TTestMcpRuntime.New(const AServices: TMcpServices): TMcpRuntime;
begin
  Result := Over(AServices, AServices.Host);
end;

class function TTestMcpRuntime.Over(const AServices: TMcpServices; const AHost: TMcpHost): TMcpRuntime;
begin
  Result := TMcpRuntime.Create(AHost, AServices.Group.UsesGraph, AServices.ImpactOptions());
end;

end.
