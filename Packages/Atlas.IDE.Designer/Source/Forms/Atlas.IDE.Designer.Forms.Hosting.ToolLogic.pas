unit Atlas.IDE.Designer.Forms.Hosting.ToolLogic;

// Zugang des Hostings zur Logik des Features, Gruppe Tool (Werkzeuge der Leiste; #3093): Die Shell setzt sie mit Use
// beim Anmelden des Moduls und nimmt sie beim Abmelden zurück (Modulregel 3). Das Hosting ruft die Logik nur über
// diese Schnittstellen auf, nie die Root-Units direkt. Nur im Hauptthread.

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
    class procedure Use(const ALogic: TAtlasDesignerToolLogic); static;
    class property BarItems: IAtlasBarItems read FBarItems;
    class property SelectionBar: IAtlasSelectionBar read FSelectionBar;
    class property CaptionLayout: IAtlasCaptionLayout read FCaptionLayout;
    class property InlineCaption: IAtlasInlineCaption read FInlineCaption;
    class property ContainerWrap: IAtlasContainerWrap read FContainerWrap;
    class property WrapOrder: IAtlasWrapOrder read FWrapOrder;
    class property DuplicateRow: IAtlasDuplicateRow read FDuplicateRow;
    class property LabelPairs: IAtlasLabelPairs read FLabelPairs;
    class property NearAlign: IAtlasNearAlign read FNearAlign;
    class property NearExceptionStores: IAtlasNearExceptionStores read FNearExceptionStores;
    class property Magnifier: IAtlasMagnifier read FMagnifier;
    class property Measure: IAtlasMeasure read FMeasure;
    class property Layers: IAtlasLayers read FLayers;
    class property TabMarks: IAtlasTabMarks read FTabMarks;
    class property TabOrder: IAtlasTabOrder read FTabOrder;
    class property TabClickStates: IAtlasTabClickStates read FTabClickStates;
    class property IconAlpha: IAtlasIconAlpha read FIconAlpha;
    class property PropertyPainter: IAtlasPropertyPainter read FPropertyPainter;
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
