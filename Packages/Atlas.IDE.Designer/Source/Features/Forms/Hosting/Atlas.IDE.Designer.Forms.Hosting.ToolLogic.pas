/// <summary>Zugang des Hostings zur Logik des Features, Gruppe Tool.</summary>
/// <remarks>
/// Zugang des Hostings zur Logik des Features, Gruppe Tool (Werkzeuge der Leiste; #3093): Die Shell setzt sie mit Use
/// beim Anmelden des Moduls und nimmt sie beim Abmelden zurück (Modulregel 3). Das Hosting ruft die Logik nur über
/// diese Schnittstellen auf, nie die Root-Units direkt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.ToolLogic;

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
  Atlas.IDE.Designer.Forms.Contract.ToolLogic,
  Atlas.IDE.Designer.Forms.Contract.Wrap;

type
  TAtlasToolLogic = class
  private class var
    FBarItems: IAtlasBarItems;
    FSelectionBar: IAtlasSelectionBar;
    FCaptionLayout: IAtlasCaptionLayout;
    FInlineCaption: IAtlasInlineCaption;
    FContainerWrap: IAtlasContainerWrap;
    FWrapOrder: IAtlasWrapOrder;
    FDuplicateRow: IAtlasDuplicateRow;
    FLabelPairs: IAtlasLabelPairs;
    FNearAlign: IAtlasNearAlign;
    FNearExceptionStores: IAtlasNearExceptionStores;
    FMagnifier: IAtlasMagnifier;
    FMeasure: IAtlasMeasure;
    FLayers: IAtlasLayers;
    FTabMarks: IAtlasTabMarks;
    FTabOrder: IAtlasTabOrder;
    FTabClickStates: IAtlasTabClickStates;
    FIconAlpha: IAtlasIconAlpha;
    FPropertyPainter: IAtlasPropertyPainter;
    FPaintMemories: IAtlasPaintMemories;
  public
    /// <summary>Übernimmt die Logik ALogic.</summary>
    class procedure Use(const ALogic: TAtlasDesignerToolLogic); static;
    /// <summary>Logik BarItems (IAtlasBarItems); gesetzt mit Use.</summary>
    class property BarItems: IAtlasBarItems read FBarItems;
    /// <summary>Logik SelectionBar (IAtlasSelectionBar); gesetzt mit Use.</summary>
    class property SelectionBar: IAtlasSelectionBar read FSelectionBar;
    /// <summary>Logik CaptionLayout (IAtlasCaptionLayout); gesetzt mit Use.</summary>
    class property CaptionLayout: IAtlasCaptionLayout read FCaptionLayout;
    /// <summary>Logik InlineCaption (IAtlasInlineCaption); gesetzt mit Use.</summary>
    class property InlineCaption: IAtlasInlineCaption read FInlineCaption;
    /// <summary>Logik ContainerWrap (IAtlasContainerWrap); gesetzt mit Use.</summary>
    class property ContainerWrap: IAtlasContainerWrap read FContainerWrap;
    /// <summary>Logik WrapOrder (IAtlasWrapOrder); gesetzt mit Use.</summary>
    class property WrapOrder: IAtlasWrapOrder read FWrapOrder;
    /// <summary>Logik DuplicateRow (IAtlasDuplicateRow); gesetzt mit Use.</summary>
    class property DuplicateRow: IAtlasDuplicateRow read FDuplicateRow;
    /// <summary>Logik LabelPairs (IAtlasLabelPairs); gesetzt mit Use.</summary>
    class property LabelPairs: IAtlasLabelPairs read FLabelPairs;
    /// <summary>Logik NearAlign (IAtlasNearAlign); gesetzt mit Use.</summary>
    class property NearAlign: IAtlasNearAlign read FNearAlign;
    /// <summary>Logik NearExceptionStores (IAtlasNearExceptionStores); gesetzt mit Use.</summary>
    class property NearExceptionStores: IAtlasNearExceptionStores read FNearExceptionStores;
    /// <summary>Logik Magnifier (IAtlasMagnifier); gesetzt mit Use.</summary>
    class property Magnifier: IAtlasMagnifier read FMagnifier;
    /// <summary>Logik Measure (IAtlasMeasure); gesetzt mit Use.</summary>
    class property Measure: IAtlasMeasure read FMeasure;
    /// <summary>Logik Layers (IAtlasLayers); gesetzt mit Use.</summary>
    class property Layers: IAtlasLayers read FLayers;
    /// <summary>Logik TabMarks (IAtlasTabMarks); gesetzt mit Use.</summary>
    class property TabMarks: IAtlasTabMarks read FTabMarks;
    /// <summary>Logik TabOrder (IAtlasTabOrder); gesetzt mit Use.</summary>
    class property TabOrder: IAtlasTabOrder read FTabOrder;
    /// <summary>Logik TabClickStates (IAtlasTabClickStates); gesetzt mit Use.</summary>
    class property TabClickStates: IAtlasTabClickStates read FTabClickStates;
    /// <summary>Logik IconAlpha (IAtlasIconAlpha); gesetzt mit Use.</summary>
    class property IconAlpha: IAtlasIconAlpha read FIconAlpha;
    /// <summary>Logik PropertyPainter (IAtlasPropertyPainter); gesetzt mit Use.</summary>
    class property PropertyPainter: IAtlasPropertyPainter read FPropertyPainter;
    /// <summary>Logik PaintMemories (IAtlasPaintMemories); gesetzt mit Use.</summary>
    class property PaintMemories: IAtlasPaintMemories read FPaintMemories;
  end;

implementation

{ TAtlasToolLogic }

class procedure TAtlasToolLogic.Use(const ALogic: TAtlasDesignerToolLogic);
begin
  FBarItems := ALogic.BarItems;
  FSelectionBar := ALogic.SelectionBar;
  FCaptionLayout := ALogic.CaptionLayout;
  FInlineCaption := ALogic.InlineCaption;
  FContainerWrap := ALogic.ContainerWrap;
  FWrapOrder := ALogic.WrapOrder;
  FDuplicateRow := ALogic.DuplicateRow;
  FLabelPairs := ALogic.LabelPairs;
  FNearAlign := ALogic.NearAlign;
  FNearExceptionStores := ALogic.NearExceptionStores;
  FMagnifier := ALogic.Magnifier;
  FMeasure := ALogic.Measure;
  FLayers := ALogic.Layers;
  FTabMarks := ALogic.TabMarks;
  FTabOrder := ALogic.TabOrder;
  FTabClickStates := ALogic.TabClickStates;
  FIconAlpha := ALogic.IconAlpha;
  FPropertyPainter := ALogic.PropertyPainter;
  FPaintMemories := ALogic.PaintMemories;
end;

end.
