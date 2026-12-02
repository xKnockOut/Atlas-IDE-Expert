unit Atlas.IDE.Designer.Forms.StateLogic;

// Logik des Features Forms für das Hosting, Gruppe State (#3093): erzeugt je Bereich die Schnittstelle über die
// Root-Units. Die Shell übergibt das Ergebnis an TAtlasStateLogic.

interface

uses
  Atlas.IDE.Designer.Forms.Contract.StateLogic;

type
  TAtlasDesignerStateLogics = class
  public
    class function New: TAtlasDesignerStateLogic; static;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.DesktopSwitch,
  Atlas.IDE.Designer.Forms.Groups,
  Atlas.IDE.Designer.Forms.SelectionSets,
  Atlas.IDE.Designer.Forms.StoredButtons,
  Atlas.IDE.Designer.Forms.UndoFlow;

class function TAtlasDesignerStateLogics.New: TAtlasDesignerStateLogic;
begin
  Result := Default(TAtlasDesignerStateLogic);
  Result.StoredButtons := TAtlasIdeDesignerButtonStatesService.Create;
  Result.DesktopLayouts := TAtlasDesktopLayoutsService.Create;
  Result.DesktopSwitches := TAtlasDesktopSwitchesService.Create;
  Result.GroupRules := TAtlasGroupRulesService.Create;
  Result.GroupStores := TAtlasGroupStoresService.Create;
  Result.SetMenu := TAtlasSetMenuService.Create;
  Result.SelectionSetStores := TAtlasSelectionSetStoresService.Create;
  Result.UndoFlows := TAtlasUndoFlowsService.Create;
end;

end.
