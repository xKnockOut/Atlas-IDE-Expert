/// <summary>Surface des Formular-Designers für die Werkzeuge des Moduls.</summary>
/// <remarks>
/// Zu einem IDesigner aus einer Benachrichtigung (Wrap), zum Designer des aktiven Editorfensters (Active) oder zu
/// Designer und Formular-Editor (Make). Die Surface selbst (Atlas.IDE.Designer.Adapters.Surface) erzeugt die Fabrik
/// aus dem Konstruktor; ohne Fabrik gibt es keine Surface (nil), wie ohne Designer. Werkzeuge bekommen das Objekt über
/// TAtlasDesignerContext. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Surface;

interface

uses
  ToolsAPI,
  DesignIntf,
  Atlas.IDE.Designer.Forms.Contract;

type
  /// <summary>Surface zu ADesigner; AEditor darf nil sein (dann sucht das Löschen den Editor im aktiven Fenster).
  /// </summary>
  TAtlasIdeDesignSurfaceFactory = reference to function(const ADesigner: IDesigner;
    const AEditor: IOTAFormEditor): IAtlasDesignSurface;

  /// <summary>Surfaces für die Werkzeuge des Moduls.</summary>
  TAtlasIdeDesignSurfaces = class
  private
    FFactory: TAtlasIdeDesignSurfaceFactory;
  public
    /// <summary>AFactory legt die Surface an (darf nil sein).</summary>
    constructor Create(const AFactory: TAtlasIdeDesignSurfaceFactory);
    /// <summary>Surface zu ADesigner und AEditor (AEditor darf nil sein); nil ohne Designer oder Fabrik.</summary>
    function Make(const ADesigner: IDesigner; const AEditor: IOTAFormEditor): IAtlasDesignSurface;
    /// <summary>Surface zu ADesigner aus einer Benachrichtigung; nil ohne Designer.</summary>
    function Wrap(const ADesigner: IDesigner): IAtlasDesignSurface;
    /// <summary>Designer des aktiven Editorfensters; nil ohne Formular.</summary>
    function Active: IAtlasDesignSurface;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Designer.Forms.Hosting.Access;

{ TAtlasIdeDesignSurfaces }

constructor TAtlasIdeDesignSurfaces.Create(const AFactory: TAtlasIdeDesignSurfaceFactory);
begin
  inherited Create;
  FFactory := AFactory;
end;

function TAtlasIdeDesignSurfaces.Make(const ADesigner: IDesigner;
  const AEditor: IOTAFormEditor): IAtlasDesignSurface;
begin
  Result := nil;
  if (ADesigner <> nil) and Assigned(FFactory) then
  begin
    Result := FFactory(ADesigner, AEditor);
  end;
end;

function TAtlasIdeDesignSurfaces.Wrap(const ADesigner: IDesigner): IAtlasDesignSurface;
begin
  Result := Make(ADesigner, nil);
end;

function TAtlasIdeDesignSurfaces.Active: IAtlasDesignSurface;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  Result := nil;
  if TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Result := Make(TAtlasDesignerAccess.DesignerOf(mEditor), mEditor);
  end;
end;

end.
