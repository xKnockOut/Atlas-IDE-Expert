/// <summary>Texte der Logik der Notizen und Lesezeichen (Meldungen, Rückfragen, Liste) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Texte, die die Logik der Notizen und Lesezeichen selbst bildet (Meldungen, Rückfragen, Liste im
/// Ergebnisfenster), auf Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Texts;

interface

type
  TAtlasMarksTextId = (
    NotesListTitle, NotesOrphanGroup, NotesOrphanEntry, NotesEdit, NotesDelete, NotesDeleteConfirm, NotesDisabled,
    NotesNoEditor, NotesNoProject, NotesNone, NotesSaveFailed, BookmarksDeleteConfirm, BookmarksDisabled,
    BookmarksNoEditor, BookmarksNoProject, BookmarksNone, BookmarksSaveFailed, BookmarksLostJump, BookmarksListTitle,
    BookmarksStoredLocal, BookmarksStoredShared, BookmarksNoProjectList, QuickBookmarkNotAssigned,
    QuickBookmarkNotFound, QuickBookmarkOtherFile, QuickBookmarkNoneInFile, QuickBookmarkImported,
    QuickBookmarkDisabled, BookmarkGroupsAsk, BookmarkGroupsCreated, BookmarkGroupsNoOpen, BookmarkGroupsNone,
    BookmarkGroupsRemoved, BookmarkGroupsDeleteConfirm, PlaceStackEmpty, PlaceStackMissing, PlaceStackStatus,
    PlaceStackHint, PlaceStackNoEditor, RemindOnDate, RemindIssue, RemindMerged, RemindDue, RemindWaiting,
    RemindNoTracker, RemindNoVcs, RemindIssueUnknown, RemindBranchNotFound, RemindSvnWaiting, RemindFailed,
    RemindNotifyTitle, RemindGoTo, RemindTomorrow, RemindNextWeek, RemindRemove, NotesDueGroup, RemindInvalid,
    BookmarksPreviewLost, TourAskName, TourRecording, TourAskStep, TourAskEdit, TourNone, TourNoEditor, TourTitle,
    TourLost, TourDeleteConfirm, TourSaveFailed, TourSteps, TourEmpty, TourStepAdded, TourNoProject,
    PathUnknownVariable, NotesLineChanged, NotesConfirmLine, NotesPin, NotesMoveTo, NotesPinOtherProject,
    NotesNoChangedLine, NotesNoOrphans, NotesNoMoves);

  TAtlasMarksTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasMarksTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMarksTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMarksTextId] of string = (
    ('Notizen in %s: %d, davon %d verwaist',
     'Verwaist (%d)',
     '%s, Zeile %d: %s',
     'Notiz bearbeiten…',
     'Notiz löschen',
     'Notiz „%s“ löschen?',
     'Persönliche Notizen sind ausgeschaltet (Tools › Optionen › Atlas, Reiter Editor).',
     'Für eine Notiz zuerst eine Datei im Editor öffnen.',
     'Notizen gehören zu einem Projekt; bitte zuerst ein Projekt öffnen.',
     'An dieser Zeile steht keine Notiz.',
     'Notizen konnten nicht gespeichert werden.',
     'Lesezeichen „%s“ löschen?',
     'Benannte Lesezeichen sind ausgeschaltet (Tools › Optionen › Atlas, Reiter Editor).',
     'Für ein Lesezeichen zuerst eine Datei im Editor öffnen.',
     'Lesezeichen gehören zu einem Projekt; bitte zuerst ein Projekt öffnen.',
     'Das Projekt hat noch keine Lesezeichen.',
     'Lesezeichen konnten nicht gespeichert werden.',
     'Lesezeichen „%s“ nicht gefunden; der Editor zeigt die letzte bekannte Stelle.',
     'Lesezeichen in %s: %d, davon %d nicht gefunden',
     'Lokal in .atlas-bookmarks.json neben der Projektdatei (nicht eingecheckt)',
     'Für das Team in atlas-bookmarks.json neben der Projektdatei (zum Einchecken)',
     'Kein Projekt geöffnet.',
     'Lesezeichen %d ist nicht vergeben.',
     'Lesezeichen %d nicht gefunden; Sprung zur letzten bekannten Zeile.',
     'Lesezeichen %d steht in einer anderen Datei (Strg+1…9 springt nur in der aktuellen Datei).',
     'Keine Lesezeichen in dieser Datei.',
     'Atlas hat %d IDE-Lesezeichen aus %s übernommen.',
     'Schnelle Lesezeichen sind ausgeschaltet (bookmarks.quick).',
     '%d Treffer als Lesezeichen anlegen?',
     'Lesezeichengruppe „%s“ mit %d Stellen angelegt.',
     'Die Gruppe „%s“ hat keine offenen Stellen mehr.',
     'Keine Lesezeichengruppe mit offenen Stellen.',
     '%d erledigte Lesezeichen entfernt.',
     'Gruppe „%s“ mit %d Lesezeichen löschen?',
     'Keine gemerkte Stelle.',
     '%s gibt es nicht mehr; die Stelle ist vom Stapel genommen.',
     '⤒ %d gemerkt',
     'Gemerkte Stellen: Klick zeigt die Liste, %s springt zur obersten.',
     'Zum Merken zuerst eine Datei im Editor öffnen.',
     'am %s',
     'wenn Issue %s geschlossen ist',
     'wenn Branch %s gemergt ist',
     'Fällig: %s',
     'Wartet: %s',
     'Das Modul Issue-Tracker läuft nicht; die Bedingung bleibt offen.',
     'Das Modul Versionsverwaltung läuft nicht; die Bedingung bleibt offen.',
     'Zustand des Issues noch unbekannt (Tracker fragt nach).',
     'Branch %s nicht gefunden.',
     'SVN: fällig, sobald der Branch nach dem Reintegrieren entfernt ist.',
     'Versionsverwaltung nicht erreichbar.',
     'Notiz fällig: „%s“',
     'Zur Stelle',
     'Morgen erinnern',
     'In einer Woche erinnern',
     'Erinnerung entfernen',
     'Fällig (%d)',
     'Erinnerung nicht gespeichert: Bitte ein Datum als JJJJ-MM-TT bzw. eine Issue-Kennung oder einen Branch angeben.',
     'Nicht gefunden – zuletzt bekannte Zeile:',
     'Name des Rundgangs',
     'Rundgang „%s“: Stellen mit „Stelle zum Rundgang hinzufügen“ anfügen.',
     'Schritt %d von „%s“ (%s:%d) – Erklärtext',
     'Text von Schritt %d',
     'Keine Rundgänge in %s.',
     'Kein Editor mit einer Datei geöffnet.',
     'Rundgang „%s“ · Schritt %d von %d',
     'nicht gefunden · %s',
     'Rundgang „%s“ löschen?',
     'Rundgang „%s“ konnte nicht gespeichert werden.',
     '%d Schritte',
     'Rundgang „%s“ hat keine Schritte.',
     'Schritt %d zu „%s“ hinzugefügt.',
     'Kein Projekt geöffnet: Rundgänge liegen neben der Projektdatei.',
     'Variable $(%s) unbekannt',
     'Zeile geändert',
     'Zeile bestätigen',
     'An Cursorzeile heften',
     'Nach %s umziehen (%s)',
     'Die Datei im Editor gehört nicht zu %s.',
     'An dieser Zeile steht keine Notiz mit geänderter Zeile.',
     'Keine verwaisten Notizen in %s.',
     'Keine verwaiste Notiz in %s, deren Methode in einer anderen Unit steht.'),
    ('Notes in %s: %d, %d of them orphaned',
     'Orphaned (%d)',
     '%s, line %d: %s',
     'Edit note…',
     'Delete note',
     'Delete note “%s”?',
     'Personal notes are switched off (Tools › Options › Atlas, Editor tab).',
     'Open a file in the editor first to add a note.',
     'Notes belong to a project; please open a project first.',
     'There is no note on this line.',
     'Notes could not be saved.',
     'Delete bookmark “%s”?',
     'Named bookmarks are switched off (Tools › Options › Atlas, Editor tab).',
     'Open a file in the editor first to set a bookmark.',
     'Bookmarks belong to a project; please open a project first.',
     'The project has no bookmarks yet.',
     'Bookmarks could not be saved.',
     'Bookmark “%s” not found; the editor shows its last known location.',
     'Bookmarks in %s: %d, %d of them not found',
     'Local in .atlas-bookmarks.json next to the project file (not committed)',
     'For the team in atlas-bookmarks.json next to the project file (to commit)',
     'No project open.',
     'Bookmark %d is not set.',
     'Bookmark %d not found; jumped to the last known line.',
     'Bookmark %d is in another file (Ctrl+1…9 only jumps within the current file).',
     'No bookmarks in this file.',
     'Atlas took over %d IDE bookmarks from %s.',
     'Quick bookmarks are switched off (bookmarks.quick).',
     'Create %d bookmarks from the search results?',
     'Bookmark group “%s” created with %d places.',
     'Group “%s” has no open places left.',
     'No bookmark group with open places.',
     'Removed %d done bookmarks.',
     'Delete group “%s” with %d bookmarks?',
     'No saved place.',
     '%s no longer exists; the place was removed from the stack.',
     '⤒ %d saved',
     'Saved places: click shows the list, %s jumps to the top one.',
     'Open a file in the editor first to save a place.',
     'on %s',
     'when issue %s is closed',
     'when branch %s is merged',
     'Due: %s',
     'Waiting: %s',
     'The issue tracker module is not running; the condition stays open.',
     'The version control module is not running; the condition stays open.',
     'State of the issue not known yet (the tracker is asking).',
     'Branch %s not found.',
     'SVN: due once the branch has been removed after reintegration.',
     'Version control not reachable.',
     'Note due: “%s”',
     'Go to note',
     'Remind tomorrow',
     'Remind in a week',
     'Remove reminder',
     'Due (%d)',
     'Reminder not saved: please enter a date as YYYY-MM-DD, an issue key or a branch.',
     'Not found – last known line:',
     'Name of the tour',
     'Tour “%s”: add places with “Add place to tour”.',
     'Step %d of “%s” (%s:%d) – explanation',
     'Text of step %d',
     'No tours in %s.',
     'No editor with a file is open.',
     'Tour “%s” · step %d of %d',
     'not found · %s',
     'Delete tour “%s”?',
     'Tour “%s” could not be saved.',
     '%d steps',
     'Tour “%s” has no steps.',
     'Step %d added to “%s”.',
     'No project open: tours are stored next to the project file.',
     'variable $(%s) unknown',
     'line changed',
     'Confirm line',
     'Pin to cursor line',
     'Move to %s (%s)',
     'The file in the editor does not belong to %s.',
     'There is no note with a changed line on this line.',
     'No orphaned notes in %s.',
     'No orphaned note in %s whose method is in another unit.'));

{ TAtlasMarksTexts }

class function TAtlasMarksTexts.Text(AId: TAtlasMarksTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMarksTexts.Fmt(AId: TAtlasMarksTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
