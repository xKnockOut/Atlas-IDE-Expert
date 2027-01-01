/// <summary>Texte der Shell des Moduls Versionsverwaltung auf Deutsch und Englisch (#1905): Befehls- und
/// Fensternamen, Marken des lokalen Verlaufs.</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasVcsShellTextId = (
    VcsBranchCommand, VcsBranchesCommand, VcsCommitMessageCommand, VcsCommitRefineCommand, VcsCommitSplitCommand,
    VcsCompareCommand, VcsLocalHistoryMarkCommand, VcsLocalHistoryMarkTitle, VcsLocalHistoryMarkName,
    VcsLocalHistoryMarkSet, VcsLocalHistoryMarkFailed, VcsLocalHistoryNoFolder, VcsWorkingCopiesCommand,
    VcsCheckMergeRisksCommand, VcsMergeMainBranchCommand, ModuleName, CompareFormCommand, LineBaseCommand,
    ShelveCommand, ShelfCommand, SaveSessionCommand, RestoreSessionCommand, InlineDiffCommand, RevertCommand,
    StageCommand, VcsNextConflictCommand, VcsConflictFilesCommand, VcsLocalHistoryCommand, VcsLocalHistoryWindow,
    VcsBranchesWindow, VcsCheckChangesCommand, VcsCommitSplitWindow, VcsCompareWindow);

  TAtlasVcsShellTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasVcsShellTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasVcsShellTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasVcsShellTextId] of string = (
    ('Branch anlegen …',
     'Branches anzeigen',
     'Commit-Nachricht vorschlagen',
     'Commit-Nachricht mit KI-Assistent verfeinern …',
     'Änderungen in Commits aufteilen',
     'Mit HEAD vergleichen (nach Methoden)',
     'Marke setzen …',
     'Lokaler Verlauf: Marke setzen',
     'Name der Marke:',
     'Lokaler Verlauf: Marke „%s“ gesetzt.',
     'Lokaler Verlauf: Marke „%s“ nicht gesetzt (%s).',
     'Lokaler Verlauf: Kein gespeichertes Projekt offen, eine Marke braucht den Ordner eines Projekts.',
     'Arbeitskopien …',
     'Merge-Risiken prüfen',
     'Hauptbranch zusammenführen',
     'Versionsverwaltung',
     'Formular vergleichen …',
     'Änderungsmarken vergleichen mit: %s …',
     'Block beiseitelegen',
     'Beiseitegelegte Blöcke',
     'Sitzung des Branchs speichern',
     'Sitzung des Branchs wiederherstellen',
     'Block auf- oder zuklappen (Inline-Diff)',
     'Block zurücksetzen',
     'Block stagen',
     'Nächster Merge-Konflikt',
     'Merge-Konflikte …',
     'Lokalen Verlauf anzeigen',
     'Lokaler Verlauf',
     'Branches',
     'Änderungen prüfen',
     'Commits aufteilen',
     'Vergleich nach Methoden'),
    ('Create branch …',
     'Show branches',
     'Suggest commit message',
     'Refine commit message with the AI assistant …',
     'Split changes into commits',
     'Compare with HEAD (by method)',
     'Set mark …',
     'Local history: Set mark',
     'Name of the mark:',
     'Local history: Mark “%s” set.',
     'Local history: Mark “%s” not set (%s).',
     'Local history: No saved project is open; a mark needs the folder of a project.',
     'Working copies …',
     'Check merge risks',
     'Merge main branch',
     'Version control',
     'Compare form …',
     'Compare change marks with: %s …',
     'Set block aside',
     'Blocks set aside',
     'Save branch session',
     'Restore branch session',
     'Expand or collapse block (inline diff)',
     'Revert block',
     'Stage block',
     'Next merge conflict',
     'Merge conflicts …',
     'Show local history',
     'Local history',
     'Branches',
     'Check changes',
     'Split into commits',
     'Compare by method'));

{ TAtlasVcsShellTexts }

class function TAtlasVcsShellTexts.Text(AId: TAtlasVcsShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasVcsShellTexts.Fmt(AId: TAtlasVcsShellTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
