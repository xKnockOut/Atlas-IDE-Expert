/// <summary>Ansicht der IDE als IAtlasEditSurface für verknüpftes Bearbeiten und Mehrfachcursor.</summary>
unit Atlas.ToolsApi.Editor.Surfaces;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Puffer der Ansicht AView; nil ohne Ansicht oder Puffer. Nur im Hauptthread.</summary>
  TAtlasEditSurfaceFactory = reference to function(const AView: IOTAEditView): IAtlasEditSurface;

implementation

end.
