/// <summary>Texte des Reiters „Vervollständigung“ im Optionsdialog auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.SettingsTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasCompletionPageTextId = (
    Rows, PanelCollapsed, Chips, Learning, GroupInherited, Preview, ResetHistory, ResetWidths, OpenDelay,
    AutoWidth, Favorites, FavoritesRemove, FavoritesRemoveAll, FavoritesNone, ListMode, ListModeFilter,
    ListModeAll, ListModeRest, ListScope, ListScopeMembers, ListScopeEverywhere, SelectionMarker,
    CompletionVariantBranch, CompletionExpectedTypeGroups, SuggestionsGuard, FormatSpecifiers, FavoritesTitle,
    SuggestionsLearned, SuggestionsDelay, SuggestionsMinShare, SuggestionsMinCount, SuggestionsLearnFromUsage);

  TAtlasCompletionPageStrings = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasCompletionPageTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasCompletionPageTextId] of string = (
    ('Sichtbare Zeilen der Liste:',
     'Detailpanel eingeklappt (Strg+Q schaltet im Popup um)',
     'Filter-Chips über der Liste (Alt+1 … Alt+6)',
     'Häufig und zuletzt gewählte Einträge nach oben',
     'Geerbte Member nachrangig und nach Klasse gruppiert',
     'Vorschau des gewählten Eintrags im Editor',
     'Verlauf zurücksetzen',
     'Breiten zurücksetzen',
     'Verzögerung bis zum Öffnen (ms):',
     'Breite der Liste automatisch',
     'Favoriten anheften (Strg+D oder Stern in der Liste)',
     'Entfernen',
     'Alle entfernen',
     'Keine Favoriten angeheftet.',
     'Beim Tippen zeigen:',
     'Nur Treffer',
     'Alle Einträge, Treffer oben',
     'Treffer, darunter gedämpft der Rest',
     'Gilt für:',
     'Mitgliederlisten nach „.“',
     'Alle Listen',
     'Gewählten Eintrag mit Rahmen und Marke ▸ zeigen (nicht nur farbig)',
     'Zweig varianter Record-Felder zeigen',
     'Nach erwartetem Typ ordnen (Enthält, Verlauf der Routine, unpassende Typen abblenden)',
     'try … finally nach .Create als Schattentext anbieten',
     'Platzhalter nach % im Formatstring vorschlagen',
     'Angeheftete Favoriten (höchstens 5 je Typ)',
     'Gelernte Vorschläge nach Enter (Tab übernimmt, Esc verwirft)',
     'Pause bis zum Vorschlag (ms):',
     'Mindestanteil der Folge (%):',
     'Mindestzahl der Stellen:',
     'Aus der Nutzung lernen (Tab und Esc zählen)'),
    ('Visible rows of the list:',
     'Detail panel collapsed (Ctrl+Q toggles in the popup)',
     'Filter chips above the list (Alt+1 … Alt+6)',
     'Frequently and recently chosen entries first',
     'Inherited members ranked lower and grouped by class',
     'Preview of the selected entry in the editor',
     'Reset history',
     'Reset widths',
     'Delay before opening (ms):',
     'Automatic list width',
     'Pin favorites (Ctrl+D or star in the list)',
     'Remove',
     'Remove all',
     'No pinned favorites.',
     'While typing, show:',
     'Only matches',
     'All entries, matches on top',
     'Matches, then the rest dimmed',
     'Applies to:',
     'Member lists after “.”',
     'All lists',
     'Show the selected entry with a frame and ▸ marker (not only by colour)',
     'Show the branch of variant record fields',
     'Order by expected type (contains, routine history, dim unfit types)',
     'Offer try … finally after .Create as ghost text',
     'Suggest placeholders after % in format strings',
     'Pinned favorites (at most 5 per type)',
     'Learned suggestions after Enter (Tab accepts, Esc discards)',
     'Pause before the suggestion (ms):',
     'Minimum share of the follow-up (%):',
     'Minimum number of places:',
     'Learn from usage (Tab and Esc count)'));

{ TAtlasCompletionPageStrings }

class function TAtlasCompletionPageStrings.Text(AId: TAtlasCompletionPageTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
