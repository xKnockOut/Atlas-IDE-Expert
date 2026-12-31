/// <summary>Vertrag der Logik des Features Forms für das Hosting, Gruppe Tool: je Bereich die Schnittstelle.</summary>
/// <remarks>
/// Logik des Features Forms für das Hosting, Gruppe Tool (Werkzeuge der Leiste; #3093): je Bereich die Schnittstelle
/// aus dem Contract. Ein Provider füllt den Record (Atlas.IDE.Designer.Forms.Providers.ToolLogic), die Shell reicht ihn
/// beim Anmelden an TAtlasToolLogic (Atlas.IDE.Designer.Forms.Hosting.ToolLogic) und nimmt ihn beim Abmelden
/// zurück.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.ToolLogic;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.DuplicateRow,
  Atlas.IDE.Designer.Forms.Contract.IconAlpha,
  Atlas.IDE.Designer.Forms.Contract.InlineCaption,
  Atlas.IDE.Designer.Forms.Contract.LabelPairs,
  Atlas.IDE.Designer.Forms.Contract.Layers,
  Atlas.IDE.Designer.Forms.Contract.Magnifier,
  Atlas.IDE.Designer.Forms.Contract.Measure,
  Atlas.IDE.Designer.Forms.Contract.NearAlign,
  Atlas.IDE.Designer.Forms.Contract.PropertyPainter,
  Atlas.IDE.Designer.Forms.Contract.SelectionBar,
  Atlas.IDE.Designer.Forms.Contract.TabOrder,
  Atlas.IDE.Designer.Forms.Contract.Wrap;

type
  TAtlasDesignerToolLogic = record
    BarItems: IAtlasBarItems;
    SelectionBar: IAtlasSelectionBar;
    CaptionLayout: IAtlasCaptionLayout;
    InlineCaption: IAtlasInlineCaption;
    ContainerWrap: IAtlasContainerWrap;
    WrapOrder: IAtlasWrapOrder;
    DuplicateRow: IAtlasDuplicateRow;
    LabelPairs: IAtlasLabelPairs;
    NearAlign: IAtlasNearAlign;
    NearExceptionStores: IAtlasNearExceptionStores;
    Magnifier: IAtlasMagnifier;
    Measure: IAtlasMeasure;
    Layers: IAtlasLayers;
    TabMarks: IAtlasTabMarks;
    TabOrder: IAtlasTabOrder;
    TabClickStates: IAtlasTabClickStates;
    IconAlpha: IAtlasIconAlpha;
    PropertyPainter: IAtlasPropertyPainter;
    PaintMemories: IAtlasPaintMemories;
  end;

  /// <summary>Stellt die Logik der Gruppe Tool zusammen.</summary>
  IAtlasDesignerToolLogics = interface
    ['{8A41F6C3-2B7D-4E58-93AC-D60E1B95F274}']
    /// <summary>Neue Schnittstellen aller Bereiche der Gruppe.</summary>
    function New: TAtlasDesignerToolLogic;
  end;

implementation

end.
