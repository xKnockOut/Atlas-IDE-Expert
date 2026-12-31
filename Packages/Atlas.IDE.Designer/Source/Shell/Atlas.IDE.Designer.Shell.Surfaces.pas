/// <summary>Modul Designer, Teil der Komposition: die Surface des Formular-Designers für die Werkzeuge.</summary>
/// <remarks>
/// Hier läuft zusammen, was die Adapter nicht voneinander wissen dürfen: der Adapter zur IDE (TAtlasIdeDesignSurface)
/// und das Platzieren neuer Komponenten aus dem Feature (IAtlasDuplicateRow.PlaceIn).
/// Atlas.IDE.Designer.Shell.Composition ruft nur Provide und beim Abmelden Revoke auf.</remarks>
unit Atlas.IDE.Designer.Shell.Surfaces;

interface

type
  /// <summary>Reicht dem Hosting die Fabrik für die Surface des Formular-Designers.</summary>
  TAtlasDesignerShellSurfaces = class
  public
    /// <summary>Stellt TAtlasIdeDesignSurfaces die Fabrik der Surface zur Verfügung.</summary>
    class procedure Provide; static;
    /// <summary>Nimmt die Fabrik beim Abmelden zurück (Regel 3: danach erreicht nichts mehr das Modul).</summary>
    class procedure Revoke; static;
  end;

implementation

uses
  ToolsAPI,
  DesignIntf,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Contract.ToolLogic,
  Atlas.IDE.Designer.Forms.Providers.ToolLogic,
  Atlas.IDE.Designer.Forms.Hosting.Surface,
  Atlas.IDE.Designer.Adapters.Surface;

/// <summary>Surface des Formular-Designers für die Werkzeuge (TAtlasIdeDesignSurfaces).</summary>
function NewSurface(const ADesigner: IDesigner; const AEditor: IOTAFormEditor): IAtlasDesignSurface;
begin
  Result := TAtlasIdeDesignSurface.Create(ADesigner, AEditor,
    (TAtlasDesignerToolLogics.Create as IAtlasDesignerToolLogics).New.DuplicateRow);
end;

class procedure TAtlasDesignerShellSurfaces.Provide;
begin
  TAtlasIdeDesignSurfaces.Use(NewSurface);
end;

class procedure TAtlasDesignerShellSurfaces.Revoke;
begin
  TAtlasIdeDesignSurfaces.Use(nil);
end;

end.
