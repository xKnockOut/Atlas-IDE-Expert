/// <summary>Oberflächentexte des Moduls Prüfregeln (Befehle, Abschnitte im Optionsdialog) auf Deutsch und
/// Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Befehle und Abschnitte im Optionsdialog.
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesShellTextId = (
    BaselineUpdateCommand, DfmRulesFormCommand, DfmRulesProjectCommand, DfmRulesGroupCommand,
    CompilerBaselineCommand, SettingsBaselineUpdate, SettingsDfmPropertyRules, SettingsFixBulk,
    SettingsFixCompilerBulk, RulesGlobalNote,
    RulesProfilesNode, RulesProfilesText, ServerPageBaselineDelete, ServerPageBaselineDeleteConfirm,
    ServerPageBaselineUpdate, ServerPageSuppressionsRefresh, ServerPageSuppressionsTitle, RulesProjectButton,
    RulesGlobalButton, ServerPageBaselineTitle, RulesGalleryCustomRule, RulesGalleryCustomRuleHint,
    SettingsOwnershipHints, SettingsOwnershipHintsOnlyProblems, ModuleName, SettingsRulesPreview,
    SettingsReportFalseAlarm, SettingsSuppressionPatterns, ServerPagePatterns, BaselineViewCommand, BaselineViewMenu,
    SettingsBaselineView, ServerPageBaselineView, RuleFromExampleCommand, RuleFromExampleHint, SettingsRuleFromExample);

  TAtlasRulesShellStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesShellTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesShellTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesShellTextId] of string = (
    ('Baseline des Projekts aktualisieren',
     'Eigenschaftsregeln anwenden: Formular',
     'Eigenschaftsregeln anwenden: Projekt',
     'Eigenschaftsregeln anwenden: Projektgruppe',
     'Aktuelle Compilermeldungen in die Basislinie',
     'Befehl „Baseline des Projekts aktualisieren“ in der Befehlspalette',
     'Befehle „Eigenschaftsregeln anwenden“ in der Befehlspalette',
     'Sammelkorrektur im Fenster Atlas-Prüfung („Alle sicheren Treffer korrigieren …“)',
     'Sichere Korrekturen für Compilermeldungen im Fenster Atlas-Prüfung (Glühbirne, „Alle sicheren Compilerkorrekturen anwenden …“)',
     'Die Prüfregeln stehen im Projekt (atlas.json) und für alle Projekte in settings.json, je Gruppe mit Hauptschalter; atlas.json übersteuert je Regel.',
     'Profile und Baseline',
     'Profil, eigene Profile, Mindestkonfidenz und die Regeln des Projekts stehen in atlas.json des aktiven Projekts. Die Baseline hält bekannte Befunde fest, damit nur neue gemeldet werden.',
     'Baseline löschen',
     'Baseline des aktiven Projekts löschen? Danach meldet Atlas wieder alle Treffer.',
     'Baseline neu erzeugen',
     'Auswerten',
     'Unterdrückungen (lsp-ignore) je Regel',
     'Projekt-Prüfregeln bearbeiten …',
     'Globale Prüfregeln bearbeiten …',
     'Baseline (atlas-baseline.json des aktiven Projekts)',
     'Eigene Prüfregel …',
     'Legt in der Projektdatei atlas.json eine neue Schichtregel an (Prüfregel forbidden-uses: welche Units ' +
     'welche anderen nicht verwenden dürfen) und öffnet den Regel-Editor dazu.',
     'Marke „Wer gibt das frei?“ an jedem Create',
     'Nur Problemfälle zeigen',
     'Prüfregeln',
     'Folgen prüfen im Regel-Editor („Folgen prüfen …“ vor dem Einschalten einer Regel)',
     '„Fehlalarm melden …“ im Fenster Atlas-Prüfung und im Befund-Hover',
     '„Muster erkennen …“ in Unterdrückungen und Baseline',
     'Muster erkennen …',
     'Baseline-Ansicht öffnen',
     'Atlas-Baseline',
     'Fenster „Atlas-Baseline“ (Abbauplan und Verlauf der Baseline)',
     'Baseline-Ansicht öffnen …',
     'Regel daraus …',
     'Macht aus dem Symbol oder der uses-Klausel unter dem Cursor einen Eintrag für forbidden-symbol bzw. ' +
     'forbidden-uses in atlas.json; der Dialog zeigt vorher, wie viele Treffer er im Projekt hätte.',
     'Regel daraus … (Kontextmenü des Editors und Befehlspalette)'),
    ('Update project baseline',
     'Apply property rules: form',
     'Apply property rules: project',
     'Apply property rules: project group',
     'Add current compiler messages to the baseline',
     'Command "Update project baseline" in the command palette',
     'Commands “Apply property rules” in the command palette',
     'Bulk fix in the Atlas check window ("Fix all safe findings …")',
     'Safe fixes for compiler messages in the Atlas check window (light bulb, "Apply all safe compiler fixes …")',
     'Rules are set per project (atlas.json) and for all projects (settings.json), with a master switch per group; atlas.json overrides per rule.',
     'Profiles and baseline',
     'Profile, custom profiles, minimum confidence and the project''s rules live in the active project''s atlas.json. The baseline records known findings so that only new ones are reported.',
     'Delete baseline',
     'Delete the baseline of the active project? Atlas then reports all findings again.',
     'Regenerate baseline',
     'Analyze',
     'Suppressions (lsp-ignore) per rule',
     'Edit project rules …',
     'Edit global rules …',
     'Baseline (atlas-baseline.json of the active project)',
     'Custom rule…',
     'Creates a new layer rule in the project file atlas.json (rule forbidden-uses: which units must not use ' +
     'which others) and opens the rule editor for it.',
     '“Who frees this?” mark on every Create',
     'Show problem cases only',
     'Check rules',
     'Check consequences in the rule editor ("Check consequences …" before enabling a rule)',
     '“Report false alarm …” in the Atlas check window and in the finding hover',
     '“Detect patterns …” in suppressions and baseline',
     'Detect patterns …',
     'Open baseline view',
     'Atlas baseline',
     '“Atlas baseline” window (reduction plan and history of the baseline)',
     'Open baseline view …',
     'Rule from code …',
     'Turns the symbol or uses clause under the cursor into an entry for forbidden-symbol or forbidden-uses in ' +
     'atlas.json; the dialog first shows how many findings it would have in the project.',
     'Rule from code … (editor context menu and command palette)'));

{ TAtlasRulesShellStrings }

class function TAtlasRulesShellStrings.Text(AId: TAtlasRulesShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesShellStrings.Fmt(AId: TAtlasRulesShellTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
