/// <summary>Vertrag der Logik des Features Forms für das Hosting, Gruppe State: je Bereich die Schnittstelle.</summary>
/// <remarks>
/// Logik des Features Forms für das Hosting, Gruppe State (Gemerkte Zustände: Knöpfe, Desktop, Gruppen, Auswahlsätze,
/// Rückgängig; #3093): je Bereich die Schnittstelle aus dem Contract. Root füllt den Record
/// (Atlas.IDE.Designer.Forms.StateLogic), die Shell reicht ihn beim Anmelden an TAtlasStateLogic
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

implementation

end.
