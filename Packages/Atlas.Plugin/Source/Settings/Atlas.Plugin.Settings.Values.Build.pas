/// <summary>Einstellungen des Plugins, Bereich Build (build.*, tests.*, taskRunner.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Build (build.*, tests.*, taskRunner.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Build;

interface

uses
  Atlas.Plugin.Settings.KeyCodes,
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>build.snapshots (#555): Vorgabe und Obergrenze der gemerkten Builds.</summary>
  cDefaultSnapshots = 5;
  cMaxSnapshots = 50;
  cMinCheckDelay = 500;
  cMaxCheckDelay = 10000;
  cMinCheckMax = 200;
  cMaxCheckMax = 20000;
  /// <summary>Vorgaben für die Prüfung beim Speichern: Wartezeit und Zeitgrenze in ms.</summary>
  cDefaultCheckDelay = 2000;
  cDefaultCheckMax = 1500;
  /// <summary>Grenzen für tests.affectedDepth (#1353).</summary>
  cMinTestsAffectedDepth = 1;
  cMaxTestsAffectedDepth = 5;
  cDefaultTestsAffectedDepth = 3;
  /// <summary>Grenzen für tests.coveredBy.depth (#1778).</summary>
  cMinTestsCoveredByDepth = 1;
  cMaxTestsCoveredByDepth = 5;
  /// <summary>Grenzen für tests.untested.warnPercent (#1783).</summary>
  cMinTestsUntestedWarnPercent = 0;
  cMaxTestsUntestedWarnPercent = 100;
  cDefaultTestsUntestedWarnPercent = 50;
  /// <summary>Grenzen für tests.onSave.max (#1775).</summary>
  cMinTestsOnSaveMax = 1;
  cMaxTestsOnSaveMax = 1000;
  cDefaultTestsOnSaveMax = 50;
  /// <summary>Grenzen und Vorgabe für tests.slowMs (#1772).</summary>
  cMinTestsSlowMs = 50;
  cMaxTestsSlowMs = 60000;
  cDefaultTestsSlowMs = 500;
  /// <summary>Grenzen und Vorgabe für tests.testTimeoutSec (#2397); 0 schaltet die Zeitgrenze je Test ab.</summary>
  cMinTestsTestTimeoutSec = 0;
  cMaxTestsTestTimeoutSec = 3600;
  cDefaultTestsTestTimeoutSec = 60;
  /// <summary>Grenzen und Vorgabe für tests.repeat.count (#1782).</summary>
  cMinTestsRepeatCount = 2;
  cMaxTestsRepeatCount = 1000;
  cDefaultTestsRepeatCount = 20;
  /// <summary>Grenzen und Vorgabe für tests.flaky.runs (#1773).</summary>
  cMinTestsFlakyRuns = 3;
  cMaxTestsFlakyRuns = 50;
  cDefaultTestsFlakyRuns = 10;
  /// <summary>Grenzen und Vorgabe für tests.benchmark.runs (#2622).</summary>
  cMinTestsBenchmarkRuns = 3;
  cMaxTestsBenchmarkRuns = 50;
  cDefaultTestsBenchmarkRuns = 7;
  /// <summary>Grenzen und Vorgaben für tests.slowdown.factor und tests.slowdown.minMs (#2398).</summary>
  cMinTestsSlowdownFactor = 2;
  cMaxTestsSlowdownFactor = 20;
  cDefaultTestsSlowdownFactor = 3;
  cMinTestsSlowdownMinMs = 10;
  cMaxTestsSlowdownMinMs = 60000;
  cDefaultTestsSlowdownMinMs = 50;
  /// <summary>Grenzen und Vorgabe für tests.bisect.repeats (#2400).</summary>
  cMinTestsBisectRepeats = 1;
  cMaxTestsBisectRepeats = 3;
  cDefaultTestsBisectRepeats = 1;
  /// <summary>Grenzen und Vorgabe für tests.mutation.timeoutSec (#1460).</summary>
  cMinTestsMutationTimeoutSec = 5;
  cMaxTestsMutationTimeoutSec = 3600;
  cDefaultTestsMutationTimeoutSec = 60;
  /// <summary>Grenzen und Vorgabe für tests.profile.wideUnits (#2627).</summary>
  cMinTestsProfileWideUnits = 1;
  cMaxTestsProfileWideUnits = 200;
  cDefaultTestsProfileWideUnits = 8;
  /// <summary>Grenzen und Vorgabe für tests.boundaryCases.maxCases (#2173).</summary>
  cMinTestsBoundaryMax = 1;
  cMaxTestsBoundaryMax = 200;
  cDefaultTestsBoundaryMax = 20;
  /// <summary>Taste „Zuletzt benutzte Testliste ausführen“ (#2167): Strg+Alt+R.</summary>
  cDefaultTestsListsRunKey = cKeyCtrl + cKeyAlt + Ord('R');
  /// <summary>Grenzen und Vorgabe für tests.log.maxLines (#2168).</summary>
  cMinTestsLogMaxLines = 100;
  cMaxTestsLogMaxLines = 100000;
  cDefaultTestsLogMaxLines = 2000;
  /// <summary>Grenzen und Vorgabe für assistants.context.selectionMax (#2050), in Zeichen.</summary>
  cMinAssistantsContextSelectionMax = 0;
  cMaxAssistantsContextSelectionMax = 50000;
  cDefaultAssistantsContextSelectionMax = 4000;
  /// <summary>Strg+Umschalt+Alt+K (TShortCut).</summary>
  cDefaultAssistantsLinkMentionKey = $E000 + Ord('K');
  cMinAssistantsLogMax = 50;
  cMaxAssistantsLogMax = 5000;
  cDefaultAssistantsLogMax = 500;

type
  /// <summary>Plugin-Einstellungen: Compiler, Build, Tests und Aufgaben.</summary>
  TAtlasPluginBuildSettings = record
    /// <summary>Syntaxprüfung des Compilers nach dem Speichern (#548). Schließt CompileOnSave aus: Die
    /// Optionsseite bietet eine Auswahl „Nach dem Speichern“ (aus, Syntaxprüfung, Kompilieren).</summary>
    CheckOnSave: Boolean;
    /// <summary>Der Server kompiliert nach dem Speichern im Hintergrund (compiler.onSave, #40).</summary>
    CompileOnSave: Boolean;
    /// <summary>Wartezeit nach dem letzten Speichern.</summary>
    CheckOnSaveDelayMs: Integer;
    /// <summary>Höchstdauer einer Prüfung; darüber nur noch von Hand (Strg+Alt+F9).</summary>
    CheckOnSaveMaxMs: Integer;
    /// <summary>Ein KI-Assistent darf über das MCP-Werkzeug build_project offene Projekte in dieser IDE bauen (#261),
    /// z. B. in der Starter Edition ohne Kommandozeilen-Compiler.</summary>
    McpBuild: Boolean;
    /// <summary>Modul-Schalter assistants.enabled (#1888): KI-Assistenten nehmen Aufträge in der IDE an (Builds,
    /// Schreiben in offene Dateien); aus = kein Eingang, der MCP-Server meldet „nicht angenommen“.</summary>
    AssistantsEnabled: Boolean;
    /// <summary>assistants.edit (#1888, #397): KI-Assistenten schreiben in offene Dateien über den Eingang des
    /// Plugins; aus = der MCP-Server bekommt „nicht angenommen“ und fasst offene Dateien nicht an.</summary>
    AssistantsEdit: Boolean;
    /// <summary>debug.mcp (#1874): KI-Assistenten debuggen über die MCP-Werkzeuge debug_* in dieser IDE; aus = der
    /// Eingang läuft nicht, die Werkzeuge melden „nicht angenommen“.</summary>
    DebugMcp: Boolean;
    /// <summary>debug.mcp.sideEffects: debug_evaluate darf Aufrufe auswerten.</summary>
    DebugMcpSideEffects: Boolean;
    /// <summary>debug.mcp.modify: debug_evaluate darf Werte ändern (Zuweisungen).</summary>
    DebugMcpModify: Boolean;
    /// <summary>debug.mcp.attach: eine Sitzung übernehmen, die der Benutzer gestartet hat.</summary>
    DebugMcpAttach: Boolean;
    /// <summary>debug.mcp.banner: Leiste, solange ein KI-Assistent den Debugger steuert.</summary>
    DebugMcpBanner: Boolean;
    /// <summary>assistants.banner (#1906): Feld „KI-Assistent aktiv“ im Statusfeld mit „Pause für KI“.</summary>
    AssistantsBanner: Boolean;
    /// <summary>assistants.context (#2050): Das Modul KI-Assistenten legt den Zustand der IDE (Datei, Cursor,
    /// Methode, Auswahl, Projekt, letzter Build, Reiter) für get_ide_context ab; aus = keine Datei.</summary>
    AssistantsContext: Boolean;
    /// <summary>assistants.context.selection (#2050): markierten Text mitgeben; aus = nur der Bereich.</summary>
    AssistantsContextSelection: Boolean;
    /// <summary>assistants.context.selectionMax (#2050): höchstens so viele Zeichen der Auswahl,
    /// cMinAssistantsContextSelectionMax bis cMaxAssistantsContextSelectionMax.</summary>
    AssistantsContextSelectionMax: Integer;
    /// <summary>assistants.instructionsHint (#2615): Hinweis in der Meldungsansicht, wenn nach dem Speichern der
    /// atlas.json der Abschnitt in einer Anweisungsdatei für KI-Assistenten veraltet ist.</summary>
    AssistantsInstructionsHint: Boolean;
    /// <summary>assistants.link (#2377): RAD Studio als verbundene IDE für Kommandozeilen-Assistenten (WebSocket
    /// nur auf 127.0.0.1, Lock-Datei, Werkzeuge der IDE); aus = kein Port, keine Lock-Datei.</summary>
    AssistantsLink: Boolean;
    /// <summary>assistants.link.shareSelection (#2377): Auswahl im Editor laufend an den Assistenten melden.
    /// </summary>
    AssistantsLinkShareSelection: Boolean;
    /// <summary>assistants.link.diffPreview (#2377): Vorschläge des Assistenten als Vergleich zeigen und erst nach
    /// der Entscheidung antworten; aus = openDiff wird nicht angeboten.</summary>
    AssistantsLinkDiffPreview: Boolean;
    /// <summary>assistants.link.mentionKey (#2377): Taste „Auswahl an den Assistenten“ (TShortCut, 0 = keine;
    /// Vorgabe Strg+Umschalt+Alt+K).</summary>
    AssistantsLinkMentionKey: Integer;
    /// <summary>assistants.editHoldModified (#2605): Änderungen von KI-Assistenten an ungespeichert geänderten
    /// Dateien zurückhalten, bis der Benutzer entscheidet; aus = ablehnen wie bisher.</summary>
    AssistantsEditHoldModified: Boolean;
    /// <summary>assistants.editMarks (#2616): von KI-Assistenten geänderte Zeilen in der Rinne markieren, bis die
    /// Datei gespeichert ist.</summary>
    AssistantsEditMarks: Boolean;
    /// <summary>assistants.questionsInIde (#2620): Rückfragen von KI-Assistenten (ask_user) als Fenster in der IDE;
    /// aus = das Werkzeug sagt, der Assistent soll im Client fragen.</summary>
    AssistantsQuestionsInIde: Boolean;
    /// <summary>assistants.log (#2049): Aufträge von KI-Assistenten in dieser Sitzung im Fenster
    /// „Atlas-KI-Protokoll“ festhalten; aus = nichts festhalten.</summary>
    AssistantsLog: Boolean;
    /// <summary>assistants.log.max (#2049): höchstens so viele Einträge, cMinAssistantsLogMax bis
    /// cMaxAssistantsLogMax.</summary>
    AssistantsLogMax: Integer;
    /// <summary>Beim Öffnen eines Projekts oder einer Projektgruppe einmal bauen (build.onOpen): sobald die IDE
    /// ruhig ist, über den Compiler der IDE (mit eingeschalteter Hintergrundcompilierung der IDE ohne zu
    /// blockieren). Aus = kein Bau beim Öffnen.</summary>
    BuildOnOpen: Boolean;
    /// <summary>Art des Baus beim Öffnen (build.onOpenKind): check (Syntaxprüfung), make (Compilieren) oder build
    /// (Erzeugen).</summary>
    BuildOnOpenKind: string;
    /// <summary>Bei einer Projektgruppe alle Projekte (all) oder nur das aktive (active) (build.onOpenScope).
    /// </summary>
    BuildOnOpenScope: string;
    /// <summary>Wartezeit nach dem Öffnen und nach der letzten Eingabe (build.onOpenDelayMs).</summary>
    BuildOnOpenDelayMs: Integer;
    /// <summary>Projekte, die beim Öffnen nicht gebaut werden (build.onOpenExclude), Namen ohne Endung, durch
    /// Komma getrennt, z. B. ein in der IDE installiertes Package.</summary>
    BuildOnOpenExclude: string;
    /// <summary>Konfiguration für den Lauf beim Öffnen (build.onOpenConfig, #1293), z. B. Debug; '' = wie im
    /// Projekt. Kennt ein Projekt sie nicht, gilt dort die Einstellung des Projekts.</summary>
    BuildOnOpenConfig: string;
    /// <summary>Zielplattform für den Lauf beim Öffnen (build.onOpenPlatform, #1293), z. B. Win64; '' = wie im
    /// Projekt. Ist sie in einem Projekt nicht aktiviert, gilt dort die Einstellung des Projekts.</summary>
    BuildOnOpenPlatform: string;
    /// <summary>Laufendes Programm vor dem Build beenden (build.stopRunningProgram, #551): ask (Rückfrage), always
    /// (ohne Rückfrage beenden) oder never (nichts tun). Programme im Debugger der IDE bleiben unberührt.</summary>
    BuildStopRunningProgram: string;
    /// <summary>Neu bauen, wenn der Make der IDE nicht reicht (build.autoRebuild, #569): ask (einmal fragen, Grund
    /// nennen), always (ohne Rückfrage, Hinweis im Meldungsfenster) oder never.</summary>
    BuildAutoRebuild: string;
    /// <summary>Befehle „Tests ausführen“ und „Fehlgeschlagene Tests erneut ausführen“ (#69, Atlas.RunTests,
    /// Atlas.RunFailedTests); aus = Befehle, Code Lens und Lauf nach dem Build verschwinden.</summary>
    TestRun: Boolean;
    /// <summary>Tests nach jedem erfolgreichen Build des Testprojekts automatisch ausführen (#69, über die
    /// Compile-Ereignisse #527).</summary>
    TestsAfterBuild: Boolean;
    /// <summary>Vor „Tests ausführen“ das Testprojekt bauen (make); aus = die vorhandene Test-EXE läuft.</summary>
    TestsBuildFirst: Boolean;
    /// <summary>Befehl „Betroffene Tests ausführen“ (#1353, Atlas.RunAffectedTests); tests.affected in settings.json,
    /// der Server liest denselben Wert (--affected-tests, get_affected_tests).</summary>
    TestsAffected: Boolean;
    /// <summary>Befehl „Leckprüfung einrichten …“ (#1880, tests.leakSetup).</summary>
    TestsLeakSetup: Boolean;
    /// <summary>Ebenen von der Änderung bis zum Test (#1353, tests.affectedDepth), MinTestsAffectedDepth bis
    /// MaxTestsAffectedDepth.</summary>
    TestsAffectedDepth: Integer;
    /// <summary>Vor jedem git commit die betroffenen Tests anbieten (#1353): Atlas legt dafür einen
    /// pre-commit-Hook an (Atlas.IDE.Tests.Testing.AffectedHook).</summary>
    TestsAffectedBeforeCommit: Boolean;
    /// <summary>Veraltete Testergebnisse (#1770, tests.stale): Wurde der Rumpf eines Tests seit dem Lauf geändert
    /// (ohne Leerraum und Kommentare), zeigt die Code Lens den alten Stand grau „(veraltet)“ und die Zählung nimmt ihn
    /// nicht als bestanden; dazu der Befehl „Veraltete Tests ausführen“. Aus = Stand wie nach dem Lauf.</summary>
    TestsStale: Boolean;
    /// <summary>Auch Änderungen an den Units, die die Testunit verwendet und die im Testprojekt liegen, machen das
    /// Ergebnis veraltet (#1770, tests.stale.units).</summary>
    TestsStaleUnits: Boolean;
    /// <summary>Ebenen vom Test bis zur Methode für die Marke „getestet von“ (#1778, tests.coveredBy.depth);
    /// 1 = nur Tests, die die Methode direkt aufrufen.</summary>
    TestsCoveredByDepth: Integer;
    /// <summary>Marke „getestet von“ auch an privaten und geschützten Methoden (#1778, tests.coveredBy.private).
    /// </summary>
    TestsCoveredByPrivate: Boolean;
    /// <summary>Unter diesem Anteil getesteter Methoden ist die Marke „n von m Methoden getestet“ gelb (#1783,
    /// tests.untested.warnPercent).</summary>
    TestsUntestedWarnPercent: Integer;
    /// <summary>Betroffene Tests nach dem Speichern im Hintergrund ausführen (#1775, tests.onSave): kein Fenster,
    /// Fortschritt und Ergebnis im Atlas-Statusfeld.</summary>
    TestsOnSave: Boolean;
    /// <summary>Mehr betroffene Tests als diese: kein Lauf im Hintergrund, nur ein Hinweis (#1775, tests.onSave.max),
    /// cMinTestsOnSaveMax bis cMaxTestsOnSaveMax.</summary>
    TestsOnSaveMax: Integer;
    /// <summary>Fehlschlag an der Anweisung statt am Methodenkopf (#1771, tests.failureAtAssert): Zeile aus dem
    /// Stacktrace des Berichts, sonst der eine Assert, dessen erwarteter Wert passt.</summary>
    TestsFailureAtAssert: Boolean;
    /// <summary>Hinter der Assert-Zeile kurz „erwartet 4, erhalten 3“ statt der ganzen Meldung (#1771,
    /// tests.failureInline).</summary>
    TestsFailureInline: Boolean;
    /// <summary>Befehl „Erwartet und erhalten vergleichen“ (#1779, tests.compare): Fenster mit beiden Werten in zwei
    /// Spalten, Unterschiede zeichengenau.</summary>
    TestsCompare: Boolean;
    /// <summary>JSON und XML vor dem Vergleich gleich einrücken (#1779, tests.compare.format).</summary>
    TestsCompareFormat: Boolean;
    /// <summary>Meldungen der Hilfs-Unit Atlas.Testing.Approval erkennen: Abweichung an der Testmarke, übernehmen,
    /// aufräumen (#1881, tests.approvalFiles).</summary>
    TestsApprovalFiles: Boolean;
    /// <summary>Dauer an den Marken der Testlinse, langsame Tests gelb, die langsamsten auf der Willkommensseite
    /// (#1772, tests.showDuration).</summary>
    TestsShowDuration: Boolean;
    /// <summary>Andockbares Fenster „Atlas-Tests“ mit allen Tests des Testprojekts (#1776, tests.window).</summary>
    TestsWindow: Boolean;
    /// <summary>Fenster „Atlas-Tests“ nach einem Lauf mit Fehlschlägen oder Abbruch zeigen (#2467,
    /// tests.window.openOnFailure).</summary>
    TestsWindowOnFailure: Boolean;
    /// <summary>Zuletzt rote Tests zuerst ausführen, den Rest danach (#2401, tests.failedFirst).</summary>
    TestsFailedFirst: Boolean;
    /// <summary>Testlisten im Fenster „Atlas-Tests“ (#2167, tests.lists).</summary>
    TestsLists: Boolean;
    /// <summary>Taste für die zuletzt benutzte Testliste (#2167, tests.lists.runKey; TShortCut, 0 = keine).</summary>
    TestsListsRunKey: Integer;
    /// <summary>Protokoll je Test im Fenster „Atlas-Tests“ (#2168, tests.log): Seitendatei für den Atlas-Logger.
    /// </summary>
    TestsLog: Boolean;
    /// <summary>Höchstens so viele Zeilen je Test im Protokoll (#2168, tests.log.maxLines), cMinTestsLogMaxLines bis
    /// cMaxTestsLogMaxLines.</summary>
    TestsLogMaxLines: Integer;
    /// <summary>Letzten Testlauf je Testprojekt für KI-Assistenten ablegen (#2409, tests.lastRun; MCP-Werkzeug
    /// get_last_tests).</summary>
    TestsLastRun: Boolean;
    /// <summary>Ab dieser Dauer (Millisekunden) gilt ein Test als langsam (#1772, tests.slowMs), cMinTestsSlowMs bis
    /// cMaxTestsSlowMs.</summary>
    TestsSlowMs: Integer;
    /// <summary>Zeitgrenze je Test in Sekunden (#2397, tests.testTimeoutSec): Läuft ein Test länger, gilt er als
    /// hängend, die Testanwendung wird beendet und der Rest des Laufs bleibt erhalten; 0 = aus,
    /// cMinTestsTestTimeoutSec bis cMaxTestsTestTimeoutSec.</summary>
    TestsTestTimeoutSec: Integer;
    /// <summary>[TestCase]-Fälle als Tabelle: Marke an der Testmethode und Befehl (#1879, tests.testCaseTable).
    /// </summary>
    TestsCaseTable: Boolean;
    /// <summary>Grenzfälle als Testfälle vorschlagen: Befehl im Kontextmenü und in der Palette (#2173,
    /// tests.boundaryCases).</summary>
    TestsBoundaryCases: Boolean;
    /// <summary>Höchstens so viele Grenzfälle je Routine (#2173, tests.boundaryCases.maxCases),
    /// cMinTestsBoundaryMax bis cMaxTestsBoundaryMax.</summary>
    TestsBoundaryMax: Integer;
    /// <summary>Lecks je Test (#1774, tests.leaks): Ein Test, den DUnitX nur wegen eines Lecks als fehlgeschlagen
    /// meldet, gilt als bestanden mit Leck (gelbe Marke, Warnung in Atlas-Probleme). Aus = wie im Bericht.</summary>
    TestsLeaks: Boolean;
    /// <summary>Vorgabe für „N-mal ausführen …“ (#1782, tests.repeat.count), cMinTestsRepeatCount bis
    /// cMaxTestsRepeatCount.</summary>
    TestsRepeatCount: Integer;
    /// <summary>Wackelnde Tests erkennen (#1773, tests.flaky): Verlauf der letzten Läufe je Test, Marke „wackelt“
    /// an der Testlinse und Filter im Fenster „Atlas-Tests“. Aus = kein Verlauf, keine Marke.</summary>
    TestsFlaky: Boolean;
    /// <summary>So viele Läufe merkt sich der Verlauf je Test (#1773, tests.flaky.runs), cMinTestsFlakyRuns bis
    /// cMaxTestsFlakyRuns.</summary>
    TestsFlakyRuns: Integer;
    /// <summary>Läufe je Benchmark-Messung nach dem Aufwärmlauf (#2622, tests.benchmark.runs),
    /// cMinTestsBenchmarkRuns bis cMaxTestsBenchmarkRuns.</summary>
    TestsBenchmarkRuns: Integer;
    /// <summary>Vergleich zum letzten Lauf zeigen: neu rot, wieder grün, weiter rot (#2404, tests.runChanges).
    /// </summary>
    TestsRunChanges: Boolean;
    /// <summary>Fehlschläge im Fenster „Atlas-Tests“ nach Ursache gruppieren (#2402, tests.groupByCause).</summary>
    TestsGroupByCause: Boolean;
    /// <summary>Langsamer gewordene Tests erkennen (#2398, tests.slowdown): Dauer im Verlauf gegen den Median der Läufe
    /// davor, Marke „3,1× langsamer“, Spalte und Filter in „Langsamste Tests“.</summary>
    TestsSlowdown: Boolean;
    /// <summary>Schwelle: so viel mal den Median (#2398, tests.slowdown.factor), cMinTestsSlowdownFactor bis
    /// cMaxTestsSlowdownFactor.</summary>
    TestsSlowdownFactor: Integer;
    /// <summary>... und mindestens so viele Millisekunden länger (#2398, tests.slowdown.minMs), cMinTestsSlowdownMinMs
    /// bis cMaxTestsSlowdownMinMs.</summary>
    TestsSlowdownMinMs: Integer;
    /// <summary>Verursacher eines reihenfolgeabhängigen Fehlschlags suchen (#2400, tests.bisect): Halbierung der Tests
    /// vor dem roten Test im Hintergrund.</summary>
    TestsBisect: Boolean;
    /// <summary>Läufe je Schritt der Suche (#2400, tests.bisect.repeats), cMinTestsBisectRepeats bis
    /// cMaxTestsBisectRepeats.</summary>
    TestsBisectRepeats: Integer;
    /// <summary>Befehl „Verursachenden Commit suchen“ (#3932, tests.breakingCommit).</summary>
    TestsBreakingCommit: Boolean;
    /// <summary>Befehl „Ursache unter meinen Änderungen suchen“ (#4003, tests.breakingChange).</summary>
    TestsBreakingChange: Boolean;
    /// <summary>Mutationslauf (#1460, tests.mutation, experimentell): Befehle „Mutationen der Methode/Unit/geänderter
    /// Methoden prüfen“ bauen je Mutant ein Schattenprojekt und führen die Tests aus; Ergebnis als Symbole in der
    /// Rinne.</summary>
    TestsMutation: Boolean;
    /// <summary>Symbole des Mutationslaufs im Editor anzeigen (#1460, tests.mutation.marks); nur die Anzeige,
    /// der Lauf hängt an TestsMutation.</summary>
    TestsMutationMarks: Boolean;
    /// <summary>Test für eine überlebende Mutante vorschlagen (#2406, tests.mutation.suggest): Befehl, der aus der
    /// Mutante Werte bestimmt, einen [TestCase] anlegt und die Routine danach erneut prüft.</summary>
    TestsMutationSuggest: Boolean;
    /// <summary>Zeitlimit je Mutant für die Tests in Sekunden (#1460, tests.mutation.timeoutSec),
    /// cMinTestsMutationTimeoutSec bis cMaxTestsMutationTimeoutSec; überschritten zählt als erkannt.</summary>
    TestsMutationTimeoutSec: Integer;
    /// <summary>Ab so vielen berührten Units gilt ein Test im Steckbrief als „breit“ (#2627, tests.profile.wideUnits),
    /// cMinTestsProfileWideUnits bis cMaxTestsProfileWideUnits.</summary>
    TestsProfileWideUnits: Integer;
    /// <summary>Operatoren des Mutationslaufs (#1460, tests.mutation.operators), Kennungen wie "boundary,
    /// equality"; leer = alle.</summary>
    TestsMutationOperators: string;
    /// <summary>Welche Tests der Mutationslauf je Mutant ausführt (#2399, tests.mutation.tests): "reaching" = nur
    /// die, die die mutierte Routine erreichen (Vorgabe), "all" = alle.</summary>
    TestsMutationTests: string;
    /// <summary>Ein Build gilt nur ohne Warnungen und Hinweise als erfolgreich (build.zeroHints, #530); Meldungen
    /// in der Basislinie zählen nicht. Bewertung in Atlas.Plugin.Build.Verdict.</summary>
    BuildZeroHints: Boolean;
    /// <summary>Kosten einer Änderung im interface-Teil in der Statusleiste (#554, build.showInterfaceCost):
    /// „interface-Änderung: N Units werden neu kompiliert“, solange die Einfügemarke im interface steht. Aus = kein
    /// Feld.</summary>
    ShowInterfaceCost: Boolean;
    /// <summary>Zusammenfassung nach jedem Build in der Atlas-Gruppe des Meldungsfensters (build.summary, #530).
    /// Ein Build, den zeroHints oder warningsAsErrors scheitern lassen, wird auch ohne sie gemeldet.</summary>
    BuildSummary: Boolean;
    /// <summary>Fenster „Versionsinfo“ (dialogs.versionInfo, #790): alle Versionsoptionen der Konfigurationen und
    /// Plattformen in einer Tabelle, Befehl „Versionsinfo (Atlas)“; aus = der Befehl verschwindet und Atlas zählt
    /// die Buildnummer nicht.</summary>
    DialogsVersionInfo: Boolean;
    /// <summary>Buildnummer durch Atlas erhöhen (dialogs.versionInfo.autoIncrement, #790): off, release (nach einem
    /// gelungenen Release-Build) oder always (nach jedem gelungenen Build). Zählt die IDE selbst
    /// (VerInfo_AutoGenVersion), erhöht Atlas nicht zusätzlich.</summary>
    DialogsVersionInfoAutoIncrement: string;
    /// <summary>Die Zusammenfassung vergleicht den Build mit dem letzten erfolgreichen derselben Konfiguration und
    /// Plattform: neue und weggefallene Meldungen, Dauer, Größe der Ausgabe (build.summary.compare, #2637).
    /// </summary>
    BuildSummaryCompare: Boolean;
    /// <summary>Ab dieser Zunahme der Größe der Ausgabe in Prozent hebt die Zusammenfassung sie hervor
    /// (build.summary.sizePercent, #2637), cCompareMinPercent bis cCompareMaxPercent.</summary>
    BuildSummarySizePercent: Integer;
    /// <summary>Ab dieser Zunahme der Dauer in Prozent hebt die Zusammenfassung sie hervor
    /// (build.summary.durationPercent, #2637).</summary>
    BuildSummaryDurationPercent: Integer;
    /// <summary>Codes von Warnungen und Hinweisen, die als Fehler zählen (build.warningsAsErrors, #530), z. B.
    /// "W1035, H2164"; gespeichert in der Form von TAtlasBuildVerdicts.NormalizeCodes.</summary>
    BuildWarningsAsErrors: string;
    /// <summary>Fenster „Compiler-Schalter“ (#558, build.compilerSwitches, Befehl Atlas.CompilerSwitches): wirksame
    /// Schalter R, Q, O, C, I, A, HINTS, WARNINGS, abgeschaltete Warnungen und aktive Symbole an der Cursorposition
    /// mit Herkunft (Projektoption, Include-Datei, Direktive mit Zeile); Abweichungen von der .dproj hervorgehoben.
    /// Aus = kein Fenster, kein Befehl, keine Anfrage.</summary>
    BuildCompilerSwitches: Boolean;
    /// <summary>Nach einem erfolgreichen Release-Build des Benutzers eine Zeile in der Meldungsansicht, welche
    /// Laufzeitdateien fehlen oder nur in der Delphi-Installation liegen (#573, build.runtimeFilesAfterRelease). Der
    /// Befehl „Laufzeitdateien ermitteln“ wirkt davon unabhängig.</summary>
    BuildRuntimeFilesAfterRelease: Boolean;
    /// <summary>Nach einem erfolgreichen Build des Benutzers eine Zeile in der Meldungsansicht mit der Größe der exe
    /// und der größten Zunahme je Unit (#559, build.analyzeExeSize). Der Befehl „Größe der exe“ wirkt davon
    /// unabhängig. Braucht die detaillierte Map-Datei in den Projektoptionen.</summary>
    BuildAnalyzeExeSize: Boolean;
    /// <summary>Beim Bauen eines installierten Design-Packages dieses vorher aus der IDE entladen (offene Formulare
    /// mit Komponenten daraus nach Rückfrage schließen) und nach dem Build neu laden (#534,
    /// build.reloadPackages). Aus = die IDE verhält sich wie bisher.</summary>
    BuildReloadPackages: Boolean;
    /// <summary>Suchfenster für Projektoptionen (#792, dialogs.projectOptionsSearch, Befehl Atlas.ProjectOptionSearch
    /// und Präfix „option:“ der Befehlspalette): Option nach Name, Compiler-Schalter oder Wert finden, mit Seite und
    /// Wert je Konfiguration. Aus = kein Befehl, kein Präfix, keine Anfrage.</summary>
    DialogsProjectOptionsSearch: Boolean;
    /// <summary>Pfad-Editor für Such- und Bibliothekspfade (#781, dialogs.pathEditor, Befehle Atlas.PathEditorSearch
    /// und Atlas.PathEditorLibrary): Liste mit aufgelöstem Pfad, Zustand je Eintrag, Abgleich der Konfigurationen und
    /// Einfügen einer ;-Liste. Aus = keine Befehle, kein Fenster. Der IDE-Dialog bleibt unverändert.</summary>
    DialogsPathEditor: Boolean;
    /// <summary>Suchpfad-Doktor (#2624, build.searchPathDoctor, Befehl Atlas.UnitSources): Units, die mehrfach auf den
    /// Such- und Bibliothekspfaden liegen, und veraltete .dcu des aktiven Projekts mit Aktionen. Aus = kein Befehl,
    /// kein Fenster, keine Anfrage.</summary>
    BuildSearchPathDoctor: Boolean;
    /// <summary>Bedingte Symbole (#572, build.conditionalSymbols, Befehl Atlas.ConditionalSymbols): Abfragen von
    /// Symbolen, die nirgends gesetzt sind, und Symbole, die nie abgefragt werden, im aktiven Projekt. Aus = kein
    /// Befehl, kein Fenster, keine Anfrage. Die Regel undefined-conditional schaltet sich je Regel ab.</summary>
    BuildConditionalSymbols: Boolean;
    /// <summary>Veraltete Versionszweige (#574, build.obsoleteBranches, Befehl Atlas.ObsoleteBranches): löst die
    /// Zweige, die für alle unterstützten Delphi-Versionen gleich ausfallen, im ganzen Projekt auf (Vorschau, ein
    /// Rückgängig-Schritt je Datei). Aus = kein Befehl, keine Anfrage. Die Regel obsolete-version-branch schaltet sich
    /// je Regel ab.</summary>
    BuildObsoleteBranches: Boolean;
    /// <summary>Feld in der Statusleiste mit den Schaltern, die an der Cursorposition von der .dproj abweichen („R−
    /// Q− HINTS OFF“; #558, build.showSwitchesInStatusBar); ohne Abweichung kein Feld. Ein Klick öffnet das Fenster
    /// „Compiler-Schalter“.</summary>
    BuildSwitchesInStatusBar: Boolean;
    /// <summary>Wahrscheinliche Folgefehler im Fenster „Compilermeldungen“ abgeschwächt zeigen
    /// (build.dimFollowUpErrors, #560); aus = alle Meldungen sehen gleich aus.</summary>
    BuildDimFollowUpErrors: Boolean;
    /// <summary>Nach einem erfolgreichen Bauen die Fehler der Error Insight mit dem Compiler vergleichen und die
    /// unbestätigten im Statusfeld zählen (#567, build.errorInsightCheck).</summary>
    BuildErrorInsightCheck: Boolean;
    /// <summary>Internes Merkmal: Das einmalige Angebot, die Error Insight abzuschalten, wurde schon gezeigt (#567,
    /// build.errorInsightOffered).</summary>
    BuildErrorInsightOffered: Boolean;
    /// <summary>Nach jedem Bau die Compilermeldungen mit den Atlas-Befunden vergleichen und sammeln, was keine Regel
    /// meldet (#3933, build.ruleGaps).</summary>
    BuildRuleGaps: Boolean;
    /// <summary>Internes Merkmal: zuletzt genutzte Größe des Dialogs „Atlas-Regellücken“, etwa „760x470“; leer =
    /// Vorgabe (#3933, build.ruleGapsSize).</summary>
    BuildRuleGapsSize: string;
    /// <summary>Marken an den Editor-Reitern für Fehler und Warnungen (#563, build.tabMarkers): all = Compiler und
    /// Atlas, compiler = nur Compilermeldungen, off = keine.</summary>
    BuildTabMarkers: string;
    /// <summary>Bei einem internen Compilerfehler (F2084, „Out of memory“ des Compilers) einen Dialog mit den
    /// Schritten zeigen, die meist helfen (#566, build.internalErrorHelp).</summary>
    BuildInternalErrorHelp: Boolean;
    /// <summary>Nach dem Speichern einer Unit im Statusfeld zeigen, wie viele Units eine Änderung im interface neu
    /// übersetzen lässt und wie lange das etwa dauert (#2636, build.interfaceChangeCost).</summary>
    BuildInterfaceChangeCost: Boolean;
    /// <summary>Release-Build-Wächter (#533, build.releaseGuard): vor make und build in einer Release-Konfiguration
    /// die Projektoptionen prüfen, dazu der Befehl „Release-Build prüfen“ (Atlas.CheckRelease) mit Tipp. Aus = keine
    /// Prüfung, Befehl und Tipp verschwinden.</summary>
    ReleaseGuard: Boolean;
    /// <summary>Verhalten bei Verstößen (build.gate, #529): off, warn oder block (bricht den Build ab). Gilt für die
    /// Prüfung vor dem Kompilieren (off = keine Prüfung) und den Release-Wächter (#533, off und warn melden nur).
    /// </summary>
    BuildGate: string;
    /// <summary>Projektaufgaben (#900, tasks.enabled): Aufgaben aus dem Abschnitt „tasks“ von atlas.json mit Befehlen,
    /// Menü Atlas › Aufgaben, Tasten je Aufgabe, Statusfeld und Schnellaktion. Aus = keine Befehle, kein Menü, keine
    /// Tasten und kein Lauf vor dem Build.</summary>
    TasksEnabled: Boolean;
    /// <summary>Fundstellen der Ausgabe als Befunde in Problemliste und Editor (tasks.problemsFromOutput); aus = nur
    /// die Ausgabe im Register „Atlas-Aufgaben“.</summary>
    TasksProblemsFromOutput: Boolean;
    /// <summary>Aufgaben der Gruppe „check“ vor jedem Compile/Build (tasks.beforeBuild): off, warn (Build läuft,
    /// Befunde erscheinen) oder block (Exit-Code ungleich 0 oder Fehler brechen den Build ab). „beforeBuild“ einer
    /// Aufgabe überschreibt den Wert.</summary>
    TasksBeforeBuild: string;
    /// <summary>Geänderte Dateien vor dem Start einer Aufgabe speichern (tasks.saveBeforeRun).</summary>
    TasksSaveBeforeRun: Boolean;
    /// <summary>„Alle Prüfungen ausführen“ und der Lauf vor dem Build starten die check-Aufgaben gleichzeitig
    /// (tasks.runChecksParallel); aus = nacheinander.</summary>
    TasksRunChecksParallel: Boolean;
    /// <summary>Register „Atlas-Aufgaben“ zeigt nur die erkannten Fundstellen (tasks.onlyFindings); aus = die ganze
    /// Ausgabe. Umschaltbar über den Befehl „Aufgaben: nur Befunde / ganze Ausgabe“.</summary>
    TasksOnlyFindings: Boolean;
    /// <summary>Die Schnellaktion „Aufgaben einrichten …“ der Willkommensseite schlägt vor, Projektaufgaben aus
    /// vorhandenen Skripten anzulegen, wenn das Projekt Kandidaten, aber keine Aufgaben hat
    /// (taskRunner.suggestSetup, #2298).</summary>
    TasksSuggestSetup: Boolean;
    /// <summary>Aufgaben mit runOn "save" starten nach dem Speichern einer passenden Datei, 2 s entprellt
    /// (taskRunner.runOnSave, #2299). Hauptschalter; ohne ihn gelten nur die von Hand gestarteten.</summary>
    TasksRunOnSave: Boolean;
    /// <summary>Startprofile führen ihre Aufgaben before (vor dem Start) und after (nach dem Ende des Programms) aus
    /// (taskRunner.startProfiles, #2300). Aus = „Start“ und „Ohne Debugger starten“ wie ohne Atlas.</summary>
    TasksStartProfiles: Boolean;
    /// <summary>Zeitlimit der Prüfung vor dem Kompilieren in ms (build.gateTimeoutMs, #529); danach läuft der
    /// Compile ungeprüft.</summary>
    BuildGateTimeoutMs: Integer;
    /// <summary>Ein Build des Benutzers, der länger dauert (Sekunden), meldet sein Ende außerhalb der IDE, wenn sie
    /// nicht im Vordergrund ist (build.notifyAfterSeconds, #535); 0 = aus.</summary>
    BuildNotifyAfterSeconds: Integer;
    /// <summary>Kompilierreihenfolge der Projektgruppe vor jedem Gruppen-Build prüfen (build.checkGroupOrder, #557).
    /// </summary>
    BuildCheckGroupOrder: Boolean;
    /// <summary>Ausgabeordner der Gruppe mitprüfen (build.checkOutputDirs, #562).</summary>
    BuildCheckOutputDirs: Boolean;
    /// <summary>Nach den Compilerfehlern F2051, F2063 und F2084 die .dcu im Suchpfad auf veraltete, doppelte und
    /// fremde prüfen und melden (build.checkDcus, #552).</summary>
    BuildCheckDcus: Boolean;
    /// <summary>Kombinationen für „Alle Kombinationen bauen“ (build.matrix, #553): „Konfiguration|Plattform“ durch
    /// Komma getrennt; leer = alle, die das Projekt kennt.</summary>
    BuildMatrix: string;
    /// <summary>So viele erfolgreiche Builds merkt sich Atlas für „Was hat den Build kaputt gemacht?“
    /// (build.snapshots, #555); 0 = aus.</summary>
    BuildSnapshots: Integer;
    /// <summary>Ab wie viel Prozent des Medians der letzten 20 vergleichbaren Builds ein Build als langsam gemeldet
    /// wird (build.slowBuildPercent, #570); 0 = aus.</summary>
    BuildSlowBuildPercent: Integer;
    /// <summary>Bau-Zwilling anbieten (build.twin.enabled, #2303).</summary>
    BuildTwinEnabled: Boolean;
    /// <summary>Weg des Zwillings (build.twin.way): auto (MSBuild mit dem Kommandozeilen-Compiler, wo Delphi ihn
    /// erlaubt, sonst die zweite IDE), compiler oder ide.</summary>
    BuildTwinWay: string;
    /// <summary>Pfad von Tools\Build-Ide.ps1 (build.twin.script); leer = im Projektordner oder darüber
    /// suchen.</summary>
    BuildTwinScript: string;
    /// <summary>Ziele des Zwillings (build.twin.targets): „Plattform/Konfiguration“ durch Komma getrennt; leer = wie im
    /// Projekt eingestellt.</summary>
    BuildTwinTargets: string;
    /// <summary>Auslöser des Zwillings (build.twin.trigger): manual (nur der Befehl), commit (neuer Stand der
    /// Arbeitskopie) oder idle (gespeichert und Ruhe in der IDE).</summary>
    BuildTwinTrigger: string;
    /// <summary>Der Zwilling baut eine Kopie des Arbeitsstands samt ungespeicherten Puffern (build.twin.snapshot);
    /// aus = den Stand auf der Platte im Arbeitsordner.</summary>
    BuildTwinSnapshot: Boolean;
    /// <summary>Testprojekte, die nach ihrem Bau im Zwilling laufen (build.twin.tests): Namen ohne Endung, auch mit *,
    /// durch Komma getrennt; leer = keine.</summary>
    BuildTwinTests: string;
    /// <summary>Stufe der Prüfung je Branch (build.gateByBranch, #2634): „Muster=Stufe“ durch Semikolon getrennt,
    /// z. B. "main=block; release/*=block; claude/*=off"; leer = es gilt build.gate. atlas.json des Projekts
    /// überdeckt sie.</summary>
    BuildGateByBranch: string;
    /// <summary>Ein blockierter Build (build.gate = block) lässt sich einmal mit Grund übersteuern
    /// (build.gateOverride, #2639): Nach dem Abbruch erscheint der Dialog „Build blockiert“; aus = das Gate verhält
    /// sich wie bisher (stilles Übergehen binnen 10 s).</summary>
    BuildGateOverride: Boolean;
    /// <summary>Fehlende Begleitänderungen (coChange der atlas.json) in der Prüfung vor dem Compile melden
    /// (build.gateCoChange, #3921): verglichen werden die nicht eingecheckten Änderungen; mit Schweregrad Fehler zählen
    /// sie wie jeder Fehler für build.gate.</summary>
    BuildGateCoChange: Boolean;
    /// <summary>SDK der Zielplattform vor dem Bauen prüfen (buildPipeline.sdkCheck, #2659): Für Linux64, macOS,
    /// Android und iOS meldet die Pipeline ein fehlendes oder dem Profil nicht zugeordnetes SDK vor dem Bauen; mit
    /// build.gate = block bricht es den Lauf ab. Aus = kein Schritt.</summary>
    BuildSdkCheck: Boolean;
    /// <summary>Befehl „Auslieferung prüfen“ (buildPipeline.delivery, #2661): fasst Release-Optionen, Version,
    /// Manifest, Symbol, Ressourcen und Bereitstellung des aktiven Projekts mit einer Ampel je Punkt zusammen.
    /// </summary>
    BuildDelivery: Boolean;
    /// <summary>Punkte der Auslieferungsseite (buildPipeline.delivery.checks): Namen release, version, manifest, icon,
    /// resources, deployment durch Komma, "-Name" schaltet einen Punkt ab; leer = alle.</summary>
    BuildDeliveryChecks: string;
    /// <summary>Befehl „Build-Ereignisse anzeigen“ (buildPipeline.buildEvents, #3950): zeigt Pre-Build-, Pre-Link-
    /// und Post-Build-Ereignis der aktiven Konfiguration und Plattform mit Befunden im Meldungsfenster.</summary>
    BuildEventsView: Boolean;
    /// <summary>Geladene Bibliotheken und Pflichtdateien prüfen (buildPipeline.deploymentCheck, #2659): off, warn
    /// oder block. Fehlt eine Datei in der Bereitstellung der Plattform bzw. im Ausgabeordner, meldet die Pipeline
    /// es; nur mit block bricht sie den Lauf ab.</summary>
    BuildDeploymentCheck: string;
    /// <summary>Quelltextstand vor dem Build in eine Include-Datei schreiben (build.sourceInfo, #2628, #532): Commit,
    /// Branch, geänderte Dateien, Datum, Konfiguration und Plattform als Konstanten für {$I Projekt.BuildInfo.inc}.
    /// </summary>
    BuildSourceInfo: Boolean;
    /// <summary>Name der Include-Datei (build.sourceInfo.file), relativ zur .dproj; leer =
    /// &lt;Projekt&gt;.BuildInfo.inc.</summary>
    BuildSourceInfoFile: string;
    /// <summary>Schlüssel der Versionsinformationen, der für den Build „Branch Commit“ trägt
    /// (build.sourceInfo.versionKey); leer = keiner.</summary>
    BuildSourceInfoVersionKey: string;
    /// <summary>Build-Nummer der Versionsinformationen mit jedem Build um eins erhöhen
    /// (build.sourceInfo.incrementBuild, #532).</summary>
    BuildSourceInfoIncrement: Boolean;
    /// <summary>Konfigurationen, die außer „Release“ als Release gelten (build.releaseConfigs), durch Komma
    /// getrennt.</summary>
    ReleaseConfigs: string;
    /// <summary>Prüfungen des Release-Wächters mit an/aus und Sollwert (build.releaseChecks), Textform wie
    /// TAtlasReleaseChecks.ToText, z. B. "debugDefine,debugInfo=off,-assertions=off,…".</summary>
    ReleaseChecks: string;
    /// <summary>Masken der Units nur zum Entwickeln, die in der uses der .dpr in {$IFDEF DEBUG} stehen sollen
    /// (build.releaseDebugUnits, #2301), durch Komma getrennt.</summary>
    ReleaseDebugUnits: string;
    /// <summary>Woher der Release-Wächter die Version nimmt, die das Programm führt (build.releaseVersionSource,
    /// #2642): "tag" oder Unit.Typ.Konstante; '' = keine Prüfung.</summary>
    ReleaseVersionSource: string;
    /// <summary>Stückliste (SBOM) schreiben (build.sbom, #3617): off oder afterRelease (nach jedem erfolgreichen
    /// Release-Build neben die Exe).</summary>
    ReleaseSbom: string;
    /// <summary>Format der Stückliste (build.sbomFormat, #3617): cyclonedx (CycloneDX 1.6) oder spdx (SPDX 3.0.1).
    /// </summary>
    ReleaseSbomFormat: string;
    /// <summary>Fenster „Atlas Components“ (build.componentsWindow, #3618): Stückliste des aktiven Projekts mit Befehl
    /// und Menüeintrag. Aus = weder Fenster noch Befehl.</summary>
    BuildComponentsWindow: Boolean;
    /// <summary>Trennzeichen des CSV-Exports im Fenster „Atlas Components“ (build.componentsCsvSeparator, #3886): ein
    /// Zeichen oder \t; '' = Listentrennzeichen des Systems.</summary>
    BuildComponentsCsvSeparator: string;
    /// <summary>Modul-Schalter tests.enabled (#1454): DUnitX-Tests; aus = die wirksamen Werte aller Einstellungen des
    /// Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    TestsEnabled: Boolean;
    /// <summary>Modul-Schalter buildTools.enabled (#1454): Build-Werkzeuge; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    BuildToolsEnabled: Boolean;
    /// <summary>Modul-Schalter buildPipeline.enabled (#1455): Build-Pipeline; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    BuildPipelineEnabled: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginBuildSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Teil von Normalize: Bauen beim Öffnen.</summary>
    procedure NormalizeOnOpen;
    /// <summary>Teil von Normalize: Release-Wächter und Stückliste (build.release*, build.sbom*).</summary>
    procedure NormalizeRelease;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Tests (tests.*).</summary>
    procedure DefaultTests;
    /// <summary>Vorgaben der Einstellungen zu Compilerschaltern, Meldungsfenster und Error Insight.</summary>
    procedure DefaultCompilerMessages;
    /// <summary>Austausch der Einstellungen zu Compilerschaltern, Meldungsfenster und Error Insight.</summary>
    procedure ExchangeCompilerMessages(const AIo: TAtlasSettingsExchange);
    /// <summary>Einstellungen der Tests (tests.*) über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeTests(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Projektaufgaben (tasks.*).</summary>
    procedure DefaultTasks;
    /// <summary>Einstellungen der Projektaufgaben (tasks.*) über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeTasks(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Schalter für MCP und KI-Assistenten (aus Defaults ausgelagert, Längengrenze).</summary>
    procedure DefaultAssistants;
    /// <summary>Schalter für MCP und KI-Assistenten über AIo lesen bzw. schreiben (aus Exchange ausgelagert).</summary>
    procedure ExchangeAssistants(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Zusammenfassung nach dem Build (build.summary*).</summary>
    procedure DefaultSummary;
    /// <summary>Einstellungen der Zusammenfassung (build.summary*) über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeSummary(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Prüfung von SDK und Bereitstellung (buildPipeline.sdkCheck, .deploymentCheck).</summary>
    procedure DefaultDelivery;
    /// <summary>Einstellungen der Prüfung von SDK und Bereitstellung über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeDelivery(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben des Release-Wächters (build.release*).</summary>
    procedure DefaultRelease;
    /// <summary>Einstellungen des Release-Wächters (build.release*) über AIo lesen bzw. schreiben.</summary>
    procedure ExchangeRelease(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Text.Csv,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Build.LongBuild,
  Atlas.Plugin.Build.OpenBuildSettings,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.SlowBuild,
  Atlas.Plugin.Build.Verdict;

/// <summary>Bekannter Wert aus ANames klein (tasks.beforeBuild, build.stopRunningProgram, build.tabMarkers), sonst
/// der erste.</summary>
function NormalizedName(const AText: string; const ANames: array of string): string;
var
  mName: string;
begin
  for mName in ANames do
  begin
    if SameText(Trim(AText), mName) then
    begin
      Exit(mName);
    end;
  end;
  Result := ANames[0];
end;

{ TAtlasPluginBuildSettings }

class function TAtlasPluginBuildSettings.Defaults: TAtlasPluginBuildSettings;
begin
  // Die Prüfung in der IDE zeigt deren Fortschritt; Standard ist die Prüfung des Servers mit dcc (compiler.onSave).
  Result.CheckOnSave := False;
  Result.CompileOnSave := False;
  Result.CheckOnSaveDelayMs := cDefaultCheckDelay;
  Result.CheckOnSaveMaxMs := cDefaultCheckMax;
  Result.DefaultAssistants;
  Result.BuildOnOpen := False;
  Result.BuildOnOpenKind := TAtlasOpenBuildSettings.KindName(TAtlasCompileKind.Make);
  Result.BuildOnOpenScope := TAtlasOpenBuildSettings.cScopeNames[TAtlasOpenBuildScope.All];
  Result.BuildOnOpenDelayMs := TAtlasOpenBuildSettings.cDefaultDelayMs;
  Result.BuildOnOpenExclude := '';
  Result.BuildOnOpenConfig := '';
  Result.BuildOnOpenPlatform := '';
  Result.BuildStopRunningProgram := cStopRunningProgramNames[0];
  Result.BuildAutoRebuild := cAutoRebuildNames[0];
  Result.DefaultTests;
  Result.BuildZeroHints := False;
  Result.ShowInterfaceCost := True;
  Result.DialogsVersionInfo := True;
  Result.DialogsVersionInfoAutoIncrement := cVersionAutoIncrementNames[0];
  Result.DefaultSummary;
  Result.BuildWarningsAsErrors := '';
  Result.DefaultCompilerMessages;
  Result.BuildRuntimeFilesAfterRelease := False;
  Result.BuildAnalyzeExeSize := True;
  Result.BuildReloadPackages := False;
  Result.DialogsProjectOptionsSearch := True;
  Result.DialogsPathEditor := True;
  Result.BuildSearchPathDoctor := True;
  Result.BuildConditionalSymbols := True;
  Result.BuildObsoleteBranches := True;
  Result.ReleaseGuard := True;
  Result.BuildGate := 'off';
  Result.DefaultTasks;
  Result.BuildGateTimeoutMs := TAtlasBuildPipelineSettings.cGateDefaultTimeoutMs;
  Result.BuildNotifyAfterSeconds := TAtlasLongBuild.cDefaultSeconds;
  Result.BuildCheckGroupOrder := True;
  Result.BuildCheckOutputDirs := True;
  Result.BuildCheckDcus := True;
  Result.BuildMatrix := '';
  Result.BuildSnapshots := cDefaultSnapshots;
  Result.BuildSlowBuildPercent := TAtlasSlowBuild.cDefaultPercent;
  Result.BuildTwinEnabled := True;
  Result.BuildTwinScript := '';
  Result.BuildTwinWay := cBuildTwinWayNames[0];
  Result.BuildTwinTargets := '';
  Result.BuildTwinTrigger := cBuildTwinTriggerNames[0];
  Result.BuildTwinSnapshot := True;
  Result.BuildTwinTests := '';
  Result.BuildGateByBranch := '';
  Result.BuildGateOverride := True;
  Result.BuildGateCoChange := True;
  Result.DefaultDelivery;
  Result.DefaultRelease;
  Result.TestsEnabled := True;
  Result.BuildToolsEnabled := True;
  Result.BuildPipelineEnabled := True;
end;

procedure TAtlasPluginBuildSettings.NormalizeRelease;
begin
  ReleaseConfigs := TAtlasBuildPipelineSettings.NormalizedConfigurations(ReleaseConfigs);
  ReleaseChecks := TAtlasReleaseChecks.Normalized(ReleaseChecks);
  ReleaseDebugUnits := TAtlasBuildPipelineSettings.NormalizedDebugUnits(ReleaseDebugUnits);
  ReleaseVersionSource := TAtlasBuildPipelineSettings.NormalizedVersionSource(ReleaseVersionSource);
  ReleaseSbom := TAtlasBuildPipelineSettings.NormalizedSbom(ReleaseSbom);
  ReleaseSbomFormat := TAtlasBuildPipelineSettings.NormalizedSbomFormat(ReleaseSbomFormat);
  BuildComponentsCsvSeparator := TTextCsv.NormalizedSeparator(BuildComponentsCsvSeparator);
end;

procedure TAtlasPluginBuildSettings.NormalizeOnOpen;
begin
  BuildOnOpenKind := TAtlasOpenBuildSettings.KindName(TAtlasOpenBuildSettings.KindOf(BuildOnOpenKind));
  BuildOnOpenScope := TAtlasOpenBuildSettings.cScopeNames[TAtlasOpenBuildSettings.ScopeOf(BuildOnOpenScope)];
  BuildOnOpenDelayMs := EnsureRange(BuildOnOpenDelayMs, TAtlasOpenBuildSettings.cMinDelayMs,
    TAtlasOpenBuildSettings.cMaxDelayMs);
  BuildOnOpenExclude := TAtlasOpenBuildSettings.NormalizedExclude(BuildOnOpenExclude);
  BuildOnOpenConfig := Trim(BuildOnOpenConfig);
  BuildOnOpenPlatform := Trim(BuildOnOpenPlatform);
end;

procedure TAtlasPluginBuildSettings.Normalize;
begin
  CheckOnSaveDelayMs := EnsureRange(CheckOnSaveDelayMs, cMinCheckDelay, cMaxCheckDelay);
  CheckOnSaveMaxMs := EnsureRange(CheckOnSaveMaxMs, cMinCheckMax, cMaxCheckMax);
  NormalizeOnOpen;
  BuildStopRunningProgram := NormalizedName(BuildStopRunningProgram, cStopRunningProgramNames);
  BuildAutoRebuild := NormalizedName(BuildAutoRebuild, cAutoRebuildNames);
  BuildTwinTrigger := NormalizedName(BuildTwinTrigger, cBuildTwinTriggerNames);
  BuildTwinWay := NormalizedName(BuildTwinWay, cBuildTwinWayNames);
  BuildTabMarkers := NormalizedName(BuildTabMarkers, cBuildTabMarkerNames);
  // Nach dem Speichern genau eins von beiden: Die Syntaxprüfung der IDE gewinnt.
  if CheckOnSave then
  begin
    CompileOnSave := False;
  end;
  BuildGate := TAtlasBuildPipelineSettings.cGateNames[TAtlasBuildPipelineSettings.GateOf(BuildGate)];
  TasksBeforeBuild := NormalizedName(TasksBeforeBuild, cTasksBeforeBuildNames);
  BuildGateTimeoutMs := EnsureRange(BuildGateTimeoutMs, TAtlasBuildPipelineSettings.cGateMinTimeoutMs,
    TAtlasBuildPipelineSettings.cGateMaxTimeoutMs);
  BuildGateByBranch := TAtlasGateBranches.Normalized(BuildGateByBranch);
  DialogsVersionInfoAutoIncrement := NormalizedName(DialogsVersionInfoAutoIncrement, cVersionAutoIncrementNames);
  BuildSnapshots := EnsureRange(BuildSnapshots, 0, cMaxSnapshots);
  BuildSlowBuildPercent := EnsureRange(BuildSlowBuildPercent, 0, TAtlasSlowBuild.cMaxPercent);
  BuildNotifyAfterSeconds := EnsureRange(BuildNotifyAfterSeconds, 0, TAtlasLongBuild.cMaxSeconds);
  BuildDeploymentCheck := TAtlasBuildPipelineSettings.cGateNames[TAtlasBuildPipelineSettings.GateOf(
    BuildDeploymentCheck)];
  BuildSourceInfoFile := Trim(BuildSourceInfoFile);
  BuildDeliveryChecks := Trim(BuildDeliveryChecks);
  BuildSourceInfoVersionKey := Trim(BuildSourceInfoVersionKey);
  BuildSummarySizePercent := EnsureRange(BuildSummarySizePercent, TAtlasBuildPipelineSettings.cCompareMinPercent,
    TAtlasBuildPipelineSettings.cCompareMaxPercent);
  BuildSummaryDurationPercent := EnsureRange(BuildSummaryDurationPercent,
    TAtlasBuildPipelineSettings.cCompareMinPercent, TAtlasBuildPipelineSettings.cCompareMaxPercent);
  BuildWarningsAsErrors := TAtlasBuildVerdicts.NormalizeCodes(BuildWarningsAsErrors);
  NormalizeRelease;
  AssistantsLinkMentionKey := EnsureRange(AssistantsLinkMentionKey, 0, $FFFF);
  TestsAffectedDepth := EnsureRange(TestsAffectedDepth, cMinTestsAffectedDepth, cMaxTestsAffectedDepth);
  TestsCoveredByDepth := EnsureRange(TestsCoveredByDepth, cMinTestsCoveredByDepth, cMaxTestsCoveredByDepth);
  TestsUntestedWarnPercent := EnsureRange(TestsUntestedWarnPercent, cMinTestsUntestedWarnPercent,
    cMaxTestsUntestedWarnPercent);
  TestsOnSaveMax := EnsureRange(TestsOnSaveMax, cMinTestsOnSaveMax, cMaxTestsOnSaveMax);
  TestsSlowMs := EnsureRange(TestsSlowMs, cMinTestsSlowMs, cMaxTestsSlowMs);
  TestsTestTimeoutSec := EnsureRange(TestsTestTimeoutSec, cMinTestsTestTimeoutSec, cMaxTestsTestTimeoutSec);
  TestsRepeatCount := EnsureRange(TestsRepeatCount, cMinTestsRepeatCount, cMaxTestsRepeatCount);
  TestsFlakyRuns := EnsureRange(TestsFlakyRuns, cMinTestsFlakyRuns, cMaxTestsFlakyRuns);
  TestsBenchmarkRuns := EnsureRange(TestsBenchmarkRuns, cMinTestsBenchmarkRuns, cMaxTestsBenchmarkRuns);
  TestsSlowdownFactor := EnsureRange(TestsSlowdownFactor, cMinTestsSlowdownFactor, cMaxTestsSlowdownFactor);
  TestsSlowdownMinMs := EnsureRange(TestsSlowdownMinMs, cMinTestsSlowdownMinMs, cMaxTestsSlowdownMinMs);
  TestsBisectRepeats := EnsureRange(TestsBisectRepeats, cMinTestsBisectRepeats, cMaxTestsBisectRepeats);
  TestsMutationTimeoutSec := EnsureRange(TestsMutationTimeoutSec, cMinTestsMutationTimeoutSec,
    cMaxTestsMutationTimeoutSec);
  TestsProfileWideUnits := EnsureRange(TestsProfileWideUnits, cMinTestsProfileWideUnits, cMaxTestsProfileWideUnits);
  TestsMutationOperators := Trim(TestsMutationOperators);
  TestsMutationTests := Choice(TestsMutationTests, ['reaching', 'all']);
  TestsBoundaryMax := EnsureRange(TestsBoundaryMax, cMinTestsBoundaryMax, cMaxTestsBoundaryMax);
  TestsListsRunKey := EnsureRange(TestsListsRunKey, 0, $FFFF);
  TestsLogMaxLines := EnsureRange(TestsLogMaxLines, cMinTestsLogMaxLines, cMaxTestsLogMaxLines);
  AssistantsContextSelectionMax := EnsureRange(AssistantsContextSelectionMax, cMinAssistantsContextSelectionMax,
    cMaxAssistantsContextSelectionMax);
  AssistantsLogMax := EnsureRange(AssistantsLogMax, cMinAssistantsLogMax, cMaxAssistantsLogMax);
end;

procedure TAtlasPluginBuildSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('CheckOnSave', CheckOnSave);
  AIo.Flag('CompileOnSave', CompileOnSave);
  AIo.Number('CheckOnSaveDelayMs', CheckOnSaveDelayMs);
  AIo.Number('CheckOnSaveMaxMs', CheckOnSaveMaxMs);
  ExchangeAssistants(AIo);
  AIo.Flag('BuildOnOpen', BuildOnOpen);
  AIo.Text('BuildOnOpenKind', BuildOnOpenKind);
  AIo.Text('BuildOnOpenScope', BuildOnOpenScope);
  AIo.Number('BuildOnOpenDelayMs', BuildOnOpenDelayMs);
  AIo.Text('BuildOnOpenExclude', BuildOnOpenExclude);
  AIo.Text('BuildOnOpenConfig', BuildOnOpenConfig);
  AIo.Text('BuildOnOpenPlatform', BuildOnOpenPlatform);
  AIo.Text('BuildStopRunningProgram', BuildStopRunningProgram);
  AIo.Text('BuildAutoRebuild', BuildAutoRebuild);
  AIo.Flag('DialogsVersionInfo', DialogsVersionInfo);
  AIo.Text('DialogsVersionInfoAutoIncrement', DialogsVersionInfoAutoIncrement);
  AIo.Flag('DialogsProjectOptionsSearch', DialogsProjectOptionsSearch);
  AIo.Flag('DialogsPathEditor', DialogsPathEditor);
  AIo.Flag('BuildSearchPathDoctor', BuildSearchPathDoctor);
  AIo.Flag('BuildConditionalSymbols', BuildConditionalSymbols);
  AIo.Flag('BuildObsoleteBranches', BuildObsoleteBranches);
  ExchangeTests(AIo);
  AIo.Flag('BuildZeroHints', BuildZeroHints);
  AIo.Flag('ShowInterfaceCost', ShowInterfaceCost);
  ExchangeSummary(AIo);
  AIo.Text('BuildWarningsAsErrors', BuildWarningsAsErrors);
  ExchangeCompilerMessages(AIo);
  AIo.Flag('BuildRuntimeFilesAfterRelease', BuildRuntimeFilesAfterRelease);
  AIo.Flag('BuildAnalyzeExeSize', BuildAnalyzeExeSize);
  AIo.Flag('BuildReloadPackages', BuildReloadPackages);
  AIo.Flag('ReleaseGuard', ReleaseGuard);
  AIo.Text('BuildGate', BuildGate);
  ExchangeTasks(AIo);
  AIo.Number('BuildGateTimeoutMs', BuildGateTimeoutMs);
  AIo.Number('BuildNotifyAfterSeconds', BuildNotifyAfterSeconds);
  AIo.Flag('BuildCheckGroupOrder', BuildCheckGroupOrder);
  AIo.Flag('BuildCheckOutputDirs', BuildCheckOutputDirs);
  AIo.Flag('BuildCheckDcus', BuildCheckDcus);
  AIo.Text('BuildMatrix', BuildMatrix);
  AIo.Number('BuildSnapshots', BuildSnapshots);
  AIo.Number('BuildSlowBuildPercent', BuildSlowBuildPercent);
  AIo.Flag('BuildTwinEnabled', BuildTwinEnabled);
  AIo.Text('BuildTwinScript', BuildTwinScript);
  AIo.Text('BuildTwinWay', BuildTwinWay);
  AIo.Text('BuildTwinTargets', BuildTwinTargets);
  AIo.Text('BuildTwinTrigger', BuildTwinTrigger);
  AIo.Flag('BuildTwinSnapshot', BuildTwinSnapshot);
  AIo.Text('BuildTwinTests', BuildTwinTests);
  AIo.Text('BuildGateByBranch', BuildGateByBranch);
  AIo.Flag('BuildGateOverride', BuildGateOverride);
  AIo.Flag('BuildGateCoChange', BuildGateCoChange);
  ExchangeDelivery(AIo);
  ExchangeRelease(AIo);
  AIo.Flag('TestsEnabled', TestsEnabled);
  AIo.Flag('BuildToolsEnabled', BuildToolsEnabled);
  AIo.Flag('BuildPipelineEnabled', BuildPipelineEnabled);
end;

procedure TAtlasPluginBuildSettings.DefaultTasks;
begin
  TasksEnabled := True;
  TasksProblemsFromOutput := True;
  TasksBeforeBuild := 'off';
  TasksSaveBeforeRun := True;
  TasksRunChecksParallel := False;
  TasksOnlyFindings := False;
  TasksSuggestSetup := True;
  TasksRunOnSave := False;
  TasksStartProfiles := True;
end;

procedure TAtlasPluginBuildSettings.ExchangeTasks(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TasksEnabled', TasksEnabled);
  AIo.Flag('TasksProblemsFromOutput', TasksProblemsFromOutput);
  AIo.Text('TasksBeforeBuild', TasksBeforeBuild);
  AIo.Flag('TasksSaveBeforeRun', TasksSaveBeforeRun);
  AIo.Flag('TasksRunChecksParallel', TasksRunChecksParallel);
  AIo.Flag('TasksOnlyFindings', TasksOnlyFindings);
  AIo.Flag('TasksSuggestSetup', TasksSuggestSetup);
  AIo.Flag('TasksRunOnSave', TasksRunOnSave);
  AIo.Flag('TasksStartProfiles', TasksStartProfiles);
end;

procedure TAtlasPluginBuildSettings.DefaultAssistants;
begin
  McpBuild := True;
  AssistantsEnabled := True;
  AssistantsEdit := True;
  DebugMcp := False;
  DebugMcpSideEffects := False;
  DebugMcpModify := False;
  DebugMcpAttach := False;
  DebugMcpBanner := True;
  AssistantsBanner := True;
  AssistantsContext := True;
  AssistantsContextSelection := True;
  AssistantsContextSelectionMax := cDefaultAssistantsContextSelectionMax;
  AssistantsInstructionsHint := True;
  AssistantsLink := False;
  AssistantsLinkShareSelection := True;
  AssistantsLinkDiffPreview := True;
  AssistantsLinkMentionKey := cDefaultAssistantsLinkMentionKey;
  AssistantsEditHoldModified := True;
  AssistantsEditMarks := True;
  AssistantsQuestionsInIde := True;
  AssistantsLog := True;
  AssistantsLogMax := cDefaultAssistantsLogMax;
end;

procedure TAtlasPluginBuildSettings.ExchangeAssistants(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('McpBuild', McpBuild);
  AIo.Flag('AssistantsEnabled', AssistantsEnabled);
  AIo.Flag('AssistantsEdit', AssistantsEdit);
  AIo.Flag('DebugMcp', DebugMcp);
  AIo.Flag('DebugMcpSideEffects', DebugMcpSideEffects);
  AIo.Flag('DebugMcpModify', DebugMcpModify);
  AIo.Flag('DebugMcpAttach', DebugMcpAttach);
  AIo.Flag('DebugMcpBanner', DebugMcpBanner);
  AIo.Flag('AssistantsBanner', AssistantsBanner);
  AIo.Flag('AssistantsContext', AssistantsContext);
  AIo.Flag('AssistantsContextSelection', AssistantsContextSelection);
  AIo.Number('AssistantsContextSelectionMax', AssistantsContextSelectionMax);
  AIo.Flag('AssistantsInstructionsHint', AssistantsInstructionsHint);
  AIo.Flag('AssistantsLink', AssistantsLink);
  AIo.Flag('AssistantsLinkShareSelection', AssistantsLinkShareSelection);
  AIo.Flag('AssistantsLinkDiffPreview', AssistantsLinkDiffPreview);
  AIo.Number('AssistantsLinkMentionKey', AssistantsLinkMentionKey);
  AIo.Flag('AssistantsEditHoldModified', AssistantsEditHoldModified);
  AIo.Flag('AssistantsEditMarks', AssistantsEditMarks);
  AIo.Flag('AssistantsQuestionsInIde', AssistantsQuestionsInIde);
  AIo.Flag('AssistantsLog', AssistantsLog);
  AIo.Number('AssistantsLogMax', AssistantsLogMax);
end;

procedure TAtlasPluginBuildSettings.DefaultSummary;
begin
  BuildSummary := True;
  BuildSummaryCompare := True;
  BuildSummarySizePercent := TAtlasBuildPipelineSettings.cCompareDefaultSizePercent;
  BuildSummaryDurationPercent := TAtlasBuildPipelineSettings.cCompareDefaultDurationPercent;
end;

procedure TAtlasPluginBuildSettings.ExchangeSummary(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BuildSummary', BuildSummary);
  AIo.Flag('BuildSummaryCompare', BuildSummaryCompare);
  AIo.Number('BuildSummarySizePercent', BuildSummarySizePercent);
  AIo.Number('BuildSummaryDurationPercent', BuildSummaryDurationPercent);
end;

procedure TAtlasPluginBuildSettings.DefaultDelivery;
begin
  BuildSdkCheck := True;
  BuildDelivery := True;
  BuildDeliveryChecks := '';
  BuildEventsView := True;
  BuildDeploymentCheck := TAtlasBuildPipelineSettings.cGateNames[TAtlasBuildGate.Warn];
  BuildSourceInfo := False;
  BuildSourceInfoFile := '';
  BuildSourceInfoVersionKey := '';
  BuildSourceInfoIncrement := False;
end;

procedure TAtlasPluginBuildSettings.ExchangeDelivery(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BuildSdkCheck', BuildSdkCheck);
  AIo.Flag('BuildDelivery', BuildDelivery);
  AIo.Text('BuildDeliveryChecks', BuildDeliveryChecks);
  AIo.Flag('BuildEventsView', BuildEventsView);
  AIo.Text('BuildDeploymentCheck', BuildDeploymentCheck);
  AIo.Flag('BuildSourceInfo', BuildSourceInfo);
  AIo.Text('BuildSourceInfoFile', BuildSourceInfoFile);
  AIo.Text('BuildSourceInfoVersionKey', BuildSourceInfoVersionKey);
  AIo.Flag('BuildSourceInfoIncrement', BuildSourceInfoIncrement);
end;

procedure TAtlasPluginBuildSettings.DefaultRelease;
begin
  ReleaseConfigs := TAtlasBuildPipelineSettings.cReleaseConfiguration;
  ReleaseChecks := TAtlasReleaseChecks.Defaults.ToText;
  ReleaseDebugUnits := TAtlasBuildPipelineSettings.cDefaultDebugUnits;
  ReleaseVersionSource := '';
  ReleaseSbom := TAtlasBuildPipelineSettings.cSbomOff;
  ReleaseSbomFormat := TAtlasBuildPipelineSettings.cSbomCycloneDx;
  BuildComponentsWindow := True;
  BuildComponentsCsvSeparator := '';
end;

procedure TAtlasPluginBuildSettings.ExchangeRelease(const AIo: TAtlasSettingsExchange);
begin
  AIo.Text('ReleaseConfigs', ReleaseConfigs);
  AIo.Text('ReleaseChecks', ReleaseChecks);
  AIo.Text('ReleaseDebugUnits', ReleaseDebugUnits);
  AIo.Text('ReleaseVersionSource', ReleaseVersionSource);
  AIo.Text('ReleaseSbom', ReleaseSbom);
  AIo.Text('ReleaseSbomFormat', ReleaseSbomFormat);
  AIo.Flag('BuildComponentsWindow', BuildComponentsWindow);
  AIo.Text('BuildComponentsCsvSeparator', BuildComponentsCsvSeparator);
end;

procedure TAtlasPluginBuildSettings.DefaultCompilerMessages;
begin
  BuildCompilerSwitches := True;
  BuildSwitchesInStatusBar := False;
  BuildDimFollowUpErrors := True;
  BuildErrorInsightCheck := True;
  BuildErrorInsightOffered := False;
  BuildRuleGaps := True;
  BuildRuleGapsSize := '';
  BuildTabMarkers := cBuildTabMarkerNames[0];
  BuildInternalErrorHelp := True;
  BuildInterfaceChangeCost := True;
end;

procedure TAtlasPluginBuildSettings.ExchangeCompilerMessages(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BuildCompilerSwitches', BuildCompilerSwitches);
  AIo.Flag('BuildSwitchesInStatusBar', BuildSwitchesInStatusBar);
  AIo.Flag('BuildDimFollowUpErrors', BuildDimFollowUpErrors);
  AIo.Flag('BuildErrorInsightCheck', BuildErrorInsightCheck);
  AIo.Flag('BuildErrorInsightOffered', BuildErrorInsightOffered);
  AIo.Flag('BuildRuleGaps', BuildRuleGaps);
  AIo.Text('BuildRuleGapsSize', BuildRuleGapsSize);
  AIo.Text('BuildTabMarkers', BuildTabMarkers);
  AIo.Flag('BuildInternalErrorHelp', BuildInternalErrorHelp);
  AIo.Flag('BuildInterfaceChangeCost', BuildInterfaceChangeCost);
end;

procedure TAtlasPluginBuildSettings.DefaultTests;
begin
  TestRun := True;
  TestsAfterBuild := False;
  TestsBuildFirst := True;
  TestsAffected := True;
  TestsLeakSetup := True;
  TestsAffectedDepth := cDefaultTestsAffectedDepth;
  TestsAffectedBeforeCommit := False;
  TestsStale := True;
  TestsStaleUnits := False;
  TestsCoveredByDepth := 1;
  TestsCoveredByPrivate := False;
  TestsUntestedWarnPercent := cDefaultTestsUntestedWarnPercent;
  TestsOnSave := False;
  TestsOnSaveMax := cDefaultTestsOnSaveMax;
  TestsFailureAtAssert := True;
  TestsFailureInline := True;
  TestsCompare := True;
  TestsCompareFormat := True;
  TestsApprovalFiles := True;
  TestsShowDuration := True;
  TestsWindow := True;
  TestsWindowOnFailure := True;
  TestsFailedFirst := False;
  TestsLists := True;
  TestsListsRunKey := cDefaultTestsListsRunKey;
  TestsLog := True;
  TestsLogMaxLines := cDefaultTestsLogMaxLines;
  TestsLastRun := True;
  TestsSlowMs := cDefaultTestsSlowMs;
  TestsTestTimeoutSec := cDefaultTestsTestTimeoutSec;
  TestsCaseTable := True;
  TestsBoundaryCases := True;
  TestsBoundaryMax := cDefaultTestsBoundaryMax;
  TestsLeaks := True;
  TestsRepeatCount := cDefaultTestsRepeatCount;
  TestsFlaky := True;
  TestsFlakyRuns := cDefaultTestsFlakyRuns;
  TestsBenchmarkRuns := cDefaultTestsBenchmarkRuns;
  TestsRunChanges := True;
  TestsGroupByCause := False;
  TestsSlowdown := True;
  TestsSlowdownFactor := cDefaultTestsSlowdownFactor;
  TestsSlowdownMinMs := cDefaultTestsSlowdownMinMs;
  TestsBisect := True;
  TestsBisectRepeats := cDefaultTestsBisectRepeats;
  TestsBreakingCommit := True;
  TestsBreakingChange := True;
  TestsMutation := False;
  TestsMutationMarks := True;
  TestsMutationSuggest := True;
  TestsMutationTimeoutSec := cDefaultTestsMutationTimeoutSec;
  TestsProfileWideUnits := cDefaultTestsProfileWideUnits;
  TestsMutationOperators := '';
  TestsMutationTests := 'reaching';
end;

procedure TAtlasPluginBuildSettings.ExchangeTests(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TestRun', TestRun);
  AIo.Flag('TestsAfterBuild', TestsAfterBuild);
  AIo.Flag('TestsBuildFirst', TestsBuildFirst);
  AIo.Flag('TestsAffected', TestsAffected);
  AIo.Flag('TestsLeakSetup', TestsLeakSetup);
  AIo.Number('TestsAffectedDepth', TestsAffectedDepth);
  AIo.Flag('TestsAffectedBeforeCommit', TestsAffectedBeforeCommit);
  AIo.Flag('TestsStale', TestsStale);
  AIo.Flag('TestsStaleUnits', TestsStaleUnits);
  AIo.Number('TestsCoveredByDepth', TestsCoveredByDepth);
  AIo.Flag('TestsCoveredByPrivate', TestsCoveredByPrivate);
  AIo.Number('TestsUntestedWarnPercent', TestsUntestedWarnPercent);
  AIo.Flag('TestsOnSave', TestsOnSave);
  AIo.Number('TestsOnSaveMax', TestsOnSaveMax);
  AIo.Flag('TestsFailureAtAssert', TestsFailureAtAssert);
  AIo.Flag('TestsFailureInline', TestsFailureInline);
  AIo.Flag('TestsCompare', TestsCompare);
  AIo.Flag('TestsCompareFormat', TestsCompareFormat);
  AIo.Flag('TestsApprovalFiles', TestsApprovalFiles);
  AIo.Flag('TestsShowDuration', TestsShowDuration);
  AIo.Flag('TestsWindow', TestsWindow);
  AIo.Flag('TestsWindowOnFailure', TestsWindowOnFailure);
  AIo.Flag('TestsFailedFirst', TestsFailedFirst);
  AIo.Flag('TestsLists', TestsLists);
  AIo.Number('TestsListsRunKey', TestsListsRunKey);
  AIo.Flag('TestsLog', TestsLog);
  AIo.Number('TestsLogMaxLines', TestsLogMaxLines);
  AIo.Flag('TestsLastRun', TestsLastRun);
  AIo.Number('TestsSlowMs', TestsSlowMs);
  AIo.Number('TestsTestTimeoutSec', TestsTestTimeoutSec);
  AIo.Flag('TestsCaseTable', TestsCaseTable);
  AIo.Flag('TestsBoundaryCases', TestsBoundaryCases);
  AIo.Number('TestsBoundaryMax', TestsBoundaryMax);
  AIo.Flag('TestsLeaks', TestsLeaks);
  AIo.Number('TestsRepeatCount', TestsRepeatCount);
  AIo.Flag('TestsFlaky', TestsFlaky);
  AIo.Number('TestsFlakyRuns', TestsFlakyRuns);
  AIo.Number('TestsBenchmarkRuns', TestsBenchmarkRuns);
  AIo.Flag('TestsRunChanges', TestsRunChanges);
  AIo.Flag('TestsGroupByCause', TestsGroupByCause);
  AIo.Flag('TestsSlowdown', TestsSlowdown);
  AIo.Number('TestsSlowdownFactor', TestsSlowdownFactor);
  AIo.Number('TestsSlowdownMinMs', TestsSlowdownMinMs);
  AIo.Flag('TestsBisect', TestsBisect);
  AIo.Number('TestsBisectRepeats', TestsBisectRepeats);
  AIo.Flag('TestsBreakingCommit', TestsBreakingCommit);
  AIo.Flag('TestsBreakingChange', TestsBreakingChange);
  AIo.Flag('TestsMutation', TestsMutation);
  AIo.Flag('TestsMutationMarks', TestsMutationMarks);
  AIo.Flag('TestsMutationSuggest', TestsMutationSuggest);
  AIo.Number('TestsMutationTimeoutSec', TestsMutationTimeoutSec);
  AIo.Number('TestsProfileWideUnits', TestsProfileWideUnits);
  AIo.Text('TestsMutationOperators', TestsMutationOperators);
  AIo.Text('TestsMutationTests', TestsMutationTests);
end;

end.
