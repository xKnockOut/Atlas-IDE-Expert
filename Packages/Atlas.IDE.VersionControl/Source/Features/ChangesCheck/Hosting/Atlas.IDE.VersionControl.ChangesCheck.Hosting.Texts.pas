/// <summary>Texte zur Prüfung der Änderungen (#2585): Statuszeile, Ergebnisliste, Hinweis und Meldungen auf Deutsch und
/// Englisch.</summary>
/// <remarks>Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung eines Texts; Platzhalter stehen beim Text.</summary>
  TAtlasChangesCheckTextId = (
    StatusWaitServer, StatusWaitIndex, StatusStart, StatusRunning, StatusClean, StatusFindingOne, StatusFindingMany,
    FileOne, FileMany, FindingNone, FindingOne, FindingMany, SeverityError, SeverityWarning, SeverityInfo,
    SeverityHint, ResultsTitle, ResultsLines, ResultsWidened, ResultsDeleted, NoticeTitle, NoticeText, NoticeShow,
    NoWorkingCopy, NoServer, IndexLoading, Failed, FailedUnknown, NoChanges, NothingChecked, ChangedMeanwhile,
    Cancelled);

  /// <summary>Texte in der Sprache der Oberfläche.</summary>
  TAtlasChangesCheckTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasChangesCheckTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasChangesCheckTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasChangesCheckTextId] of string = (
    ('Änderungen prüfen: wartet auf den Atlas-Server',
     'Änderungen prüfen: wartet auf den Index',
     'Änderungen werden geprüft …',
     'Änderungen werden geprüft: %d von %d',
     '✓ Änderungen sauber',
     '%d Befund in Änderungen',
     '%d Befunde in Änderungen',
     '%d Datei',
     '%d Dateien',
     'keine Befunde',
     '%d Befund',
     '%d Befunde',
     'Fehler',
     'Warnung',
     'Info',
     'Hinweis',
     'Änderungen geprüft: %s, %s',
     '%s (nur geänderte Zeilen)',
     'Projektdatei geändert: Die Kommandozeile prüft zusätzlich alle Units (%s)',
     '%s (gelöscht)',
     'Änderungen vor dem Commit',
     'Atlas meldet %s in %s.',
     'Anzeigen',
     'Atlas: Änderungen nicht geprüft, weil das Projekt in keiner Arbeitskopie von Git oder SVN liegt.',
     'Atlas: Änderungen nicht geprüft, weil der Atlas-Server nicht läuft.',
     'Atlas: Änderungen nicht geprüft, weil der Index noch lädt.',
     'Atlas: Änderungen nicht geprüft: %s',
     'Atlas: Änderungen nicht geprüft, weil der Atlas-Server keine brauchbare Antwort geliefert hat.',
     'Atlas: Es gibt keine Änderungen zu prüfen.',
     'Atlas: Unter den Änderungen ist keine Datei, die Atlas prüft.',
     'Atlas: Während der Prüfung haben sich Dateien geändert; das Ergebnis gilt nicht für den jetzigen Stand.',
     'Atlas: Prüfung der Änderungen abgebrochen.'),
    ('Check changes: waiting for the Atlas server',
     'Check changes: waiting for the index',
     'Checking changes …',
     'Checking changes: %d of %d',
     '✓ Changes clean',
     '%d finding in changes',
     '%d findings in changes',
     '%d file',
     '%d files',
     'no findings',
     '%d finding',
     '%d findings',
     'Error',
     'Warning',
     'Info',
     'Hint',
     'Changes checked: %s, %s',
     '%s (changed lines only)',
     'Project file changed: The command line also checks all units (%s)',
     '%s (deleted)',
     'Changes before the commit',
     'Atlas reports %s in %s.',
     'Show',
     'Atlas: Changes not checked because the project is not in a Git or SVN working copy.',
     'Atlas: Changes not checked because the Atlas server is not running.',
     'Atlas: Changes not checked because the index is still loading.',
     'Atlas: Changes not checked: %s',
     'Atlas: Changes not checked because the Atlas server did not return a usable answer.',
     'Atlas: There are no changes to check.',
     'Atlas: None of the changed files is one that Atlas checks.',
     'Atlas: Files changed during the check; the result does not apply to the current state.',
     'Atlas: Check of the changes cancelled.'));

{ TAtlasChangesCheckTexts }

class function TAtlasChangesCheckTexts.Text(AId: TAtlasChangesCheckTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasChangesCheckTexts.Fmt(AId: TAtlasChangesCheckTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
