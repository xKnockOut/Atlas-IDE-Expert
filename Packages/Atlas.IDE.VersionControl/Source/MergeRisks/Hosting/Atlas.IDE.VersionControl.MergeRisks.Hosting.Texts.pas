/// <summary>Ansichtstexte der Merge-Risiken auf Deutsch und Englisch.</summary>
/// <remarks>
/// Ansichtstexte der Merge-Risiken (#3637) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Texte mit einer Zahl nehmen immer Hauptbranch und Zahl
/// (%0:s, %1:d); Atlas.IDE.VersionControl.MergeRisks.Hosting.Captions setzt sie zu Sätzen zusammen.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung je Text.</summary>
  TAtlasMergeRisksTextId = (
    RiskOne, RiskMany, AlsoRiskOne, AlsoRiskMany, ShortRiskOne, ShortRiskMany, ConflictOne, ConflictMany,
    ShortConflictOne, ShortConflictMany, Unchecked, ShortUnchecked, PartlyChecked, ShortPartlyChecked, ReasonNames,
    ReasonPartial, ReasonOldGit, ReasonServerMissing, ReasonTimedOut, ReasonFailed, StaleNote, Running, Busy, CleanOne,
    CleanMany, NoWorkingCopy, Detached, NoMainBranch, OnMainBranch, TargetFailed, Merging, Merged, UpToDate,
    LocalChanges, Unsaved, Moved, OtherBranch, Rejected, Unfinished, MergeFailed, ButtonShow, ButtonMerge, ButtonClose,
    HintShow, HintMerge, HintClose, ResultsTitle, ResultsConflicts, ResultsCommit);

  /// <summary>Texte der Merge-Risiken, deutsch und englisch.</summary>
  TAtlasMergeRisksTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasMergeRisksTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasMergeRisksTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMergeRisksTextId] of string = (
    ('Nach dem Zusammenführen mit %0:s passt 1 Stelle nicht mehr',
     'Nach dem Zusammenführen mit %0:s passen %1:d Stellen nicht mehr',
     '1 weitere Stelle passt nach dem Zusammenführen nicht mehr',
     '%1:d weitere Stellen passen nach dem Zusammenführen nicht mehr',
     '1 Stelle passt nicht mehr',
     '%1:d Stellen passen nicht mehr',
     '1 Datei hat Textkonflikte mit %0:s',
     '%1:d Dateien haben Textkonflikte mit %0:s',
     '1 Datei mit Textkonflikt',
     '%1:d Dateien mit Textkonflikten',
     'Merge-Risiken mit %s nicht geprüft: %s',
     'Merge-Risiken nicht geprüft.',
     'Merge-Risiken mit %s nicht vollständig geprüft: %s',
     'Merge-Risiken nicht vollständig geprüft.',
     'Der Symbolindex kennt die RTL nicht, geprüft sind nur Textkonflikte.',
     'Zu viele Units sind betroffen, einen Teil hat Atlas ausgelassen.',
     'Dafür braucht Atlas Git ab 2.38.',
     'AtlasServer.exe nicht gefunden.',
     'Die Prüfung hat zu lange gedauert.',
     'Der Server hat keinen Bericht geliefert.',
     'Der Abruf vom Server ist gescheitert, es gilt der letzte Stand.',
     'Merge-Risiken mit %s werden geprüft …',
     'Merge-Risiken: Eine Prüfung oder ein Zusammenführen läuft schon.',
     '%s passt zu %s (1 Unit geprüft).',
     '%s passt zu %s (%d Units geprüft).',
     'Merge-Risiken: Das Projekt liegt in keiner Arbeitskopie von Git.',
     'Merge-Risiken: Es ist kein Branch ausgecheckt.',
     'Merge-Risiken: Den Hauptbranch gibt es weder lokal noch auf dem Server.',
     'Merge-Risiken: %s ist selbst der Hauptbranch, es gibt nichts zusammenzuführen.',
     'Merge-Risiken: Der Stand von Git ist nicht lesbar.',
     '%s wird in %s zusammengeführt …',
     '%s in %s zusammengeführt.',
     '%1:s enthält %0:s schon.',
     'Nicht zusammengeführt: Die Arbeitskopie hat geänderte Dateien oder einen offenen Merge. Bitte zuerst einchecken oder beiseitelegen.',
     'Nicht zusammengeführt: Im Editor gibt es ungespeicherte Dateien. Bitte zuerst speichern.',
     'Noch nicht zusammengeführt: Inzwischen gibt es andere Commits oder einen anderen Branch. Atlas beginnt neu.',
     'Nicht zusammengeführt: %s ist nicht mehr ausgecheckt.',
     'Git hat das Zusammenführen abgelehnt (Konflikt, Hook oder unversionierte Datei im Weg). Die Arbeitskopie ist wie vorher.',
     'Das Zusammenführen ist gescheitert und ließ sich nicht vollständig zurücknehmen. Bitte die Arbeitskopie mit „git status“ prüfen.',
     'Nicht zusammengeführt: Der Stand von Git ist nicht lesbar.',
     'Anzeigen',
     'Trotzdem zusammenführen',
     '✕',
     'Stellen und Textkonflikte im Ergebnisfenster zeigen',
     'Hauptbranch jetzt in den ausgecheckten Branch zusammenführen',
     'Leiste schließen, ohne zusammenzuführen',
     'Merge-Risiken mit %s',
     'Textkonflikte',
     '%s · Commit %s „%s“'),
    ('After merging %0:s, 1 place no longer fits',
     'After merging %0:s, %1:d places no longer fit',
     '1 more place no longer fits after merging',
     '%1:d more places no longer fit after merging',
     '1 place no longer fits',
     '%1:d places no longer fit',
     '1 file has text conflicts with %0:s',
     '%1:d files have text conflicts with %0:s',
     '1 file with a text conflict',
     '%1:d files with text conflicts',
     'Merge risks with %s not checked: %s',
     'Merge risks not checked.',
     'Merge risks with %s not fully checked: %s',
     'Merge risks not fully checked.',
     'The symbol index does not know the RTL, only text conflicts are checked.',
     'Too many units are affected, Atlas left some of them out.',
     'Atlas needs Git 2.38 or later for this.',
     'AtlasServer.exe not found.',
     'The check took too long.',
     'The server did not deliver a report.',
     'Fetching from the server failed, the last known state applies.',
     'Checking merge risks with %s …',
     'Merge risks: a check or a merge is already running.',
     '%s fits %s (1 unit checked).',
     '%s fits %s (%d units checked).',
     'Merge risks: the project is not in a Git working copy.',
     'Merge risks: no branch is checked out.',
     'Merge risks: the main branch exists neither locally nor on the server.',
     'Merge risks: %s is the main branch itself, there is nothing to merge.',
     'Merge risks: the state of Git cannot be read.',
     'Merging %s into %s …',
     'Merged %s into %s.',
     '%1:s already contains %0:s.',
     'Not merged: the working copy has changed files or an open merge. Please commit or stash first.',
     'Not merged: there are unsaved files in the editor. Please save first.',
     'Not merged yet: by now there are other commits or another branch. Atlas starts over.',
     'Not merged: %s is no longer checked out.',
     'Git rejected the merge (conflict, hook or unversioned file in the way). The working copy is as before.',
     'The merge failed and could not be undone completely. Please check the working copy with “git status”.',
     'Not merged: the state of Git cannot be read.',
     'Show',
     'Merge anyway',
     '✕',
     'Show places and text conflicts in the results window',
     'Merge the main branch into the checked out branch now',
     'Close the bar without merging',
     'Merge risks with %s',
     'Text conflicts',
     '%s · commit %s “%s”'));

{ TAtlasMergeRisksTexts }

class function TAtlasMergeRisksTexts.Text(AId: TAtlasMergeRisksTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasMergeRisksTexts.Fmt(AId: TAtlasMergeRisksTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
