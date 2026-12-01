unit Atlas.IDE.Editor.Composition.EditorCommands;

// Meldet die Tasten der Editorbefehle (IAtlasEditorKeyGroups) und ihre Einträge im Hauptmenü (IAtlasEditorMenu)
// über den Scope des Moduls an (#2935). Composition.Editing ruft es mit den Bearbeitungshilfen; die Tastaturbindung
// und das Hauptmenü in Base suchen die Anbieter bei jedem Neubelegen bzw. Klick neu.

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Tasten und Menüeinträge der Editorbefehle über AScope anmelden.</summary>
procedure ProvideEditorCommands(const AScope: IAtlasModuleScope);
/// <summary>Anmeldungen zurücknehmen.</summary>
procedure RevokeEditorCommands;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.EditorKeys,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Editor.Adapters.EditorKeys,
  Atlas.IDE.Editor.Adapters.EditorMenu;

var
  GKeyGroups: IAtlasRegistration;
  GMenu: IAtlasRegistration;

procedure ProvideEditorCommands(const AScope: IAtlasModuleScope);
begin
  RevokeEditorCommands;
  GKeyGroups := AScope.Provide(IAtlasEditorKeyGroups,
    TAtlasEditorKeyGroupsAdapter.Create as IAtlasEditorKeyGroups);
  GMenu := AScope.Provide(IAtlasEditorMenu, TAtlasEditorMenuAdapter.Create as IAtlasEditorMenu);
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
