unit Atlas.IDE.Designer.Forms.Hosting.StateLogic;

// Zugang des Hostings zur Logik des Features, Gruppe State (Gemerkte Zustände: Knöpfe, Desktop, Gruppen,
// Auswahlsätze, Rückgängig; #3093): Die Shell setzt sie mit Use beim Anmelden des Moduls und nimmt sie beim Abmelden
// zurück (Modulregel 3). Das Hosting ruft die Logik nur über diese Schnittstellen auf, nie die Root-Units direkt. Nur
// im Hauptthread.

interface

uses
  Atlas.IDE.Designer.Forms.Contract.DesktopSwitch,
  Atlas.IDE.Designer.Forms.Contract.Groups,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets,
  Atlas.IDE.Designer.Forms.Contract.StateLogic,
  Atlas.IDE.Designer.Forms.Contract.StoredButtons,
  Atlas.IDE.Designer.Forms.Contract.UndoFlow;

type
  TAtlasStateLogic = class
  private class var
    FStoredButtons: IAtlasIdeDesignerButtonStates;
    FDesktopLayouts: IAtlasDesktopLayouts;
    FDesktopSwitches: IAtlasDesktopSwitches;
    FGroupRules: IAtlasGroupRules;
    FGroupStores: IAtlasGroupStores;
    FSetMenu: IAtlasSetMenu;
    FSelectionSetStores: IAtlasSelectionSetStores;
    FUndoFlows: IAtlasUndoFlows;
  public
    class procedure Use(const ALogic: TAtlasDesignerStateLogic); static;
    class property StoredButtons: IAtlasIdeDesignerButtonStates read FStoredButtons;
    class property DesktopLayouts: IAtlasDesktopLayouts read FDesktopLayouts;
    class property DesktopSwitches: IAtlasDesktopSwitches read FDesktopSwitches;
    class property GroupRules: IAtlasGroupRules read FGroupRules;
    class property GroupStores: IAtlasGroupStores read FGroupStores;
    class property SetMenu: IAtlasSetMenu read FSetMenu;
    class property SelectionSetStores: IAtlasSelectionSetStores read FSelectionSetStores;
    class property UndoFlows: IAtlasUndoFlows read FUndoFlows;
  end;

implementation

{ TAtlasStateLogic }

class procedure TAtlasStateLogic.Use(const ALogic: TAtlasDesignerStateLogic);
begin
  FStoredButtons := ALogic.StoredButtons;
  FDesktopLayouts := ALogic.DesktopLayouts;
  FDesktopSwitches := ALogic.DesktopSwitches;
  FGroupRules := ALogic.GroupRules;
  FGroupStores := ALogic.GroupStores;
  FSetMenu := ALogic.SetMenu;
  FSelectionSetStores := ALogic.SelectionSetStores;
  FUndoFlows := ALogic.UndoFlows;
end;

end.
