/// <summary>Logik des Features Forms für das Hosting, Gruppe Model (#3093).</summary>
/// <remarks>
/// Erzeugt je Bereich die Schnittstelle über die Root-Units. Die Shell übergibt das Ergebnis an TAtlasModelLogic.
/// </remarks>
unit Atlas.IDE.Designer.Forms.ModelLogic;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.ModelLogic;

type
  TAtlasDesignerModelLogics = class
  public
    /// <summary>Schnittstellen der Gruppe Model über die Root-Units.</summary>
    class function New: TAtlasDesignerModelLogic; static;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Internals.CodeLink,
  Atlas.IDE.Designer.Forms.Internals.Components,
  Atlas.IDE.Designer.Forms.Internals.DataBindings,
  Atlas.IDE.Designer.Forms.Internals.EventMap,
  Atlas.IDE.Designer.Forms.Internals.ExtractFrame,
  Atlas.IDE.Designer.Forms.Internals.FontsColors,
  Atlas.IDE.Designer.Forms.Internals.FormModel,
  Atlas.IDE.Designer.Forms.Internals.FormTexts,
  Atlas.IDE.Designer.Forms.Internals.NameSuggest,
  Atlas.IDE.Designer.Forms.Internals.Names,
  Atlas.IDE.Designer.Forms.Internals.PropertySearch,
  Atlas.IDE.Designer.Forms.Internals.Similar,
  Atlas.IDE.Designer.Forms.Internals.Structure,
  Atlas.IDE.Designer.Forms.Internals.Usages;

class function TAtlasDesignerModelLogics.New: TAtlasDesignerModelLogic;
begin
  Result := Default(TAtlasDesignerModelLogic);
  Result.DataBindings := TAtlasDataBindings.Create;
  Result.DesignerLink := TAtlasDesignerLink.Create;
  Result.DesignerNames := TAtlasDesignerNames.Create;
  Result.NameSuggest := TAtlasNameSuggest.Create;
  Result.DesignerSearch := TAtlasDesignerSearch.Create;
  Result.DesignerUsages := TAtlasDesignerUsages.Create;
  Result.EventMap := TAtlasEventMap.Create;
  Result.ExtractFrame := TAtlasExtractFrame.Create;
  Result.FontsColors := TAtlasFontsColors.Create;
  Result.FormModel := TAtlasFormModel.Create;
  Result.FormTexts := TAtlasFormTexts.Create;
  Result.PropertySearch := TAtlasPropertySearch.Create;
  Result.Similar := TAtlasSimilar.Create;
  Result.Structure := TAtlasStructure.Create;
  Result.StructureHide := TAtlasStructureHide.Create;
  Result.StructureModel := TAtlasStructureModel.Create;
end;

end.
