/// <summary>Texte der Abschnitte des Moduls Prüfregeln im Optionsdialog auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Rules.Settings.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesPageTextId = (
    BaselineUpdate, DfmPropertyRules, FixBulk, FixCompilerBulk, RulesGlobalNote, RulesProfilesNode,
    RulesProfilesText, BaselineDelete, BaselineDeleteConfirm, BaselineUpdateButton, SuppressionsRefresh,
    SuppressionsTitle, RulesProjectButton, RulesGlobalButton, BaselineTitle, OwnershipHints,
    OwnershipHintsOnlyProblems, RulesPreview, ReportFalseAlarm, SuppressionPatterns, Patterns, BaselineView,
    BaselineViewButton, RuleFromExample, BaselineNone);

  TAtlasRulesPageStrings = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasRulesPageTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesPageTextId] of string = (
    ('Befehl „Baseline des Projekts aktualisieren“ in der Befehlspalette',
     'Befehle „Eigenschaftsregeln anwenden“ in der Befehlspalette',
     'Sammelkorrektur im Fenster Atlas-Prüfung („Alle sicheren Treffer korrigieren …“)',
     'Sichere Korrekturen für Compilermeldungen im Fenster Atlas-Prüfung (Glühbirne, „Alle sicheren ' +
       'Compilerkorrekturen anwenden …“)',
     'Die Prüfregeln stehen im Projekt (atlas.json) und für alle Projekte in settings.json, je Gruppe mit ' +
       'Hauptschalter; atlas.json übersteuert je Regel.',
     'Profile und Baseline',
     'Profil, eigene Profile, Mindestkonfidenz und die Regeln des Projekts stehen in atlas.json des aktiven ' +
       'Projekts. Die Baseline hält bekannte Befunde fest, damit nur neue gemeldet werden.',
     'Baseline löschen',
     'Baseline des aktiven Projekts löschen? Danach meldet Atlas wieder alle Treffer.',
     'Baseline neu erzeugen',
     'Auswerten',
     'Unterdrückungen (lsp-ignore) je Regel',
     'Projekt-Prüfregeln bearbeiten …',
     'Globale Prüfregeln bearbeiten …',
     'Baseline (atlas-baseline.json des aktiven Projekts)',
     'Marke „Wer gibt das frei?“ an jedem Create',
     'Nur Problemfälle zeigen',
     'Folgen prüfen im Regel-Editor („Folgen prüfen …“ vor dem Einschalten einer Regel)',
     '„Fehlalarm melden …“ im Fenster Atlas-Prüfung und im Befund-Hover',
     '„Muster erkennen …“ in Unterdrückungen und Baseline',
     'Muster erkennen …',
     'Fenster „Atlas-Baseline“ (Abbauplan und Verlauf der Baseline)',
     'Baseline-Ansicht öffnen …',
     'Regel daraus … (Kontextmenü des Editors und Befehlspalette)',
     'Keine Baseline im aktiven Projekt'),
    ('Command "Update project baseline" in the command palette',
     'Commands “Apply property rules” in the command palette',
     'Bulk fix in the Atlas check window ("Fix all safe findings …")',
     'Safe fixes for compiler messages in the Atlas check window (light bulb, "Apply all safe compiler fixes …")',
     'Rules are set per project (atlas.json) and for all projects (settings.json), with a master switch per group; ' +
       'atlas.json overrides per rule.',
     'Profiles and baseline',
     'Profile, custom profiles, minimum confidence and the project''s rules live in the active project''s ' +
       'atlas.json. The baseline records known findings so that only new ones are reported.',
     'Delete baseline',
     'Delete the baseline of the active project? Atlas then reports all findings again.',
     'Regenerate baseline',
     'Analyze',
     'Suppressions (lsp-ignore) per rule',
     'Edit project rules …',
     'Edit global rules …',
     'Baseline (atlas-baseline.json of the active project)',
     '“Who frees this?” mark on every Create',
     'Show problem cases only',
     'Check consequences in the rule editor ("Check consequences …" before enabling a rule)',
     '“Report false alarm …” in the Atlas check window and in the finding hover',
     '“Detect patterns …” in suppressions and baseline',
     'Detect patterns …',
     '“Atlas baseline” window (reduction plan and history of the baseline)',
     'Open baseline view …',
     'Rule from code … (editor context menu and command palette)',
     'No baseline in the active project'));

{ TAtlasRulesPageStrings }

class function TAtlasRulesPageStrings.Text(AId: TAtlasRulesPageTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
