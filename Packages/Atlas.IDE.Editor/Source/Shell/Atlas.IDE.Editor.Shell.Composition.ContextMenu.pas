/// <summary>Kontextmenü des Editors und Ereignisse der Editorfenster anmelden.</summary>
/// <remarks>
/// Untermenü Atlas (#399, Einträge in TAtlasEditorMenu) und die Empfänger aus Shell.Composition.EditorEvents. Die IDE
/// hat ihr Kontextmenü beim Start noch nicht: Angemeldet wird es beim ersten Editorfenster. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Shell.Composition.ContextMenu;

interface

/// <summary>Kontextmenü und Ereignisse anmelden.</summary>
procedure InstallContextMenu;
/// <summary>Beide abmelden und freigeben, zuerst die Ereignisse.</summary>
procedure UninstallContextMenu;
/// <summary>Nach geänderten Einstellungen: abschaltbare Einträge (#1120) ein- bzw. ausblenden.</summary>
procedure ApplyContextMenuSettings;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.ViewEvents,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Editor.ContextMenu.Contract,
  Atlas.IDE.Editor.ContextMenu.Hosting.Menu,
  Atlas.IDE.Editor.Shell.Workbench,
  Atlas.IDE.Editor.Shell.Commands.EditorMenu,
  Atlas.IDE.Editor.Shell.Composition.EditorEvents;

var
  mMenu: TAtlasIdeContextMenu;
  mEvents: TAtlasEditorViewEvents;

/// <summary>Einträge der Module im Kontextmenü mit ihren Befehlen; Einträge ohne angemeldeten Befehl fehlen.</summary>
function ModuleItems: TArray<TAtlasContextMenuItem>;
var
  mEntry: TAtlasMenuEntry;
  mItem: TAtlasContextMenuItem;
begin
  Result := nil;
  for mEntry in TAtlasModuleContributions.MenuEntries(AtlasModuleRegistry, TAtlasMenuPlace.EditorContext) do
  begin
    mItem := Default(TAtlasContextMenuItem);
    mItem.Entry := mEntry;
    mItem.Command.Id := '-';
    mItem.Command.Caption := '-';
    if (mEntry.CommandId <> '-') and
      not TAtlasModuleContributions.FindCommand(AtlasModuleRegistry, mEntry.CommandId, mItem.Command) then
    begin
      Continue;
    end;
    mItem.Shown := (mItem.Command.Id = '-') or TAtlasModuleContributions.IsVisible(mItem.Command);
    Result := Result + [mItem];
  end;
end;

/// <summary>Dienste des Kontextmenüs aus Base und der Registry.</summary>
function MenuServices: TAtlasContextMenuServices;
begin
  Result := Default(TAtlasContextMenuServices);
  Result.State := TAtlasEditorWorkbench.MenuState;
  Result.ModuleItems := ModuleItems;
  Result.FindCommand :=
    function(const AId: string; out ACommand: TAtlasModuleCommand): Boolean
    begin
      Result := TAtlasModuleContributions.FindCommand(AtlasModuleRegistry, AId, ACommand);
    end;
end;

/// <summary>Untermenü Atlas anmelden, sobald die IDE ihr Kontextmenü hat.</summary>
procedure EnsureMenu;
begin
  if mMenu <> nil then
  begin
    mMenu.EnsureAll;
  end;
end;

procedure InstallContextMenu;
var
  mHandlers: TAtlasEditorViewHandlers;
begin
  if mMenu <> nil then
  begin
    Exit;
  end;
  mMenu := TAtlasIdeContextMenu.Create(MenuServices);
  TAtlasEditorMenu.Fill(mMenu);
  mHandlers := Default(TAtlasEditorViewHandlers);
  mHandlers.Shown := TArray<TAtlasEditorViewHandler>.Create(
    TAtlasEditorViewHandler.Plain(TAtlasFeature.EditorCommands, EnsureMenu));
  mHandlers.Activated := mHandlers.Shown + ViewActivatedHandlers;
  mHandlers.Modified := ViewModifiedHandlers;
  mEvents := TAtlasEditorViewEvents.Create(mHandlers);
  EnsureMenu;
end;

procedure UninstallContextMenu;
begin
  // Erst abmelden, dann freigeben (#493).
  FreeAndNil(mEvents);
  FreeAndNil(mMenu);
end;

procedure ApplyContextMenuSettings;
begin
  if mMenu <> nil then
  begin
    mMenu.UpdateVisibility;
  end;
end;

end.
