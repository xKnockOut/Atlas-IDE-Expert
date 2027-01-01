/// <summary>Texte der Einstellungen des Moduls Tests auf Deutsch und Englisch (#1455).</summary>
unit Atlas.IDE.Tests.Testing.Hosting.SettingsTexts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Einstellungen.</summary>
  TAtlasTestsSettingsTextId = (
    SettingsCodeLensTests, SettingsTestRun, SettingsTestsBuildFirst, SettingsTestsAfterBuild, SettingsTestDebug,
    SettingsTestBreakAtStart, SettingsTestsAffected, SettingsTestsAffectedDepth, SettingsTestsAffectedBeforeCommit,
    // Kontextmenü der Projektverwaltung (#1817).
    SettingsTestsStale, SettingsTestsStaleUnits, SettingsCodeLensCoveredBy, SettingsTestsCoveredByDepth,
    SettingsTestsCoveredByPrivate,
    // Betroffene Tests beim Speichern (#1775).
    SettingsTestsOnSave, SettingsTestsOnSaveMax, SettingsTestsFailureAtAssert, SettingsTestsFailureInline,
    // Erwartet und erhalten vergleichen (#1779).
    SettingsTestsCompare, SettingsTestsCompareFormat, SettingsTestCoverage, SettingsTestsShowDuration,
    SettingsTestsSlowMs,
    // TestCase-Tabelle (#1879).
    SettingsTestsCaseTable,
    // Leckprüfung einrichten (#1880).
    SettingsLeakSetup, SettingsTestsLeaks, SettingsTestsApprovalFiles,
    // Test aus dem Debug-Halt (#1873).
    SettingsTestsFromDebugStop, SettingsTestsFromDebugStopFields, SettingsTestsFromDebugStopProperties,
    SettingsTestsFromDebugStopMaxArray, SettingsCodeLensUntested, SettingsTestsUntestedWarnPercent,
    SettingsTestsWindow, SettingsTestsLog, SettingsTestsLogMaxLines,
    // Letzter Testlauf für KI-Assistenten (#2409).
    SettingsTestsLastRun, SettingsTestsLists, SettingsTestsListsRunKey,
    // Grenzfälle als Testfälle (#2173).
    SettingsTestsBoundaryCases, SettingsTestsBoundaryMax, SettingsTestsFlaky, SettingsTestsFlakyRuns,
    // Tests N-mal bzw. in zufälliger Reihenfolge (#1782).
    SettingsTestsRepeatCount,
    // Mutationslauf in der IDE (#1460).
    SettingsTestsMutation, SettingsTestsMutationTimeout, SettingsTestsMutationOperators, SettingsTestsMutationMarks,
    // Fenster „Atlas-Tests“ bei Fehlschlägen öffnen (#2467).
    SettingsTestsWindowOnFailure,
    // Zeitgrenze je Test (#2397).
    SettingsTestsTestTimeout,
    // Benchmarks mit Wiederholungen, Median und Streuung (#2622).
    SettingsTestsBenchmarkRuns,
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
    SettingsTestProfileWideUnits,
    // Tests je Mutant (#2399).
    SettingsMutationTests, SettingsMutationTestsReaching, SettingsMutationTestsAll,
    // Test für eine überlebende Mutante (#2406).
    SettingsMutantSuggest,
    // Geänderter Code ohne Test (#2405).
    SettingsNewCodeBase, SettingsNewCodeBaseBranch, SettingsNewCodeBaseUncommitted, SettingsNewCodeBaseDays,
    SettingsNewCodeDays);

  /// <summary>Zugang zu den Texten.</summary>
  TAtlasTestsSettingsTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasTestsSettingsTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTestsSettingsTextId] of string = (
    ('Code Lens „Test ausführen“ an [TestFixture] und [Test]',
     'DUnitX-Tests ausführen (Befehle, Code Lens, Fehlschläge als Probleme)',
     'Vor den Tests bauen (sonst läuft die vorhandene Test-EXE)',
     'Tests nach erfolgreichem Build automatisch ausführen',
     'Test debuggen (Befehl „Test am Cursor debuggen“, Kontextmenü, Marke „Debuggen“ der Code Lens)',
     'Beim Test-Debuggen am Anfang der Methode anhalten (einmaliger Haltepunkt)',
     'Befehl „Betroffene Tests ausführen“: nur die Tests, die die Änderungen gegenüber main bzw. BASE erreichen',
     'Ebenen von der Änderung bis zum Test (1 bis 5):',
     'Vor dem Commit anbieten (Git-Hook pre-commit, nur Git)',
     'Geänderte Tests als veraltet zeigen (grau „(veraltet)“, Befehl „Veraltete Tests ausführen“)',
     'Auch Änderungen in verwendeten Units des Testprojekts zählen',
     'Marke „getestet von“ an Methoden normaler Units (Klick führt genau diese Tests aus)',
     'Ebenen vom Test bis zur Methode (1 bis 5):',
     'Auch private und geschützte Methoden',
     'Betroffene Tests nach dem Speichern im Hintergrund ausführen (Ergebnis im Statusfeld)',
     'Höchstens so viele betroffene Tests im Hintergrund',
     'Fehlschlag an der Assert-Zeile zeigen (Stacktrace bzw. eindeutiger Assert), sonst am Methodenkopf',
     'Dahinter kurz „erwartet …, erhalten …“',
     'Befehl „Erwartet und erhalten vergleichen“ (zwei Spalten, Unterschiede zeichengenau)',
     'JSON und XML vor dem Vergleich gleich einrücken',
     'Testabdeckung aus DelphiCodeCoverage in der Rinne (Befehl „Testabdeckung laden …“)',
     'Dauer an der Testmarke zeigen, langsame Tests gelb',
     'Langsam ab (ms)',
     '[TestCase]-Fälle als Tabelle (Marke an der Testmethode, Befehl)',
     'Befehl „Leckprüfung einrichten …“ (Projektverwaltung, Befehlspalette)',
     'Lecks je Test als Warnung zeigen (bestanden mit Leck, gelbe Marke)',
     'Vergleichsdateien erkennen (Abweichung an der Testmarke, übernehmen, aufräumen)',
     '„Test daraus anlegen …“ in der Exception-Leiste und im Kontextmenü beim Debuggen',
     'Felder der Klasse mit anbieten',
     'Getter beim Auswerten erlauben',
     'Höchstens so viele Elemente je Array übernehmen:',
     'Marke „n von m Methoden getestet“ an der Unit',
     'Gelb unter Prozent getestet',
     'Fenster „Atlas-Tests“',
     'Protokoll je Test (Log- und Konsolenausgabe)',
     'Höchstens Zeilen je Test',
     'Letzten Testlauf für KI-Assistenten ablegen (get_last_tests)',
     'Testlisten im Fenster „Atlas-Tests“',
     'Taste: zuletzt benutzte Testliste ausführen',
     'Grenzfälle als Testfälle vorschlagen',
     'Höchstens Grenzfälle',
     'Wackelnde Tests erkennen',
     'Gemerkte Läufe je Test',
     'Vorgabe für „N-mal ausführen“',
     'Mutationslauf: prüfen, ob die Tests Fehler im Code bemerken',
     'Zeitlimit je Mutant (Sekunden)',
     'Operatoren (leer = alle)',
     'Symbole des Mutationslaufs im Editor anzeigen',
     'Bei Fehlschlägen von selbst öffnen',
     'Zeitgrenze je Test (Sekunden, 0 = aus)',
     'Läufe je Benchmark-Messung (nach dem Aufwärmlauf)',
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
     'Test gilt als breit ab Units',
     'Tests je Mutant',
     'Nur die erreichenden Tests',
     'Alle Tests',
     'Tests zu überlebenden Mutanten vorschlagen',
     'Neuer Code gegenüber',
     'Abzweig vom Hauptzweig',
     'Nicht übertragen',
     'Letzte Tage',
     'Tage für „Letzte Tage“'),
    ('Code lens “Run test” at [TestFixture] and [Test]',
     'Run DUnitX tests (commands, code lens, failures as problems)',
     'Build before running tests (otherwise the existing test EXE runs)',
     'Run tests automatically after a successful build',
     'Debug test (command “Debug test at cursor”, context menu, code lens mark “Debug”)',
     'Stop at the start of the method when debugging a test (one-time breakpoint)',
     'Command “Run affected tests”: only the tests reached by the changes against main or BASE',
     'Levels from the change to the test (1 to 5):',
     'Offer before committing (Git pre-commit hook, Git only)',
     'Show changed tests as outdated (grey “(outdated)”, command “Run outdated tests”)',
     'Changes in used units of the test project count too',
     '“Tested by” mark on methods of normal units (a click runs exactly these tests)',
     'Levels from the test to the method (1 to 5):',
     'Private and protected methods too',
     'Run affected tests in the background after saving (result in the status field)',
     'At most this many affected tests in the background',
     'Show a failure at the assert line (stack trace or unique assert), otherwise at the method header',
     'Short “expected …, got …” after it',
     'Command “Compare expected and actual” (two columns, differences per character)',
     'Indent JSON and XML the same way before comparing',
     'Test coverage from DelphiCodeCoverage in the gutter (command “Load test coverage…”)',
     'Show the duration on the test mark, slow tests in yellow',
     'Slow from (ms)',
     '[TestCase] cases as a table (mark on the test method, command)',
     'Command “Set up leak check…” (project manager, command palette)',
     'Show leaks per test as warnings (passed with leak, yellow mark)',
     'Recognize approval files (difference on the test mark, accept, clean up)',
     '“Create test …” in the exception bar and in the context menu while debugging',
     'Offer the fields of the class too',
     'Allow getters when evaluating',
     'Take at most this many elements per array:',
     '“n of m methods tested” mark on the unit',
     'Yellow below percent tested',
     '“Atlas Tests” window',
     'Log per test (log and console output)',
     'At most lines per test',
     'Store the last test run for AI assistants (get_last_tests)',
     'Test lists in the “Atlas Tests” window',
     'Key: run last used test list',
     'Suggest boundary cases as test cases',
     'Maximum boundary cases',
     'Detect flaky tests',
     'Runs kept per test',
     'Default for “Run N times”',
     'Mutation testing: check whether tests notice faults in the code',
     'Time limit per mutant (seconds)',
     'Operators (empty = all)',
     'Show mutation testing marks in the editor',
     'Open automatically when tests fail',
     'Time limit per test (seconds, 0 = off)',
     'Runs per benchmark measurement (after the warm-up run)',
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
     'Test counts as wide from units',
     'Tests per mutant',
     'Only the reaching tests',
     'All tests',
     'Suggest tests for surviving mutants',
     'New code compared with',
     'Branch point from the main branch',
     'Uncommitted',
     'Last days',
     'Days for "Last days"'));

{ TAtlasTestsSettingsTexts }

class function TAtlasTestsSettingsTexts.Text(AId: TAtlasTestsSettingsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
