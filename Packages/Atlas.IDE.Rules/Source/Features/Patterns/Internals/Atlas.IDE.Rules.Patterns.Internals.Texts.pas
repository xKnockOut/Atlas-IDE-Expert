/// <summary>Oberflächentexte zu „Muster in Unterdrückungen“ (Meldungen, Zeilen, Einzelheiten, Issue) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): „Muster in Unterdrückungen“ (#2614),
/// Meldungen, die Zeilen der Liste, die Einzelheiten und der Text des Issues; die Texte des Dialogs stehen in
/// `Atlas.IDE.Rules.Patterns.Hosting.Texts`. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest
/// sie neu. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.Patterns.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesPatternsTextId = (
    // Meldungsansicht und Übernehmen.
    MessageRunning, MessageFailed, MessageNoAnswer, ApplyNotApplicable, ApplyNoProject, ApplyFailed, ApplyDone,
    // Zeile über der Liste und Zeilen der Liste.
    Summary, SummaryNone, GroupLine,
    // Einzelheiten.
    DetailRule, DetailCases, DetailFeatures, DetailSuggestion, DetailExamples, DetailWholeFile,
    // Text des Issues.
    IssueTitle, IssueCases, IssueFeatures, IssueSuggestion, IssueQuestion,
    // Vorbelegung des Dialogs „Fehlalarm melden“.
    ReportReason);

  TAtlasRulesPatternsStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesPatternsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesPatternsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesPatternsTextId] of string = (
    ('Muster in Unterdrückungen werden ausgewertet …',
     'Muster in Unterdrückungen: %s',
     'der Server hat keine Auswertung geliefert',
     'Dieser Vorschlag lässt sich nicht übernehmen: Die Regel hat die Option nicht. Der Issue-Text beschreibt ihn.',
     'Kein Projekt geöffnet: atlas.json lässt sich nicht ändern.',
     'Die Datei %s ließ sich nicht schreiben.',
     'Übernommen: %s der Regel %s in %s.',
     '%d Regeln mit Mustern in %d Dateien (Gruppen ab %d Fällen).',
     'Keine Gruppe ab %d Fällen in %d Dateien.',
     '%s · %d · %s',
     'Regel: %s',
     'Fälle: %d (%d Unterdrückungen, %d in der Baseline)',
     'Merkmale: %s',
     'Vorschlag: %s',
     'Beispiele:',
     '(ganze Datei)',
     'Muster in Unterdrückungen: %s',
     '%d Stellen (%d `lsp-ignore`, %d in der Baseline) haben dieselben Merkmale: %s',
     'Merkmale',
     'Vorschlag von Atlas',
     'Was sollte die Regel an diesen Stellen anders machen?',
     'Muster in %d Unterdrückungen und Baseline-Einträgen der Regel %s: %s.'),
    ('Evaluating the patterns in suppressions …',
     'Patterns in suppressions: %s',
     'the server returned no evaluation',
     'This suggestion cannot be applied: the rule does not have the option. The issue text describes it.',
     'No project open: atlas.json cannot be changed.',
     'The file %s could not be written.',
     'Applied: %s of the rule %s in %s.',
     '%d rules with patterns in %d files (groups from %d cases).',
     'No group from %d cases in %d files.',
     '%s · %d · %s',
     'Rule: %s',
     'Cases: %d (%d suppressions, %d in the baseline)',
     'Features: %s',
     'Suggestion: %s',
     'Examples:',
     '(whole file)',
     'Patterns in suppressions: %s',
     '%d places (%d `lsp-ignore`, %d in the baseline) share the same features: %s',
     'Features',
     'Atlas suggestion',
     'What should the rule do differently at these places?',
     'Patterns in %d suppressions and baseline entries of the rule %s: %s.'));

{ TAtlasRulesPatternsStrings }

class function TAtlasRulesPatternsStrings.Text(AId: TAtlasRulesPatternsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesPatternsStrings.Fmt(AId: TAtlasRulesPatternsTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
