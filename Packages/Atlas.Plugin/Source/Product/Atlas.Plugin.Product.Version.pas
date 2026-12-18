/// <summary>Version des Plugins, gemeinsam mit dem Server aus Atlas.Text.Product.Version.</summary>
/// <remarks>
/// Version des Plugins (#493: steht in jeder Fehlerzeile des Protokolls). Die
/// Versionsangabe steht nur in Atlas.Text.Product.Version, gemeinsam mit dem
/// Server; Tools/Set-Version.ps1 schreibt sie dort.
/// </remarks>
unit Atlas.Plugin.Product.Version;

interface

uses
  Atlas.Text.Product.Version;

type
  TAtlasPluginVersion = class
  public const
    cVersion = TAtlasVersion.cVersion;
  end;

implementation

end.
