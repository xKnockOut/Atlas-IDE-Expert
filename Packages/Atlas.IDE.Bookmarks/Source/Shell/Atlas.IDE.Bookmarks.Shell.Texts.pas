/// <summary>Texte der Shell des Moduls Lesezeichen (Befehle, Menü, Tasten, Optionsseite, TODO-Liste) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Texte der Shell des Moduls Lesezeichen (Befehle, Menü, Tasten, Optionsseite, TODO-Liste des Projekts) auf
/// Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung.</remarks>
unit Atlas.IDE.Bookmarks.Shell.Texts;

interface

type
  TAtlasBookmarksShellTextId = (
    MenuGroupNotes, NotesMenuAdd, NotesMenuDelete, NotesMenuList, BookmarksMenuWindow, QuickBookmarkSetN,
    QuickBookmarkJumpN, SettingsNotes, SettingsBookmarksNamed, SettingsBookmarksShared, SettingsQuickBookmarks,
    SettingsQuickBookmarksGutter, SettingsQuickBookmarksGutterClick, SettingsQuickBookmarksNumberedKeys,
    SettingsQuickBookmarkChordWait, SettingsQuickBookmarksScope, SettingsQuickBookmarksScopeProject,
    SettingsQuickBookmarksScopeFile, SettingsQuickBookmarksImportIde, TodoListCommand, TodoListNoProject,
    TodoListFailed, TodoListEmpty, TodoListTitle, TodoListBusy, TodoFilterCommand, TodoListFilteredTitle,
    TodoListNoMatch, SettingsBookmarkGroupsAutoDone, SettingsPlaceStack, PlaceStackListCommand,
    SettingsNoteReminders, SettingsHoverPreview, SettingsTours, TourRecordCommand, TourAddStepCommand,
    TourPlayCommand, TourDeleteCommand, ActivityBookmarks, ModuleName, NoteConfirmCommand, NotePinCommand,
    NoteMoveCommand, NoteTodoCommand, NoteIssueCommand, NoteCommentCommand, SettingsNotesKeepAfterHandoff);

  TAtlasBookmarksShellTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasBookmarksShellTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBookmarksShellTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBookmarksShellTextId] of string = (
    ('Notizen und Lesezeichen',
     'Notiz an dieser Zeile…',
     'Notiz an dieser Zeile löschen',
     'Notizen des Projekts',
     'Lesezeichen-Fenster',
     'Lesezeichen %d setzen',
     'Zu Lesezeichen %d springen',
     'Persönliche Notizen an Codezeilen (Symbol in der Rinne, nicht im Quelltext)',
     'Benannte Lesezeichen (Seitenfenster, Symbol in der Rinne)',
     'Lesezeichen im Repository für das Team speichern (atlas-bookmarks.json statt .atlas-bookmarks.json)',
     'Schnelle Lesezeichen (nummeriert 1–9 und unnummeriert) mit Spalte links der Zeilennummern',
     'Spalte links der Zeilennummern mit den Markern',
     'Linksklick in die Spalte setzt und entfernt Lesezeichen',
     'Strg+Umschalt+1…9 und Strg+1…9 von der IDE übernehmen',
     'Wartezeit auf Faltungsakkorde in ms (0 = Strg+Umschalt+K bleibt bei der IDE):',
     'Strg+1…9 springt:',
     'projektweit',
     'nur in der aktuellen Datei',
     'IDE-Lesezeichen 1–9 beim ersten Öffnen übernehmen und dort entfernen',
     'TODOs des Projekts',
     'TODOs des Projekts: kein aktives Projekt.',
     'TODOs des Projekts: Der Atlas-Server hat keine Liste geliefert.',
     'Keine offenen TODOs in %s.',
     'TODOs in %s: %d',
     'TODOs des Projekts: Der Atlas-Server ist gerade beschäftigt; bitte gleich noch einmal versuchen.',
     'TODOs des Projekts filtern …',
     'TODOs in %s (%s): %d',
     'Keine TODOs in %s passen zum Filter (%s).',
     'Stellen einer Gruppe abhaken, an denen der Suchtext nicht mehr steht',
     'Ortsstapel: Stellen merken und gezielt zurückkehren (höchstens 20, nur für die Sitzung)',
     'Ortsstapel: gemerkte Stellen …',
     'Erinnerungen an Notizen (Tag, Issue geschlossen, Branch gemergt)',
     'Codevorschau beim Überfahren von Lesezeichen und Notizen',
     'Code-Rundgänge (Stellen mit Erklärtext aufnehmen und abspielen)',
     'Rundgang aufnehmen…',
     'Stelle zum Rundgang hinzufügen…',
     'Rundgang abspielen…',
     'Rundgang löschen…',
     'Lesezeichen',
     'Lesezeichen',
     'Notiz: geänderte Zeile bestätigen',
     'Verwaiste Notiz an Cursorzeile heften…',
     'Verwaiste Notiz umziehen…',
     'Notiz: Als TODO einfügen',
     'Notiz: Issue anlegen …',
     'Notiz: Als Kommentar an Issue …',
     'Notiz nach dem Weitergeben behalten (als TODO, Issue oder Kommentar)'),
    ('Notes and bookmarks',
     'Note on this line…',
     'Delete note on this line',
     'Project notes',
     'Bookmarks window',
     'Set bookmark %d',
     'Go to bookmark %d',
     'Personal notes on code lines (gutter icon, not in the source)',
     'Named bookmarks (side window, gutter icon)',
     'Store bookmarks in the repository for the team (atlas-bookmarks.json instead of .atlas-bookmarks.json)',
     'Quick bookmarks (numbered 1–9 and unnumbered) with a column left of the line numbers',
     'Column left of the line numbers with the markers',
     'Left click in the column sets and removes bookmarks',
     'Take over Ctrl+Shift+1…9 and Ctrl+1…9 from the IDE',
     'Wait for folding chords in ms (0 = Ctrl+Shift+K stays with the IDE):',
     'Ctrl+1…9 jumps:',
     'project-wide',
     'only in the current file',
     'Take over IDE bookmarks 1–9 on first open and remove them there',
     'Project TODOs',
     'Project TODOs: no active project.',
     'Project TODOs: the Atlas server returned no list.',
     'No open TODOs in %s.',
     'TODOs in %s: %d',
     'Project TODOs: the Atlas server is busy right now; please try again shortly.',
     'Filter project TODOs …',
     'TODOs in %s (%s): %d',
     'No TODOs in %s match the filter (%s).',
     'Tick off group places where the search text is gone',
     'Place stack: save places and return to them on purpose (up to 20, this session only)',
     'Place stack: saved places …',
     'Note reminders (day, issue closed, branch merged)',
     'Code preview when hovering bookmarks and notes',
     'Code tours (record and play places with explanations)',
     'Record tour…',
     'Add place to tour…',
     'Play tour…',
     'Delete tour…',
     'Bookmarks',
     'Bookmarks',
     'Note: confirm changed line',
     'Pin orphaned note to cursor line…',
     'Move orphaned note…',
     'Note: insert as TODO',
     'Note: create issue …',
     'Note: add as comment to issue …',
     'Keep note after handing it over (as TODO, issue or comment)'));

{ TAtlasBookmarksShellTexts }

class function TAtlasBookmarksShellTexts.Text(AId: TAtlasBookmarksShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBookmarksShellTexts.Fmt(AId: TAtlasBookmarksShellTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
