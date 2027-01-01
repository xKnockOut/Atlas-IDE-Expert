/// <summary>Logik des Features Forms für das Hosting, Gruppe State (#3093).</summary>
/// <remarks>
/// Erzeugt je Bereich die Schnittstelle über die Internals. Die Shell legt das Ergebnis in den
/// TAtlasDesignerContext des Hostings.
/// </remarks>
unit Atlas.IDE.Designer.Forms.Providers.StateLogic;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.StateLogic;

type
  TAtlasDesignerStateLogics = class(TInterfacedObject, IAtlasDesignerStateLogics)
  public
    /// <inheritdoc/>
    function New: TAtlasDesignerStateLogic;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Internals.DesktopSwitch,
  Atlas.IDE.Designer.Forms.Internals.Groups,
  Atlas.IDE.Designer.Forms.Internals.SelectionSets,
  Atlas.IDE.Designer.Forms.Internals.StoredButtons,
  Atlas.IDE.Designer.Forms.Internals.UndoFlow;

function TAtlasDesignerStateLogics.New: TAtlasDesignerStateLogic;
begin
  Result := Default(TAtlasDesignerStateLogic);
  Result.StoredButtons := TAtlasIdeDesignerButtonStates.Create;
  Result.DesktopLayouts := TAtlasDesktopLayouts.Create;
  Result.DesktopSwitches := TAtlasDesktopSwitches.Create;
  Result.GroupRules := TAtlasGroupRules.Create;
  Result.GroupStores := TAtlasGroupStores.Create;
  Result.SetMenu := TAtlasSetMenu.Create;
  Result.SelectionSetStores := TAtlasSelectionSetStores.Create;
  Result.UndoFlows := TAtlasUndoFlows.Create;
end;

end.
