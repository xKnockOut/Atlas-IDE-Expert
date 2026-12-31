/// <summary>Ansicht der IDE als IAtlasEditSurface (Atlas.Plugin.Editor.EditSurface) für verknüpftes Bearbeiten und
/// Mehrfachcursor. Nur im Hauptthread.</summary>
unit Atlas.ToolsApi.Editor.Surfaces;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Editor.Contract;

type
  TAtlasIdeEditSurfaces = class
  public
    /// <summary>Puffer der Ansicht AView; nil ohne Ansicht oder Puffer.</summary>
    class function Wrap(const AView: IOTAEditView): IAtlasEditSurface; static;
  end;

implementation

uses
  Atlas.ToolsApi.Editor.Internals.EditSurface;

{ TAtlasIdeEditSurfaces }

class function TAtlasIdeEditSurfaces.Wrap(const AView: IOTAEditView): IAtlasEditSurface;
begin
  Result := nil;
  if (AView <> nil) and (AView.Buffer <> nil) then
  begin
    Result := TAtlasIdeEditSurface.Create(AView);
  end;
end;

end.
