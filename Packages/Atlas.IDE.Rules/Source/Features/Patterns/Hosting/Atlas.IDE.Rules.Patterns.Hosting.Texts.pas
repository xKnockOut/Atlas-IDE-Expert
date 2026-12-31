/// <summary>Oberflächentexte des Dialogs „Muster in Unterdrückungen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Dialog „Muster in Unterdrückungen“
/// (#2614). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`; Meldungen, Zeilen und der Text des Issues stehen in
/// `Atlas.IDE.Rules.Patterns.Internals.Texts`.</remarks>
unit Atlas.IDE.Rules.Patterns.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesPatternsDialogTextId = (
    Title, Note, GroupsLabel, DetailLabel, Apply, Copy, Report, Close, Empty, Copied, NothingToCopy, NotApplicable);

  TAtlasRulesPatternsDialogStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesPatternsDialogTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesPatternsDialogTextId] of string = (
    ('Muster in Unterdrückungen und Baseline',
     'Atlas fasst die Stellen zusammen, an denen eine Regel immer wieder mit lsp-ignore unterdrückt oder in die ' +
       'Baseline gelegt wurde. Nichts wird geändert oder gesendet, bevor Sie eine der Schaltflächen drücken.',
     'Gruppen (Regel · Fälle · Merkmale)',
     'Einzelheiten und Vorschlag',
     'Übernehmen',
     'Als Issue-Text kopieren',
     'Muster als Fehlalarm melden …',
     'Schließen',
     'Keine Gruppe gefunden.',
     'Issue-Text kopiert. Bitte vor dem Einfügen auf Namen Ihres Projekts prüfen.',
     'Wählen Sie zuerst eine Gruppe.',
     'Dieser Vorschlag lässt sich nicht übernehmen.'),
    ('Patterns in suppressions and baseline',
     'Atlas groups the places where a rule is suppressed with lsp-ignore or put into the baseline again and again. ' +
       'Nothing is changed or sent before you press one of the buttons.',
     'Groups (rule · cases · features)',
     'Details and suggestion',
     'Apply',
     'Copy as issue text',
     'Report the pattern as a false alarm …',
     'Close',
     'No group found.',
     'Issue text copied. Please check it for names of your project before you paste it.',
     'Select a group first.',
     'This suggestion cannot be applied.'));

{ TAtlasRulesPatternsDialogStrings }

class function TAtlasRulesPatternsDialogStrings.Text(AId: TAtlasRulesPatternsDialogTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
