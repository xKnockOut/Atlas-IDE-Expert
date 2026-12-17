/// <summary>Zugang des Hostings zur Logik des Features, Gruppe State.</summary>
/// <remarks>
/// Zugang des Hostings zur Logik des Features, Gruppe State (Gemerkte Zustände: Knöpfe, Desktop, Gruppen,
/// Auswahlsätze, Rückgängig; #3093): Die Shell setzt sie mit Use beim Anmelden des Moduls und nimmt sie beim Abmelden
/// zurück (Modulregel 3). Das Hosting ruft die Logik nur über diese Schnittstellen auf, nie die Root-Units direkt. Nur
/// im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.StateLogic;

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
    /// <summary>Übernimmt die Logik ALogic.</summary>
    class procedure Use(const ALogic: TAtlasDesignerStateLogic); static;
    /// <summary>Logik StoredButtons (IAtlasIdeDesignerButtonStates); gesetzt mit Use.</summary>
    class property StoredButtons: IAtlasIdeDesignerButtonStates read FStoredButtons;
    /// <summary>Logik DesktopLayouts (IAtlasDesktopLayouts); gesetzt mit Use.</summary>
    class property DesktopLayouts: IAtlasDesktopLayouts read FDesktopLayouts;
    /// <summary>Logik DesktopSwitches (IAtlasDesktopSwitches); gesetzt mit Use.</summary>
    class property DesktopSwitches: IAtlasDesktopSwitches read FDesktopSwitches;
    /// <summary>Logik GroupRules (IAtlasGroupRules); gesetzt mit Use.</summary>
    class property GroupRules: IAtlasGroupRules read FGroupRules;
    /// <summary>Logik GroupStores (IAtlasGroupStores); gesetzt mit Use.</summary>
    class property GroupStores: IAtlasGroupStores read FGroupStores;
    /// <summary>Logik SetMenu (IAtlasSetMenu); gesetzt mit Use.</summary>
    class property SetMenu: IAtlasSetMenu read FSetMenu;
    /// <summary>Logik SelectionSetStores (IAtlasSelectionSetStores); gesetzt mit Use.</summary>
    class property SelectionSetStores: IAtlasSelectionSetStores read FSelectionSetStores;
    /// <summary>Logik UndoFlows (IAtlasUndoFlows); gesetzt mit Use.</summary>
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
