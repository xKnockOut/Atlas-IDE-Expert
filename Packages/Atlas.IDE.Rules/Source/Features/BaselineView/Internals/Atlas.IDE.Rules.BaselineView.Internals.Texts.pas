/// <summary>Oberflächentexte der Ansicht „Baseline“ (Meldungen, Zeilen, Aufwand, Aufgaben, Verlauf) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Ansicht „Baseline“ (#2606), die Meldungen,
/// die Zeilen der Tabelle, die Schätzung des Aufwands, der Text für Aufgaben und der Verlauf; die Texte des Fensters
/// stehen in `Atlas.IDE.Rules.BaselineView.Hosting.Texts`. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder
/// Aufruf liest sie neu. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.BaselineView.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesBaselineViewTextId = (
    // Meldungen beim Auswerten, Beheben und Bereinigen.
    MessageRunning, MessageFailed, MessageNoAnswer, MessageNoProject, MessageNoBaseline, MessageNothingToFix,
    MessageFixed, MessagePruned, MessageNothingToPrune, MessageCreated, MessageNoSource,
    // Kopfzeile und Zeilen der Tabelle.
    Summary, SummaryAbsent, SummaryCompiler, NameNoRoutine, NameAbsent, EffortSafe, EffortChoice, EffortNone,
    EffortMostly, EffortNoHits, FilesOfRule,
    // Einzelheiten unter der Tabelle.
    DetailRule, DetailFile, DetailRoutine, DetailAbsent, DetailEstimate,
    // Text für Aufgaben.
    TasksTitle, TasksLine, TasksRoot, TasksNone, SuggestSafe, SuggestChoice, SuggestNone, SuggestMixed,
    // Verlauf.
    HistoryNone, HistoryTotal, HistoryTotalOnly, HistoryRule, HistoryBiggest);

  TAtlasRulesBaselineViewStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesBaselineViewTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesBaselineViewTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesBaselineViewTextId] of string = (
    ('Baseline wird ausgewertet …',
     'Baseline: %s',
     'der Server hat keine Auswertung geliefert',
     'Kein Projekt geöffnet: Die Baseline lässt sich nicht auswerten.',
     'Für dieses Projekt gibt es keine Baseline. Mit „Baseline anlegen“ nimmt Atlas die heutigen Treffer hinein.',
     'Nichts automatisch Behebbares in der Auswahl.',
     'Baseline: behoben und entfernt: %d (vorher %d, jetzt %d).',
     'Baseline: Einträge ohne Treffer entfernt: %d.',
     'Keine Einträge ohne Treffer.',
     'Baseline angelegt: %s',
     'Die Korrektur steht nicht zur Verfügung: Der Server läuft nicht oder die Sammelkorrektur ist ausgeschaltet.',
     'Einträge: %d · Regeln: %d · Dateien: %d · davon automatisch behebbar: %d',
     ' · ohne Treffer: %d',
     ' · Compilermeldungen: %d (nicht Teil der Ansicht)',
     '(ganze Datei)',
     '%s (kein Treffer mehr)',
     'sichere Korrektur',
     'Korrektur mit Auswahl',
     'keine Korrektur',
     'überwiegend %s',
     '–',
     '%d',
     '%s: Einträge: %d, Dateien: %d, ohne Treffer: %d. Schätzung: sichere Korrektur %d, Korrektur mit Auswahl %d, '
       + 'keine Korrektur %d.',
     '%s: Einträge der Regel %s: %d.',
     '%s in %s: Einträge: %d, erster Treffer in Zeile %d.',
     '%s: Einträge der Regel %s ohne Treffer: %d (Code geändert, Regel abgeschaltet oder Datei weg); „Einträge '
       + 'ohne Treffer entfernen“ nimmt sie heraus.',
     'Das ist eine Schätzung nach dem, was --fix tun würde, kein Versprechen.',
     'Baseline abbauen (Einträge: %d, Regeln: %d)',
     '- [ ] `%s` in %s: Einträge %d, Dateien %d, davon automatisch behebbar %d. %s',
     '(Projektordner)',
     'Alle Einträge der Baseline passen zu keinem Treffer mehr.',
     'Vorschlag: „Alle automatischen beheben“, danach prüfen und die Baseline wird kleiner.',
     'Vorschlag: Die Korrektur mit Auswahl je Stelle ansehen, nicht blind übernehmen.',
     'Vorschlag: von Hand beheben oder die Regel für diese Stellen anpassen.',
     'Vorschlag: zuerst „Alle automatischen beheben“, den Rest von Hand.',
     'Noch kein Messpunkt mit Baseline im Projektverlauf.',
     '%s · Build %d · Einträge: %d',
     '%s · Build %d · nur die Gesamtzahl: %d',
     '%s · Build %d · %s: %d',
     '%s · Build %d · Einträge: %d, größte Regeln: %s'),
    ('Evaluating the baseline …',
     'Baseline: %s',
     'the server returned no evaluation',
     'No project open: the baseline cannot be evaluated.',
     'This project has no baseline. “Create baseline” records today’s findings.',
     'Nothing in the selection that can be fixed automatically.',
     'Baseline: fixed and removed: %d (before %d, now %d).',
     'Baseline: entries without a finding removed: %d.',
     'No entries without a finding.',
     'Baseline created: %s',
     'The fix is not available: the server is not running or the bulk fix is switched off.',
     'Entries: %d · rules: %d · files: %d · fixable automatically: %d',
     ' · without a finding: %d',
     ' · compiler messages: %d (not part of the view)',
     '(whole file)',
     '%s (no finding any more)',
     'safe fix',
     'fix with a choice',
     'no fix',
     'mostly %s',
     '–',
     '%d',
     '%s: entries: %d, files: %d, without a finding: %d. Estimate: safe fix %d, fix with a choice %d, '
       + 'no fix %d.',
     '%s: entries of the rule %s: %d.',
     '%s in %s: entries: %d, first finding at line %d.',
     '%s: entries of the rule %s without a finding: %d (code changed, rule switched off or file gone); '
       + '“Remove entries without a finding” takes them out.',
     'This is an estimate of what --fix would do, not a promise.',
     'Reduce the baseline (entries: %d, rules: %d)',
     '- [ ] `%s` in %s: entries %d, files %d, fixable automatically %d. %s',
     '(project folder)',
     'All entries of the baseline match no finding any more.',
     'Suggestion: “Fix all automatic”, then review; the baseline gets smaller.',
     'Suggestion: look at the fix with a choice at each place, do not accept it blindly.',
     'Suggestion: fix by hand or adjust the rule for these places.',
     'Suggestion: “Fix all automatic” first, the rest by hand.',
     'No measurement with a baseline in the project history yet.',
     '%s · build %d · entries: %d',
     '%s · build %d · total only: %d',
     '%s · build %d · %s: %d',
     '%s · build %d · entries: %d, biggest rules: %s'));

{ TAtlasRulesBaselineViewStrings }

class function TAtlasRulesBaselineViewStrings.Text(AId: TAtlasRulesBaselineViewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesBaselineViewStrings.Fmt(AId: TAtlasRulesBaselineViewTextId;
  const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
