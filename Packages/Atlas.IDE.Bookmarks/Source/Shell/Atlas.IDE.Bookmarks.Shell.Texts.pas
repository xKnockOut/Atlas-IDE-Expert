/// <summary>Texte der Shell des Moduls Lesezeichen (Befehle, Menü, Tasten, TODO-Liste) auf Deutsch und Englisch.
/// </summary>
/// <remarks>
/// Die Texte der Optionsseite stehen in Atlas.IDE.Bookmarks.Marks.Hosting.SettingsTexts (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung.</remarks>
unit Atlas.IDE.Bookmarks.Shell.Texts;

interface

type
  TAtlasBookmarksShellTextId = (
    MenuGroupNotes, NotesMenuAdd, NotesMenuDelete, NotesMenuList, BookmarksMenuWindow, QuickBookmarkSetN,
    QuickBookmarkJumpN, TodoListCommand, TodoListNoProject, TodoListFailed, TodoListEmpty, TodoListTitle,
    TodoListBusy, TodoFilterCommand, TodoListFilteredTitle, TodoListNoMatch, PlaceStackListCommand,
    TourRecordCommand, TourAddStepCommand, TourPlayCommand, TourDeleteCommand, ActivityBookmarks, ModuleName,
    NoteConfirmCommand, NotePinCommand, NoteMoveCommand, NoteTodoCommand, NoteIssueCommand, NoteCommentCommand);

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
     'TODOs des Projekts',
     'TODOs des Projekts: kein aktives Projekt.',
     'TODOs des Projekts: Der Atlas-Server hat keine Liste geliefert.',
     'Keine offenen TODOs in %s.',
     'TODOs in %s: %d',
     'TODOs des Projekts: Der Atlas-Server ist gerade beschäftigt; bitte gleich noch einmal versuchen.',
     'TODOs des Projekts filtern …',
     'TODOs in %s (%s): %d',
     'Keine TODOs in %s passen zum Filter (%s).',
     'Ortsstapel: gemerkte Stellen …',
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
     'Notiz: Als Kommentar an Issue …'),
    ('Notes and bookmarks',
     'Note on this line…',
     'Delete note on this line',
     'Project notes',
     'Bookmarks window',
     'Set bookmark %d',
     'Go to bookmark %d',
     'Project TODOs',
     'Project TODOs: no active project.',
     'Project TODOs: the Atlas server returned no list.',
     'No open TODOs in %s.',
     'TODOs in %s: %d',
     'Project TODOs: the Atlas server is busy right now; please try again shortly.',
     'Filter project TODOs …',
     'TODOs in %s (%s): %d',
     'No TODOs in %s match the filter (%s).',
     'Place stack: saved places …',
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
     'Note: add as comment to issue …'));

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
