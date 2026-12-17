/// <summary>Logik des Features Forms für das Hosting, Gruppe Model.</summary>
/// <remarks>
/// Logik des Features Forms für das Hosting, Gruppe Model (#3093): erzeugt je Bereich die Schnittstelle über die
/// Root-Units. Die Shell übergibt das Ergebnis an TAtlasModelLogic.</remarks>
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
  Atlas.IDE.Designer.Forms.CodeLink,
  Atlas.IDE.Designer.Forms.Components,
  Atlas.IDE.Designer.Forms.DataBindings,
  Atlas.IDE.Designer.Forms.EventMap,
  Atlas.IDE.Designer.Forms.ExtractFrame,
  Atlas.IDE.Designer.Forms.FontsColors,
  Atlas.IDE.Designer.Forms.FormModel,
  Atlas.IDE.Designer.Forms.FormTexts,
  Atlas.IDE.Designer.Forms.NameSuggest,
  Atlas.IDE.Designer.Forms.Names,
  Atlas.IDE.Designer.Forms.PropertySearch,
  Atlas.IDE.Designer.Forms.Similar,
  Atlas.IDE.Designer.Forms.Structure,
  Atlas.IDE.Designer.Forms.Usages;

class function TAtlasDesignerModelLogics.New: TAtlasDesignerModelLogic;
begin
  Result := Default(TAtlasDesignerModelLogic);
  Result.DataBindings := TAtlasDataBindingsService.Create;
  Result.DesignerLink := TAtlasDesignerLinkService.Create;
  Result.DesignerNames := TAtlasDesignerNamesService.Create;
  Result.NameSuggest := TAtlasNameSuggestService.Create;
  Result.DesignerSearch := TAtlasDesignerSearchService.Create;
  Result.DesignerUsages := TAtlasDesignerUsagesService.Create;
  Result.EventMap := TAtlasEventMapService.Create;
  Result.ExtractFrame := TAtlasExtractFrameService.Create;
  Result.FontsColors := TAtlasFontsColorsService.Create;
  Result.FormModel := TAtlasFormModelService.Create;
  Result.FormTexts := TAtlasFormTextsService.Create;
  Result.PropertySearch := TAtlasPropertySearchService.Create;
  Result.Similar := TAtlasSimilarService.Create;
  Result.Structure := TAtlasStructureService.Create;
  Result.StructureHide := TAtlasStructureHideService.Create;
  Result.StructureModel := TAtlasStructureModelService.Create;
end;

end.
