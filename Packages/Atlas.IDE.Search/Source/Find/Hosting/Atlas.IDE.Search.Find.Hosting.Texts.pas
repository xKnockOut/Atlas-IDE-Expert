/// <summary>Texte der Atlas-Suche auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der Atlas-Suche im Editor und über Dateien (#877, #878, #893), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht
/// daher keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasFindTextId = (
    SearchTextHint, SearchScopeHint, SearchScopeMethod, SearchScopeUnit, SearchScopeSelection,
    SearchCaseSensitive, SearchWholeWord, SearchIdentifier, SearchHitCount, SearchNoMethod,
    SearchNoSelection, SearchWrapped, SearchNothing, SearchOutsideMethod, SearchHitPosition, SearchPreviousHint,
    SearchNextHint, SearchListButton, SearchListHint, SearchCloseHint, SearchCaseHint, SearchWholeHint,
    SearchIdentifierHint, SearchGroup, SearchListTitle, SearchListIdentifier, SearchListScopeMethod, SearchListMore,
    SearchRoutineHead, SearchUnitLevel, SearchListRoutines, SearchToggleReplaceHint, SearchRegexHint,
    SearchCancelButton, SearchCancelHint, SearchReplaceTextHint, SearchReplaceButton, SearchReplaceHint,
    SearchReplaceAllButton, SearchReplaceAllHint, SearchChooseButton, SearchChooseHint, SearchScopeOpenFiles,
    SearchScopeProject, SearchScopeProjectGroup, SearchRegexError, SearchPreviewLabel, SearchReplaceSelectedButton,
    SearchReplaceColumnPlace, SearchReplaceColumnText, SearchReplaceColumnPreview, SearchReplaceEmpty,
    SearchReplaceListTitle, SearchReplaceLine, SearchReplaceCaption, SearchReplaceAction, SearchFileOne,
    SearchFileMany, SearchReplacementOne, SearchReplacementMany, SearchReplaced, SearchReplaceNone,
    SearchReplaceReadOnly, SearchReplaceChanged, SearchFilesCounter, SearchFilesRunning, SearchFilesTitle,
    SearchFilesMasks, SearchFilesDone, SearchFilesCancelled, SearchFilesSkipped, SearchFilesMaskSkipped,
    SearchNoFiles, SearchFilesWait, SearchReplaceSkipped, SearchMasksHint, SearchMasksTip, SearchMasksEmptyExclude,
    SearchMasksInvalidChar, SearchMasksInvalidPattern, SearchPreserveCaseHint, SearchPreserveCaseOffHint,
    SnippetMenuHint, SnippetReplaceMenuHint, SnippetGeneral, SnippetDelphi, SnippetOwn, SnippetReplace,
    SnippetWordBoundary, SnippetAnyLazy, SnippetGroup, SnippetLineStart, SnippetLineEnd, SnippetDigits,
    SnippetStringLiteral, SnippetIdentifier, SnippetTypeCast, SnippetDirective, SnippetMethodHead, SnippetHexNumber,
    SnippetLineComment, SnippetBraceComment, SnippetParenComment, SnippetReplaceWhole, SnippetReplaceGroup,
    SnippetReplaceNamed, SnippetReplaceDollar, SnippetExample, SnippetIdentifierOff, SnippetInvalid,
    // Trefferlisten festhalten (#2292).
    SearchKeepButton, SearchKeepHint, SearchKeptName, SearchKept, SearchKeepOff, SearchKeepNothing,
    SearchKeptNone, SearchKeptRenew, SearchKeptToBar, SearchKeptClose, SearchKeptCloseAll,
    // Alle Treffer markieren (#2284).
    SearchSelectAllButton, SearchSelectAllHint, SearchSelectAllFiles, SearchSelectAllOff, SearchSelectAllTooMany,
    SearchSelectAllFailed,
    // Werte suchen (#2607).
    SearchValue, SearchValueHint, SearchListValue, SearchValueNoServer);

  TAtlasFindStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasFindTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasFindTextId; const AArgs: array of const): string; static;
    /// <summary>Kopfzeile einer Routine in der Trefferliste: „Name · Anzahl“; ohne Name die Unit-Ebene.</summary>
    class function RoutineHead(const ACaption: string; ACount: Integer): string; static;
    /// <summary>Titel der Trefferliste mit dem Zusatz „ in n Routinen“.</summary>
    class function TitleWithRoutines(const ATitle: string; ARoutines: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasFindTextId] of string = (
    ('Suchen',
     'Bereich',
     'Methode',
     'Unit',
     'Auswahl',
     'Groß/klein',
     'Ganzes Wort',
     'Bezeichner',
     '%d Treffer',
     'Der Cursor steht in keiner Methode.',
     'Keine Auswahl.',
     'Atlas-Suche: Ende erreicht, weiter von der anderen Seite.',
     'Atlas-Suche: keine Treffer für „%s“.',
     'Atlas-Suche: außerhalb einer Methode, gesucht wird in der ganzen Unit.',
     '%d von %d',
     'Voriger Treffer (Umschalt+Enter)',
     'Nächster Treffer (Enter)',
     'In Meldungen',
     'Alle Treffer im Reiter „Atlas-Suche“ der Meldungen auflisten',
     'Schließen (Esc)',
     'Groß-/Kleinschreibung beachten',
     'Nur ganze Wörter',
     'Nur Bezeichner, ohne Kommentare und Strings',
     'Atlas-Suche',
     'Suche nach „%s“%s in %s%s: %d Treffer',
     ' (Bezeichner)',
     ', Methode %s',
     '… %d weitere Treffer nicht aufgeführt',
     '%s · %d',
     'Unit-Ebene',
     ' in %d Routinen',
     'Ersetzen-Zeile ein- und ausklappen (Strg+H)',
     'Regulärer Ausdruck (PCRE)',
     'Abbrechen',
     'Suche über Dateien abbrechen',
     'Ersetzen durch',
     'Ersetzen',
     'Aktuellen Treffer ersetzen und zum nächsten springen (Enter)',
     'Alle ersetzen',
     'Alle Treffer im Bereich ersetzen (Strg+Enter)',
     'Auswählen …',
     'Treffer im Fenster „Atlas-Suche: Ersetzen“ an- und abhaken',
     'Offene Dateien',
     'Projekt',
     'Projektgruppe',
     'Ungültiger Ausdruck: %s',
     'Vorschau:',
     'Ausgewählte ersetzen',
     'Datei / Zeile',
     'Text',
     'Vorher → nachher',
     'Keine Suche über Dateien.',
     '„%s“ → „%s“: %d von %d Treffern in %d Dateien ausgewählt',
     'Zeile %d',
     'Atlas-Suche: Ersetzen',
     'Ersetzen „%s“ durch „%s“',
     'Datei',
     'Dateien',
     'Ersetzung',
     'Ersetzungen',
     '%d %s in %d %s',
     'Nichts ersetzt: keine Treffer.',
     'Atlas-Suche: schreibgeschützt, nicht ersetzt: %s',
     'Atlas-Suche: seit der Suche geändert, nicht ersetzt (bitte neu suchen): %s',
     '%d Treffer in %d %s',
     'Suche … %d Treffer in %d %s',
     'Suche nach „%s“%s in %s',
     ' · Dateien: %s',
     '%d Treffer in %d von %d Dateien',
     'Abgebrochen nach %d Dateien.',
     '%d Dateien übersprungen (binär oder nicht lesbar).',
     '%d Dateien ausgelassen',
     'Keine Dateien im Bereich',
     'Atlas-Suche: Die Suche über Dateien läuft noch.',
     '%d übersprungen (schreibgeschützt oder seit der Suche geändert)',
     'Dateien: *.dfm; !Tests\*',
     'Dateimasken, durch Semikolon getrennt; „!“ davor schließt aus; mit „\“ gilt die Maske für den Pfad ab dem Basisordner',
     'Ungültige Dateimaske: „!“ ohne Maske',
     'Ungültige Dateimaske „%s“: unzulässiges Zeichen (< > " |)',
     'Ungültige Dateimaske „%s“: Muster nicht lesbar',
     'Schreibweise erhalten: PAINTER wird RENDERER, Painter wird Renderer',
     'Schreibweise erhalten: ohne Wirkung, solange „Groß/klein“ an ist',
     'Regex-Bausteine einfügen (Rechtsklick auf „.*“, Alt+↓)',
     'Ersatz-Bausteine einfügen ($1, $0 …)',
     'Allgemein',
     'Delphi',
     'Eigene',
     'Ersatz',
     'Wortgrenze',
     'Beliebige Zeichen (so wenige wie möglich)',
     'Gruppe, im Ersatz $1',
     'Zeilenanfang',
     'Zeilenende',
     'Ziffern',
     'String-Literal',
     'Bezeichner',
     'Typumwandlung TFoo(…)',
     'Bedingte Direktive',
     'Methodenkopf',
     'Hexadezimalzahl',
     'Kommentar //…',
     'Kommentar {…}',
     'Kommentar (*…*)',
     'Ganzer Treffer',
     'Gruppe 1',
     'Benannte Gruppe',
     'Dollarzeichen',
     'Beispiel: %s',
     'Im Modus „Bezeichner“ ohne Wirkung (sucht Kommentare oder Strings)',
     'Ungültige eigene Regex-Bausteine (search.regexSnippets): %s',
     'Festhalten',
     'Liste im Reiter „Atlas-Suche“ als eigenen Reiter festhalten; neue Suchen lassen ihn unverändert',
     '%s: %s',
     'Festgehalten als „%s“.',
     'Festhalten ist aus (search.keptResults = 0).',
     'Keine Trefferliste zum Festhalten.',
     'Keine festgehaltenen Trefferlisten.',
     'Neu suchen',
     'In die Suchleiste',
     'Schließen',
     'Alle schließen',
     'Alle markieren',
     'Jeden Treffer im Bereich als Mehrfachmarke markieren; Tippen ändert alle, Esc beendet (Alt+Enter, keys.searchSelectAll)',
     'Alle markieren geht nur in der aktiven Datei (Bereich Unit, Methode oder Auswahl); über Dateien bleibt „Alle ersetzen“.',
     'Alle markieren braucht mehrere Einfügemarken (editor.multiCursor, experimentell).',
     '%d Treffer: mehr als %d Marken, keine gesetzt.',
     'Marken nicht gesetzt: Die Datei steht nicht vorn im Editor oder ist schreibgeschützt.',
     'Wert',
     'Wert suchen: Zahl, #Zeichen, RGB(r, g, b), Farbe oder Konstante in allen Schreibweisen ($F0F0F0, 15790320, RGB(240, 240, 240), cPanel)',
     ' (Wert %s)',
     'Die Suche nach Werten braucht den Atlas-Server; er läuft noch nicht.'),
    ('Find',
     'Scope',
     'Method',
     'Unit',
     'Selection',
     'Match case',
     'Whole word',
     'Identifier',
     '%d matches',
     'The cursor is not inside a method.',
     'No selection.',
     'Atlas search: reached the end, continuing from the other side.',
     'Atlas search: no matches for “%s”.',
     'Atlas search: outside a method, searching the whole unit.',
     '%d of %d',
     'Previous match (Shift+Enter)',
     'Next match (Enter)',
     'In Messages',
     'List all matches in the “Atlas Search” tab of the Messages window',
     'Close (Esc)',
     'Match upper and lower case',
     'Whole words only',
     'Identifiers only, no comments or strings',
     'Atlas Search',
     'Search for “%s”%s in %s%s: %d matches',
     ' (identifier)',
     ', method %s',
     '… %d more matches not listed',
     '%s · %d',
     'Unit level',
     ' in %d routines',
     'Show or hide the replace row (Ctrl+H)',
     'Regular expression (PCRE)',
     'Cancel',
     'Cancel the search across files',
     'Replace with',
     'Replace',
     'Replace the current match and go to the next one (Enter)',
     'Replace all',
     'Replace all matches in the scope (Ctrl+Enter)',
     'Choose …',
     'Check and uncheck matches in the “Atlas Search: Replace” window',
     'Open files',
     'Project',
     'Project group',
     'Invalid expression: %s',
     'Preview:',
     'Replace selected',
     'File / line',
     'Text',
     'Before → after',
     'No search across files.',
     '“%s” → “%s”: %d of %d matches in %d files selected',
     'Line %d',
     'Atlas Search: Replace',
     'Replace “%s” with “%s”',
     'file',
     'files',
     'replacement',
     'replacements',
     '%d %s in %d %s',
     'Nothing replaced: no matches.',
     'Atlas Search: read-only, not replaced: %s',
     'Atlas Search: changed since the search, not replaced (please search again): %s',
     '%d matches in %d %s',
     'Searching … %d matches in %d %s',
     'Search for “%s”%s in %s',
     ' · Files: %s',
     '%d matches in %d of %d files',
     'Cancelled after %d files.',
     '%d files skipped (binary or unreadable).',
     '%d files left out',
     'No files in scope',
     'Atlas Search: the search across files is still running.',
     '%d skipped (read-only or changed since the search)',
     'Files: *.dfm; !Tests\*',
     'File masks separated by semicolons; a leading “!” excludes; with “\” the mask applies to the path below the base folder',
     'Invalid file mask: “!” without a mask',
     'Invalid file mask “%s”: character not allowed (< > " |)',
     'Invalid file mask “%s”: pattern not readable',
     'Preserve case: PAINTER becomes RENDERER, Painter becomes Renderer',
     'Preserve case: no effect while “Match case” is on',
     'Insert regex snippets (right-click “.*”, Alt+↓)',
     'Insert replacement snippets ($1, $0 …)',
     'General',
     'Delphi',
     'Custom',
     'Replacement',
     'Word boundary',
     'Any characters (as few as possible)',
     'Group, $1 in the replacement',
     'Start of line',
     'End of line',
     'Digits',
     'String literal',
     'Identifier',
     'Type cast TFoo(…)',
     'Conditional directive',
     'Method header',
     'Hexadecimal number',
     'Comment //…',
     'Comment {…}',
     'Comment (*…*)',
     'Whole match',
     'Group 1',
     'Named group',
     'Dollar sign',
     'Example: %s',
     'No effect in “Identifier” mode (matches comments or strings)',
     'Invalid custom regex snippets (search.regexSnippets): %s',
     'Keep',
     'Keep the list of the “Atlas Search” tab as a tab of its own; new searches leave it unchanged',
     '%s: %s',
     'Kept as “%s”.',
     'Keeping results is off (search.keptResults = 0).',
     'No result list to keep.',
     'No kept result lists.',
     'Search again',
     'To search bar',
     'Close',
     'Close all',
     'Select all',
     'Mark every match in the scope as a multi-caret; typing changes all of them, Esc ends (Alt+Enter, keys.searchSelectAll)',
     'Select all works only in the active file (scope Unit, Method or Selection); across files use “Replace all”.',
     'Select all needs multiple carets (editor.multiCursor, experimental).',
     '%d matches: more than %d carets, none set.',
     'Carets not set: the file is not in front in the editor or is read-only.',
     'Value',
     'Find a value: number, #char, RGB(r, g, b), color or constant in every notation ($F0F0F0, 15790320, RGB(240, 240, 240), cPanel)',
     ' (value %s)',
     'Value search needs the Atlas server; it is not running yet.'));

{ TAtlasFindStrings }

class function TAtlasFindStrings.Text(AId: TAtlasFindTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasFindStrings.Fmt(AId: TAtlasFindTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasFindStrings.RoutineHead(const ACaption: string; ACount: Integer): string;
var
  mName: string;
begin
  mName := ACaption;
  if mName = '' then
  begin
    mName := Text(TAtlasFindTextId.SearchUnitLevel);
  end;
  Result := Fmt(TAtlasFindTextId.SearchRoutineHead, [mName, ACount]);
end;

class function TAtlasFindStrings.TitleWithRoutines(const ATitle: string; ARoutines: Integer): string;
begin
  Result := ATitle;
  if ARoutines > 0 then
  begin
    Result := Result + Fmt(TAtlasFindTextId.SearchListRoutines, [ARoutines]);
  end;
end;

end.
