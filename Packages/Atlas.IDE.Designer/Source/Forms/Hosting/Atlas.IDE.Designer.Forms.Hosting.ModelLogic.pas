unit Atlas.IDE.Designer.Forms.Hosting.ModelLogic;

// Zugang des Hostings zur Logik des Features, Gruppe Model (Formularmodell, Namen, Code und Suche; #3093): Die Shell
// setzt sie mit Use beim Anmelden des Moduls und nimmt sie beim Abmelden zurück (Modulregel 3). Das Hosting ruft die
// Logik nur über diese Schnittstellen auf, nie die Root-Units direkt. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Designer.Forms.Contract.CodeLink,
  Atlas.IDE.Designer.Forms.Contract.Components,
  Atlas.IDE.Designer.Forms.Contract.DataBindings,
  Atlas.IDE.Designer.Forms.Contract.EventMap,
  Atlas.IDE.Designer.Forms.Contract.ExtractFrame,
  Atlas.IDE.Designer.Forms.Contract.FontsColors,
  Atlas.IDE.Designer.Forms.Contract.FormModel,
  Atlas.IDE.Designer.Forms.Contract.FormTexts,
  Atlas.IDE.Designer.Forms.Contract.ModelLogic,
  Atlas.IDE.Designer.Forms.Contract.NameSuggest,
  Atlas.IDE.Designer.Forms.Contract.Names,
  Atlas.IDE.Designer.Forms.Contract.PropertySearch,
  Atlas.IDE.Designer.Forms.Contract.Similar,
  Atlas.IDE.Designer.Forms.Contract.Structure,
  Atlas.IDE.Designer.Forms.Contract.Usages;

type
  TAtlasModelLogic = class
  private class var
    FDataBindings: IAtlasDataBindings;
    FDesignerLink: IAtlasDesignerLink;
    FDesignerNames: IAtlasDesignerNames;
    FNameSuggest: IAtlasNameSuggest;
    FDesignerSearch: IAtlasDesignerSearch;
    FDesignerUsages: IAtlasDesignerUsages;
    FEventMap: IAtlasEventMap;
    FExtractFrame: IAtlasExtractFrame;
    FFontsColors: IAtlasFontsColors;
    FFormModel: IAtlasFormModel;
    FFormTexts: IAtlasFormTexts;
    FPropertySearch: IAtlasPropertySearch;
    FSimilar: IAtlasSimilar;
    FStructure: IAtlasStructure;
    FStructureHide: IAtlasStructureHide;
    FStructureModel: IAtlasStructureModel;
  public
    class procedure Use(const ALogic: TAtlasDesignerModelLogic); static;
    class property DataBindings: IAtlasDataBindings read FDataBindings;
    class property DesignerLink: IAtlasDesignerLink read FDesignerLink;
    class property DesignerNames: IAtlasDesignerNames read FDesignerNames;
    class property NameSuggest: IAtlasNameSuggest read FNameSuggest;
    class property DesignerSearch: IAtlasDesignerSearch read FDesignerSearch;
    class property DesignerUsages: IAtlasDesignerUsages read FDesignerUsages;
    class property EventMap: IAtlasEventMap read FEventMap;
    class property ExtractFrame: IAtlasExtractFrame read FExtractFrame;
    class property FontsColors: IAtlasFontsColors read FFontsColors;
    class property FormModel: IAtlasFormModel read FFormModel;
    class property FormTexts: IAtlasFormTexts read FFormTexts;
    class property PropertySearch: IAtlasPropertySearch read FPropertySearch;
    class property Similar: IAtlasSimilar read FSimilar;
    class property Structure: IAtlasStructure read FStructure;
    class property StructureHide: IAtlasStructureHide read FStructureHide;
    class property StructureModel: IAtlasStructureModel read FStructureModel;
  end;

implementation

{ TAtlasModelLogic }

class procedure TAtlasModelLogic.Use(const ALogic: TAtlasDesignerModelLogic);
begin
  FDataBindings := ALogic.DataBindings;
  FDesignerLink := ALogic.DesignerLink;
  FDesignerNames := ALogic.DesignerNames;
  FNameSuggest := ALogic.NameSuggest;
  FDesignerSearch := ALogic.DesignerSearch;
  FDesignerUsages := ALogic.DesignerUsages;
  FEventMap := ALogic.EventMap;
  FExtractFrame := ALogic.ExtractFrame;
  FFontsColors := ALogic.FontsColors;
  FFormModel := ALogic.FormModel;
  FFormTexts := ALogic.FormTexts;
  FPropertySearch := ALogic.PropertySearch;
  FSimilar := ALogic.Similar;
  FStructure := ALogic.Structure;
  FStructureHide := ALogic.StructureHide;
  FStructureModel := ALogic.StructureModel;
end;

end.
