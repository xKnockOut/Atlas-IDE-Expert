/// <summary>Texte des Fensters „Atlas-Lokaler Verlauf“ (#4005) auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung eines Texts; Platzhalter stehen beim Text.</summary>
  TAtlasLocalHistoryTextId = (
    Caption, Compare, Restore, SetMark, RestoreFile, RestoreAll, Refresh, ShowAll, ShowMarks, ShowBuild,
    ShowTests, ShowEdits, ShowOwn, ShowCaption, SearchHint, ColumnTime, ColumnEvent, ColumnFiles, ColumnFile,
    ColumnChange, Today, Yesterday, DayTimeFormat, DateTimeFormat, Baseline, Saved, BuildOk, BuildFailed,
    TestsGreen, TestsRed, BeforeEdit, BeforeVcs, BeforeVcsPlain, BeforeRestore, BeforeRestoreTo, Own, StandOne,
    StandMany, MarkOne, MarkMany, DayOne, DayMany, Folder, FilesHead, FilesHeadPlain, Same, Missing, Created,
    Unknown, Unreadable, Waiting, HintLater, HintCreated, HintUnknown, HintMissing, HintGone, EmptyList,
    EmptyFilter, Loading, Off, NoFolder, NotRead, NotKept, FilesLoading, FilesNone, CompareTitle, CompareSame,
    CompareNotRead, MarkFailed, Preparing, ConfirmTitle, ConfirmHint, ConfirmApply, RestoreAction, Kept,
    SkipCreated, SkipUnknown, SkipUnreadable, SkipUnsaved, SkipEncoding, SkipExcluded, SkipTooLarge, AndMore,
    EntryGone, NothingToRestore, FormsOpen, AskWithoutMark, ChangedMeanwhile, RestoreNotKept, NotApplied, PartlyApplied,
    RestoredFile, RestoredFiles, UndoInEditor, UndoInJournal, UndoInHistory, Keys);

  /// <summary>Texte in der Sprache der Oberfläche.</summary>
  TAtlasLocalHistoryTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasLocalHistoryTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasLocalHistoryTextId; const AArgs: array of const): string; static;
    /// <summary>Anzahl mit Wort: „1 Stand“ mit AOne, sonst „3 Stände“ mit AMany.</summary>
    class function Counted(AOne, AMany: TAtlasLocalHistoryTextId; ACount: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Numbers,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasLocalHistoryTextId] of string = (
    ('Atlas-Lokaler Verlauf',
     'Vergleichen',
     'Zurücknehmen',
     'Marke setzen …',
     'Diese Datei auf den Stand …',
     'Alle Dateien auf den Stand …',
     'Aktualisieren',
     'Alle Ereignisse',
     'Nur Marken',
     'Build',
     'Tests',
     'Umbauten',
     'Eigene Marken',
     'Ereignisse',
     'Datei oder Marke suchen',
     'Zeit',
     'Ereignis',
     'Dateien',
     'Datei',
     'Änderung',
     'heute %s',
     'gestern %s',
     'dd.mm. hh:nn',
     'dd.mm.yyyy hh:nn',
     'Ausgangsstand',
     'gespeichert',
     'Build ok',
     'Build mit Fehlern',
     'Tests grün',
     'Tests rot',
     'vor Atlas-Umbau',
     'vor %s',
     'vor einem Befehl der Versionsverwaltung',
     'vor Rücknahme',
     'vor Rücknahme auf %s',
     'Marke',
     'Stand',
     'Stände',
     'Marke',
     'Marken',
     'Tag',
     'Tage',
     'Ordner %s',
     'Dateien des Stands %s',
     'Dateien des Stands',
     'unverändert',
     'gelöscht',
     'neu',
     'unbekannt',
     'nicht lesbar',
     '…',
     'erst nach diesem Stand geändert',
     'Zu diesem Stand gab es die Datei nicht.',
     'Der Verlauf kennt den damaligen Inhalt nicht.',
     'Die Datei gibt es nicht mehr; „Zurücknehmen“ legt sie wieder an.',
     'Mit diesem Stand gelöscht und seitdem nicht wieder angelegt.',
     'Noch keine Stände für diesen Ordner. Atlas legt beim Speichern einen Stand an und setzt Marken bei Build, ' +
       'Tests, Atlas-Umbauten und vor git pull.',
     'Kein Stand passt zu Auswahl und Suche.',
     'Stände werden gelesen …',
     'Der lokale Verlauf ist abgeschaltet (Tools › Optionen › Atlas › Versionsverwaltung).',
     'Kein gespeichertes Projekt offen. Der lokale Verlauf gehört zum Ordner des Projekts.',
     'Der Verlauf ließ sich nicht lesen (%s).',
     'Atlas konnte den letzten Stand nicht festhalten (%s). Das Speichern in der IDE ist nicht betroffen.',
     'Dateien werden gelesen …',
     'Zu diesem Stand gehört keine Datei, und seitdem hat sich keine geändert.',
     '%s: Stand %s ↔ jetzt',
     '%s: Der Text ist seit dem Stand %s unverändert.',
     '%s: %s',
     'Die Marke ließ sich nicht setzen (%s).',
     'Rücknahme wird vorbereitet …',
     'Auf den Stand %s zurücknehmen',
     'Vorher setzt Atlas die Marke „vor Rücknahme“.',
     'Zurücknehmen',
     'Rücknahme auf den Stand %s',
     'Bleibt, wie es ist (%d): %s.',
     'Seitdem neu, Atlas löscht nichts: %s',
     'Unangetastet, damaliger Inhalt unbekannt: %s',
     'Unangetastet, nicht lesbar: %s',
     'Nur noch im Editor vorhanden, Speichern legt sie wieder an: %s',
     'Unangetastet, die jetzige Kodierung kann den Text nicht aufnehmen: %s',
     'Unangetastet, vom Verlauf ausgenommen: %s',
     'Unangetastet, für den Verlauf inzwischen zu groß (über 8 MB): %s',
     '%s und %d weitere',
     'Diesen Stand gibt es nicht mehr.',
     'Zum Stand %s gibt es nichts zurückzunehmen.',
     'Im Designer offen: %s. Bitte schließen oder als Text anzeigen und noch einmal zurücknehmen.',
     'Die Marke „vor Rücknahme“ ließ sich nicht setzen (%s). Ohne sie steht der jetzige Zustand nicht im ' +
       'Verlauf.'#13#10#13#10'Trotzdem zurücknehmen?',
     'Inzwischen geändert: %s. Atlas hat nichts zurückgenommen; bitte noch einmal auslösen.',
     'Der Verlauf konnte den jetzigen Inhalt nicht festhalten (gesperrt oder kein Text): %s. Atlas hat nichts ' +
       'zurückgenommen.',
     'Nicht zurückgenommen: %s',
     'Nur teilweise zurückgenommen (%d von %d Dateien): %s',
     '%s ist auf dem Stand %s.',
     '%d Dateien sind auf dem Stand %s.',
     'Rückgängig mit Strg+Z im Editor.',
     'Rückgängig mit „Letzte Atlas-Änderung zurücknehmen“.',
     'Rückgängig über die Marke „vor Rücknahme“.',
     'Enter: Vergleich · Strg+Z: zurücknehmen · Strg+M: Marke'),
    ('Atlas local history',
     'Compare',
     'Restore',
     'Set mark …',
     'This file to the selected version …',
     'All files to the selected version …',
     'Refresh',
     'All events',
     'Marks only',
     'Build',
     'Tests',
     'Refactorings',
     'Own marks',
     'Events',
     'Search for a file or mark',
     'Time',
     'Event',
     'Files',
     'File',
     'Change',
     'today %s',
     'yesterday %s',
     'mmm d, hh:nn',
     'mmm d, yyyy hh:nn',
     'baseline',
     'saved',
     'Build ok',
     'Build with errors',
     'Tests passed',
     'Tests failed',
     'before Atlas refactoring',
     'before %s',
     'before a version control command',
     'before restore',
     'before restore to %s',
     'Mark',
     'version',
     'versions',
     'mark',
     'marks',
     'day',
     'days',
     'Folder %s',
     'Files of %s',
     'Files of the selected version',
     'unchanged',
     'deleted',
     'new',
     'unknown',
     'not readable',
     '…',
     'changed only after this version',
     'The file did not exist in this version.',
     'The history does not know the content at that time.',
     'The file no longer exists; “Restore” creates it again.',
     'Deleted with this version and not created again since.',
     'No versions for this folder yet. Atlas records a version when you save and sets marks for builds, tests, ' +
       'Atlas refactorings and before git pull.',
     'No version matches filter and search.',
     'Reading the history …',
     'Local history is switched off (Tools › Options › Atlas › Version control).',
     'No saved project is open. Local history belongs to the folder of the project.',
     'The history could not be read (%s).',
     'Atlas could not record the last version (%s). Saving in the IDE is not affected.',
     'Reading the files …',
     'No file belongs to this version, and none has changed since.',
     '%s: %s ↔ now',
     '%s: The text is unchanged since %s.',
     '%s: %s',
     'The mark could not be set (%s).',
     'Preparing the restore …',
     'Restore to %s',
     'Atlas sets the mark “before restore” first.',
     'Restore',
     'Restore to %s',
     'Left as it is (%d): %s.',
     'New since then, Atlas deletes nothing: %s',
     'Left alone, content at that time unknown: %s',
     'Left alone, not readable: %s',
     'Exists only in the editor, saving creates it again: %s',
     'Left alone, the current encoding cannot hold the text: %s',
     'Left alone, excluded from the history: %s',
     'Left alone, now too large for the history (over 8 MB): %s',
     '%s and %d more',
     'This version no longer exists.',
     'There is nothing to restore to %s.',
     'Open in the designer: %s. Please close or view as text and restore again.',
     'The mark “before restore” could not be set (%s). Without it, the history does not hold the current ' +
       'state.'#13#10#13#10'Restore anyway?',
     'Changed in the meantime: %s. Atlas restored nothing; please start again.',
     'The history could not keep the current content (locked or not text): %s. Atlas restored nothing.',
     'Not restored: %s',
     'Only partly restored (%d of %d files): %s',
     '%s is at %s.',
     '%d files are at %s.',
     'Undo with Ctrl+Z in the editor.',
     'Undo with “Undo last Atlas change”.',
     'Undo with the mark “before restore”.',
     'Enter: compare · Ctrl+Z: restore · Ctrl+M: mark'));

{ TAtlasLocalHistoryTexts }

class function TAtlasLocalHistoryTexts.Text(AId: TAtlasLocalHistoryTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasLocalHistoryTexts.Fmt(AId: TAtlasLocalHistoryTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasLocalHistoryTexts.Counted(AOne, AMany: TAtlasLocalHistoryTextId; ACount: Integer): string;
begin
  Result := TTextNumbers.Counted(ACount, Text(AOne), Text(AMany));
end;

end.
