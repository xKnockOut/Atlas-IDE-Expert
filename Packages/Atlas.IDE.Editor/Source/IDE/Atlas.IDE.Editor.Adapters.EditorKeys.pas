unit Atlas.IDE.Editor.Adapters.EditorKeys;

// Tasten der Editorbefehle (TAtlasEditingKeys, TAtlasNavigationKeys) als IAtlasEditorKeyGroups für die
// Tastaturbindung in Base (#399, #2935). Composition.EditorCommands meldet sie mit den Bearbeitungshilfen an und ab.
// Nur im Hauptthread.

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.EditorKeys;

type
  TAtlasEditorKeyGroupsAdapter = class(TInterfacedObject, IAtlasEditorKeyGroups)
  public
    procedure AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink;
      const ASettings: TAtlasPluginSettings);
  end;

implementation

uses
  Atlas.IDE.Editor.Commands.KeysEditing,
  Atlas.IDE.Editor.Commands.KeysNavigation;

procedure TAtlasEditorKeyGroupsAdapter.AddKeys(AGroup: TAtlasEditorKeyGroup; const AKeys: IAtlasEditorKeySink;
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

end.
