/// <summary>Vertrag der Logik des Features Forms für das Hosting, Gruppe Layout: je Bereich die
/// Schnittstelle.</summary>
/// <remarks>
/// Logik des Features Forms für das Hosting, Gruppe Layout (Anordnung und Maße; #3093): je Bereich die Schnittstelle
/// aus dem Contract. Ein Provider füllt den Record (Atlas.IDE.Designer.Forms.Providers.LayoutLogic), die Shell reicht
/// ihn beim Anmelden an TAtlasLayoutLogic (Atlas.IDE.Designer.Forms.Hosting.LayoutLogic) und nimmt ihn beim Abmelden
/// zurück.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.LayoutLogic;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Contract.ButtonBar,
  Atlas.IDE.Designer.Forms.Contract.Components,
  Atlas.IDE.Designer.Forms.Contract.DefaultSizes,
  Atlas.IDE.Designer.Forms.Contract.FitContainer,
  Atlas.IDE.Designer.Forms.Contract.FitText,
  Atlas.IDE.Designer.Forms.Contract.FormGrid,
  Atlas.IDE.Designer.Forms.Contract.Gaps,
  Atlas.IDE.Designer.Forms.Contract.GridSnap,
  Atlas.IDE.Designer.Forms.Contract.InsertSpace,
  Atlas.IDE.Designer.Forms.Contract.Layout,
  Atlas.IDE.Designer.Forms.Contract.MultiResize,
  Atlas.IDE.Designer.Forms.Contract.Neighbours,
  Atlas.IDE.Designer.Forms.Contract.Reparent,
  Atlas.IDE.Designer.Forms.Contract.Scale;

type
  TAtlasDesignerLayoutLogic = record
    AnchorSuggest: IAtlasAnchorSuggest;
    ButtonBar: IAtlasButtonBar;
    DefaultSizes: IAtlasDefaultSizes;
    DesignerAlign: IAtlasDesignerAlign;
    DesignerRowGroups: IAtlasDesignerRowGroups;
    FitContainer: IAtlasFitContainer;
    FitText: IAtlasFitText;
    FormGrid: IAtlasFormGrid;
    FormLayout: IAtlasFormLayout;
    FormScale: IAtlasFormScale;
    Gaps: IAtlasGaps;
    GridSnap: IAtlasGridSnap;
    InsertSpace: IAtlasInsertSpace;
    MultiResize: IAtlasMultiResize;
    Neighbours: IAtlasNeighbours;
    Reparent: IAtlasReparent;
  end;

  /// <summary>Stellt die Logik der Gruppe Layout zusammen.</summary>
  IAtlasDesignerLayoutLogics = interface
    ['{5D8E2A17-6C34-4B9F-A1D0-3E7F52C8B461}']
    /// <summary>Neue Schnittstellen aller Bereiche der Gruppe.</summary>
    function New: TAtlasDesignerLayoutLogic;
  end;

implementation

end.
