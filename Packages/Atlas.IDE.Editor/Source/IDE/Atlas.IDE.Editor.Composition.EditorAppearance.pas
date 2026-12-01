unit Atlas.IDE.Editor.Composition.EditorAppearance;

// Thema und Einstellungen der Fenster und Leisten der Editor-Funktionen (#2935), die Base über
// IAtlasFollowsTheme und IAtlasAppliesSettings ruft: Gliederung (#537), Kontextmenü (#1117, #1120),
// Editorleiste (#1101), mitlaufender Kopf (#506), Übersichtsleiste (#519) und Minimap (#873). Nur im Hauptthread.

interface

/// <summary>Thema der IDE gewechselt: Fenster und Leisten der Editor-Funktionen nachziehen.</summary>
procedure EditorThemeChanged;
/// <summary>Geänderte Einstellungen an Fenster, Leisten und Kontextmenü der Editor-Funktionen.</summary>
procedure ApplyEditorSettings;

implementation

uses
  Atlas.IDE.Editor.Outline.Hosting.Service,
  Atlas.IDE.Outline.StickyScroll,
  Atlas.IDE.EditorToolbar.Service,
  Atlas.IDE.Editor.Commands.Editor,
  Atlas.IDE.Editor.Overview.Hosting.Ruler,
  Atlas.IDE.Editor.Overview.Hosting.Minimap;

procedure EditorThemeChanged;
begin
  TAtlasIdeOutline.ThemeChanged;
  TAtlasIdeStickyScroll.ThemeChanged;
  TAtlasIdeEditorToolbar.ThemeChanged;
  TAtlasIdeOverviewRuler.ThemeChanged;
  TAtlasIdeMinimap.ThemeChanged;
end;

procedure ApplyEditorSettings;
begin
  TAtlasIdeOutline.ApplySettings;
  // navigation.symbolPath (#1117): Kontextmenü „Weg von hier nach …“.
  TAtlasIdeEditorCommands.ApplySettings;
  TAtlasIdeEditorToolbar.ApplySettings;
  TAtlasIdeStickyScroll.ApplySettings;
  // editor.overviewRuler, editor.overviewRulerKinds (#519).
  TAtlasIdeOverviewRuler.ApplySettings;
  // editor.minimap* (#873, experimentell).
  TAtlasIdeMinimap.ApplySettings;
  // Abschaltbare Einträge im Kontextmenü des Editors (#1120).
  TAtlasIdeEditorCommands.UpdateContextMenus;
end;

end.
