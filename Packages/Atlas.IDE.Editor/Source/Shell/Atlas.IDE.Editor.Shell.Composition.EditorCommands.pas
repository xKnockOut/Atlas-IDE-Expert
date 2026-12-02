unit Atlas.IDE.Editor.Shell.Composition.EditorCommands;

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
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Editor.Adapters.EditorKeys,
  Atlas.IDE.Editor.Adapters.EditorMenu,
  Atlas.IDE.Editor.Shell.Commands.EditorMenuActions,
  Atlas.IDE.Editor.Shell.Commands.KeysEditing,
  Atlas.IDE.Editor.Shell.Commands.KeysNavigation;

var
  GKeyGroups: IAtlasRegistration;
  GMenu: IAtlasRegistration;

procedure AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink;
  const ASettings: TAtlasPluginSettings);
begin
  case AGroup of
    TAtlasEditorKeyGroup.Basics: TAtlasEditingKeys.AddBasics(AKeys, ASettings);
    TAtlasEditorKeyGroup.Checks: TAtlasEditingKeys.AddChecks(AKeys, ASettings);
    TAtlasEditorKeyGroup.TextEdits: TAtlasEditingKeys.AddTextEdits(AKeys, ASettings);
    TAtlasEditorKeyGroup.Search: TAtlasEditingKeys.AddSearch(AKeys, ASettings);
    TAtlasEditorKeyGroup.Jumps: TAtlasNavigationKeys.AddJumps(AKeys, ASettings);
    TAtlasEditorKeyGroup.Windows: TAtlasNavigationKeys.AddWindows(AKeys, ASettings);
    TAtlasEditorKeyGroup.LineEdits: TAtlasEditingKeys.AddLineEdits(AKeys, ASettings);
    TAtlasEditorKeyGroup.CursorAndUndo: TAtlasEditingKeys.AddCursorAndUndo(AKeys, ASettings);
  end;
end;

function MenuParts: TAtlasEditorMenuParts;
begin
  Result := Default(TAtlasEditorMenuParts);
  Result.Run :=
    procedure(ACommand: TAtlasEditorMenuCommand)
    begin
      TAtlasEditorMenuActions.Run(ACommand);
    end;
  Result.Caption :=
    function(ACommand: TAtlasEditorMenuCommand): string
    begin
      Result := TAtlasEditorMenuActions.Caption(ACommand);
    end;
  Result.Shown :=
    function(ACommand: TAtlasEditorMenuCommand): Boolean
    begin
      Result := TAtlasEditorMenuActions.Shown(ACommand);
    end;
end;

procedure ProvideEditorCommands(const AScope: IAtlasModuleScope);
begin
  RevokeEditorCommands;
  GKeyGroups := AScope.Provide(IAtlasEditorKeyGroups,
    TAtlasEditorKeyGroupsAdapter.Create(AddKeys) as IAtlasEditorKeyGroups);
  GMenu := AScope.Provide(IAtlasEditorMenu, TAtlasEditorMenuAdapter.Create(MenuParts) as IAtlasEditorMenu);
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
