/// <summary>Logik des Features Forms für das Hosting, Gruppe Layout (#3093).</summary>
/// <remarks>
/// Erzeugt je Bereich die Schnittstelle über die Root-Units. Die Shell übergibt das Ergebnis an TAtlasLayoutLogic.
/// </remarks>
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
  Atlas.IDE.Designer.Forms.Internals.Anchors,
  Atlas.IDE.Designer.Forms.Internals.ButtonBar,
  Atlas.IDE.Designer.Forms.Internals.Components,
  Atlas.IDE.Designer.Forms.Internals.DefaultSizes,
  Atlas.IDE.Designer.Forms.Internals.FitContainer,
  Atlas.IDE.Designer.Forms.Internals.FitText,
  Atlas.IDE.Designer.Forms.Internals.FormGrid,
  Atlas.IDE.Designer.Forms.Internals.Gaps,
  Atlas.IDE.Designer.Forms.Internals.GridSnap,
  Atlas.IDE.Designer.Forms.Internals.InsertSpace,
  Atlas.IDE.Designer.Forms.Internals.Layout,
  Atlas.IDE.Designer.Forms.Internals.MultiResize,
  Atlas.IDE.Designer.Forms.Internals.Neighbours,
  Atlas.IDE.Designer.Forms.Internals.Reparent,
  Atlas.IDE.Designer.Forms.Internals.Scale;

class function TAtlasDesignerLayoutLogics.New: TAtlasDesignerLayoutLogic;
begin
  Result := Default(TAtlasDesignerLayoutLogic);
  Result.AnchorSuggest := TAtlasAnchorSuggest.Create;
  Result.ButtonBar := TAtlasButtonBar.Create;
  Result.DefaultSizes := TAtlasDefaultSizes.Create;
  Result.DesignerAlign := TAtlasDesignerAlign.Create;
  Result.DesignerRowGroups := TAtlasDesignerRowGroups.Create;
  Result.FitContainer := TAtlasFitContainer.Create;
  Result.FitText := TAtlasFitText.Create;
  Result.FormGrid := TAtlasFormGrid.Create;
  Result.FormLayout := TAtlasFormLayout.Create;
  Result.FormScale := TAtlasFormScale.Create;
  Result.Gaps := TAtlasGaps.Create;
  Result.GridSnap := TAtlasGridSnap.Create;
  Result.InsertSpace := TAtlasInsertSpace.Create;
  Result.MultiResize := TAtlasMultiResize.Create;
  Result.Neighbours := TAtlasNeighbours.Create;
  Result.Reparent := TAtlasReparent.Create;
end;

end.
