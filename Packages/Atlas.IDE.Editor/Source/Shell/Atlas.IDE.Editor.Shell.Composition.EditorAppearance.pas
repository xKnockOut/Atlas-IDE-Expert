/// <summary>Thema und Einstellungen der Fenster und Leisten der Editor-Funktionen.</summary>
/// <remarks>
/// Thema und Einstellungen der Fenster und Leisten der Editor-Funktionen (#2935), die Base über
/// IAtlasFollowsTheme und IAtlasAppliesSettings ruft: Gliederung (#537), Kontextmenü (#1117, #1120),
/// Editorleiste (#1101), mitlaufender Kopf (#506), Übersichtsleiste (#519) und Minimap (#873). Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Shell.Composition.EditorAppearance;

interface

/// <summary>Thema der IDE gewechselt: Fenster und Leisten der Editor-Funktionen nachziehen.</summary>
procedure EditorThemeChanged;
/// <summary>Geänderte Einstellungen an Fenster, Leisten und Kontextmenü der Editor-Funktionen.</summary>
procedure ApplyEditorSettings;

implementation

uses
  Atlas.IDE.Editor.Outline.Composition,
  Atlas.IDE.Editor.Structure.Composition,
  Atlas.IDE.Editor.Toolbar.Composition,
  Atlas.IDE.Editor.Shell.Commands.Editor,
  Atlas.IDE.Editor.Overview.Composition,
  Atlas.IDE.Editor.Shell.Composition.Templates;

procedure EditorThemeChanged;
begin
  TAtlasOutlineComposition.ThemeChanged;
  TAtlasStructureComposition.ThemeChanged;
  TAtlasToolbarComposition.ThemeChanged;
  TAtlasOverviewComposition.ThemeChanged;
end;

procedure ApplyEditorSettings;
begin
  TAtlasOutlineComposition.ApplySettings;
  // navigation.symbolPath (#1117): Kontextmenü „Weg von hier nach …“.
  TAtlasIdeEditorCommands.ApplySettings;
  TAtlasToolbarComposition.ApplySettings;
  TAtlasStructureComposition.ApplySettings;
  // editor.overviewRuler, editor.overviewRulerKinds (#519), editor.minimap* (#873, experimentell).
  TAtlasOverviewComposition.ApplySettings;
  // Abschaltbare Einträge im Kontextmenü des Editors (#1120).
  TAtlasIdeEditorCommands.UpdateContextMenus;
  // editor.templateScripts.builtins (#2656): mitgelieferte Code-Vorlagen anlegen bzw. herausnehmen.
  ApplyTemplateSettings;
end;

end.
