/// <summary>Texte des Fensters „Atlas-Commits aufteilen“ (#2589) auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung eines Texts; Platzhalter stehen beim Text.</summary>
  TAtlasCommitSplitTextId = (
    Caption, ApplyNone, ApplyOne, ApplyMany, ApplyListOne, ApplyListMany, Undo, MoveTo, NewGroup, Propose, Skip,
    Skipped, MenuOpen, MenuRename, MenuUp, MenuDown, BlockOne, BlockMany, FileOne, FileMany, CommitOne, CommitMany,
    ListOne, ListMany, CommitNumber, ListNumber, WholeFile, WasNamed, NeedLater, NeedEarlier, NeedSkipped, MoreNames,
    WarnLater, WarnSkipped, SvnHint, Created, CreatedLists, LeftOut, NeedFolder, Undone, Stale, StaleKept, Unsaved,
    Loading, LoadingFiles, LoadingSymbols, LoadingMessages, StopLoading, Stopped, Applying, Undoing,
    Empty, NoVcs, NoServer, NoProposal, Failed, RecalcFailed, Creating, ProblemChanged,
    ProblemChangedFile, ProblemBusy, ProblemNoCommit, ProblemRejected, ProblemHook, ProblemNotRestored,
    ProblemHeadMoved, ProblemInterrupted, ProblemNotLatest, ProblemPublished, ProblemIndexChanged, ProblemNothing,
    ProblemUndo, ProblemUndoStopped, RestoredAll, RestoredCommits, FilesChanged, BackupIn, NotInBackup, ReasonTool,
    ReasonTimeout, ReasonFailed, Remaining, Keys, MessageCaption, MessageOf, LinesOf);

  /// <summary>Texte in der Sprache der Oberfläche.</summary>
  TAtlasCommitSplitTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasCommitSplitTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasCommitSplitTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasCommitSplitTextId] of string = (
    ('Atlas-Commits aufteilen',
     'Commits anlegen',
     '1 Commit anlegen',
     '%d Commits anlegen',
     '1 Änderungsliste anlegen',
     '%d Änderungslisten anlegen',
     'Rückgängig',
     'Verschieben nach',
     'Neue Gruppe',
     'Neu vorschlagen',
     'Nicht aufnehmen',
     'Nicht aufgenommen',
     'Im Editor öffnen',
     'Umbenennen',
     'Nach oben',
     'Nach unten',
     '1 Block',
     '%d Blöcke',
     '1 Datei',
     '%d Dateien',
     '1 Commit',
     '%d Commits',
     '1 Änderungsliste',
     '%d Änderungslisten',
     'Commit %d',
     'Liste %d',
     'ganze Datei',
     'bisher %s',
     '⚠ verwendet %s, eingeführt erst in %s',
     'verwendet %s aus %s (Reihenfolge passt)',
     '⚠ verwendet %s aus nicht aufgenommenen Blöcken',
     '%s und %d weitere',
     '%s verwendet Bezeichner, die erst danach kommen, und ließe sich allein nicht bauen.',
     '%s verwendet Bezeichner aus nicht aufgenommenen Blöcken und ließe sich allein nicht bauen.',
     'Subversion teilt nur ganze Dateien auf: Eine Datei kommt mit allen Blöcken in die erste Liste, die einen ' +
       'davon enthält.',
     '%s angelegt. Rückgängig geht, solange kein weiterer Commit dazukommt und keiner davon übertragen ist.',
     '%s angelegt. Rückgängig entfernt sie wieder; die Dateien bleiben, wie sie sind.',
     'Außen vor: %s, nicht versioniert oder schon in einer eigenen Änderungsliste.',
     'In keine Liste kommen: %s. Dateien aus neuen, verschobenen oder gelöschten Ordnern überträgt „svn commit“ nur ' +
       'mit dem Ordner als Pfad, fehlende Dateien erst nach „svn delete“.',
     'Das Aufteilen ist zurückgenommen.',
     'Die Dateien haben sich geändert; der Vorschlag ist neu.',
     'Die Dateien haben sich geändert. Diese Aufteilung bleibt stehen, weil sie von Hand geändert ist; „Neu ' +
       'vorschlagen“ liest die Dateien neu ein und ersetzt sie.',
     'Im Editor sind Dateien ungespeichert; ihre Änderungen fehlen in der Aufteilung.',
     'Änderungen werden gelesen und gruppiert …',
     'Änderungen werden gelesen … %d von %d Dateien',
     'Blöcke werden ihren Routinen zugeordnet … %d von %d Dateien',
     'Nachrichten werden gebildet … %d von %d Dateien',
     'Abbrechen',
     'Abgebrochen. „Neu vorschlagen“ beginnt von vorn.',
     'Wird angelegt …',
     'Wird zurückgenommen …',
     'Es gibt keine nicht übertragenen Änderungen.',
     'Das aktive Projekt liegt in keiner Arbeitskopie von Git oder SVN.',
     'Kein Vorschlag, weil der Atlas-Server nicht läuft.',
     'Kein Vorschlag: %s',
     'Der Server hat keine Aufteilung geliefert. „Neu vorschlagen“ fragt noch einmal.',
     'Nachrichten und Abhängigkeiten ließen sich nicht neu rechnen.',
     'Das Anlegen',
     'Die Dateien haben sich seit dem Vorschlag geändert; es wurde nichts angelegt. „Neu vorschlagen“ liest sie neu ' +
       'ein.',
     '%s hat sich seit dem Vorschlag geändert; es wurde nichts angelegt. „Neu vorschlagen“ liest die Dateien neu ' +
       'ein.',
     'In der Arbeitskopie läuft ein Merge, Rebase oder anderer Vorgang; es wurde nichts geändert.',
     'Das Repository hat noch keinen Commit; bitte den ersten selbst anlegen.',
     '%s wurde abgelehnt (%s).',
     'Ein Hook hat den Inhalt von %s geändert.',
     '%s wurde abgelehnt (%s), und der alte Stand ließ sich nicht wiederherstellen. „Rückgängig“ versucht es noch ' +
       'einmal.',
     'Beim Anlegen kam ein fremder Commit dazu, oder der Branch hat gewechselt. Atlas hat deshalb aufgehört und ' +
       'nichts zurückgenommen; Commits und Index bitte prüfen.',
     'Das letzte Aufteilen wurde unterbrochen. „Rückgängig“ stellt den Stand davor wieder her.',
     'Rückgängig geht nicht mehr: Seit dem Aufteilen gibt es einen neueren Commit.',
     'Rückgängig geht nicht mehr: Mindestens ein Commit ist schon übertragen.',
     'Rückgängig geht nicht: Seit dem Aufteilen wurde etwas ausgewählt (git add).',
     'Es gibt nichts zurückzunehmen.',
     'Das Zurücknehmen wurde abgelehnt; es hat sich nichts geändert.',
     'Das Zurücknehmen brach ab (%s). „Rückgängig“ setzt es fort.',
     'Es ist alles wieder wie vorher.',
     'Commits und Index sind wieder wie vorher.',
     'Seitdem geändert: %s.',
     'Der Stand davor liegt unter %s.',
     'Dort fehlt, weil git es nicht lesen konnte: %s.',
     '%s wurde nicht gefunden (Tools › Optionen › Atlas › Versionsverwaltung).',
     '%s hat nicht rechtzeitig geantwortet.',
     '%s hat den Aufruf abgelehnt.',
     '%s übrig',
     'Enter: im Editor öffnen · F2: umbenennen · Strg+↑/↓: Reihenfolge · Ziehen oder Strg+M: verschieben · Entf: ' +
       'nicht aufnehmen',
     'Nachricht',
     'Nachricht zu %s',
     'Zeilen von %s'),
    ('Atlas Split Commits',
     'Create commits',
     'Create 1 commit',
     'Create %d commits',
     'Create 1 changelist',
     'Create %d changelists',
     'Undo',
     'Move to',
     'New group',
     'Suggest again',
     'Do not include',
     'Not included',
     'Open in editor',
     'Rename',
     'Move up',
     'Move down',
     '1 block',
     '%d blocks',
     '1 file',
     '%d files',
     '1 commit',
     '%d commits',
     '1 changelist',
     '%d changelists',
     'Commit %d',
     'List %d',
     'whole file',
     'was %s',
     '⚠ uses %s, introduced only in %s',
     'uses %s from %s (order is fine)',
     '⚠ uses %s from blocks that are not included',
     '%s and %d more',
     '%s uses identifiers that only come later and would not build on its own.',
     '%s uses identifiers from blocks that are not included and would not build on its own.',
     'Subversion only splits whole files: a file goes with all its blocks into the first list that contains one of ' +
       'them.',
     '%s created. Undo works as long as no further commit is added and none of them is pushed.',
     '%s created. Undo removes them again; the files stay as they are.',
     'Left out: %s, unversioned or already in a changelist of their own.',
     'Not in any list: %s. “svn commit” takes files from new, moved or deleted folders only with the folder as path, ' +
       'missing files only after “svn delete”.',
     'The split has been undone.',
     'The files have changed; this is a new suggestion.',
     'The files have changed. This split stays because it was edited by hand; “Suggest again” reads the files again ' +
       'and replaces it.',
     'There are unsaved files in the editor; their changes are missing from the split.',
     'Reading and grouping changes …',
     'Reading changes … %d of %d files',
     'Assigning blocks to their routines … %d of %d files',
     'Building messages … %d of %d files',
     'Cancel',
     'Cancelled. “Suggest again” starts over.',
     'Creating …',
     'Undoing …',
     'There are no uncommitted changes.',
     'The active project is not in a Git or SVN working copy.',
     'No suggestion because the Atlas server is not running.',
     'No suggestion: %s',
     'The server did not return a split. “Suggest again” asks once more.',
     'Messages and dependencies could not be recalculated.',
     'Creating them',
     'The files have changed since the suggestion; nothing was created. “Suggest again” reads them again.',
     '%s has changed since the suggestion; nothing was created. “Suggest again” reads the files again.',
     'A merge, rebase or another operation is in progress in the working copy; nothing was changed.',
     'The repository has no commit yet; please create the first one yourself.',
     '%s was rejected (%s).',
     'A hook changed the content of %s.',
     '%s was rejected (%s), and the previous state could not be restored. “Undo” tries again.',
     'Someone else’s commit was added while creating, or the branch was switched. Atlas therefore stopped and undid ' +
       'nothing; please check the commits and the index.',
     'The last split was interrupted. “Undo” restores the state before it.',
     'Undo is no longer possible: there is a newer commit since the split.',
     'Undo is no longer possible: at least one commit has already been pushed.',
     'Undo is not possible: something has been staged since the split (git add).',
     'There is nothing to undo.',
     'Undo was rejected; nothing has changed.',
     'Undo stopped (%s). “Undo” continues it.',
     'Everything is back to how it was.',
     'Commits and index are back to how they were.',
     'Changed since then: %s.',
     'The previous state is kept in %s.',
     'Missing there because git could not read it: %s.',
     '%s was not found (Tools › Options › Atlas › Version control).',
     '%s did not answer in time.',
     '%s rejected the call.',
     '%s left',
     'Enter: open in editor · F2: rename · Ctrl+↑/↓: order · Drag or Ctrl+M: move · Del: do not include',
     'Message',
     'Message of %s',
     'Lines of %s'));

{ TAtlasCommitSplitTexts }

class function TAtlasCommitSplitTexts.Text(AId: TAtlasCommitSplitTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasCommitSplitTexts.Fmt(AId: TAtlasCommitSplitTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
