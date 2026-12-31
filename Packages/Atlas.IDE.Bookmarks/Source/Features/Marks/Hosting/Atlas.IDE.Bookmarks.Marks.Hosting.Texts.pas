/// <summary>Ansichtstexte der Notizen und Lesezeichen (Fenster, Dialoge, Rinne, Spalte) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Ansichtstexte der Notizen und Lesezeichen (Fenster, Dialoge, Rinne, Spalte der schnellen Lesezeichen) auf
/// Deutsch und Englisch (#1455).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.Texts;

interface

type
  TAtlasMarksViewTextId = (
    NotesDialogTitle, NotesDialogHint, NotesDialogSave, NotesDialogCancel, NotesDialogDelete, NotesTipTitle,
    NotesTipMore, BookmarksMenuGoTo, BookmarksCaption, BookmarksDialogTitle, BookmarksDialogPrompt, BookmarksDialogOk,
    BookmarksDialogCancel, BookmarksFilterHint, BookmarksColumnName, BookmarksColumnFile, BookmarksColumnMethod,
    BookmarksColumnLine, BookmarksLost, BookmarksEmpty, BookmarksRename, BookmarksDelete, BookmarksTipTitle,
    BookmarksTipMore, QuickBookmarkTipTitle, QuickBookmarkTipUnnumbered, QuickBookmarkTipMore, QuickBookmarkTipJump,
    QuickBookmarkTipFree, QuickBookmarkMenuNumber, QuickBookmarkMenuNumberUsed, QuickBookmarkMenuName,
    QuickBookmarkMenuRemove, QuickBookmarkMenuRemoveFile, QuickBookmarkMenuWindow, QuickBookmarkMenuGoToLine,
    GoToLineTitle, GoToLinePrompt, GoToLineOk, QuickBookmarkChordFailed, BookmarksColumnNumber, BookmarksOnlyFile,
    BookmarkGroupsUngrouped, BookmarkGroupsHeader, BookmarkGroupsMenuDone, BookmarkGroupsMenuNextOpen,
    BookmarkGroupsMenuRemoveDone, BookmarkGroupsMenuDelete, NotesTipRemind, NotesTipDue, NotesDialogRemind,
    NotesRemindNone, NotesRemindDate, NotesRemindIssue, NotesRemindMerged, NotesRemindValueHint, TourBarPrevious,
    TourBarNext, TourBarEarlier, TourBarEdit, TourBarRemove, TourBarClose, TourBarPreviousHint, TourBarNextHint,
    TourBarEarlierHint, TourBarEditHint, TourBarRemoveHint, TourBarCloseHint, TourDialogTitle,
    NotesTipLineChanged);

  TAtlasMarksViewTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasMarksViewTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMarksViewTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMarksViewTextId] of string = (
    ('Notiz – %s, Zeile %d',
     'Nur für Sie: Die Notiz steht nicht im Quelltext und in keinem Commit. Strg+Enter speichert.',
     'Speichern',
     'Abbrechen',
     'Löschen',
     'Notiz vom %s',
     '%d Notizen an dieser Zeile',
     'Gehe zu Lesezeichen…',
     'Atlas-Lesezeichen',
     'Lesezeichen – %s, Zeile %d',
     'Name des Lesezeichens:',
     'Setzen',
     'Abbrechen',
     'Filtern: Name, Datei, Methode oder Zeile',
     'Name',
     'Datei',
     'Methode',
     'Zeilenvorschau',
     'nicht gefunden',
     'Noch keine Lesezeichen: „Lesezeichen setzen…“ im Kontextmenü des Editors, im Menü Atlas oder per Tastenkürzel.',
     'Umbenennen',
     'Löschen',
     'Lesezeichen',
     '%d Lesezeichen an dieser Zeile',
     'Lesezeichen %d',
     'Lesezeichen',
     '%d Lesezeichen',
     'Springen: %s',
     'Klick setzt ein Lesezeichen',
     'Nummer vergeben',
     '%d → %s',
     'Namen geben …',
     'Lesezeichen entfernen',
     'Alle Lesezeichen der Datei entfernen',
     'Fenster „Lesezeichen“ öffnen',
     'Gehe zu Zeile …',
     'Gehe zu Zeile',
     'Zeilennummer (1–%d):',
     'Springen',
     'Faltungsakkord Strg+Umschalt+K, %s ließ sich nicht an die IDE weiterreichen.',
     'Nr.',
     'nur diese Datei',
     'Lesezeichen',
     '%s · %d von %d erledigt',
     'Erledigt',
     'Nächstes offenes der Gruppe',
     'Erledigte entfernen',
     'Gruppe löschen…',
     'Erinnerung: %s',
     'Fällig: %s',
     '&Erinnern',
     'Keine Erinnerung',
     'An einem Tag (JJJJ-MM-TT)',
     'Wenn ein Issue geschlossen ist',
     'Wenn ein Branch gemergt ist',
     'Tag, Issue-Kennung oder Branch',
     '◀ Zurück',
     'Weiter ▶',
     'Früher',
     'Text…',
     'Entfernen',
     '✕',
     'Vorheriger Schritt',
     'Nächster Schritt',
     'Diesen Schritt eine Stelle früher stellen',
     'Erklärtext dieses Schritts ändern',
     'Diesen Schritt aus dem Rundgang entfernen',
     'Rundgang beenden (Esc)',
     'Code-Rundgang',
     'Zeile geändert'),
    ('Note – %s, line %d',
     'Only for you: the note is not part of the source and never committed. Ctrl+Enter saves.',
     'Save',
     'Cancel',
     'Delete',
     'Note from %s',
     '%d notes on this line',
     'Go to bookmark…',
     'Atlas bookmarks',
     'Bookmark – %s, line %d',
     'Bookmark name:',
     'Set',
     'Cancel',
     'Filter: name, file, method or line',
     'Name',
     'File',
     'Method',
     'Line preview',
     'not found',
     'No bookmarks yet: use “Set bookmark…” in the editor context menu, the Atlas menu or its shortcut.',
     'Rename',
     'Delete',
     'Bookmark',
     '%d bookmarks on this line',
     'Bookmark %d',
     'Bookmark',
     '%d bookmarks',
     'Go to: %s',
     'Click sets a bookmark',
     'Assign number',
     '%d → %s',
     'Give a name …',
     'Remove bookmark',
     'Remove all bookmarks of the file',
     'Open the “Bookmarks” window',
     'Go to line …',
     'Go to line',
     'Line number (1–%d):',
     'Go',
     'Folding chord Ctrl+Shift+K, %s could not be passed on to the IDE.',
     'No.',
     'this file only',
     'Bookmarks',
     '%s · %d of %d done',
     'Done',
     'Next open in group',
     'Remove done',
     'Delete group…',
     'Reminder: %s',
     'Due: %s',
     '&Remind me',
     'No reminder',
     'On a day (YYYY-MM-DD)',
     'When an issue is closed',
     'When a branch is merged',
     'Day, issue key or branch',
     '◀ Back',
     'Next ▶',
     'Earlier',
     'Text…',
     'Remove',
     '✕',
     'Previous step',
     'Next step',
     'Move this step one place earlier',
     'Change the explanation of this step',
     'Remove this step from the tour',
     'End the tour (Esc)',
     'Code tour',
     'Line changed'));

{ TAtlasMarksViewTexts }

class function TAtlasMarksViewTexts.Text(AId: TAtlasMarksViewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMarksViewTexts.Fmt(AId: TAtlasMarksViewTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
