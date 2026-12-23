/// <summary>Ansichtstexte der Änderungsmarken und der Zeilenhistorie auf Deutsch und Englisch.</summary>
/// <remarks>
/// Ansichtstexte der Änderungsmarken und Zeilenhistorie (#507, #1905) auf Deutsch und Englisch. Die Sprache
/// bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasVcsLineChangesTextId = (
    ChangeOldTitle, ChangeRevert, ChangeRevertAction, ChangeMoreLines, BlameJustNow, BlameMinutes, BlameHours,
    BlameYesterday, BlameDays, BlameMonth, BlameMonths, BlameYear, BlameYears, BlameUncommitted, BlameUnsaved,
    BlameLine, BlameCommitTitle, BlameCommitText, BlameMergeSkipped,
    
ChangeBaseTitle, BaseWorkingCopy, BaseUpstream, BaseOtherBranch,
    BaseBranch, BasePointOf, BasePoint, BaseMissing, BaseDialogTitle, BaseDialogKind, BaseDialogBranch,
    BaseDialogScope, BaseDialogOk, BaseDialogCancel, ChangeShelve, NoChangeHere, CompareRunning,
    ChangeStage, StageNotHere, StageUpToDate, StageUnencodable, StageMixed, StageFailed,
    InlineTitle, InlinePrevious, InlineNext, InlineClose, CompareUnit);

  TAtlasVcsLineChangesTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasVcsLineChangesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasVcsLineChangesTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasVcsLineChangesTextId] of string = (
    ('Stand im Repository',
     'Zurücksetzen',
     'Änderung zurücksetzen',
     '… %d weitere Zeilen',
     'gerade eben',
     'vor %d Min.',
     'vor %d Std.',
     'gestern',
     'vor %d Tagen',
     'vor 1 Monat',
     'vor %d Monaten',
     'vor 1 Jahr',
     'vor %d Jahren',
     'Noch nicht übernommen',
     'Noch nicht gespeichert',
     '%s, %s · %s',
     'Commit %s',
     'Autor: %s'#10'Datum: %s'#10#10'%s',
     'Merge %s übersprungen',
     'Stand: %s',
     'Letzter Stand der Arbeitskopie (%s)',
     'Neuester Stand im Repository (%s)',
     'Anderer Branch',
     'Branch „%s“',
     'Abzweigpunkt von „%s“',
     'Abzweigpunkt vom Hauptbranch',
     'Die Vergleichsbasis „%s“ gibt es nicht oder der Server antwortet nicht. Die Änderungsmarken vergleichen mit der ' +
       'Arbeitskopie.',
     'Vergleichsbasis der Änderungsmarken',
     'Vergleichen mit:',
     'Branch:',
     'Gilt für die geöffnete Projektgruppe. Die Vorgabe für alle anderen steht in den Einstellungen.',
     'Übernehmen',
     'Abbrechen',
     'Beiseitelegen',
     'An der Cursorzeile gibt es keinen geänderten Block.',
     'Der Vergleich mit dem jetzigen Text läuft noch. Bitte gleich noch einmal versuchen.',
     'Block stagen',
     'Blöcke lassen sich nur unter Git stagen, solange die Änderungsmarken mit der Arbeitskopie vergleichen.',
     'Der Block steht schon im Staging-Bereich.',
     'Der Block enthält Zeichen, die die Kodierung der Datei nicht kennt. Der Staging-Bereich ist unverändert.',
     'Der Staging-Bereich enthält an dieser Stelle mehr als diesen Block. Er ist unverändert.',
     'Git hat den Block nicht in den Staging-Bereich aufgenommen. Der Staging-Bereich ist unverändert.',
     'Block %d von %d',
     'Vorige ↑',
     'Nächste ↓',
     'Schließen',
     'Nach Methoden vergleichen'),
    ('Version in the repository',
     'Revert',
     'Revert change',
     '… %d more lines',
     'just now',
     '%d min. ago',
     '%d hr. ago',
     'yesterday',
     '%d days ago',
     '1 month ago',
     '%d months ago',
     '1 year ago',
     '%d years ago',
     'Not committed yet',
     'Not saved yet',
     '%s, %s · %s',
     'Commit %s',
     'Author: %s'#10'Date: %s'#10#10'%s',
     'Merge %s skipped',
     'Version: %s',
     'Last version of the working copy (%s)',
     'Latest version in the repository (%s)',
     'Other branch',
     'Branch "%s"',
     'Branch point from "%s"',
     'Branch point from the main branch',
     'The comparison base "%s" does not exist or the server does not answer. The change marks compare with the ' +
       'working copy.',
     'Comparison base of the change marks',
     'Compare with:',
     'Branch:',
     'Applies to the open project group. The default for all others is in the options.',
     'Apply',
     'Cancel',
     'Set aside',
     'There is no changed block at the cursor line.',
     'The comparison with the current text is still running. Please try again in a moment.',
     'Stage block',
     'Blocks can only be staged with Git while the change marks compare with the working copy.',
     'The block is already in the staging area.',
     'The block contains characters that the encoding of the file does not have. The staging area is unchanged.',
     'The staging area has more than this block at this place. The staging area is unchanged.',
     'Git did not add the block to the staging area. The staging area is unchanged.',
     'Block %d of %d',
     'Previous ↑',
     'Next ↓',
     'Close',
     'Compare by method'));

{ TAtlasVcsLineChangesTexts }

class function TAtlasVcsLineChangesTexts.Text(AId: TAtlasVcsLineChangesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasVcsLineChangesTexts.Fmt(AId: TAtlasVcsLineChangesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
