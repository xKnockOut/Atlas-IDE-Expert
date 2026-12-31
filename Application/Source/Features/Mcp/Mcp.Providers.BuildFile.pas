/// <summary>Text der Datei mit dem letzten Build der IDE (#556).</summary>
/// <remarks>Setzt IMcpBuildFile über Mcp.Internals.BuildTools um, das die Datei auch liest.</remarks>
unit Mcp.Providers.BuildFile;

interface

uses
  Atlas.Common.Compiler.Contract.IdeBuild,
  Mcp.Contract.BuildFile;

type
  /// <summary>IMcpBuildFile über TMcpBuildTools.</summary>
  TMcpBuildFileProvider = class(TInterfacedObject, IMcpBuildFile)
  public
    /// <inheritdoc/>
    function TextOf(const ABuild: TIdeBuild): string;
  end;

implementation

uses
  Mcp.Internals.BuildTools;

{ TMcpBuildFileProvider }

function TMcpBuildFileProvider.TextOf(const ABuild: TIdeBuild): string;
begin
  Result := TMcpBuildTools.ToFileText(ABuild);
end;

end.
