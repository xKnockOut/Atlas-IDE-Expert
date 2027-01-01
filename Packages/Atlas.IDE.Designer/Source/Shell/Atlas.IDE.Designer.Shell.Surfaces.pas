/// <summary>Modul Designer, Teil der Komposition: die Surface des Formular-Designers für die Werkzeuge.</summary>
/// <remarks>
/// Hier läuft zusammen, was die Adapter nicht voneinander wissen dürfen: der Adapter zur IDE (TAtlasIdeDesignSurface)
/// und das Platzieren neuer Komponenten aus dem Feature (IAtlasDuplicateRow.PlaceIn).
/// Atlas.IDE.Designer.Shell.Services gibt die Fabrik an TAtlasDesignerContext.</remarks>
unit Atlas.IDE.Designer.Shell.Surfaces;

interface

uses
  Atlas.IDE.Designer.Forms.Hosting.Surface;

type
  /// <summary>Fabrik für die Surface des Formular-Designers.</summary>
  TAtlasDesignerShellSurfaces = class
  public
    /// <summary>Fabrik der Surface für die Werkzeuge.</summary>
    class function Factory: TAtlasIdeDesignSurfaceFactory; static;
  end;

implementation

uses
  ToolsAPI,
  DesignIntf,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Contract.ToolLogic,
  Atlas.IDE.Designer.Forms.Providers.ToolLogic,
  Atlas.IDE.Designer.Adapters.Surface;

/// <summary>Surface des Formular-Designers für die Werkzeuge (TAtlasIdeDesignSurfaces).</summary>
function NewSurface(const ADesigner: IDesigner; const AEditor: IOTAFormEditor): IAtlasDesignSurface;
begin
  Result := TAtlasIdeDesignSurface.Create(ADesigner, AEditor,
    (TAtlasDesignerToolLogics.Create as IAtlasDesignerToolLogics).New.DuplicateRow);
end;

class function TAtlasDesignerShellSurfaces.Factory: TAtlasIdeDesignSurfaceFactory;
begin
  Result := NewSurface;
end;

end.
