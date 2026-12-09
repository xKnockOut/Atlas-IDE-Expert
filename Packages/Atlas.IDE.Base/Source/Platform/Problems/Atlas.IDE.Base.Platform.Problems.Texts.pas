unit Atlas.IDE.Base.Platform.Problems.Texts;

// Oberflächentexte des Features Problemliste auf Deutsch und Englisch. Die Sprache bestimmt
// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Eigene Unit, damit ein neuer Text des Features nicht
// `Atlas.Plugin.Localization.Strings` ändert, die fast der ganze Kern verwendet; dort bleiben gemeinsame Texte.

interface

{$SCOPEDENUMS ON}

type
  TAtlasProblemsTextId = (
    ProblemsGroup, ProblemsMore, SeverityError, SeverityWarning, SeverityInformation, SeverityHint,
    InactiveCondition, InactiveTarget, InactiveRegion, ProblemsMenuCreateIssue, ProblemsMenuCreateIssueMany,
    ProblemsKindCount, ProblemsCategoryAll, ProblemsCategoryBug, ProblemsCategoryVulnerability,
    ProblemsCategoryCodeSmell, ProblemsCategoryHotspot, ProblemsCategoryCompiler, ProblemsCategoryOther,
    ProblemsFilterHint, ProblemsLive, ProblemsOnSave, ProblemsColumnKind, ProblemsColumnMessage, ProblemsColumnLine,
    ProblemsColumnLocation, ProblemsColumnRule, ProblemsStatusCount, ProblemsStatusLast, ProblemsStatusWaiting,
    ProblemsEmpty, ProblemsMenuOpen, ProblemsMenuFix, ProblemsMenuFixNone, ProblemsMenuDisable, ProblemsMenuExplain,
    ProblemsMenuCopy, ProblemsMenuColumns, ProblemsMenuResetSort, ProblemsExplainUnknown, ProblemsExplainTitle,
    ProblemsExplainClose, ProblemsColumnCompiler, ProblemsSectionActive, ProblemsSectionOpen, ProblemsSectionClosed,
    ProblemsTagActive, ProblemsTagClosed, ProblemsCleanActive, ProblemsCheckingActive, ProblemsOpenFirst,
    ProblemsOpenFirstHint, ProblemsStatusTiers, ProblemsStatusHidden, ProblemsMenuFixAll, ProblemsManual,
    // Fehler der IDE (#1819): Spalte und Filter „Quelle“.
    ProblemsColumnSource, ProblemsOriginAll, ProblemsOriginAtlas, ProblemsOriginIde,
    // Spalte und Gruppe „Regel“ für Befunde ohne Regel-ID: Fehler der IDE, sonstige.
    ProblemsRuleIde, ProblemsRuleNone,
    // Compilermeldungen erklären (#54).
    ProblemsMenuExplainMessage, ProblemsExplainMessageTitle, ProblemsExplainCause, ProblemsExplainDocWiki,
    // Auftrag für KI-Assistenten (#2570).
    ProblemsMenuCopyPrompt, ProblemsPromptCopied, ProblemsPromptFailed,
    UsesUnusedHint, UsesInitializationHint, UsesAllowlistHint, UsesImplementationHint,
    // Abruf der IDE-Fehler angehalten (dauerte zu lange).
    ProblemsIdeErrorsPaused,
    // Leiste anpassen (#3541): Einträge, die kein Steuerelement beschriften.
    ProblemsBarScope, ProblemsBarCategory, ProblemsBarGrouping, ProblemsBarFilter, ProblemsBarSource, ProblemsBarLive,
    ProblemsBarStatus,
    // Compilermeldungen an der Stelle erklären (#2618).
    ProblemsExplainLikely, ProblemsExplainOther, ProblemsExplainRule, ProblemsExplainGoToRule, ProblemsExplainFix,
    ProblemsExplainFollowUp, ProblemsExplainMoved, ProblemsExplainNotes, ProblemsExplainSafeFix,
    ProblemsExplainProjectTrap,
    // Weitere Stelle in derselben Datei am Zeilenende (#2569): „→ Zeile 12“.
    ProblemsRelatedLine,
    // Weg eines Datenflussbefunds (#2574): Leiste im Editor „◀ Schritt n von m ▶ ✕“.
    PathStep, PathPreviousHint, PathNextHint, PathCloseHint);

  TAtlasProblemsStrings = class
  public
    class function Text(AId: TAtlasProblemsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasProblemsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasProblemsTextId] of string = (
    ('Atlas-Probleme',
     '… %d weitere Probleme',
     'Fehler',
     'Warnung',
     'Info',
     'Hinweis',
     'Inaktiv: Bedingung %s nicht erfüllt',
     ' (Zielplattform %s · %s)',
     'Inaktiver Bereich (bedingte Kompilierung)',
     'Für diesen Befund ein Issue anlegen …',
     'Für diese %d Befunde ein Issue anlegen …',
     '%s %d',
     'Alle Kategorien',
     'Bug',
     'Schwachstelle',
     'Code Smell',
     'Sicherheits-Hotspot',
     'Compiler',
     'Sonstige',
     'Filtern (Meldung, Regel, Datei)',
     '● Live',
     'Beim Speichern',
     'Art',
     'Meldung',
     'Zeile',
     'Stelle',
     'Regel',
     '%d Befunde in %d Dateien',
     'zuletzt geprüft %s (%s, %d ms)',
     'Projektweite Regeln warten auf den Index (%d %%)',
     'Keine Befunde.',
     'Gehe zu',
     'Schnellkorrektur: %s',
     'Schnellkorrektur',
     'Regel abschalten',
     'Regel erklären',
     'Kopieren',
     'Spalten',
     'Sortierung zurücksetzen',
     'Zur Regel %s gibt es keinen Katalogtext.',
     'Regel %s',
     'Schließen',
     'Compiler',
     '%s · aktiver Editor',
     'Geöffnet · %d Units · %d Befunde',
     'Nicht geöffnet · %d Units · %d Befunde',
     'aktiver Editor',
     'nicht geöffnet',
     '%s · Keine Befunde',
     '%s · wird geprüft …',
     'Offene zuerst',
     'Aktive Unit oben anpinnen, geöffnete Units zuerst, nicht geöffnete danach',
     '%d Befunde · %d offene Units (%d) · %d nicht geöffnete Units (%d)',
     '%d nicht geöffnete Units ausgeblendet',
     'Alle sicheren Treffer von %s korrigieren …',
     'Manuell',
     'Quelle',
     'Atlas und IDE',
     'nur Atlas',
     'nur IDE',
     'IDE-Fehler',
     'Ohne Regel',
     'Meldung erklären',
     'Meldung %s',
     'Typische Ursache',
     'Im DocWiki öffnen',
     'Als Auftrag für KI-Assistenten kopieren',
     'Auftrag mit %d Befunden in die Zwischenablage kopiert',
     'Auftrag für KI-Assistenten: Der Server hat keinen Text geliefert.',
     'Aus %s wird nichts verwendet',
     '%s wird wegen initialization nicht als ungenutzt gezeigt',
     '%s steht in usesKeep (atlas.json) und wird nicht als ungenutzt gezeigt',
     '%s wird nur in der implementation gebraucht',
     'Fehler der IDE: Der Abruf dauerte %d ms. Atlas fragt in dieser Delphi-Version nicht mehr nach; ' +
       'zum neuen Versuch problems.ideErrors aus- und wieder einschalten.',
     'Bereich',
     'Kategorien',
     'Gruppierung',
     'Filter',
     'Quelle (Atlas und IDE)',
     'Live-Anzeige',
     'Statuszeile',
     'Wahrscheinlich hier',
     'Weitere Ursachen',
     'Atlas-Regel: %s meldet das schon beim Tippen',
     'Zur Regel',
     'Korrigieren …',
     'Folgefehler von %s weiter oben; zuerst jene Meldung beheben.',
     'Die Datei hat sich seit dem Build geändert: Die Stelle steht jetzt in Zeile %d.',
     'Hinweis zum Fallenkatalog des Projekts: %s',
     'Korrektur (sicher): %s',
     'aus dem Fallenkatalog des Projekts',
     '→ Zeile %d',
     'Schritt %d von %d',
     'Voriger Schritt',
     'Nächster Schritt',
     'Weg ausblenden (Esc)'),
    ('Atlas problems',
     '… %d more problems',
     'Error',
     'Warning',
     'Info',
     'Hint',
     'Inactive: condition %s not met',
     ' (target platform %s · %s)',
     'Inactive region (conditional compilation)',
     'Create an issue for this finding …',
     'Create one issue for these %d findings …',
     '%s %d',
     'All categories',
     'Bug',
     'Vulnerability',
     'Code smell',
     'Security hotspot',
     'Compiler',
     'Other',
     'Filter (message, rule, file)',
     '● Live',
     'On save',
     'Kind',
     'Message',
     'Line',
     'Location',
     'Rule',
     '%d findings in %d files',
     'last checked %s (%s, %d ms)',
     'Project-wide rules wait for the index (%d %%)',
     'No findings.',
     'Go to',
     'Quick fix: %s',
     'Quick fix',
     'Disable rule',
     'Explain rule',
     'Copy',
     'Columns',
     'Reset sorting',
     'There is no catalog text for rule %s.',
     'Rule %s',
     'Close',
     'Compiler',
     '%s · active editor',
     'Open · %d units · %d findings',
     'Not open · %d units · %d findings',
     'active editor',
     'not open',
     '%s · No findings',
     '%s · checking …',
     'Open first',
     'Pin the active unit on top, open units first, units that are not open after them',
     '%d findings · %d open units (%d) · %d units not open (%d)',
     '%d units that are not open hidden',
     'Fix all safe findings of %s …',
     'Manual',
     'Source',
     'Atlas and IDE',
     'Atlas only',
     'IDE only',
     'IDE error',
     'No rule',
     'Explain message',
     'Message %s',
     'Typical cause',
     'Open in DocWiki',
     'Copy as task for an AI assistant',
     'Task with %d findings copied to the clipboard',
     'Task for an AI assistant: the server returned no text.',
     'Nothing from %s is used',
     '%s is not shown as unused because of its initialization',
     '%s is listed in usesKeep (atlas.json) and not shown as unused',
     '%s is only needed in the implementation',
     'IDE errors: the request took %d ms. Atlas stops asking in this Delphi version; ' +
       'switch problems.ideErrors off and on again to retry.',
     'Scope',
     'Categories',
     'Grouping',
     'Filter',
     'Source (Atlas and IDE)',
     'Live indicator',
     'Status line',
     'Likely here',
     'Other causes',
     'Atlas rule: %s reports this while you type',
     'Go to rule',
     'Fix …',
     'Follow-up error of %s further up; fix that message first.',
     'The file has changed since the build: the place is now in line %d.',
     'Note on the project trap catalog: %s',
     'Fix (safe): %s',
     'from the trap catalog of the project',
     '→ line %d',
     'Step %d of %d',
     'Previous step',
     'Next step',
     'Hide the path (Esc)'));

{ TAtlasProblemsStrings }

class function TAtlasProblemsStrings.Text(AId: TAtlasProblemsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasProblemsStrings.Fmt(AId: TAtlasProblemsTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
