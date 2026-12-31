/// <summary>Vertrag der Logik des Features Forms für das Hosting, Gruppe Model: je Bereich die Schnittstelle.</summary>
/// <remarks>
/// Logik des Features Forms für das Hosting, Gruppe Model (Formularmodell, Namen, Code und Suche; #3093): je Bereich
/// die Schnittstelle aus dem Contract. Ein Provider füllt den Record (Atlas.IDE.Designer.Forms.Providers.ModelLogic),
/// die Shell reicht ihn beim Anmelden an TAtlasModelLogic (Atlas.IDE.Designer.Forms.Hosting.ModelLogic) und nimmt ihn
/// beim Abmelden zurück.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.ModelLogic;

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
  Atlas.IDE.Designer.Forms.Contract.NameSuggest,
  Atlas.IDE.Designer.Forms.Contract.Names,
  Atlas.IDE.Designer.Forms.Contract.PropertySearch,
  Atlas.IDE.Designer.Forms.Contract.Similar,
  Atlas.IDE.Designer.Forms.Contract.Structure,
  Atlas.IDE.Designer.Forms.Contract.Usages;

type
  TAtlasDesignerModelLogic = record
    DataBindings: IAtlasDataBindings;
    DesignerLink: IAtlasDesignerLink;
    DesignerNames: IAtlasDesignerNames;
    NameSuggest: IAtlasNameSuggest;
    DesignerSearch: IAtlasDesignerSearch;
    DesignerUsages: IAtlasDesignerUsages;
    EventMap: IAtlasEventMap;
    ExtractFrame: IAtlasExtractFrame;
    FontsColors: IAtlasFontsColors;
    FormModel: IAtlasFormModel;
    FormTexts: IAtlasFormTexts;
    PropertySearch: IAtlasPropertySearch;
    Similar: IAtlasSimilar;
    Structure: IAtlasStructure;
    StructureHide: IAtlasStructureHide;
    StructureModel: IAtlasStructureModel;
  end;

  /// <summary>Stellt die Logik der Gruppe Model zusammen.</summary>
  IAtlasDesignerModelLogics = interface
    ['{E36B905D-71FA-4C82-8D4E-29A7C5F01B38}']
    /// <summary>Neue Schnittstellen aller Bereiche der Gruppe.</summary>
    function New: TAtlasDesignerModelLogic;
  end;

implementation

end.
