/// <summary>Texte zum Vorschlag der Commit-Nachricht (#2587): Meldungen und Dialog „Commit-Nachricht verfeinern“ auf
/// Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.CommitMessage.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennung eines Texts; Platzhalter stehen beim Text.</summary>
  TAtlasCommitMessageTextId = (
    NoProject, NoServer, NoVcs, Failed, NoChanges, Filled, Copied, FieldUsed, NoAi, RefineTitle, RefineDraft,
    RefineResult, RefineNote, RefineRun, RefineAccept, RefineRunning, RefineEmpty, RefineCancelled, RefineNotReady,
    RefineFailed);

  /// <summary>Texte in der Sprache der Oberfläche.</summary>
  TAtlasCommitMessageTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasCommitMessageTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasCommitMessageTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasCommitMessageTextId] of string = (
    ('Atlas: Das aktive Projekt liegt in keiner Arbeitskopie von Git oder SVN.',
     'Atlas: Kein Vorschlag, weil der Atlas-Server nicht läuft.',
     'Atlas: Kein Vorschlag für die Commit-Nachricht: %s',
     'Atlas: Der Server hat keinen Vorschlag für die Commit-Nachricht geliefert.',
     'Atlas: Es gibt keine Änderungen an Symbolen, Einstellungen oder Tests für eine Commit-Nachricht.',
     'Atlas: Commit-Nachricht in den Commit-Dialog eingetragen.',
     'Atlas: Commit-Nachricht in die Zwischenablage kopiert.',
     'Atlas: Im Commit-Dialog steht schon Text. Die Commit-Nachricht liegt in der Zwischenablage.',
     'Atlas: Kein KI-Anbieter eingerichtet (Tools › Optionen › Atlas › KI-Assistenten).',
     'Commit-Nachricht verfeinern',
     'Vorlage',
     'Verfeinert',
     '„Verfeinern“ schickt die Vorlage an %s. Sie wird erst mit „Übernehmen“ ersetzt.',
     'Verfeinern',
     'Übernehmen',
     'Wird verfeinert …',
     'Der Anbieter hat keinen Text geliefert.',
     'Die Anfrage wurde abgebrochen.',
     'Der KI-Anbieter ist nicht mehr eingerichtet.',
     'Der KI-Anbieter meldet: %s'),
    ('Atlas: The active project is not in a Git or SVN working copy.',
     'Atlas: No suggestion because the Atlas server is not running.',
     'Atlas: No suggestion for the commit message: %s',
     'Atlas: The server did not return a suggestion for the commit message.',
     'Atlas: There are no changes to symbols, settings or tests for a commit message.',
     'Atlas: Commit message entered into the commit dialog.',
     'Atlas: Commit message copied to the clipboard.',
     'Atlas: The commit dialog already contains text. The commit message is on the clipboard.',
     'Atlas: No AI provider is set up (Tools › Options › Atlas › AI assistants).',
     'Refine commit message',
     'Draft',
     'Refined',
     '“Refine” sends the draft to %s. It is only replaced when you click “Apply”.',
     'Refine',
     'Apply',
     'Refining …',
     'The provider returned no text.',
     'The request was cancelled.',
     'The AI provider is no longer set up.',
     'The AI provider reports: %s'));

{ TAtlasCommitMessageTexts }

class function TAtlasCommitMessageTexts.Text(AId: TAtlasCommitMessageTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasCommitMessageTexts.Fmt(AId: TAtlasCommitMessageTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
