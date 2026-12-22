/// <summary>Texte des Moduls Suche für Befehle, Menü und Einstellungen auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte des Moduls Suche, die Modulklasse und Einstellungsabschnitte brauchen: Befehle, Menü, Einstellungen,
/// auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Search.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSearchTextId = (
    UnitSearchIdeDialog, SearchClearCommand, UseUnitCommand, FormsCommand, UseUnitIdeDialog, FormsIdeDialog,
    QueryCommand, SettingsUnitSearchEnabled, SettingsUnitSearchReplace, SettingsUnitSearchPathStyle,
    SettingsUnitSearchPathRelative, SettingsUnitSearchPathCompact, SettingsUnitSearchPathAbsolute,
    SettingsUnitSearchGroupBy, SettingsUnitSearchRememberCollapsed, SettingsUnitSearchFilters,
    SettingsUnitSearchDefaultScope, SettingsUnitSearchFilterSyntax, SettingsUnitSearchFormCaptions,
    SettingsUnitSearchPreview, SettingsUnitSearchPreviewForm, SettingsUnitSearchPreviewUsedBy,
    SettingsUnitSearchPreviewAutoCollapse, SettingsUnitSearchMultiSelect, SettingsUnitSearchActions,
    SettingsUnitSearchAddUses, SettingsUnitSearchKey, SettingsSearchTitle, SettingsSearchReplace,
    SettingsSearchMessages, SettingsUnitSearchReplaceUseUnit, SettingsUnitSearchReplaceForms,
    SettingsSearchReplaceBar, SettingsSearchRegex, SettingsSearchHistory, SettingsSearchMultiFile,
    SettingsSearchFileMasks, SettingsSearchFileMasksDefault, SettingsSearchFromFirst, SettingsSearchByRoutine,
    SettingsSearchPreserveCase, SettingsSearchFormHits, SettingsQuery, MenuGroupUnits, SettingsUnitSearchRecent,
    // Trefferlisten festhalten (#2292).
    SearchKeepCommand, SearchKeptCommand, SettingsSearchKeptResults, SettingsSearchKeepKey,
    // Alle Treffer markieren (#2284).
    SettingsSearchSelectAll,
    BookmarkHitsCommand,
    // Werte suchen (#2607).
    SettingsSearchValue, SettingsSearchValueSystemColors, ActivitySearch,
    // Suche im Verlauf der Versionsverwaltung (#2289).
    SettingsSearchHistoryVcs,
    // Suche nach Bedeutung (#2294).
    SettingsSearchMeaning, MeaningTitle, MeaningStatus, MeaningEmpty, MeaningPath, MeaningListTitle, MeaningNoWords,
    MeaningNoHits, MeaningNoServer, MeaningNoResults,
    // Herkunft einer Ausgabe (#2613).
    SettingsSearchOutput, OutputCommand, OutputTitle, OutputHint, OutputSearch, OutputCancel, OutputListTitle,
    OutputNoServer, OutputNoHits, OutputNoResults, ModuleName);

  TAtlasSearchStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasSearchTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSearchTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSearchTextId] of string = (
    ('IDE-Dialog Units suchen',
     'Suchmarkierungen entfernen',
     'Unit verwenden (Atlas)',
     'Formulare suchen (Atlas)',
     'IDE-Dialog Unit verwenden',
     'IDE-Dialog Formulare',
     'Code abfragen',
     'Fenster „Units suchen“ von Atlas',
     'Strg+F12 und Ansicht › Units öffnen das Atlas-Fenster',
     'Pfadanzeige',
     'relativ zur Projektgruppe',
     'relativ, in der Mitte gekürzt',
     'absolut',
     'Gruppierung',
     'Eingeklappte Gruppen je Projektgruppe merken',
     'Chipzeile Herkunft und Art',
     'Vorgewählte Herkunft',
     'Tippsyntax p: und t: im Suchfeld',
     'Auch nach der Caption von Formularen suchen',
     'Vorschau',
     'Formularskizze in der Vorschau',
     '„Verwendet von“ in der Vorschau',
     'Abschnitte der Vorschau einklappen, wenn sie nicht passen',
     'Häkchen und Mehrfachauswahl',
     'Aktionsleiste',
     'Aktion „In uses aufnehmen“',
     'Units suchen (Atlas), eigenes Kürzel',
     'Suche im Editor',
     'Atlas-Suche statt IDE-Suche (Strg+F öffnet die Suchleiste unter dem Editor, F3 und Umschalt+F3 springen)',
     'Treffer im Reiter „Atlas-Suche“ der Meldungen auflisten',
     'Alt+F11 und Datei › Unit verwenden öffnen das Atlas-Fenster',
     'Umschalt+F12 und Ansicht › Formulare öffnen das Atlas-Fenster',
     'Ersetzen in der Suchleiste (Strg+H)',
     'Reguläre Ausdrücke mit Vorschau',
     'Länge des Such- und Ersetzen-Verlaufs (0 = aus)',
     'Bereiche „Offene Dateien“, „Projekt“ und „Projektgruppe“',
     'Feld „Dateien“ mit Dateimasken (*.pas, !Tests\*) bei Suchen über Dateien',
     'Vorgabe der Masken für neue Suchen (z. B. !Tests\*)',
     'Beim Tippen zum ersten Treffer springen (sonst zum nächsten ab dem Cursor)',
     'Treffer in den Meldungen nach Routine gruppieren (sonst eine flache Liste)',
     'Schalter „AB“: Schreibweise des Treffers beim Ersetzen erhalten',
     'Treffer in Formulardateien im Designer zeigen (Umschalt+Doppelklick: Text)',
     'Code-Abfragen (Fenster „Atlas-Abfrage“, MCP query_code, AtlasServer --query)',
     'Units und Abfragen',
     'Zuletzt benutzte Units oben (Anzahl, 0 = aus; derselbe Verlauf wie „Schnell öffnen“)',
     'Atlas-Suche: Trefferliste festhalten',
     'Atlas-Suche: festgehaltene Trefferlisten …',
     'Festgehaltene Trefferlisten (älteste fällt weg; 0 = Festhalten aus)',
     'Taste „Festhalten“ in der Suchleiste',
     'Knopf „Alle markieren“ (jeder Treffer eine Mehrfachmarke, Alt+Enter in der Suchleiste)',
     'Atlas-Suche: Treffer als Lesezeichengruppe',
     'Schalter „Wert“: Zahlen und Farben in allen Schreibweisen finden ($F0F0F0 = 15790320 = RGB(240, 240, 240))',
     'Mit „Wert“ auch Systemfarben mit diesem Standardwert (clBtnFace …)',
     'Suche',
     'Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“: Commits, in denen der Suchtext dazukam oder verschwand (Git)',
     'Suche nach Bedeutung: „?“ in der Befehlspalette stellt eine Frage („?wo wird der Rabatt berechnet“)',
     'Suche nach Bedeutung',
     'Enter: passende Routinen und Typen im Ergebnisfenster · ohne KI',
     'Frage nach dem „?“ eingeben, etwa „?wo wird der Rabatt berechnet“',
     'Suche',
     'Bedeutung „%s“ · %d Stellen · ohne KI',
     'Suche nach Bedeutung: Die Frage enthält keine Wörter mit Inhalt.',
     'Suche nach Bedeutung: keine Treffer für „%s“. Andere Wörter versuchen oder Synonyme in ' +
       'navigation.meaningSynonyms eintragen.',
     'Suche nach Bedeutung: Der Atlas-Server läuft nicht.',
     'Suche nach Bedeutung: Das Ergebnisfenster ist nicht verfügbar.',
     'Herkunft einer Ausgabe: eingefügte Logzeile oder Meldung auf Formatmuster, resourcestrings und ' +
       'Texttabellen zurückführen',
     'Atlas-Suche: Herkunft einer Ausgabe …',
     'Herkunft einer Ausgabe',
     'Ausgabe einfügen, wie ein Programm sie geschrieben hat (Logzeilen, Fehlermeldung). Jede Zeile wird ' +
       'einzeln gesucht, auch in der anderen Sprache der Texttabellen. Strg+Enter sucht.',
     'Suchen',
     'Abbrechen',
     'Herkunft der Ausgabe · %d von %d Zeilen zugeordnet',
     'Herkunft einer Ausgabe: Der Atlas-Server läuft nicht.',
     'Herkunft einer Ausgabe: Kein Muster in %d Units des Projekts erzeugt diese Ausgabe.',
     'Herkunft einer Ausgabe: Das Ergebnisfenster ist nicht verfügbar.',
     'Suche'),
    ('IDE dialog Search units',
     'Clear search highlights',
     'Use unit (Atlas)',
     'Find forms (Atlas)',
     'IDE dialog Use Unit',
     'IDE dialog Forms',
     'Query code',
     'Atlas window “Search units”',
     'Ctrl+F12 and View › Units open the Atlas window',
     'Path display',
     'relative to project group',
     'relative, shortened in the middle',
     'absolute',
     'Grouping',
     'Remember collapsed groups per project group',
     'Chip row origin and kind',
     'Preselected origin',
     'Typed filters p: and t: in the search field',
     'Also search the caption of forms',
     'Preview',
     'Form sketch in the preview',
     '“Used by” in the preview',
     'Collapse preview sections that do not fit',
     'Check marks and multiple selection',
     'Action bar',
     'Action “Add to uses”',
     'Search units (Atlas), own shortcut',
     'Search in the editor',
     'Atlas search instead of the IDE search (Ctrl+F opens the search bar below the editor, F3 and Shift+F3 jump)',
     'List matches in the “Atlas Search” tab of the Messages window',
     'Alt+F11 and File › Use Unit open the Atlas window',
     'Shift+F12 and View › Forms open the Atlas window',
     'Replace in the search bar (Ctrl+H)',
     'Regular expressions with preview',
     'Length of the search and replace history (0 = off)',
     'Scopes “Open files”, “Project” and “Project group”',
     'Field “Files” with file masks (*.pas, !Tests\*) for searches across files',
     'Default masks for new searches (e.g. !Tests\*)',
     'Jump to the first match while typing (otherwise the next one after the cursor)',
     'Group matches in Messages by routine (otherwise a flat list)',
     'Switch “AB”: preserve the case of the match when replacing',
     'Show matches in form files in the designer (Shift+double-click: text)',
     'Code queries (window “Atlas Query”, MCP query_code, AtlasServer --query)',
     'Units and queries',
     'Recently used units on top (count, 0 = off; same history as Quick Open)',
     'Atlas Search: keep results',
     'Atlas Search: kept result lists …',
     'Kept result lists (the oldest is dropped; 0 = keeping off)',
     'Key “Keep” in the search bar',
     'Button “Select all” (every match a multi-caret, Alt+Enter in the search bar)',
     'Atlas Search: matches as bookmark group',
     'Switch “Value”: find numbers and colors in every notation ($F0F0F0 = 15790320 = RGB(240, 240, 240))',
     'With “Value” also system colors with this default value (clBtnFace …)',
     'Search',
     'Scopes “History: unit” and “History: project”: commits that added or removed the search text (Git)',
     'Search by meaning: “?” in the command palette asks a question (“?where is the discount calculated”)',
     'Search by meaning',
     'Enter: matching routines and types in the results window · without AI',
     'Type a question after the “?”, e.g. “?where is the discount calculated”',
     'Search',
     'Meaning “%s” · %d places · without AI',
     'Search by meaning: the question contains no words with content.',
     'Search by meaning: no matches for “%s”. Try other words or add synonyms in navigation.meaningSynonyms.',
     'Search by meaning: the Atlas server is not running.',
     'Search by meaning: the results window is not available.',
     'Find source of output: lead a pasted log line or message back to format patterns, resourcestrings and ' +
       'text tables',
     'Atlas Search: find source of output …',
     'Find source of output',
     'Paste output as a program wrote it (log lines, error message). Each line is searched on its own, also in ' +
       'the other language of text tables. Ctrl+Enter searches.',
     'Search',
     'Cancel',
     'Output source · %d of %d lines traced',
     'Find source of output: the Atlas server is not running.',
     'Find source of output: no pattern in %d project units produces this output.',
     'Find source of output: the results window is not available.',
     'Search'));

{ TAtlasSearchStrings }

class function TAtlasSearchStrings.Text(AId: TAtlasSearchTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSearchStrings.Fmt(AId: TAtlasSearchTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
