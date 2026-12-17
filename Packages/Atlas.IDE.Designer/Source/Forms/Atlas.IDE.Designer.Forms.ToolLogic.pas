/// <summary>Logik des Features Forms für das Hosting, Gruppe Tool.</summary>
/// <remarks>
/// Logik des Features Forms für das Hosting, Gruppe Tool (#3093): erzeugt je Bereich die Schnittstelle über die
/// Root-Units. Die Shell übergibt das Ergebnis an TAtlasToolLogic.</remarks>
unit Atlas.IDE.Designer.Forms.ToolLogic;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.ToolLogic;

type
  TAtlasDesignerToolLogics = class
  public
    /// <summary>Schnittstellen der Gruppe Tool über die Root-Units.</summary>
    class function New: TAtlasDesignerToolLogic; static;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.DuplicateRow,
  Atlas.IDE.Designer.Forms.IconAlpha,
  Atlas.IDE.Designer.Forms.InlineCaption,
  Atlas.IDE.Designer.Forms.LabelPairs,
  Atlas.IDE.Designer.Forms.Layers,
  Atlas.IDE.Designer.Forms.Magnifier,
  Atlas.IDE.Designer.Forms.Measure,
  Atlas.IDE.Designer.Forms.NearAlign,
  Atlas.IDE.Designer.Forms.PropertyPainter,
  Atlas.IDE.Designer.Forms.SelectionBar,
  Atlas.IDE.Designer.Forms.TabOrder,
  Atlas.IDE.Designer.Forms.Wrap;

class function TAtlasDesignerToolLogics.New: TAtlasDesignerToolLogic;
begin
  Result := Default(TAtlasDesignerToolLogic);
  Result.BarItems := TAtlasBarItemsService.Create;
  Result.SelectionBar := TAtlasSelectionBarService.Create;
  Result.CaptionLayout := TAtlasCaptionLayoutService.Create;
  Result.InlineCaption := TAtlasInlineCaptionService.Create;
  Result.ContainerWrap := TAtlasContainerWrapService.Create;
  Result.WrapOrder := TAtlasWrapOrderService.Create;
  Result.DuplicateRow := TAtlasDuplicateRowService.Create;
  Result.LabelPairs := TAtlasLabelPairsService.Create;
  Result.NearAlign := TAtlasNearAlignService.Create;
  Result.NearExceptionStores := TAtlasNearExceptionStoresService.Create;
  Result.Magnifier := TAtlasMagnifierService.Create;
  Result.Measure := TAtlasMeasureService.Create;
  Result.Layers := TAtlasLayersService.Create;
  Result.TabMarks := TAtlasTabMarksService.Create;
  Result.TabOrder := TAtlasTabOrderService.Create;
  Result.TabClickStates := TAtlasTabClickStatesService.Create;
  Result.IconAlpha := TAtlasIconAlphaService.Create;
  Result.PropertyPainter := TAtlasPropertyPainterService.Create;
  Result.PaintMemories := TAtlasPaintMemoriesService.Create;
end;

end.
