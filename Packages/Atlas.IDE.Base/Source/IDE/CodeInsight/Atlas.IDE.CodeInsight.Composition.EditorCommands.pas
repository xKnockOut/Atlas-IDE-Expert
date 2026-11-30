unit Atlas.IDE.CodeInsight.Composition.EditorCommands;

// Meldet die Tasten der Editorbefehle (IAtlasEditorKeyGroups) und ihre Einträge im Hauptmenü (IAtlasEditorMenu) in
// der Registry an (#2935). Composition.Editing ruft es mit den Bearbeitungshilfen; die Tastaturbindung und das
// Hauptmenü in Base suchen die Anbieter bei jedem Neubelegen bzw. Klick neu.

interface

/// <summary>Tasten und Menüeinträge der Editorbefehle anmelden.</summary>
procedure ProvideEditorCommands;
/// <summary>Anmeldungen zurücknehmen.</summary>
procedure RevokeEditorCommands;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.EditorKeys,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.CodeInsight.Adapters.EditorKeys,
  Atlas.IDE.CodeInsight.Adapters.EditorMenu;

var
  GKeyGroups: IAtlasRegistration;
  GMenu: IAtlasRegistration;

procedure ProvideEditorCommands;
begin
  RevokeEditorCommands;
  GKeyGroups := AtlasModuleRegistry.Provide(IAtlasEditorKeyGroups,
    TAtlasEditorKeyGroupsAdapter.Create as IAtlasEditorKeyGroups);
  GMenu := AtlasModuleRegistry.Provide(IAtlasEditorMenu, TAtlasEditorMenuAdapter.Create as IAtlasEditorMenu);
end;

procedure RevokeEditorCommands;
begin
  if GMenu <> nil then
  begin
    GMenu.Revoke;
    GMenu := nil;
  end;
  if GKeyGroups <> nil then
  begin
    GKeyGroups.Revoke;
    GKeyGroups := nil;
  end;
end;

end.
