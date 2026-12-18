/// <summary>Oberflächentexte der Aktivitätsleisten auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte der Aktivitätsleisten (#3055) auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Die Namen der IDE-Fenster folgen der IDE.</remarks>
unit Atlas.IDE.Base.ActivityBar.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasActivityBarTextId = (
    ItemObjectInspector, ItemStructure, ItemProjects, ItemToolPalette, ItemProblems, Server, Settings, More,
    MoveLeft, MoveRight, MoveUp, MoveDown, Hide, ShowHidden, AtlasOptions, IdeOptions, Customize, Reset, HideBars,
    ToggleCommand, ViewMenu, HintClick, HintShortcut, ServerHint, ClickBehavior, ModeToggle, ModeSwitch,
    ContextHeader, ContextDesigner, ContextEditor, ContextDebugger);

  TAtlasActivityBarStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasActivityBarTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasActivityBarTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasActivityBarTextId] of string = (
    ('Objektinspektor',
     'Delphi-Struktur',
     'Projekte',
     'Tool-Palette',
     'Atlas-Prüfung',
     'Atlas-Server',
     'Einstellungen',
     'Weitere …',
     'In linke Leiste',
     'In rechte Leiste',
     'Nach oben',
     'Nach unten',
     'Ausblenden',
     'Ausgeblendete zeigen',
     'Atlas-Optionen …',
     'IDE-Optionen …',
     'Aktivitätsleisten anpassen',
     'Vorgabe wiederherstellen',
     'Aktivitätsleisten ausblenden',
     'Aktivitätsleisten ein/aus',
     'Aktivitätsleisten',
     '%s · Klick: zeigen bzw. ausblenden · Ziehen: verschieben',
     '%s (%s)',
     '%s · Klick: Fenster „Atlas-Server“',
     'Klickverhalten',
     'Ein- und ausblenden, wo das Fenster liegt',
     'Ein Bereich je Seite (wie VS Code)',
     'Belegung für: %s',
     'Designer',
     'Editor',
     'Debugger'),
    ('Object Inspector',
     'Structure (Delphi)',
     'Projects',
     'Tool Palette',
     'Atlas Findings',
     'Atlas Server',
     'Settings',
     'More …',
     'Move to Left Bar',
     'Move to Right Bar',
     'Move Up',
     'Move Down',
     'Hide',
     'Show Hidden',
     'Atlas Options …',
     'IDE Options …',
     'Customize Activity Bars',
     'Reset to Default',
     'Hide Activity Bars',
     'Toggle Activity Bars',
     'Activity Bars',
     '%s · Click: show or hide · Drag: move',
     '%s (%s)',
     '%s · Click: “Atlas Server” window',
     'Click Behavior',
     'Toggle Where Docked',
     'One Area per Side (Like VS Code)',
     'Layout for: %s',
     'Designer',
     'Editor',
     'Debugger'));

{ TAtlasActivityBarStrings }

class function TAtlasActivityBarStrings.Text(AId: TAtlasActivityBarTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasActivityBarStrings.Fmt(AId: TAtlasActivityBarTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
