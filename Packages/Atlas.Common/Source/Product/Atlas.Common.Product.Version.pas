/// <summary>Name und Version des Servers, etwa für serverInfo in der Antwort auf initialize (Framework-Feature
/// Product).</summary>
/// <remarks>
/// Framework-Feature "Product", Root: Name und Version des Servers.
/// Wird u. a. für "serverInfo" in der Antwort auf "initialize" verwendet.
/// Die Version steht nur in Atlas.Text.Product.Version.</remarks>
unit Atlas.Common.Product.Version;

interface

uses
  Atlas.Text.Product.Version;

type
  /// <summary>Name und Version von Atlas.</summary>
  TProductVersion = record
  public const
    cName = 'Atlas';
    cVersion = TAtlasVersion.cVersion;
  end;

implementation

end.
