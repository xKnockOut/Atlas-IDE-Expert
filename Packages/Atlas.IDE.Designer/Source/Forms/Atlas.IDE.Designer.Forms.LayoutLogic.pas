/// <summary>Logik des Features Forms für das Hosting, Gruppe Layout.</summary>
/// <remarks>
/// Logik des Features Forms für das Hosting, Gruppe Layout (#3093): erzeugt je Bereich die Schnittstelle über die
/// Root-Units. Die Shell übergibt das Ergebnis an TAtlasLayoutLogic.</remarks>
unit Atlas.IDE.Designer.Forms.LayoutLogic;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.LayoutLogic;

type
  TAtlasDesignerLayoutLogics = class
  public
    /// <summary>Schnittstellen der Gruppe Layout über die Root-Units.</summary>
    class function New: TAtlasDesignerLayoutLogic; static;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Anchors,
  Atlas.IDE.Designer.Forms.ButtonBar,
  Atlas.IDE.Designer.Forms.Components,
  Atlas.IDE.Designer.Forms.DefaultSizes,
  Atlas.IDE.Designer.Forms.FitContainer,
  Atlas.IDE.Designer.Forms.FitText,
  Atlas.IDE.Designer.Forms.FormGrid,
  Atlas.IDE.Designer.Forms.Gaps,
  Atlas.IDE.Designer.Forms.GridSnap,
  Atlas.IDE.Designer.Forms.InsertSpace,
  Atlas.IDE.Designer.Forms.Layout,
  Atlas.IDE.Designer.Forms.MultiResize,
  Atlas.IDE.Designer.Forms.Neighbours,
  Atlas.IDE.Designer.Forms.Reparent,
  Atlas.IDE.Designer.Forms.Scale;

class function TAtlasDesignerLayoutLogics.New: TAtlasDesignerLayoutLogic;
begin
  Result := Default(TAtlasDesignerLayoutLogic);
  Result.AnchorSuggest := TAtlasAnchorSuggestService.Create;
  Result.ButtonBar := TAtlasButtonBarService.Create;
  Result.DefaultSizes := TAtlasDefaultSizesService.Create;
  Result.DesignerAlign := TAtlasDesignerAlignService.Create;
  Result.DesignerRowGroups := TAtlasDesignerRowGroupsService.Create;
  Result.FitContainer := TAtlasFitContainerService.Create;
  Result.FitText := TAtlasFitTextService.Create;
  Result.FormGrid := TAtlasFormGridService.Create;
  Result.FormLayout := TAtlasFormLayoutService.Create;
  Result.FormScale := TAtlasFormScaleService.Create;
  Result.Gaps := TAtlasGapsService.Create;
  Result.GridSnap := TAtlasGridSnapService.Create;
  Result.InsertSpace := TAtlasInsertSpaceService.Create;
  Result.MultiResize := TAtlasMultiResizeService.Create;
  Result.Neighbours := TAtlasNeighboursService.Create;
  Result.Reparent := TAtlasReparentService.Create;
end;

end.
