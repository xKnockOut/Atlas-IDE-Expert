/// <summary>Meldet die Tasten der Editorbefehle und ihre Einträge im Hauptmenü über den Scope des Moduls an.</summary>
/// <remarks>
/// Meldet die Tasten der Editorbefehle (IAtlasEditorKeyGroups) und ihre Einträge im Hauptmenü (IAtlasEditorMenu)
/// über den Scope des Moduls an (#2935). Composition.Editing ruft es mit den Bearbeitungshilfen; die Tastaturbindung
/// und das Hauptmenü in Base suchen die Anbieter bei jedem Neubelegen bzw. Klick neu.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.EditorCommands;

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
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Editor.Adapters.EditorKeys,
  Atlas.IDE.Editor.Adapters.EditorMenu,
  Atlas.IDE.Editor.Shell.Commands.EditorMenuActions,
  Atlas.IDE.Editor.Shell.Commands.KeysEditing,
  Atlas.IDE.Editor.Shell.Commands.KeysNavigation;

var
  GKeyGroups: IAtlasRegistration;
  GMenu: IAtlasRegistration;

/// <summary>Tasten der Gruppe AGroup nach den wirksamen Einstellungen; Base belegt nur im Hauptthread neu.</summary>
procedure AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink);
var
  mSettings: PAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.CurrentRef;
  case AGroup of
    TAtlasEditorKeyGroup.Basics: TAtlasEditingKeys.AddBasics(AKeys, mSettings^);
    TAtlasEditorKeyGroup.Checks: TAtlasEditingKeys.AddChecks(AKeys, mSettings^);
    TAtlasEditorKeyGroup.TextEdits: TAtlasEditingKeys.AddTextEdits(AKeys, mSettings^);
    TAtlasEditorKeyGroup.Search: TAtlasEditingKeys.AddSearch(AKeys, mSettings^);
    TAtlasEditorKeyGroup.Jumps: TAtlasNavigationKeys.AddJumps(AKeys, mSettings^);
    TAtlasEditorKeyGroup.Windows: TAtlasNavigationKeys.AddWindows(AKeys, mSettings^);
    TAtlasEditorKeyGroup.LineEdits: TAtlasEditingKeys.AddLineEdits(AKeys, mSettings^);
    TAtlasEditorKeyGroup.CursorAndUndo: TAtlasEditingKeys.AddCursorAndUndo(AKeys, mSettings^);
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
