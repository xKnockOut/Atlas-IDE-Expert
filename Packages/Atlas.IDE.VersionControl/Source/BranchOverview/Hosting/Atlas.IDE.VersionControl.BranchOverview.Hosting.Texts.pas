/// <summary>Ansichtstexte des Fensters „Atlas-Branches“ und des Dialogs „Branches löschen“ auf Deutsch und
/// Englisch.</summary>
/// <remarks>Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung eines Texts; Platzhalter stehen beim Text.</summary>
  TAtlasBranchOverviewTextId = (
    Caption, Switch, DeleteMerged, DeleteSelected, Refresh, BaseCaption, BaseHint, FilterCaption, FilterAll,
    FilterLocal, FilterRemote, FilterMerged, SearchHint, ColumnBranch, ColumnState, ColumnAhead, ColumnBehind,
    ColumnCommit, ColumnAuthor, ColumnIssue, StateCurrent, StateMain, StateMerged, StateEquivalent, StateUnmerged,
    StateUnused, StatePending, StateUnknown, StateGone, StateWorktree, BranchOne, BranchMany, StatusGit, StatusSvn,
    StatusNoBase, StatusPendingOne, StatusPending, Keys, Loading, Empty, EmptyFiltered, NoVcs, NoFolder, NoTool,
    ListFailed, ReasonTool, ReasonLogin, ReasonTimeout, ReasonRejected, BlockCurrent, BlockMain, BlockWorktree,
    BlockUnmerged, BlockUnknown, BlockName, MenuSwitch, MenuDelete, MenuCopy, MenuRestore, DeleteTitle, DeleteNone,
    DeleteOne, DeleteMany, DeleteOneServer, DeleteManyServer, DeleteRemote, DeleteForced, DeleteMessage,
    DeleteMessageDefault, DeleteMessageUnused, DeleteMessageHint, DeleteRestore, DeleteSvnNote, DeleteRun,
    SwitchAskOne, SwitchAsk, SwitchAskUnknown, SwitchUnsaved, SwitchDone, SwitchFailed, Deleted, DeleteFailed,
    DeleteChanged, RestoreFailed, RestoreMissing);

  /// <summary>Texte des Fensters in der Sprache der Oberfläche.</summary>
  TAtlasBranchOverviewTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasBranchOverviewTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBranchOverviewTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBranchOverviewTextId] of string = (
    ('Atlas-Branches',
     'Umschalten',
     'Gemergte löschen …',
     'Auswahl löschen …',
     'Aktualisieren',
     'Basis',
     'Mit diesem Branch werden alle anderen verglichen.',
     'Anzeige',
     'Alle Branches',
     'Nur lokale',
     'Nur entfernte',
     'Nur gemergte',
     'Branch, Autor oder Issue suchen',
     'Branch',
     'Stand',
     'Voraus',
     'Zurück',
     'Letzter Commit',
     'Autor',
     'Issue',
     'aktueller Branch',
     'Hauptbranch',
     'gemergt',
     'gleichwertig enthalten',
     '%d nicht gemergt',
     'ohne eigene Commits',
     'wird ermittelt …',
     'nicht ermittelt',
     'auf dem Server gelöscht',
     'ausgecheckt in %s',
     '1 Branch',
     '%d Branches',
     '%s (Git) · %s · %d gemergt · %d gleichwertig',
     '%s (SVN) · ^/%s · %s · %d gemergt',
     '%s · kein Hauptbranch erkannt, unter „Basis“ einen Branch wählen',
     '%s · 1 wird ermittelt …',
     '%s · %d werden ermittelt …',
     'Enter: umschalten · Entf: Auswahl löschen · Strg+G: gemergte löschen · F5: aktualisieren',
     'Branches werden gelesen …',
     'Neben dem Hauptbranch gibt es keine Branches.',
     'Kein Branch passt zu Anzeige und Suche.',
     'Das aktive Projekt liegt in keiner Arbeitskopie von Git oder SVN.',
     'Der Ort der Branches im Repository ist nicht erkennbar. Er steht unter Tools › Optionen › Atlas › ' +
       'Versionsverwaltung.',
     '%s wurde nicht gefunden. Der Pfad steht unter Tools › Optionen › Atlas › Versionsverwaltung.',
     'Die Branches lassen sich nicht lesen: %s.',
     'Programm nicht gefunden',
     'Anmeldung am Server nötig',
     'Zeitlimit abgelaufen',
     '%s hat es abgelehnt',
     'Der aktuelle Branch lässt sich nicht löschen.',
     'Hauptbranch und Basis lassen sich nicht löschen.',
     'Der Branch ist in einem anderen Ordner ausgecheckt.',
     'Der Branch hat Commits, die in der Basis fehlen.',
     'Der Stand gegenüber der Basis ist nicht ermittelt.',
     'Der Name des Branchs enthält Zeichen, die Atlas nicht an die Befehlszeile gibt.',
     'Umschalten',
     'Löschen …',
     'Namen kopieren',
     'Wiederherstellungsliste öffnen',
     'Branches löschen',
     'So wird kein Branch gelöscht:',
     '1 Branch wird gelöscht:',
     '%d Branches werden gelöscht:',
     '1 Branch wird auf dem Server gelöscht:',
     '%d Branches werden auf dem Server gelöscht:',
     'Entfernte auch (%d): ändert den Server',
     'Auch mit git branch -D (%d): Inhalt steckt in der Basis, Commits nicht im aktuellen Branch',
     'Nachricht',
     'Branch {name} gemergt, gelöscht',
     'Branch {name} gelöscht',
     '{name} steht für den Namen des Branchs.',
     'Die letzten Stände kommen vorher in eine Wiederherstellungsliste; dort steht je Branch der Befehl, ' +
       'der ihn zurückholt.',
     'Branches, die ohne Merge-Verfolgung übernommen wurden, gelten als nicht gemergt und fehlen hier.',
     'Löschen',
     'Auf %s umschalten? Eine geänderte Datei der Arbeitskopie wandert mit.',
     'Auf %s umschalten? %d geänderte Dateien der Arbeitskopie wandern mit.',
     'Auf %s umschalten? Ob die Arbeitskopie geänderte Dateien hat, ließ sich nicht feststellen.',
     'Atlas: nicht umgeschaltet, denn im Editor gibt es ungespeicherte Dateien. Bitte zuerst speichern.',
     'Atlas: auf %s umgeschaltet.',
     'Atlas: Umschalten auf %s gescheitert: %s.',
     'Atlas: %s gelöscht. Wiederherstellungsliste: %s',
     'Atlas: %s gelöscht, %d nicht (%s): %s. Wiederherstellungsliste: %s',
     'Atlas: Nicht gelöscht, weil seit dem Einlesen geändert oder auf dem Server noch nicht gemergt: %s',
     'Atlas: nichts gelöscht, denn die Wiederherstellungsliste lässt sich nicht schreiben: %s',
     'Atlas: Es gibt noch keine Wiederherstellungsliste. Sie entsteht, wenn Atlas zum ersten Mal Branches löscht.'),
    ('Atlas Branches',
     'Switch',
     'Delete merged …',
     'Delete selected …',
     'Refresh',
     'Base',
     'All other branches are compared with this one.',
     'Show',
     'All branches',
     'Local only',
     'Remote only',
     'Merged only',
     'Search branch, author or issue',
     'Branch',
     'State',
     'Ahead',
     'Behind',
     'Last commit',
     'Author',
     'Issue',
     'current branch',
     'main branch',
     'merged',
     'same content in base',
     '%d not merged',
     'no commits of its own',
     'checking …',
     'not available',
     'deleted on the server',
     'checked out in %s',
     '1 branch',
     '%d branches',
     '%s (Git) · %s · %d merged · %d equivalent',
     '%s (SVN) · ^/%s · %s · %d merged',
     '%s · no main branch found, choose one under “Base”',
     '%s · checking 1 …',
     '%s · checking %d …',
     'Enter: switch · Del: delete selected · Ctrl+G: delete merged · F5: refresh',
     'Reading branches …',
     'There are no branches besides the main branch.',
     'No branch matches the filter and search.',
     'The active project is not in a Git or SVN working copy.',
     'The location of the branches in the repository is unknown. Set it under Tools › Options › Atlas › ' +
       'Version control.',
     '%s was not found. Set its path under Tools › Options › Atlas › Version control.',
     'The branches cannot be read: %s.',
     'program not found',
     'the server requires a login',
     'timed out',
     '%s rejected it',
     'The current branch cannot be deleted.',
     'The main branch and the base cannot be deleted.',
     'The branch is checked out in another folder.',
     'The branch has commits that are missing in the base.',
     'The state compared with the base is unknown.',
     'The branch name contains characters that Atlas does not pass to the command line.',
     'Switch',
     'Delete …',
     'Copy name',
     'Open restore list',
     'Delete branches',
     'No branch will be deleted like this:',
     '1 branch will be deleted:',
     '%d branches will be deleted:',
     '1 branch will be deleted on the server:',
     '%d branches will be deleted on the server:',
     'Remote ones too (%d): changes the server',
     'Also with git branch -D (%d): content is in the base, commits are not in the current branch',
     'Message',
     'Branch {name} merged, deleted',
     'Branch {name} deleted',
     '{name} is replaced by the branch name.',
     'The last states are saved to a restore list first; it holds the command that brings each branch back.',
     'Branches merged without merge tracking count as not merged and are missing here.',
     'Delete',
     'Switch to %s? One changed file of the working copy moves along.',
     'Switch to %s? %d changed files of the working copy move along.',
     'Switch to %s? It could not be determined whether the working copy has changed files.',
     'Atlas: not switched because there are unsaved files in the editor. Please save first.',
     'Atlas: switched to %s.',
     'Atlas: switching to %s failed: %s.',
     'Atlas: %s deleted. Restore list: %s',
     'Atlas: %s deleted, %d not (%s): %s. Restore list: %s',
     'Atlas: Not deleted because changed since reading or not yet merged on the server: %s',
     'Atlas: nothing deleted because the restore list cannot be written: %s',
     'Atlas: there is no restore list yet. It is created when Atlas deletes branches for the first time.'));

{ TAtlasBranchOverviewTexts }

class function TAtlasBranchOverviewTexts.Text(AId: TAtlasBranchOverviewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBranchOverviewTexts.Fmt(AId: TAtlasBranchOverviewTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
