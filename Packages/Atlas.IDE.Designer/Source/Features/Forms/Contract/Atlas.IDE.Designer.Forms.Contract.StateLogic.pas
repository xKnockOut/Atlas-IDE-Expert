/// <summary>Vertrag der Logik des Features Forms für das Hosting, Gruppe State: je Bereich die Schnittstelle.</summary>
/// <remarks>
/// Logik des Features Forms für das Hosting, Gruppe State (Gemerkte Zustände: Knöpfe, Desktop, Gruppen, Auswahlsätze,
/// Rückgängig; #3093): je Bereich die Schnittstelle aus dem Contract. Ein Provider füllt den Record
/// (Atlas.IDE.Designer.Forms.Providers.StateLogic), die Shell reicht ihn beim Anmelden an TAtlasStateLogic
/// (Atlas.IDE.Designer.Forms.Hosting.StateLogic) und nimmt ihn beim Abmelden zurück.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.StateLogic;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.DesktopSwitch,
  Atlas.IDE.Designer.Forms.Contract.Groups,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets,
  Atlas.IDE.Designer.Forms.Contract.StoredButtons,
  Atlas.IDE.Designer.Forms.Contract.UndoFlow;

type
  TAtlasDesignerStateLogic = record
    StoredButtons: IAtlasIdeDesignerButtonStates;
    DesktopLayouts: IAtlasDesktopLayouts;
    DesktopSwitches: IAtlasDesktopSwitches;
    GroupRules: IAtlasGroupRules;
    GroupStores: IAtlasGroupStores;
    SetMenu: IAtlasSetMenu;
    SelectionSetStores: IAtlasSelectionSetStores;
    UndoFlows: IAtlasUndoFlows;
  end;

  /// <summary>Stellt die Logik der Gruppe State zusammen.</summary>
  IAtlasDesignerStateLogics = interface
    ['{17C9D4B8-E05A-4F63-B27C-8F1A6E3D5092}']
    /// <summary>Neue Schnittstellen aller Bereiche der Gruppe.</summary>
    function New: TAtlasDesignerStateLogic;
  end;

implementation

end.
