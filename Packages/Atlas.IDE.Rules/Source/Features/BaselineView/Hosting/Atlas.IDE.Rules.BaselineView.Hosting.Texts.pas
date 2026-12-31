/// <summary>Oberflächentexte des Fensters „Atlas-Baseline“ (Beschriftungen, Spalten, Kontextmenü) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): das Fenster „Atlas-Baseline“ (#2606),
/// Beschriftungen, Spalten und Kontextmenü; die Zeilen der Tabelle und die Meldungen stehen in
/// `Atlas.IDE.Rules.BaselineView.Internals.Texts`. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf
/// liest sie neu. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.BaselineView.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasBaselineWindowTextId = (
    // Fenstertitel und Leiste.
    Caption, Refresh, ProjectCaption, ExpandAll, CollapseAll, FixAll, Prune, Tasks, CreateBaseline,
    // Tabelle und Reiter.
    ColName, ColEntries, ColFixable, ColFiles, ColEffort, TabPlan, TabHistory,
    // Kontextmenü, Hinweise und Statuszeile.
    MenuOpen, MenuToggle, MenuFixRule, MenuTasksRule, FixAllHint, TasksCopied, StatusEmpty, HistoryRuleCaption,
    HistoryTotalCaption,
    // Namen der Teile in „Leiste anpassen“.
    BarProject, BarExpand, BarActions);

  TAtlasBaselineWindowStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasBaselineWindowTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBaselineWindowTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBaselineWindowTextId] of string = (
    ('Atlas-Baseline',
     'Aktualisieren',
     'Projekt:',
     'Alle aufklappen',
     'Alle zuklappen',
     'Alle automatischen beheben',
     'Einträge ohne Treffer entfernen',
     'Als Aufgaben aufteilen',
     'Baseline anlegen',
     'Regel / Datei / Routine',
     'Einträge',
     'Automatisch behebbar',
     'Dateien',
     'Geschätzter Aufwand (Schätzung)',
     'Abbauplan',
     'Verlauf',
     'Springen',
     'Auf- oder zuklappen',
     'Automatische Korrekturen dieser Regel beheben',
     'Aufgaben dieser Regel kopieren',
     'Zeigt die Vorschau der Sammelkorrektur; danach wird die Baseline um genau diese Einträge kleiner. Ohne '
       + 'Auswahl gilt es für alle Regeln, sonst für die Regeln der gewählten Zeilen.',
     'Aufgaben in die Zwischenablage kopiert.',
     'Keine Baseline-Einträge.',
     'Verlauf der Regel %s',
     'Verlauf der Gesamtzahl',
     'Projekt',
     'Auf- und Zuklappen',
     'Aktionen'),
    ('Atlas Baseline',
     'Refresh',
     'Project:',
     'Expand all',
     'Collapse all',
     'Fix all automatic',
     'Remove entries without a finding',
     'Split into tasks',
     'Create baseline',
     'Rule / file / routine',
     'Entries',
     'Fixable automatically',
     'Files',
     'Estimated effort (estimate)',
     'Reduction plan',
     'History',
     'Go to',
     'Expand or collapse',
     'Fix the automatic fixes of this rule',
     'Copy the tasks of this rule',
     'Shows the preview of the bulk fix; afterwards the baseline gets smaller by exactly those entries. Without a '
       + 'selection it applies to all rules, otherwise to the rules of the selected rows.',
     'Tasks copied to the clipboard.',
     'No baseline entries.',
     'History of the rule %s',
     'History of the total',
     'Project',
     'Expand and collapse',
     'Actions'));

{ TAtlasBaselineWindowStrings }

class function TAtlasBaselineWindowStrings.Text(AId: TAtlasBaselineWindowTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBaselineWindowStrings.Fmt(AId: TAtlasBaselineWindowTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
