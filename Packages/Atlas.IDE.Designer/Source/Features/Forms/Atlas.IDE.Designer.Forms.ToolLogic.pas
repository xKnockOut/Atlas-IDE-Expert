/// <summary>Logik des Features Forms für das Hosting, Gruppe Tool (#3093).</summary>
/// <remarks>
/// Erzeugt je Bereich die Schnittstelle über die Root-Units. Die Shell übergibt das Ergebnis an TAtlasToolLogic.
/// </remarks>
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
  Atlas.IDE.Designer.Forms.Internals.IconAlpha,
  Atlas.IDE.Designer.Forms.Internals.InlineCaption,
  Atlas.IDE.Designer.Forms.Internals.LabelPairs,
  Atlas.IDE.Designer.Forms.Internals.Layers,
  Atlas.IDE.Designer.Forms.Internals.Magnifier,
  Atlas.IDE.Designer.Forms.Internals.Measure,
  Atlas.IDE.Designer.Forms.Internals.NearAlign,
  Atlas.IDE.Designer.Forms.Internals.PropertyPainter,
  Atlas.IDE.Designer.Forms.Internals.SelectionBar,
  Atlas.IDE.Designer.Forms.Internals.TabOrder,
  Atlas.IDE.Designer.Forms.Internals.Wrap;

class function TAtlasDesignerToolLogics.New: TAtlasDesignerToolLogic;
begin
  Result := Default(TAtlasDesignerToolLogic);
  Result.BarItems := TAtlasBarItems.Create;
  Result.SelectionBar := TAtlasSelectionBar.Create;
  Result.CaptionLayout := TAtlasCaptionLayout.Create;
  Result.InlineCaption := TAtlasInlineCaption.Create;
  Result.ContainerWrap := TAtlasContainerWrap.Create;
  Result.WrapOrder := TAtlasWrapOrder.Create;
  Result.DuplicateRow := TAtlasDuplicateRow.Create;
  Result.LabelPairs := TAtlasLabelPairs.Create;
  Result.NearAlign := TAtlasNearAlign.Create;
  Result.NearExceptionStores := TAtlasNearExceptionStores.Create;
  Result.Magnifier := TAtlasMagnifier.Create;
  Result.Measure := TAtlasMeasure.Create;
  Result.Layers := TAtlasLayers.Create;
  Result.TabMarks := TAtlasTabMarks.Create;
  Result.TabOrder := TAtlasTabOrder.Create;
  Result.TabClickStates := TAtlasTabClickStates.Create;
  Result.IconAlpha := TAtlasIconAlpha.Create;
  Result.PropertyPainter := TAtlasPropertyPainter.Create;
  Result.PaintMemories := TAtlasPaintMemories.Create;
end;

end.
