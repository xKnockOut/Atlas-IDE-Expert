/// <summary>Zugang des Hostings zur Logik des Features, Gruppe Model.</summary>
/// <remarks>
/// Zugang des Hostings zur Logik des Features, Gruppe Model (Formularmodell, Namen, Code und Suche; #3093): Die Shell
/// setzt sie mit Use beim Anmelden des Moduls und nimmt sie beim Abmelden zurück (Modulregel 3). Das Hosting ruft die
/// Logik nur über diese Schnittstellen auf, nie die Root-Units direkt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.ModelLogic;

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
    /// <summary>Übernimmt die Logik ALogic.</summary>
    class procedure Use(const ALogic: TAtlasDesignerModelLogic); static;
    /// <summary>Logik DataBindings (IAtlasDataBindings); gesetzt mit Use.</summary>
    class property DataBindings: IAtlasDataBindings read FDataBindings;
    /// <summary>Logik DesignerLink (IAtlasDesignerLink); gesetzt mit Use.</summary>
    class property DesignerLink: IAtlasDesignerLink read FDesignerLink;
    /// <summary>Logik DesignerNames (IAtlasDesignerNames); gesetzt mit Use.</summary>
    class property DesignerNames: IAtlasDesignerNames read FDesignerNames;
    /// <summary>Logik NameSuggest (IAtlasNameSuggest); gesetzt mit Use.</summary>
    class property NameSuggest: IAtlasNameSuggest read FNameSuggest;
    /// <summary>Logik DesignerSearch (IAtlasDesignerSearch); gesetzt mit Use.</summary>
    class property DesignerSearch: IAtlasDesignerSearch read FDesignerSearch;
    /// <summary>Logik DesignerUsages (IAtlasDesignerUsages); gesetzt mit Use.</summary>
    class property DesignerUsages: IAtlasDesignerUsages read FDesignerUsages;
    /// <summary>Logik EventMap (IAtlasEventMap); gesetzt mit Use.</summary>
    class property EventMap: IAtlasEventMap read FEventMap;
    /// <summary>Logik ExtractFrame (IAtlasExtractFrame); gesetzt mit Use.</summary>
    class property ExtractFrame: IAtlasExtractFrame read FExtractFrame;
    /// <summary>Logik FontsColors (IAtlasFontsColors); gesetzt mit Use.</summary>
    class property FontsColors: IAtlasFontsColors read FFontsColors;
    /// <summary>Logik FormModel (IAtlasFormModel); gesetzt mit Use.</summary>
    class property FormModel: IAtlasFormModel read FFormModel;
    /// <summary>Logik FormTexts (IAtlasFormTexts); gesetzt mit Use.</summary>
    class property FormTexts: IAtlasFormTexts read FFormTexts;
    /// <summary>Logik PropertySearch (IAtlasPropertySearch); gesetzt mit Use.</summary>
    class property PropertySearch: IAtlasPropertySearch read FPropertySearch;
    /// <summary>Logik Similar (IAtlasSimilar); gesetzt mit Use.</summary>
    class property Similar: IAtlasSimilar read FSimilar;
    /// <summary>Logik Structure (IAtlasStructure); gesetzt mit Use.</summary>
    class property Structure: IAtlasStructure read FStructure;
    /// <summary>Logik StructureHide (IAtlasStructureHide); gesetzt mit Use.</summary>
    class property StructureHide: IAtlasStructureHide read FStructureHide;
    /// <summary>Logik StructureModel (IAtlasStructureModel); gesetzt mit Use.</summary>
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
