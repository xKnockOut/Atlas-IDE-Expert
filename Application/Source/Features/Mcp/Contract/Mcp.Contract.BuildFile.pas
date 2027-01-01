/// <summary>Datei, über die der Server den letzten Build der IDE an get_last_build gibt (#556).</summary>
/// <remarks>Der LSP-Prozess schreibt den Text, der MCP-Prozess liest ihn (Mcp.Internals.BuildTools).</remarks>
unit Mcp.Contract.BuildFile;

interface

uses
  Atlas.Common.Compiler.Contract.IdeBuild;

type
  /// <summary>Text der Build-Datei.</summary>
  IMcpBuildFile = interface
    ['{5B0F7E0C-6D43-4B7B-8E57-0D0C2B8E6A19}']
    /// <summary>Dateiinhalt zu ABuild.</summary>
    function TextOf(const ABuild: TIdeBuild): string;
  end;

implementation

end.
