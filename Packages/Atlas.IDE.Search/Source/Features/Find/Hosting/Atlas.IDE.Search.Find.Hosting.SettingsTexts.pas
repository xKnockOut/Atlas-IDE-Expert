/// <summary>Texte des Abschnitts „Suche im Editor“ im Optionsdialog auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Search.Find.Hosting.SettingsTexts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSearchBarPageTextId = (
    Title, Replace, Messages, ReplaceBar, Regex, History, MultiFile, FileMasks, FileMasksDefault, FromFirst,
    ByRoutine, PreserveCase, FormHits, KeptResults, KeepKey, SelectAll, Value, ValueSystemColors, HistoryVcs,
    Meaning, Output);

  TAtlasSearchBarPageStrings = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasSearchBarPageTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSearchBarPageTextId] of string = (
    ('Suche im Editor',
     'Atlas-Suche statt IDE-Suche (Strg+F öffnet die Suchleiste unter dem Editor, F3 und Umschalt+F3 springen)',
     'Treffer im Reiter „Atlas-Suche“ der Meldungen auflisten',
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
     'Festgehaltene Trefferlisten (älteste fällt weg; 0 = Festhalten aus)',
     'Taste „Festhalten“ in der Suchleiste',
     'Knopf „Alle markieren“ (jeder Treffer eine Mehrfachmarke, Alt+Enter in der Suchleiste)',
     'Schalter „Wert“: Zahlen und Farben in allen Schreibweisen finden ($F0F0F0 = 15790320 = RGB(240, 240, 240))',
     'Mit „Wert“ auch Systemfarben mit diesem Standardwert (clBtnFace …)',
     'Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“: Commits, in denen der Suchtext dazukam oder verschwand (Git)',
     'Suche nach Bedeutung: „?“ in der Befehlspalette stellt eine Frage („?wo wird der Rabatt berechnet“)',
     'Herkunft einer Ausgabe: eingefügte Logzeile oder Meldung auf Formatmuster, resourcestrings und ' +
       'Texttabellen zurückführen'),
    ('Search in the editor',
     'Atlas search instead of the IDE search (Ctrl+F opens the search bar below the editor, F3 and Shift+F3 jump)',
     'List matches in the “Atlas Search” tab of the Messages window',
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
     'Kept result lists (the oldest is dropped; 0 = keeping off)',
     'Key “Keep” in the search bar',
     'Button “Select all” (every match a multi-caret, Alt+Enter in the search bar)',
     'Switch “Value”: find numbers and colors in every notation ($F0F0F0 = 15790320 = RGB(240, 240, 240))',
     'With “Value” also system colors with this default value (clBtnFace …)',
     'Scopes “History: unit” and “History: project”: commits that added or removed the search text (Git)',
     'Search by meaning: “?” in the command palette asks a question (“?where is the discount calculated”)',
     'Find source of output: lead a pasted log line or message back to format patterns, resourcestrings and ' +
       'text tables'));

{ TAtlasSearchBarPageStrings }

class function TAtlasSearchBarPageStrings.Text(AId: TAtlasSearchBarPageTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
