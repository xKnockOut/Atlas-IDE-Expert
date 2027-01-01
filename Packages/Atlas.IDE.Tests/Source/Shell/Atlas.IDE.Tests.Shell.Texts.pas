/// <summary>Texte der Shell des Moduls Tests auf Deutsch und Englisch: Befehlsnamen und
/// Meldungen.</summary>
/// <remarks>
/// Texte der Shell des Moduls Tests auf Deutsch und Englisch (#1455): Befehlsnamen und Meldungen der
/// Komposition. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Tests.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTestsShellTextId = (
    TestsRunCommand, TestsRunFailedCommand, TestsDebugCommand, TestsRunHereCommand, TestsAffectedCommand,
    TestsEditorMenuGroup,
    // Kontextmenü der Projektverwaltung (#1817).
    TestsProjectRunUnit, TestsGalleryTestUnitHint, TestsRunStaleCommand,
    // Erwartet und erhalten vergleichen (#1779).
    TestsCompareCommand, CoverageClearCommand, TestsSlowestCommand,
    // TestCase-Tabelle (#1879).
    TestsCaseTableCommand,
    // Leckprüfung einrichten (#1880).
    LeakSetupCommand, LeakSetupHint, TestsApprovalCleanCommand,
    // Test aus dem Debug-Halt (#1873).
    TestsFromDebugCommand, UntestedProjectCommand, UntestedProjectHint, ExplorerHint,
    // Letzter Testlauf für KI-Assistenten (#2409).
    ListsRunCommand, ListsRunCommandHint, ListsRunLast,
    // Grenzfälle als Testfälle (#2173).
    TestsBoundaryCommand, TestsFlakyCommand, TestsFlakyHint,
    // Tests N-mal bzw. in zufälliger Reihenfolge (#1782).
    SeriesRepeatCommand, SeriesShuffleCommand,
    // Mutationslauf in der IDE (#1460).
    MutationMethodCommand, MutationUnitCommand, MutationChangedCommand, MutationCancelCommand,
    // Zeitgrenze je Test (#2397).
    ActivityTests,
    // Benchmarks mit Wiederholungen, Median und Streuung (#2622).
    BenchmarkCommand,
    // Spuren der Tests außerhalb des Testordners (#2625).
    TracesCommand,
    // Steckbrief eines Tests (#2627).
    TestProfileCommand, TestProfileHint,
    // Test für eine überlebende Mutante (#2406).
    MutantSuggestCommand, MutantSuggestHint,
    // Geänderter Code ohne Test (#2405).
    PatchCommand, PatchHint);

  TAtlasTestsShellTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasTestsShellTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTestsShellTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTestsShellTextId] of string = (
    ('Tests ausführen',
     'Fehlgeschlagene Tests erneut ausführen',
     'Test am Cursor debuggen',
     'Test am Cursor ausführen',
     'Betroffene Tests ausführen',
     'Tests',
     'Tests dieser Unit ausführen',
     'Legt zu einer Unit der Projektgruppe eine Testunit mit Fixture und je öffentlicher Methode einem Test an ' +
       'und trägt sie ins Testprojekt ein; gibt es sie schon, öffnet Atlas sie.',
     'Veraltete Tests ausführen',
     'Erwartet und erhalten vergleichen',
     'Testabdeckung ausblenden',
     'Langsamste Tests zeigen',
     'TestCase-Tabelle bearbeiten …',
     'Leckprüfung einrichten …',
     'FastMM erkennen und ReportMemoryLeaksOnShutdown bzw. FastMM4/5 mit FullDebugMode nur für Debug einrichten.',
     'Liegengebliebene .received-Dateien löschen',
     'Test aus dem Debug-Halt anlegen …',
     'Ungetestete Methoden des Projekts',
     'Listet je Unit die Methoden, die kein Test aufruft, die meisten zuerst.',
     'Alle Tests des Testprojekts mit Stand, Filtern und Auswahl in einem andockbaren Fenster',
     'Testliste ausführen: %s',
     'Führt die Tests der Testliste aus dem Fenster „Atlas-Tests“ aus',
     'Zuletzt benutzte Testliste ausführen',
     'Grenzfälle vorschlagen …',
     'Wackelnde Tests zeigen',
     'Fenster „Atlas-Tests“ mit dem Filter „wackelt“: Tests, die bei unverändertem Rumpf mal grün, mal rot waren.',
     'Test am Cursor N-mal ausführen …',
     'Tests der Klasse in zufälliger Reihenfolge ausführen',
     'Mutationen der Methode prüfen',
     'Mutationen der Unit prüfen',
     'Mutationen geänderter Methoden prüfen',
     'Mutationslauf abbrechen',
     'Tests',
     'Benchmark messen',
     'Tests mit Spurensuche ausführen',
     'Was läuft durch diesen Test?',
     'Zeigt, welche Units und Methoden die Testmethode an der Schreibmarke erreicht (statisch, ohne Lauf).',
     'Test für überlebende Mutante vorschlagen …',
     'Bestimmt zur überlebenden Mutante der Zeile die Werte, bei denen Original und Mutante verschieden ' +
       'entscheiden, und legt sie als [TestCase] in der Testunit an.',
     'Geänderter Code ohne Test',
     'Zeigt, ob Tests die Zeilen ausgeführt haben, die du geändert hast (Abdeckung nur des geänderten Codes).'),
    ('Run tests',
     'Re-run failed tests',
     'Debug test at cursor',
     'Run test at cursor',
     'Run affected tests',
     'Tests',
     'Run tests for this unit',
     'Creates a test unit with a fixture and one test per public method for a unit of the project group and ' +
       'adds it to the test project; if it already exists, Atlas opens it.',
     'Run outdated tests',
     'Compare expected and actual',
     'Hide test coverage',
     'Show slowest tests',
     'Edit TestCase table …',
     'Set up leak check…',
     'Detect FastMM and set up ReportMemoryLeaksOnShutdown or FastMM4/5 with FullDebugMode for Debug only.',
     'Delete leftover .received files',
     'Create test from debug stop …',
     'Untested methods of the project',
     'Lists the methods no test calls per unit, most first.',
     'All tests of the test project with state, filters and selection in a dockable window',
     'Run test list: %s',
     'Runs the tests of the test list from the “Atlas Tests” window',
     'Run last used test list',
     'Suggest boundary cases …',
     'Show flaky tests',
     '“Atlas Tests” window filtered to “flaky”: tests that were green and red with an unchanged body.',
     'Run test at cursor N times …',
     'Run class tests in random order',
     'Mutation-test method',
     'Mutation-test unit',
     'Mutation-test changed methods',
     'Cancel mutation run',
     'Tests',
     'Measure benchmark',
     'Run tests and look for traces',
     'What runs through this test?',
     'Shows which units and methods the test method at the caret reaches (static, without a run).',
     'Suggest a test for the surviving mutant …',
     'Determines the values for which the original and the mutant on the line decide differently and adds them ' +
       'as a [TestCase] to the test unit.',
     'Changed code without a test',
     'Shows whether tests ran the lines you changed (coverage of the changed code only).'));

{ TAtlasTestsShellTexts }

class function TAtlasTestsShellTexts.Text(AId: TAtlasTestsShellTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTestsShellTexts.Fmt(AId: TAtlasTestsShellTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
