/// <summary>Texte der Shell des Moduls Tests auf Deutsch und Englisch: Befehlsnamen, Einstellungen und
/// Meldungen.</summary>
/// <remarks>
/// Texte der Shell des Moduls Tests auf Deutsch und Englisch (#1455): Befehlsnamen, Einstellungen und Meldungen der
/// Komposition. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Tests.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasTestsShellTextId = (
    TestsRunCommand, TestsRunFailedCommand, TestsDebugCommand, TestsRunHereCommand, TestsAffectedCommand,
    SettingsCodeLensTests, SettingsTestRun, SettingsTestsBuildFirst, SettingsTestsAfterBuild, SettingsTestDebug,
    SettingsTestBreakAtStart, SettingsTestsAffected, SettingsTestsAffectedDepth, SettingsTestsAffectedBeforeCommit,
    TestsEditorMenuGroup,
    // Kontextmenü der Projektverwaltung (#1817).
    TestsProjectRunUnit, TestsGalleryTestUnitHint, TestsRunStaleCommand, SettingsTestsStale, SettingsTestsStaleUnits,
    SettingsCodeLensCoveredBy, SettingsTestsCoveredByDepth, SettingsTestsCoveredByPrivate,
    // Betroffene Tests beim Speichern (#1775).
    SettingsTestsOnSave, SettingsTestsOnSaveMax, SettingsTestsFailureAtAssert, SettingsTestsFailureInline,
    // Erwartet und erhalten vergleichen (#1779).
    TestsCompareCommand, SettingsTestsCompare, SettingsTestsCompareFormat, CoverageClearCommand, SettingsTestCoverage,
    TestsSlowestCommand, SettingsTestsShowDuration, SettingsTestsSlowMs,
    // TestCase-Tabelle (#1879).
    TestsCaseTableCommand, SettingsTestsCaseTable,
    // Leckprüfung einrichten (#1880).
    LeakSetupCommand, LeakSetupHint, SettingsLeakSetup, SettingsTestsLeaks, TestsApprovalCleanCommand,
    SettingsTestsApprovalFiles,
    // Test aus dem Debug-Halt (#1873).
    TestsFromDebugCommand, SettingsTestsFromDebugStop, SettingsTestsFromDebugStopFields,
    SettingsTestsFromDebugStopProperties, SettingsTestsFromDebugStopMaxArray, UntestedProjectCommand,
    UntestedProjectHint, SettingsCodeLensUntested, SettingsTestsUntestedWarnPercent, ExplorerHint, SettingsTestsWindow,
    SettingsTestsLog, SettingsTestsLogMaxLines,
    // Letzter Testlauf für KI-Assistenten (#2409).
    SettingsTestsLastRun, ListsRunCommand, ListsRunCommandHint, ListsRunLast, SettingsTestsLists,
    SettingsTestsListsRunKey,
    // Grenzfälle als Testfälle (#2173).
    SettingsTestsBoundaryCases, SettingsTestsBoundaryMax, TestsBoundaryCommand, TestsFlakyCommand, TestsFlakyHint,
    SettingsTestsFlaky, SettingsTestsFlakyRuns,
    // Tests N-mal bzw. in zufälliger Reihenfolge (#1782).
    SeriesRepeatCommand, SeriesShuffleCommand, SettingsTestsRepeatCount,
    // Mutationslauf in der IDE (#1460).
    MutationMethodCommand, MutationUnitCommand, MutationChangedCommand, MutationCancelCommand, SettingsTestsMutation,
    SettingsTestsMutationTimeout, SettingsTestsMutationOperators, SettingsTestsMutationMarks,
    // Fenster „Atlas-Tests“ bei Fehlschlägen öffnen (#2467).
    SettingsTestsWindowOnFailure,
    // Zeitgrenze je Test (#2397).
    SettingsTestsTestTimeout, ActivityTests,
    // Benchmarks mit Wiederholungen, Median und Streuung (#2622).
    BenchmarkCommand, SettingsTestsBenchmarkRuns,
    // Spuren der Tests außerhalb des Testordners (#2625).
    TracesCommand,
    // Zuletzt rote Tests zuerst (#2401).
    SettingsTestsFailedFirst,
    // Vergleich zum letzten Lauf (#2404).
    SettingsTestsRunChanges,
    // Gruppieren nach Ursache (#2402).
    SettingsTestsGroupByCause,
    // Langsamer gewordene Tests (#2398).
    SettingsTestsSlowdown, SettingsTestsSlowdownFactor, SettingsTestsSlowdownMinMs,
    // Verursacher eines reihenfolgeabhängigen Fehlschlags suchen (#2400).
    SettingsTestsBisect, SettingsTestsBisectRepeats,
    // Verursachenden Commit (#3932) und Block unter den eigenen Änderungen (#4003) suchen.
    SettingsBreakingCommit, SettingsBreakingChange,
    // Zweigabdeckung (#2617).
    SettingsBranches,
    // Steckbrief eines Tests (#2627).
    TestProfileCommand, TestProfileHint, SettingsTestProfileWideUnits,
    // Tests je Mutant (#2399).
    SettingsMutationTests, SettingsMutationTestsReaching, SettingsMutationTestsAll,
    // Test für eine überlebende Mutante (#2406).
    MutantSuggestCommand, MutantSuggestHint, SettingsMutantSuggest,
    // Geänderter Code ohne Test (#2405).
    PatchCommand, PatchHint, SettingsNewCodeBase, SettingsNewCodeBaseBranch, SettingsNewCodeBaseUncommitted,
    SettingsNewCodeBaseDays, SettingsNewCodeDays);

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
     'Code Lens „Test ausführen“ an [TestFixture] und [Test]',
     'DUnitX-Tests ausführen (Befehle, Code Lens, Fehlschläge als Probleme)',
     'Vor den Tests bauen (sonst läuft die vorhandene Test-EXE)',
     'Tests nach erfolgreichem Build automatisch ausführen',
     'Test debuggen (Befehl „Test am Cursor debuggen“, Kontextmenü, Marke „Debuggen“ der Code Lens)',
     'Beim Test-Debuggen am Anfang der Methode anhalten (einmaliger Haltepunkt)',
     'Befehl „Betroffene Tests ausführen“: nur die Tests, die die Änderungen gegenüber main bzw. BASE erreichen',
     'Ebenen von der Änderung bis zum Test (1 bis 5):',
     'Vor dem Commit anbieten (Git-Hook pre-commit, nur Git)',
     'Tests',
     'Tests dieser Unit ausführen',
     'Legt zu einer Unit der Projektgruppe eine Testunit mit Fixture und je öffentlicher Methode einem Test an ' +
       'und trägt sie ins Testprojekt ein; gibt es sie schon, öffnet Atlas sie.',
     'Veraltete Tests ausführen',
     'Geänderte Tests als veraltet zeigen (grau „(veraltet)“, Befehl „Veraltete Tests ausführen“)',
     'Auch Änderungen in verwendeten Units des Testprojekts zählen',
     'Marke „getestet von“ an Methoden normaler Units (Klick führt genau diese Tests aus)',
     'Ebenen vom Test bis zur Methode (1 bis 5):',
     'Auch private und geschützte Methoden',
     'Betroffene Tests nach dem Speichern im Hintergrund ausführen (Ergebnis im Statusfeld)',
     'Höchstens so viele betroffene Tests im Hintergrund',
     'Fehlschlag an der Assert-Zeile zeigen (Stacktrace bzw. eindeutiger Assert), sonst am Methodenkopf',
     'Dahinter kurz „erwartet …, erhalten …“',
     'Erwartet und erhalten vergleichen',
     'Befehl „Erwartet und erhalten vergleichen“ (zwei Spalten, Unterschiede zeichengenau)',
     'JSON und XML vor dem Vergleich gleich einrücken',
     'Testabdeckung ausblenden',
     'Testabdeckung aus DelphiCodeCoverage in der Rinne (Befehl „Testabdeckung laden …“)',
     'Langsamste Tests zeigen',
     'Dauer an der Testmarke zeigen, langsame Tests gelb',
     'Langsam ab (ms)',
     'TestCase-Tabelle bearbeiten …',
     '[TestCase]-Fälle als Tabelle (Marke an der Testmethode, Befehl)',
     'Leckprüfung einrichten …',
     'FastMM erkennen und ReportMemoryLeaksOnShutdown bzw. FastMM4/5 mit FullDebugMode nur für Debug einrichten.',
     'Befehl „Leckprüfung einrichten …“ (Projektverwaltung, Befehlspalette)',
     'Lecks je Test als Warnung zeigen (bestanden mit Leck, gelbe Marke)',
     'Liegengebliebene .received-Dateien löschen',
     'Vergleichsdateien erkennen (Abweichung an der Testmarke, übernehmen, aufräumen)',
     'Test aus dem Debug-Halt anlegen …',
     '„Test daraus anlegen …“ in der Exception-Leiste und im Kontextmenü beim Debuggen',
     'Felder der Klasse mit anbieten',
     'Getter beim Auswerten erlauben',
     'Höchstens so viele Elemente je Array übernehmen:',
     'Ungetestete Methoden des Projekts',
     'Listet je Unit die Methoden, die kein Test aufruft, die meisten zuerst.',
     'Marke „n von m Methoden getestet“ an der Unit',
     'Gelb unter Prozent getestet',
     'Alle Tests des Testprojekts mit Stand, Filtern und Auswahl in einem andockbaren Fenster',
     'Fenster „Atlas-Tests“',
     'Protokoll je Test (Log- und Konsolenausgabe)',
     'Höchstens Zeilen je Test',
     'Letzten Testlauf für KI-Assistenten ablegen (get_last_tests)',
     'Testliste ausführen: %s',
     'Führt die Tests der Testliste aus dem Fenster „Atlas-Tests“ aus',
     'Zuletzt benutzte Testliste ausführen',
     'Testlisten im Fenster „Atlas-Tests“',
     'Taste: zuletzt benutzte Testliste ausführen',
     'Grenzfälle als Testfälle vorschlagen',
     'Höchstens Grenzfälle',
     'Grenzfälle vorschlagen …',
     'Wackelnde Tests zeigen',
     'Fenster „Atlas-Tests“ mit dem Filter „wackelt“: Tests, die bei unverändertem Rumpf mal grün, mal rot waren.',
     'Wackelnde Tests erkennen',
     'Gemerkte Läufe je Test',
     'Test am Cursor N-mal ausführen …',
     'Tests der Klasse in zufälliger Reihenfolge ausführen',
     'Vorgabe für „N-mal ausführen“',
     'Mutationen der Methode prüfen',
     'Mutationen der Unit prüfen',
     'Mutationen geänderter Methoden prüfen',
     'Mutationslauf abbrechen',
     'Mutationslauf: prüfen, ob die Tests Fehler im Code bemerken',
     'Zeitlimit je Mutant (Sekunden)',
     'Operatoren (leer = alle)',
     'Symbole des Mutationslaufs im Editor anzeigen',
     'Bei Fehlschlägen von selbst öffnen',
     'Zeitgrenze je Test (Sekunden, 0 = aus)',
     'Tests',
     'Benchmark messen',
     'Läufe je Benchmark-Messung (nach dem Aufwärmlauf)',
     'Tests mit Spurensuche ausführen',
     'Zuletzt rote Tests zuerst ausführen',
     'Vergleich zum letzten Lauf zeigen',
     'Fehlschläge nach Ursache gruppieren',
     'Langsamer gewordene Tests erkennen',
     'Faktor gegen den Median',
     'Mindestens länger um (ms)',
     'Verursacher eines reihenfolgeabhängigen Fehlschlags suchen',
     'Läufe je Schritt',
     'Verursachenden Commit eines roten Tests suchen',
     'Ursache unter den eigenen Änderungen suchen',
     'Zweigabdeckung zeigen (halb gefüllte Marke, wenn eine Seite einer Bedingung nie lief)',
     'Was läuft durch diesen Test?',
     'Zeigt, welche Units und Methoden die Testmethode an der Schreibmarke erreicht (statisch, ohne Lauf).',
     'Test gilt als breit ab Units',
     'Tests je Mutant',
     'Nur die erreichenden Tests',
     'Alle Tests',
     'Test für überlebende Mutante vorschlagen …',
     'Bestimmt zur überlebenden Mutante der Zeile die Werte, bei denen Original und Mutante verschieden ' +
       'entscheiden, und legt sie als [TestCase] in der Testunit an.',
     'Tests zu überlebenden Mutanten vorschlagen',
     'Geänderter Code ohne Test',
     'Zeigt, ob Tests die Zeilen ausgeführt haben, die du geändert hast (Abdeckung nur des geänderten Codes).',
     'Neuer Code gegenüber',
     'Abzweig vom Hauptzweig',
     'Nicht übertragen',
     'Letzte Tage',
     'Tage für „Letzte Tage“'),
    ('Run tests',
     'Re-run failed tests',
     'Debug test at cursor',
     'Run test at cursor',
     'Run affected tests',
     'Code lens “Run test” at [TestFixture] and [Test]',
     'Run DUnitX tests (commands, code lens, failures as problems)',
     'Build before running tests (otherwise the existing test EXE runs)',
     'Run tests automatically after a successful build',
     'Debug test (command “Debug test at cursor”, context menu, code lens mark “Debug”)',
     'Stop at the start of the method when debugging a test (one-time breakpoint)',
     'Command “Run affected tests”: only the tests reached by the changes against main or BASE',
     'Levels from the change to the test (1 to 5):',
     'Offer before committing (Git pre-commit hook, Git only)',
     'Tests',
     'Run tests for this unit',
     'Creates a test unit with a fixture and one test per public method for a unit of the project group and ' +
       'adds it to the test project; if it already exists, Atlas opens it.',
     'Run outdated tests',
     'Show changed tests as outdated (grey “(outdated)”, command “Run outdated tests”)',
     'Changes in used units of the test project count too',
     '“Tested by” mark on methods of normal units (a click runs exactly these tests)',
     'Levels from the test to the method (1 to 5):',
     'Private and protected methods too',
     'Run affected tests in the background after saving (result in the status field)',
     'At most this many affected tests in the background',
     'Show a failure at the assert line (stack trace or unique assert), otherwise at the method header',
     'Short “expected …, got …” after it',
     'Compare expected and actual',
     'Command “Compare expected and actual” (two columns, differences per character)',
     'Indent JSON and XML the same way before comparing',
     'Hide test coverage',
     'Test coverage from DelphiCodeCoverage in the gutter (command “Load test coverage…”)',
     'Show slowest tests',
     'Show the duration on the test mark, slow tests in yellow',
     'Slow from (ms)',
     'Edit TestCase table …',
     '[TestCase] cases as a table (mark on the test method, command)',
     'Set up leak check…',
     'Detect FastMM and set up ReportMemoryLeaksOnShutdown or FastMM4/5 with FullDebugMode for Debug only.',
     'Command “Set up leak check…” (project manager, command palette)',
     'Show leaks per test as warnings (passed with leak, yellow mark)',
     'Delete leftover .received files',
     'Recognize approval files (difference on the test mark, accept, clean up)',
     'Create test from debug stop …',
     '“Create test …” in the exception bar and in the context menu while debugging',
     'Offer the fields of the class too',
     'Allow getters when evaluating',
     'Take at most this many elements per array:',
     'Untested methods of the project',
     'Lists the methods no test calls per unit, most first.',
     '“n of m methods tested” mark on the unit',
     'Yellow below percent tested',
     'All tests of the test project with state, filters and selection in a dockable window',
     '“Atlas Tests” window',
     'Log per test (log and console output)',
     'At most lines per test',
     'Store the last test run for AI assistants (get_last_tests)',
     'Run test list: %s',
     'Runs the tests of the test list from the “Atlas Tests” window',
     'Run last used test list',
     'Test lists in the “Atlas Tests” window',
     'Key: run last used test list',
     'Suggest boundary cases as test cases',
     'Maximum boundary cases',
     'Suggest boundary cases …',
     'Show flaky tests',
     '“Atlas Tests” window filtered to “flaky”: tests that were green and red with an unchanged body.',
     'Detect flaky tests',
     'Runs kept per test',
     'Run test at cursor N times …',
     'Run class tests in random order',
     'Default for “Run N times”',
     'Mutation-test method',
     'Mutation-test unit',
     'Mutation-test changed methods',
     'Cancel mutation run',
     'Mutation testing: check whether tests notice faults in the code',
     'Time limit per mutant (seconds)',
     'Operators (empty = all)',
     'Show mutation testing marks in the editor',
     'Open automatically when tests fail',
     'Time limit per test (seconds, 0 = off)',
     'Tests',
     'Measure benchmark',
     'Runs per benchmark measurement (after the warm-up run)',
     'Run tests and look for traces',
     'Run the tests that failed last time first',
     'Show the comparison with the last run',
     'Group failures by cause',
     'Detect tests that became slower',
     'Factor against the median',
     'At least longer by (ms)',
     'Find the cause of an order-dependent failure',
     'Runs per step',
     'Find the commit that broke a test',
     'Find the cause among your own changes',
     'Show branch coverage (half-filled mark when one side of a condition never ran)',
     'What runs through this test?',
     'Shows which units and methods the test method at the caret reaches (static, without a run).',
     'Test counts as wide from units',
     'Tests per mutant',
     'Only the reaching tests',
     'All tests',
     'Suggest a test for the surviving mutant …',
     'Determines the values for which the original and the mutant on the line decide differently and adds them ' +
       'as a [TestCase] to the test unit.',
     'Suggest tests for surviving mutants',
     'Changed code without a test',
     'Shows whether tests ran the lines you changed (coverage of the changed code only).',
     'New code compared with',
     'Branch point from the main branch',
     'Uncommitted',
     'Last days',
     'Days for "Last days"'));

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
