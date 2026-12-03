unit Atlas.IDE.Base.ActivityBar.Hosting.Texts;

// Oberflächentexte der Aktivitätsleisten (#3055) auf Deutsch und Englisch. Die Sprache bestimmt
// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Die Namen der IDE-Fenster folgen der IDE.

interface

{$SCOPEDENUMS ON}

type
  TAtlasActivityBarTextId = (
    ItemObjectInspector, ItemStructure, ItemProjects, ItemToolPalette, ItemProblems, Server, Settings, More,
    MoveLeft, MoveRight, MoveUp, MoveDown, Hide, ShowHidden, AtlasOptions, IdeOptions, Customize, Reset, HideBars,
    ToggleCommand, ViewMenu, HintClick, HintShortcut, ServerHint);

  TAtlasActivityBarStrings = class
  public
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
     'Struktur',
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
     '%s · Klick: zeigen bzw. ausblenden',
     '%s (%s)',
     '%s · Klick: Fenster „Atlas-Server“'),
    ('Object Inspector',
     'Structure',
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
     '%s · Click: show or hide',
     '%s (%s)',
     '%s · Click: “Atlas Server” window'));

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
