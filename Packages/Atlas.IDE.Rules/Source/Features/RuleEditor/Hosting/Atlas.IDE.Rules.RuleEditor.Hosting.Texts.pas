/// <summary>Oberflächentexte des Regel-Editors und der Regel-Aktionen auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Regel-Editor und Regel-Aktionen (#909,
/// #1755). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesEditorTextId = (
    ProblemsRuleDisabled, RulesAllGroups, RulesColumnExclude, RulesColumnGroup, RulesColumnId, RulesColumnName,
    RulesColumnSeverity, RulesEmpty, RulesExclude, RulesGlobal, RulesGroupArchitecture, RulesGroupCompiler,
    RulesGroupComponents, RulesGroupDatabase, RulesGroupExceptions, RulesGroupFindBugs, RulesGroupForms,
    RulesGroupInternal, RulesGroupMaster, RulesGroupMigration, RulesGroupPackages, RulesGroupPerformance,
    RulesGroupRobustness, RulesGroupSecurity, RulesGroupStyle, RulesGroupThreads, RulesLoading, RulesNoCatalog,
    RulesNoSelection, RulesOptionInvalid, RulesOptions, RulesOverriddenBy, RulesSearchHint, RulesSeverity,
    RulesSeverityDefault, RulesSeverityError, RulesSeverityHint, RulesSeverityInfo, RulesSeverityOff,
    RulesSeverityWarning, RulesTypeLevel, RulesPreview, RulesPreviewHint, RulesConflictTitle, RulesConflictRule,
    RulesConflictSetting, RulesConflictSet, RulesConflictIgnore);

  TAtlasRulesEditorStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesEditorTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesEditorTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesEditorTextId] of string = (
    ('Regel %s in %s abgeschaltet.',
     'Alle Gruppen',
     'Ausnahmen',
     'Gruppe',
     'Regel-ID',
     'Name',
     'Schweregrad',
     'Keine Regeln gefunden.',
     'Ausnahmen (Muster, mit ; getrennt):',
     '(global: %s)',
     'Architektur',
     'Compiler vorab',
     'Komponenten',
     'Datenbank',
     'Exceptions',
     'Fehler finden',
     'Formulare und Daten',
     'Atlas intern',
     'Regeln der Gruppe „%s“ prüfen',
     'Migration',
     'Packages und Tests',
     'Performance',
     'Robustheit und Muster',
     'Sicherheit',
     'Stil und Metriken',
     'Threads',
     'Regelkatalog wird geladen …',
     'Ohne laufenden Server fehlt der Regelkatalog; hier stehen nur die eingestellten Regeln.',
     'Regel in der Tabelle wählen, um sie einzustellen.',
     'Ungültiger Wert für %s.',
     'Optionen',
     'Wird durch %s übersteuert: Solange diese Regel an ist, meldet diese hier nichts.',
     'Regeln suchen (Name, ID, Kategorie)',
     'Schweregrad:',
     'Vorgabe (%s)',
     'Error',
     'Hinweis',
     'Info',
     'aus',
     'Warnung',
     'Regeln der Stufe T prüfen (brauchen Ausdruckstypen; aus: nur die sicheren Stufen A und B)',
     'Folgen prüfen …',
     'Prüft das Projekt mit dieser Einstellung und zeigt, wie viele Treffer die Regel hätte.',
     'Widerspruch mit einer Einstellung',
     'Regel: %s = %s',
     '%s: %s',
     '%s = %s setzen',
     'Ignorieren'),
    ('Rule %s disabled in %s.',
     'All groups',
     'Exclusions',
     'Group',
     'Rule ID',
     'Name',
     'Severity',
     'No rules found.',
     'Exclusions (patterns separated by ;):',
     '(global: %s)',
     'Architecture',
     'Compiler ahead',
     'Components',
     'Database',
     'Exceptions',
     'Find bugs',
     'Forms and data',
     'Atlas internal',
     'Check the rules of group "%s"',
     'Migration',
     'Packages and tests',
     'Performance',
     'Robustness and patterns',
     'Security',
     'Style and metrics',
     'Threads',
     'Loading the rule catalog …',
     'Without a running server the rule catalog is missing; only the configured rules are listed.',
     'Select a rule in the table to configure it.',
     'Invalid value for %s.',
     'Options',
     'Overridden by %s: while that rule is on, this one reports nothing.',
     'Search rules (name, ID, category)',
     'Severity:',
     'Default (%s)',
     'Error',
     'Hint',
     'Info',
     'off',
     'Warning',
     'Check level T rules (need expression types; off: only the certain levels A and B)',
     'Check consequences …',
     'Checks the project with this setting and shows how many findings the rule would have.',
     'Conflict with a setting',
     'Rule: %s = %s',
     '%s: %s',
     'Set %s = %s',
     'Ignore'));

{ TAtlasRulesEditorStrings }

class function TAtlasRulesEditorStrings.Text(AId: TAtlasRulesEditorTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesEditorStrings.Fmt(AId: TAtlasRulesEditorTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
