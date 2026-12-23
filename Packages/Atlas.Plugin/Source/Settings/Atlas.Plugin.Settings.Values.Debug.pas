/// <summary>Einstellungen des Plugins, Bereich Debuggen (debug.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Debuggen (debug.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Debug;

interface

uses
  Atlas.Plugin.Settings.KeyCodes,
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>Grenzen und Vorgabe für debug.inlineValuesPerLine (#508).</summary>
  cMinInlineValuesPerLine = 1;
  cMaxInlineValuesPerLine = 20;
  cDefaultInlineValuesPerLine = 5;
  /// <summary>Abstand der Messungen des Speicherverlaufs (#858) in Millisekunden.</summary>
  cMinMemoryTimelineIntervalMs = 250;
  cMaxMemoryTimelineIntervalMs = 10000;
  cDefaultMemoryTimelineIntervalMs = 1000;
  /// <summary>Treffer je Reihe des Logpunkt-Verlaufs (#2552, debug.logpoints.recordLimit).</summary>
  cMinLogpointRecordLimit = 10;
  cMaxLogpointRecordLimit = 1000000;
  cDefaultLogpointRecordLimit = 10000;
  /// <summary>Abstand der Proben des Profilers (#2057) in Millisekunden.</summary>
  cMinProfilerIntervalMs = 1;
  cMaxProfilerIntervalMs = 100;
  cDefaultProfilerIntervalMs = 10;
  /// <summary>Grenzen für debug.whyHere.depth (#1878).</summary>
  cMinWhyHereDepth = 1;
  cMaxWhyHereDepth = 10;
  cDefaultWhyHereDepth = 3;
  /// <summary>Grenzen und Vorgaben für debug.variablesWindow.searchDepth und .searchLimit (#853).</summary>
  cMinVariablesSearchDepth = 1;
  cMaxVariablesSearchDepth = 10;
  cDefaultVariablesSearchDepth = 3;
  cMinVariablesSearchLimit = 10;
  cMaxVariablesSearchLimit = 10000;
  cDefaultVariablesSearchLimit = 500;
  /// <summary>Grenzen und Vorgabe für debug.predictConditions.lines (#2169).</summary>
  cMinPredictLines = 1;
  cMaxPredictLines = 200;
  cDefaultPredictLines = 20;
  /// <summary>Grenzen und Vorgabe für debug.hoverMaxChildren (#895).</summary>
  cMinHoverMaxChildren = 10;
  cMaxHoverMaxChildren = 1000;
  cDefaultHoverMaxChildren = 100;
  /// <summary>Grenzen und Vorgabe für debug.evaluateWindow.dataSetTable.pageSize (#3024).</summary>
  cMinDataSetTablePageSize = 1;
  cMaxDataSetTablePageSize = 1000;
  cDefaultDataSetTablePageSize = 50;
  /// <summary>Werte von debug.evaluateWindow.dataSetTable.moveCursor (#3024); die Vorgabe ist „ask“.</summary>
  cDataSetTableMoveCursorValues: array[0..2] of string = ('never', 'ask', 'always');
  cDefaultDataSetTableMoveCursor = 'ask';
  /// <summary>Vorgabe von debug.eventLogColors (#580): Muster=Farbe, durch „;“ getrennt.</summary>
  cDefaultEventLogColors = '[FEHLER]=#D13438; [ERROR]=#D13438; [WARN]=#C19C00';
  /// <summary>Grenzen für tests.fromDebugStop.maxArray (#1873).</summary>
  cMinTestsFromDebugStopMaxArray = 0;
  cMaxTestsFromDebugStopMaxArray = 1000;
  cDefaultTestsFromDebugStopMaxArray = 20;
  /// <summary>Grenzen für debug.parallelStacks.maxThreads (#837).</summary>
  cMinParallelStacksThreads = 1;
  cMaxParallelStacksThreads = 1024;
  /// <summary>Vorgabe von debug.parallelStacks.maxThreads.</summary>
  cDefaultParallelStacksThreads = 64;
  /// <summary>Vorgabe von debug.logpointPrefix (#583).</summary>
  cDefaultLogpointPrefix = '[LOG]';
  /// <summary>Werte von debug.closeOpenedFiles (#842) in der Reihenfolge von TAtlasCloseOpenedFiles; Vorgabe ask.
  /// </summary>
  cCloseOpenedFilesModes: array[0..2] of string = ('off', 'ask', 'auto');
  /// <summary>Grenzen und Vorgabe für debug.asyncOrigin.maxPerSite (#859).</summary>
  cMinAsyncOriginPerSite = 1;
  cMaxAsyncOriginPerSite = 1000;
  cDefaultAsyncOriginPerSite = 20;
  /// <summary>Vorgabe von debug.reattach.key (#2171): Umschalt+Alt+P.</summary>
  cDefaultReattachKey = cKeyShift + cKeyAlt + Ord('P');
  /// <summary>Vorgabe und Grenzen von debug.reattach.waitIntervalMs (#2171).</summary>
  cDefaultReattachWaitMs = 100;
  cMinReattachWaitMs = 20;
  cMaxReattachWaitMs = 2000;

type
  /// <summary>Plugin-Einstellungen: Debuggen.</summary>
  TAtlasPluginDebugSettings = record
    /// <summary>Einzelnen Test im Debugger starten (#585, tests.debug): Befehl „Test am Cursor debuggen“
    /// (Atlas.DebugTest) mit Tipp, Eintrag im Kontextmenü und Marke „Debuggen“ der Code Lens; braucht TestRun. Aus
    /// = Befehl, Tipp und Marke verschwinden.</summary>
    TestDebug: Boolean;
    /// <summary>Beim Test-Debuggen am Anfang der Methode anhalten (#585, debug.testBreakAtStart): einmaliger
    /// Haltepunkt an der ersten Anweisung, nach dem Halt entfernt.</summary>
    TestBreakAtStart: Boolean;
    /// <summary>„Test daraus anlegen …“ beim Debug-Halt (#1873, tests.fromDebugStop): Werte des Halts in einen
    /// DUnitX-Test übernehmen; aus = Eintrag und Knopf der Exception-Leiste fehlen.</summary>
    TestsFromDebugStop: Boolean;
    /// <summary>Einfache Felder des Objekts anbieten (#1873, tests.fromDebugStop.fields).</summary>
    TestsFromDebugStopFields: Boolean;
    /// <summary>Eigenschaften mit Getter auswerten (#1873, tests.fromDebugStop.properties); aus = nur Felder und
    /// Argumente ohne Nebenwirkungen.</summary>
    TestsFromDebugStopProperties: Boolean;
    /// <summary>Elemente je Array höchstens (#1873, tests.fromDebugStop.maxArray); längere werden TODO.</summary>
    TestsFromDebugStopMaxArray: Integer;
    /// <summary>Variablenwerte im Hover beim Debuggen (#891, debug.hoverValues): Bei angehaltenem Prozess wertet
    /// Atlas den Ausdruck unter der Maus über den Debugger der IDE aus und zeigt den Wert oben im Tooltip (bzw.
    /// im Tooltip der IDE, wenn der eigene aus ist); aus = kein Wert.</summary>
    DebugHoverValues: Boolean;
    /// <summary>Visualisierer für häufige Typen (#835, debug.visualizers): Ersatztexte für Listen, Dictionaries,
    /// Datenmengen, Bytes und Streams, JSON, Farben, TGUID, Geometrie und Grafiken im Hover, in Überwachten
    /// Ausdrücken und Lokalen Variablen, dazu das Ansichtsfenster über die Lupe; aus = die IDE zeigt ihre Texte.
    /// </summary>
    DebugVisualizers: Boolean;
    /// <summary>Arten der Visualisierer (debug.visualizers.types), kommagetrennt, normalisiert.</summary>
    DebugVisualizerTypes: string;
    /// <summary>Namensfelder für Objekte in Listen (debug.visualizers.nameFields).</summary>
    DebugVisualizerNameFields: string;
    /// <summary>Höchstlänge des Ersatztexts (debug.visualizers.maxLength).</summary>
    DebugVisualizerMaxLength: Integer;
    /// <summary>Zeitlimit je Auswertung in ms (debug.visualizers.timeoutMs).</summary>
    DebugVisualizerTimeoutMs: Integer;
    /// <summary>Größtes gelesenes Bild in Pixeln (debug.visualizers.maxImagePixels).</summary>
    DebugVisualizerMaxImagePixels: Integer;
    /// <summary>fields, properties oder calls (debug.visualizers.evaluation).</summary>
    DebugVisualizerEvaluation: string;
    /// <summary>Eigene Wertdarstellungen (#854, debug.displayRules): Regeln aus // atlas-debug:,
    /// [AtlasDebugDisplay] und der Projektdatei .atlas im Hover, in Überwachten Ausdrücken und Lokalen Variablen;
    /// aus = die IDE zeigt ihre eigenen Werte.</summary>
    DebugDisplayRules: Boolean;
    /// <summary>Getter und Funktionsaufrufe in Vorlagen auswerten (debug.displayRules.allowCalls); aus = nur Felder
    /// und Eigenschaften mit direktem Feldzugriff.</summary>
    DebugDisplayRulesAllowCalls: Boolean;
    /// <summary>Gezielt hineinspringen (#836, debug.stepIntoTarget): Befehl mit Tastenkürzel, Kontextmenü und
    /// Befehlspalette, der im angehaltenen Zustand die Aufrufe der Anweisung zur Wahl stellt; aus = Kürzel frei, kein
    /// Menüeintrag.</summary>
    DebugStepIntoTarget: Boolean;
    /// <summary>debug.stepFilters (#850): F7 überspringt eigene Routinen der Arten aus debug.stepFilters.kinds und
    /// Methoden nach debug.stepFilters.patterns und hält in der Routine, um die es geht; Umschalt+F7 springt ohne
    /// Filter hinein.</summary>
    DebugStepFilters: Boolean;
    /// <summary>Gefilterte Arten (debug.stepFilters.kinds, kommagetrennt): getters, setters, trivial, operators,
    /// emptyConstructors; Vorgabe getters,trivial.</summary>
    DebugStepFilterKinds: string;
    /// <summary>Gefilterte Methoden nach Muster (debug.stepFilters.patterns): Unit.Klasse.Methode mit * als
    /// Platzhalter, durch ; getrennt.</summary>
    DebugStepFilterPatterns: string;
    /// <summary>Tastenkürzel „Gezielt hineinspringen“ (debug.stepIntoTarget.key, 0 = keins).</summary>
    DebugStepIntoTargetKey: Integer;
    /// <summary>Beim nächsten Ereignis anhalten (#856, debug.breakOnNextEvent): Befehl im Menü Start und in der
    /// Befehlspalette, der vorübergehende Haltepunkte auf die Ereignis-Handler setzt; aus = kein Befehl, kein
    /// Menüeintrag.</summary>
    DebugBreakOnNextEvent: Boolean;
    /// <summary>Häufige Ereignisse, die nur auf ausdrückliche Wahl beobachtet werden
    /// (debug.breakOnNextEvent.excluded, kommagetrennt).</summary>
    DebugBreakOnNextEventExcluded: string;
    /// <summary>Anhalten bei Datenzugriff (#870, debug.dataBreaks): Befehl im Menü Start und in der Befehlspalette,
    /// der vorübergehende Haltepunkte auf eigene SQL- und HTTP-Aufrufe setzt und nur bei passendem Text anhält;
    /// aus = kein Befehl, kein Menüeintrag.</summary>
    DebugDataBreaks: Boolean;
    /// <summary>Beobachtete Klassen (debug.dataBreaks.classes, kommagetrennt, unbekannte mit =sql bzw. =http).
    /// </summary>
    DebugDataBreaksClasses: string;
    /// <summary>Haltepunkte, die nicht greifen werden (#577, debug.checkBreakpoints): Vor dem Start einer
    /// Debug-Sitzung meldet Atlas Haltepunkte auf Zeilen ohne Code, in inaktiven Zweigen, unter {$D-} und in Units
    /// anderer Projekte der Gruppe, mit Verschieben auf die nächste Codezeile; dazu der Befehl „Haltepunkte prüfen“.
    /// Aus = keine Prüfung, kein Befehl.</summary>
    DebugCheckBreakpoints: Boolean;
    /// <summary>Haltepunkte auf Methoden nach Name oder Muster (#855, debug.methodBreakpoints): Befehle
    /// „Haltepunkt auf Methoden …“ und „Haltepunktgruppen der Methoden …“, Gruppen mit „Mitwachsen“ beim Debug-Start.
    /// Aus = keine Befehle, kein Mitwachsen.</summary>
    DebugMethodBreakpoints: Boolean;
    /// <summary>Haltepunkt nur für ein Objekt (#857, debug.instanceBreakpoints): Befehle „Haltepunkt nur für dieses
    /// Objekt“ (Bedingung auf die Adresse von Self) und „Haltepunkt nur wenn …“ (Feldwert von Self) im Kontextmenü
    /// des Editors; vor dem nächsten Start die Frage zu Adressbedingungen der letzten Sitzung. Aus = keine Befehle,
    /// keine Frage.</summary>
    DebugInstanceBreakpoints: Boolean;
    /// <summary>Anhalten, wenn sich ein Feld ändert (#584, debug.dataBreakpoints): Befehl „Anhalten, wenn sich …
    /// ändert“ im Kontextmenü des Editors setzt im angehaltenen Programm einen Datenhaltepunkt auf das Feld unter der
    /// Schreibmarke; Atlas zeigt beim Halt alten und neuen Wert und entfernt seine Datenhaltepunkte am Ende der
    /// Sitzung. Aus = kein Befehl.</summary>
    DebugDataBreakpoints: Boolean;
    /// <summary>Haltepunkt-Sätze (#586, debug.breakpointSetPerBranch): Ein Satz mit Branch wird beim Wechsel der
    /// Arbeitskopie auf diesen Branch aktiv. Aus = Sätze nur über die Befehle.</summary>
    DebugBreakpointSetPerBranch: Boolean;
    /// <summary>Bis hier ausführen per Klick (#851, debug.runToClick): Im angehaltenen Zustand zeigt eine schmale
    /// Spalte im Rand an ausführbaren Zeilen unter der Maus ▶; Klick führt bis dorthin aus, Strg+Klick ohne Halt an
    /// anderen Haltepunkten; dazu die Befehle „Bis hier“ und „Einmaliger Haltepunkt“. Aus = nichts davon.</summary>
    DebugRunToClick: Boolean;
    /// <summary>Ausführungspfeil ziehen (#871, debug.dragNextStatement, experimentell): Im angehaltenen Zustand
    /// lässt sich der Pfeil in einer Spalte im Rand auf eine andere ausführbare Zeile derselben Routine ziehen; dazu
    /// der Befehl „Nächste Anweisung hier“. Setzt nur den Befehlszähler. Aus = nichts davon.</summary>
    DebugDragNextStatement: Boolean;
    /// <summary>Hinweis auf die Folgen beim ersten Setzen der nächsten Anweisung bestätigt (#871, Zustand).
    /// </summary>
    DebugNextStatementNoticeShown: Boolean;
    /// <summary>Haltepunktfenster (#863, debug.breakpointsWindow): eigenes andockbares Fenster mit Suche,
    /// Filterchips, Etiketten, Trefferzahlen dieser Sitzung und Gruppen. Aus = kein Fenster, kein Befehl.</summary>
    DebugBreakpointsWindow: Boolean;
    /// <summary>Haltepunkte wandern mit dem Code (#841, debug.breakpointAnchors): Nach Änderungen von außen
    /// (neu geladen, Branchwechsel, viele Zeilen auf einmal) setzt Atlas die Haltepunkte über ihren Anker auf die
    /// passende Zeile; nicht zuordenbare kommen in die Liste „Verwaist“. Aus = die IDE lässt sie, wo sie sind.
    /// </summary>
    DebugBreakpointAnchors: Boolean;
    /// <summary>Abhängige Haltepunkte und Trefferbedingungen (#864, debug.breakpointRules): erst aktiv nach einem
    /// anderen Haltepunkt, Trefferbedingung und Thread-Filter je Haltepunkt. Aus = wie in der IDE.</summary>
    DebugBreakpointRules: Boolean;
    /// <summary>„kein Zugriff auf Wert“ erklären (#840, debug.explainUnavailable): Scheitert die Auswertung im Hover
    /// oder in den Werten im Editor mit einem bekannten Text der IDE, zeigt Atlas „‹kein Zugriff›“ mit Ursache
    /// (Release-Start, $D-/$L-, $O+, Lebensdauer, inline, Bibliothek ohne Debug-DCUs), Herkunft des Schalters und
    /// Korrekturen. Aus = Fehler wie bisher ausgeblendet, keine Anfrage.</summary>
    DebugExplainUnavailable: Boolean;
    /// <summary>Vervollständigung in Debugger-Dialogen (#538, debug.completionInDialogs): In „Auswerten/Ändern“, im
    /// Überwachungsausdruck und in Bedingung und Log-Ausdruck eines Haltepunkts bietet Atlas Bezeichner aus dem
    /// Gültigkeitsbereich des Ausführungspunkts bzw. der Haltepunktzeile an; Pfeil nach unten im leeren Feld zeigt
    /// die letzten 20 Ausdrücke des Projekts. Aus = kein Zeitgeber, keine Anfrage, kein Verlauf.</summary>
    DebugCompletionInDialogs: Boolean;
    /// <summary>Fenster „Auswerten“ (#784, debug.evaluateWindow): andockbares Fenster mit mehreren Ausdrücken, die
    /// bei jedem Halt neu ausgewertet werden; Objekte, Records und Arrays klappen auf (Felder aus dem Atlas-Index),
    /// geänderte Werte sind markiert, Ansichten Text, Zeilen, JSON und Hex, Ändern, Festheften, Verlauf mit 50
    /// Ausdrücken je Projekt. Aus = kein Fenster, kein Befehl, Strg+F7 bleibt bei der IDE.</summary>
    DebugEvaluateWindow: Boolean;
    /// <summary>Strg+F7 öffnet das Fenster „Auswerten“ (#784, debug.evaluateWindow.replaceCtrlF7) mit dem Ausdruck
    /// unter dem Cursor statt des Dialogs „Auswerten/Ändern“; mit Umschalttaste bzw. Befehl
    /// Atlas.DebugEvaluateIdeDialog kommt der Dialog der IDE. Aus = Strg+F7 gehört der IDE.</summary>
    DebugEvaluateReplaceCtrlF7: Boolean;
    /// <summary>with-Variable ergänzen (#3491, debug.evaluateWindow.qualifyWith): Strg+F7 im Rumpf einer
    /// with-Anweisung stellt dem Ausdruck das with-Element voran, zu dem sein erster Name gehört (Namensauflösung
    /// des Servers). Aus = der Ausdruck bleibt, wie er im Editor steht.</summary>
    DebugEvaluateQualifyWith: Boolean;
    /// <summary>Datenmenge als Tabelle (#3024, debug.evaluateWindow.dataSetTable): Knopf „Tabelle …“ im Fenster
    /// „Auswerten“ öffnet ein Fenster mit den Datensätzen eines TDataSet. Aus = kein Knopf.</summary>
    DebugEvaluateDataSetTable: Boolean;
    /// <summary>Zeilen je Seite der Tabelle (#3024, debug.evaluateWindow.dataSetTable.pageSize).</summary>
    DebugEvaluateDataSetTablePageSize: Integer;
    /// <summary>Cursor zum Lesen bewegen (#3024, debug.evaluateWindow.dataSetTable.moveCursor): never, ask, always.
    /// </summary>
    DebugEvaluateDataSetTableMoveCursor: string;
    /// <summary>debug.explainAccessViolation (#865): Beim Halt wegen einer Zugriffsverletzung in eigenem Code die
    /// Zugriffsketten der Zeile auswerten und das nil-Glied, ein freigegebenes Objekt oder einen Index außerhalb in
    /// der Exception-Leiste bzw. in den Meldungen nennen.</summary>
    DebugExplainAccessViolation: Boolean;
    /// <summary>debug.explainAccessViolation.allowCalls (#865): Glieder mit Getter oder Funktionsaufruf auswerten;
    /// aus bleiben sie „nicht ausgewertet“.</summary>
    DebugExplainAccessViolationAllowCalls: Boolean;
    /// <summary>debug.moduleOfAddress (#1820): Modul der Fehleradresse (Programm, RTL/VCL, Windows, Fremdmodul) in
    /// der Erklärung einer Zugriffsverletzung nennen, bei Fremdmodulen mit der letzten eigenen Stelle.</summary>
    DebugModuleOfAddress: Boolean;
    /// <summary>debug.deadlocks (#587): Befehl „Was wartet worauf?“: Wartepunkte aller Threads eines
    /// angehaltenen Programms und bekannte Muster von Verklemmungen im Ergebnisfenster.</summary>
    DebugDeadlocks: Boolean;
    /// <summary>debug.leakReport (#1875): Leckbericht am Ende einer Debug-Sitzung einsammeln (Meldungsfenster von
    /// ReportMemoryLeaksOnShutdown, FastMM-Logdatei) und im Fenster „Atlas-Lecks“ zeigen.</summary>
    DebugLeakReport: Boolean;
    /// <summary>debug.leakReport.compare (#1875): mit dem letzten Lauf je Projekt und Konfiguration vergleichen.
    /// </summary>
    DebugLeakReportCompare: Boolean;
    /// <summary>debug.leakReport.window (#1875): Fenster „Atlas-Lecks“ bei Lecks öffnen.</summary>
    DebugLeakReportWindow: Boolean;
    /// <summary>debug.parallelStacks (#837): Fenster „Parallele Aufrufstapel“: die Stapel aller Threads beim Halt als
    /// Baum, gemeinsame Rahmen einmal mit der Zahl der Threads, wartende hervorgehoben.</summary>
    DebugParallelStacks: Boolean;
    /// <summary>debug.callStackWindow (#843): Fenster „Aufrufstapel“ des aktuellen Threads mit lesbaren Parametern,
    /// zugeklappten Bibliotheksrahmen, Suche, Kopieren und Vergleich mit dem letzten Halt.</summary>
    DebugCallStackWindow: Boolean;
    /// <summary>debug.callStackWindow.evaluateParams (#843): Parameter einzeln auswerten statt nur den Rahmentext
    /// der IDE zu zeigen.</summary>
    DebugCallStackWindowEvaluateParams: Boolean;
    /// <summary>debug.threadsInSource (#852): beim Halt im Rand jeder Zeile, an der andere Threads stehen, ein
    /// Zeichen mit Anzahl; Threads markieren.</summary>
    DebugThreadsInSource: Boolean;
    /// <summary>debug.threadFreeze (#852, experimentell): Threads einfrieren und auftauen
    /// (SuspendThread/ResumeThread).</summary>
    DebugThreadFreeze: Boolean;
    /// <summary>debug.asyncOrigin (#859, experimentell): Herkunft von TThread.Queue, Synchronize und TTask merken und
    /// beim Halt in der eingereihten Methode zeigen.</summary>
    DebugAsyncOrigin: Boolean;
    /// <summary>debug.asyncOrigin.maxPerSite (#859): gemerkte Einreihungen je Aufrufstelle.</summary>
    DebugAsyncOriginMaxPerSite: Integer;
    /// <summary>debug.parallelStacks.waitRoutines (#837): Warte-Routinen, durch ; getrennt; '' = Vorgabe.</summary>
    DebugParallelStacksWaitRoutines: string;
    /// <summary>debug.parallelStacks.maxThreads (#837): ab so vielen Threads abschnittsweise lesen.</summary>
    DebugParallelStacksMaxThreads: Integer;
    /// <summary>Exception-Verlauf beim Debuggen (#517, debug.exceptionHistory): Jeder Halt wegen einer Exception
    /// landet mit Klasse, Meldung, Ort, Thread und Anzahl im Fenster „Atlas: Exceptions“ (Befehl
    /// Atlas.DebugExceptions); Klassen lassen sich dort ignorieren, Atlas setzt dann still fort. Aus = kein Verlauf,
    /// kein Beobachter.</summary>
    DebugExceptionHistory: Boolean;
    /// <summary>Nur eigener Code beim Debuggen (#578, debug.justMyCode): Nach einer Exception in Bibliothekscode
    /// springt Atlas zur ersten eigenen Zeile des Aufrufstapels und markiert sie; landet F7 in Code ohne Quelltext,
    /// setzt Atlas „Bis zur Rückkehr“ fort; der Exception-Verlauf nennt den ersten eigenen Rahmen als Ort und fasst
    /// Bibliotheksrahmen zusammen. Eigener Code: Projektordner der Gruppe und debug.ownCodeFolders. Aus = IDE wie
    /// bisher.</summary>
    DebugJustMyCode: Boolean;
    /// <summary>Exception-Leiste beim Debuggen (#783, debug.exceptionBanner): Hält der Debugger wegen einer
    /// Exception, zeigt Atlas oben im Editor eine Leiste mit Klasse, Meldung, Thread, Anzahl an dieser Stelle und
    /// der ersten eigenen Zeile; in Delphi 12 und 13 schließt Atlas den Dialog der IDE dafür über „Anhalten“, sonst
    /// bleibt er und die Leiste kommt danach. Baut auf debug.exceptionHistory auf. Vorgabe aus, bis die
    /// Studie zu #783 positiv ist.</summary>
    DebugExceptionBanner: Boolean;
    /// <summary>Knopf „Nur an dieser Stelle ignorieren“ der Exception-Leiste (#783,
    /// debug.exceptionBanner.ignoreAtLocation): merkt Klasse, Datei und Zeile je Projekt; trifft dieselbe
    /// Kombination erneut ein, setzt Atlas still fort und zählt nur im Verlauf. Aus = kein Knopf, gemerkte Orte
    /// wirken nicht.</summary>
    DebugExceptionBannerIgnoreAtLocation: Boolean;
    /// <summary>Exception-Regeln mit Muster für die Meldung anwenden (#2549, debug.exceptionMessageRules).</summary>
    DebugExceptionMessageRules: Boolean;
    /// <summary>Exception-Regeln nach Klasse und Ort anwenden (#838, debug.exceptionRules).</summary>
    DebugExceptionRules: Boolean;
    /// <summary>Werte im Editor beim Debuggen (#508, debug.inlineValues): Steht der Prozess, zeigt Atlas am Ende der
    /// Zeilen der Routine mit dem Ausführungspunkt gedimmt die Werte der lokalen Variablen, Parameter und Felder von
    /// Self (Count = 3, Name = 'Meier'); seit dem letzten Halt geänderte Werte hervorgehoben. Aus = keine Anfrage,
    /// keine Auswertung, nichts gezeichnet.</summary>
    DebugInlineValues: Boolean;
    /// <summary>Höchstens so viele Werte je Zeile (#508, debug.inlineValuesPerLine, 1 bis 20).</summary>
    DebugInlineValuesPerLine: Integer;
    /// <summary>Speicherverlauf beim Debuggen (#858, debug.memoryTimeline): Fenster „Atlas: Speicher“ mit privatem
    /// Speicher, Arbeitssatz, Handles, GDI- und USER-Objekten des Programms, Marken bei Halt, Exception und per
    /// Knopf, Zuwachs im gewählten Bereich, CSV. Aus = nichts wird gemessen.</summary>
    DebugMemoryTimeline: Boolean;
    /// <summary>Abstand der Messungen in Millisekunden (#858, debug.memoryTimeline.intervalMs).</summary>
    DebugMemoryTimelineIntervalMs: Integer;
    /// <summary>Stichproben-Profiler (#2057, debug.profiler, experimentell): Befehle „Mit Profil ausführen“ und
    /// „Profil starten/beenden“, Fenster „Atlas: Profil“. Gemessen wird im Server. Aus = keine Befehle, kein
    /// Fenster.</summary>
    DebugProfiler: Boolean;
    /// <summary>Abstand der Proben in Millisekunden (#2057, debug.profiler.intervalMs).</summary>
    DebugProfilerIntervalMs: Integer;
    /// <summary>Objekte je Klasse zählen und vergleichen (#858, debug.memoryTimeline.objectCount, experimentell):
    /// Bereich „Objekte zählen“ im Fenster „Atlas: Speicher“. Aus = kein Bereich, nichts wird gelesen.</summary>
    DebugMemoryTimelineObjectCount: Boolean;
    /// <summary>„Debug-Zustand festhalten“ (#582, debug.note): Befehl, der im angehaltenen Programm Ort, Aufrufstapel,
    /// lokale Variablen, überwachte Ausdrücke, letzte Exception und das Ende des Ereignisprotokolls als
    /// Markdown-Notiz in die Zwischenablage legt. Aus = kein Befehl.</summary>
    DebugNote: Boolean;
    /// <summary>Notiz auch als Datei im Ordner „debug-notizen“ neben dem Projekt (#582, debug.note.saveFile).
    /// </summary>
    DebugNoteSaveFile: Boolean;
    /// <summary>Vom Debugger geöffnete Dateien nach der Sitzung schließen (#842, debug.closeOpenedFiles): off = nichts,
    /// ask = Hinweis mit „Schließen“, „Offen lassen“, „Immer automatisch“, auto = selbst schließen mit „Wieder
    /// öffnen“.</summary>
    DebugCloseOpenedFiles: string;
    /// <summary>Vom Debugger geöffnete Dateien teilen sich einen Reiter (#842, debug.previewTab): Beim Halt in einer
    /// weiteren schließt Atlas die vorige, wenn sie unberührt ist.</summary>
    DebugPreviewTab: Boolean;
    /// <summary>„Warum bin ich hier?“ (#1878, debug.whyHere): Beim Halt zeigt Atlas am Ende der Kopfzeilen der
    /// umgebenden if, while, repeat, for und case die Werte ihrer Bedingungen („True and (1200 > 1000) → True“,
    /// „I = 3 von 7“); Aufrufe nur auf Klick. Aus = keine Anfrage, keine Werte.</summary>
    DebugWhyHere: Boolean;
    /// <summary>So viele umgebende Blöcke (#1878, debug.whyHere.depth, 1 bis 10).</summary>
    DebugWhyHereDepth: Integer;
    /// <summary>Laufzeit zwischen Haltepunkten (#579, debug.showElapsed): Beim Halt steht am Ende der Zeile des
    /// Ausführungspunkts gedimmt die Zeit seit dem letzten Halt („+124 ms“, ohne angehaltene Zeit); Klick zeigt die
    /// letzten 20 Messungen. Aus = nichts gezeichnet.</summary>
    DebugShowElapsed: Boolean;
    /// <summary>Rückgabewerte (#844, debug.returnValues, experimentell): Nach F8 über eine Zeile mit Aufrufen eigener
    /// Funktionen bzw. Umschalt+F8 in einer eigenen Funktion steht am Ende der Aufrufzeile gedimmt
    /// „→ Name = Wert“; Klick zeigt die letzten 20. Setzt dafür vorübergehende Haltepunkte auf die end-Zeilen.
    /// Aus = keine Haltepunkte, keine Anzeige.</summary>
    DebugReturnValues: Boolean;
    /// <summary>Fenster „Variablen“ (#853, debug.variablesWindow): andockbares Fenster mit den Reitern Autos
    /// (Ausdrücke der aktuellen und der vorigen Anweisung, ohne Aufrufe), Lokal und Überwachung, Suche nach Name
    /// oder Wert. Aus = kein Fenster, kein Befehl, keine Anfrage.</summary>
    DebugVariablesWindow: Boolean;
    /// <summary>Suchtiefe in Unterelementen (#853, debug.variablesWindow.searchDepth, 1 bis 10).</summary>
    DebugVariablesSearchDepth: Integer;
    /// <summary>Höchstzahl der Auswertungen je Suche (#853, debug.variablesWindow.searchLimit, 10 bis 10000).
    /// </summary>
    DebugVariablesSearchLimit: Integer;
    /// <summary>Überwachte Ausdrücke an Klasse oder Unit binden (#2550, debug.variablesWindow.scopedWatches): beim
    /// Halt nur die Ausdrücke der Klasse bzw. Unit des Halts und die überall geltenden. Aus = alle überall.</summary>
    DebugVariablesScopedWatches: Boolean;
    /// <summary>Objekte beim Debuggen markieren (#839, debug.objectMarks): Etiketten an Werten, Fenster „Markierte
    /// Objekte“. Aus = kein Menüpunkt, keine Etiketten.</summary>
    DebugObjectMarks: Boolean;
    /// <summary>Ausdrücke in allen Threads auswerten (#866, debug.parallelWatch): Fenster „Parallel auswerten“.
    /// Aus = kein Fenster, kein Menüpunkt.</summary>
    DebugParallelWatch: Boolean;
    /// <summary>Bedingungen vorausschauen (#2169, debug.predictConditions): Beim Halt zeigt Atlas an den kommenden
    /// if, while und case derselben Routine das vorhergesagte Ergebnis („= False · FOnline“, „→ smManual“), wenn
    /// dazwischen nichts die Bedingung ändern kann; Aufrufe werden nie ausgewertet. Aus = keine Anfrage.</summary>
    DebugPredictConditions: Boolean;
    /// <summary>Übersprungene Zweige blass zeichnen (#2169, debug.predictConditions.dimSkipped).</summary>
    DebugPredictDimSkipped: Boolean;
    /// <summary>So viele Zeilen voraus (#2169, debug.predictConditions.lines, 1 bis 200).</summary>
    DebugPredictLines: Integer;
    /// <summary>Bedingung beim Halt zerlegen (#3927, debug.conditionBreakdown): Hält der Debugger auf if, while,
    /// until, case oder Assert, zeigt ein Fenster unter der Zeile das Ergebnis jedes Teils. Aus = keine Anfrage.
    /// </summary>
    DebugConditionBreakdown: Boolean;
    /// <summary>Werte ändern (#868, debug.editValues): „Ändern …“ und Umschalten im Debug-Hover, F2 auf einem Wert im
    /// Editor; Eingabe nach Typ geprüft, „Rückgängig“ bis zum nächsten Schritt. Aus = Werte nur lesbar.</summary>
    DebugEditValues: Boolean;
    /// <summary>Debug-Hover aufklappen (#895, debug.hoverExpand): Objekte, Records und Arrays im Debug-Hover als
    /// Baum, Getter erst auf Klick. Aus = Wert wie bisher in einer Zeile.</summary>
    DebugHoverExpand: Boolean;
    /// <summary>Geänderte Werte markieren (#895, debug.hoverChanges): seit dem vorigen Halt geänderte Werte im
    /// Debug-Hover hinterlegt, alter Wert gedimmt dahinter.</summary>
    DebugHoverChanges: Boolean;
    /// <summary>Höchstzahl Kinder je Ebene vor „weitere …“ (#895, debug.hoverMaxChildren, 10 bis 1000).</summary>
    DebugHoverMaxChildren: Integer;
    /// <summary>Angeheftete Werte (#526, debug.pinnedValues): „Anheften“ im Debug-Hover; angeheftete Ausdrücke
    /// stehen beim Halt am Ende ihrer Zeile. Aus = keine Aktion im Hover, keine Felder im Editor.</summary>
    DebugPinnedValues: Boolean;
    /// <summary>Weitere Ordner mit eigenem Code (#578, debug.ownCodeFolders), durch „;“ getrennt; die Projektordner
    /// der Gruppe gelten immer.</summary>
    DebugOwnCodeFolders: string;
    /// <summary>Ereignisprotokoll beim Debuggen (#580, debug.eventLog): Fenster „Atlas: Ereignisprotokoll“ (Befehl
    /// Atlas.DebugEventLog) mit Ausgaben, Modulen, Threads und Logpunkten der Sitzung, Filter nach Text, Ausdruck und
    /// Art, Farben und Sprung zum Quelltext. Aus = kein Fenster, kein Mitlesen.</summary>
    DebugEventLog: Boolean;
    /// <summary>Farben im Ereignisprotokoll (#580, debug.eventLogColors): „Muster=Farbe“, durch „;“ getrennt; Farbe
    /// als #RRGGBB oder Name (rot, gelb, grün, blau, orange, grau). Erstes passendes Muster gewinnt.</summary>
    DebugEventLogColors: string;
    /// <summary>Spalte „Stelle“ im Ereignisprotokoll (#4002, debug.eventLog.findOutputSite): Zu Ausgaben ohne eigenes
    /// Sprungziel sucht der Server den Aufruf, der den Text schreibt; Doppelklick springt. Aus = keine Spalte, keine
    /// Anfragen.</summary>
    DebugEventLogFindOutputSite: Boolean;
    /// <summary>Eigene Ausgabe-Routinen (#4002, debug.eventLog.outputRoutines), durch „;“ getrennt, z. B.
    /// „TLogger.Warn; Log“; OutputDebugString gilt immer.</summary>
    DebugEventLogOutputRoutines: string;
    /// <summary>Logpunkte (#583, debug.logpoints): Befehl „Logpunkt setzen“ (Umschalt+F5, Kontextmenü am Rand) legt
    /// einen Haltepunkt ohne Anhalten an, der einen Text mit Werten ins Ereignisprotokoll schreibt; Raute in der
    /// Rinne; Befehle für alle Logpunkte. Aus = keine Befehle, keine Raute.</summary>
    DebugLogpoints: Boolean;
    /// <summary>Präfix vor jeder Logpunkt-Ausgabe (#583, debug.logpointPrefix).</summary>
    DebugLogpointPrefix: string;
    /// <summary>Logpunkt-Verlauf (#2552, debug.logpoints.recordValues): Im Dialog des Logpunkts „Zahl aufzeichnen“;
    /// die Werte stehen als Linie im Fenster „Logpunkt-Verlauf“. Aus = kein Ankreuzfeld, keine Aufzeichnung.</summary>
    DebugLogpointsRecordValues: Boolean;
    /// <summary>Höchstzahl Treffer je Reihe (#2552, debug.logpoints.recordLimit); die ältesten fallen heraus.</summary>
    DebugLogpointsRecordLimit: Integer;
    /// <summary>Fenster „Kein Quelltext“ (#869, debug.noSourcePage): Hält der Debugger in Code ohne Quelltext, nennt
    /// ein kleines Fenster Routine, Modul, Adresse, Grund und Auswege. Aus = nur das CPU-Fenster der IDE.</summary>
    DebugNoSourcePage: Boolean;
    /// <summary>Units ohne Fenster „Kein Quelltext“ (#869, debug.noSourcePage.ignoredUnits), durch „;“ getrennt.
    /// </summary>
    DebugNoSourceIgnoredUnits: string;
    /// <summary>Neu starten (#872, debug.restart): Befehl „Neu starten“ (Strg+Umschalt+F2) beendet das Programm, baut
    /// nur nach Änderungen, startet und kehrt an die Stelle im Editor zurück. Aus = kein Befehl, keine Taste.</summary>
    DebugRestart: Boolean;
    /// <summary>Beim Neustart Haltepunkte wieder einschalten, die in der Sitzung abgeschaltet wurden (#872,
    /// debug.restart.reenableBreakpoints).</summary>
    DebugRestartReenableBreakpoints: Boolean;
    /// <summary>Erneut anhängen (#2171, debug.reattach): Atlas merkt den Pfad angehängter Prozesse je
    /// Projektgruppe; Befehle „Erneut an … anhängen“ und „Anhängen, sobald gestartet …“ im Menü Start. Aus = keine
    /// Einträge, kein Merken, kein Warten.</summary>
    DebugReattach: Boolean;
    /// <summary>Tastenkürzel „Erneut anhängen“ (#2171, debug.reattach.key; 0 = keins).</summary>
    DebugReattachKey: Integer;
    /// <summary>Abstand der Abfragen der Prozessliste beim Warten in ms (#2171, debug.reattach.waitIntervalMs).
    /// </summary>
    DebugReattachWaitIntervalMs: Integer;
    /// <summary>Startverbünde (#867, debug.launchGroups): Verbünde aus der Projektdatei .atlas ("launchGroups"),
    /// Fenster „Startverbünde“; F9 startet den aktiven Verbund, Strg+F2 beendet alle seine Programme. Aus = F9
    /// startet nur das aktive Projekt.</summary>
    DebugLaunchGroups: Boolean;
    /// <summary>Ausgabe von Konsolenprogrammen andocken (#581, debug.captureConsole): Atlas startet
    /// Konsolenprogramme selbst mit Pipes, hängt den Debugger an und zeigt die Ausgabe im Fenster
    /// „Konsolenausgabe“ mit Eingabefeld. Aus = die IDE startet sie in einem eigenen Konsolenfenster.</summary>
    DebugCaptureConsole: Boolean;
    /// <summary>Startprofile (#575, startProfiles.enabled): Befehl „Startprofil: …“ (Atlas.StartProfile) mit Tipp,
    /// Feld in der Statusleiste und Setzen der Startoptionen des Projekts; aus = Befehl, Tipp und Feld
    /// verschwinden, die Startoptionen der IDE bleiben, wie sie sind.</summary>
    StartProfiles: Boolean;
    /// <summary>Aktives Startprofil als Feld in der Statusleiste des Editors (#575, startProfiles.statusField);
    /// Klick öffnet die Auswahl.</summary>
    StartProfilesStatusField: Boolean;
    /// <summary>Modul-Schalter debug.enabled (#1454): Debugger; aus = die wirksamen Werte aller Einstellungen des
    /// Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    DebugEnabled: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginDebugSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben ab debug.inlineValues (Werte, Halt, Protokoll, Neustart, Anhängen, Start); Teil von
    /// Defaults.</summary>
    procedure SetStopAndLaunchDefaults;
    /// <summary>Werte ab debug.inlineValues über AIo lesen bzw. schreiben; Teil von Exchange.</summary>
    procedure ExchangeStopAndLaunch(const AIo: TAtlasSettingsExchange);
    /// <summary>Vorgaben der Haltepunkte (Ereignis, Datenzugriff, Prüfung, Methoden, Fenster …); Teil von
    /// Defaults.</summary>
    procedure SetBreakpointDefaults;
    /// <summary>Werte der Haltepunkte (Ereignis, Datenzugriff, Prüfen bis Regeln, mit „Bis hier“ und nächster
    /// Anweisung) über AIo lesen bzw. schreiben; Teil von Exchange.</summary>
    procedure ExchangeBreakpoints(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils,
  Atlas.Plugin.Settings.EventBreakNames,
  Atlas.Plugin.Settings.DataBreakClasses,
  Atlas.Plugin.Settings.VisualizerKinds,
  Atlas.Text.StepFilter;

{ TAtlasPluginDebugSettings }

class function TAtlasPluginDebugSettings.Defaults: TAtlasPluginDebugSettings;
begin
  Result.TestDebug := True;
  Result.TestBreakAtStart := True;
  Result.TestsFromDebugStop := True;
  Result.TestsFromDebugStopFields := True;
  Result.TestsFromDebugStopProperties := False;
  Result.TestsFromDebugStopMaxArray := cDefaultTestsFromDebugStopMaxArray;
  Result.DebugHoverValues := True;
  Result.DebugVisualizers := True;
  Result.DebugVisualizerTypes := TAtlasVisualizerSettings.KindsText(TAtlasVisualizerSettings.cAllKinds);
  Result.DebugVisualizerNameFields := TAtlasVisualizerSettings.cDefaultNameFields;
  Result.DebugVisualizerMaxLength := TAtlasVisualizerSettings.cDefaultMaxLength;
  Result.DebugVisualizerTimeoutMs := TAtlasVisualizerSettings.cDefaultTimeoutMs;
  Result.DebugVisualizerMaxImagePixels := TAtlasVisualizerSettings.cDefaultMaxImagePixels;
  Result.DebugVisualizerEvaluation := TAtlasVisualizerSettings.cEvaluationNames[TAtlasVisualizerEvaluation.Properties];
  Result.DebugDisplayRules := True;
  Result.DebugDisplayRulesAllowCalls := False;
  Result.DebugStepIntoTarget := True;
  Result.DebugStepFilters := True;
  Result.DebugStepFilterKinds := TStepFilterNames.KindsText(TStepFilterNames.cDefaultKinds);
  Result.DebugStepFilterPatterns := '';
  Result.DebugStepIntoTargetKey := cKeyCtrl + cKeyAlt + cKeyF7; // Strg+Alt+F7
  Result.SetBreakpointDefaults;
  Result.DebugExplainUnavailable := True;
  Result.DebugCompletionInDialogs := True;
  Result.DebugEvaluateWindow := True;
  Result.DebugEvaluateReplaceCtrlF7 := True;
  Result.DebugEvaluateQualifyWith := True;
  Result.DebugEvaluateDataSetTable := True;
  Result.DebugEvaluateDataSetTablePageSize := cDefaultDataSetTablePageSize;
  Result.DebugEvaluateDataSetTableMoveCursor := cDefaultDataSetTableMoveCursor;
  Result.DebugExplainAccessViolation := True;
  Result.DebugExplainAccessViolationAllowCalls := False;
  Result.DebugAsyncOrigin := False;
  Result.DebugAsyncOriginMaxPerSite := cDefaultAsyncOriginPerSite;
  Result.DebugThreadFreeze := False;
  Result.DebugThreadsInSource := True;
  Result.DebugParallelStacks := True;
  Result.DebugParallelStacksWaitRoutines := '';
  Result.DebugParallelStacksMaxThreads := cDefaultParallelStacksThreads;
  Result.DebugDeadlocks := True;
  Result.DebugLeakReport := True;
  Result.DebugLeakReportCompare := True;
  Result.DebugLeakReportWindow := True;
  Result.DebugModuleOfAddress := True;
  Result.DebugExceptionHistory := True;
  Result.DebugJustMyCode := True;
  Result.DebugExceptionBanner := False;
  Result.DebugExceptionBannerIgnoreAtLocation := True;
  Result.DebugExceptionMessageRules := True;
  Result.DebugExceptionRules := True;
  Result.SetStopAndLaunchDefaults;
end;

procedure TAtlasPluginDebugSettings.Normalize;
begin
  // Bereinigt (Trenner, doppelte) wird beim Speichern der Seite und beim Lesen in TAtlasFolderList.Parse (#1455).
  DebugOwnCodeFolders := Trim(DebugOwnCodeFolders);
  DebugEventLogColors := Trim(DebugEventLogColors);
  DebugEventLogOutputRoutines := Trim(DebugEventLogOutputRoutines);
  DebugParallelStacksWaitRoutines := Trim(DebugParallelStacksWaitRoutines);
  DebugParallelStacksMaxThreads := EnsureRange(DebugParallelStacksMaxThreads, cMinParallelStacksThreads,
    cMaxParallelStacksThreads);
  DebugEvaluateDataSetTablePageSize := EnsureRange(DebugEvaluateDataSetTablePageSize, cMinDataSetTablePageSize,
    cMaxDataSetTablePageSize);
  DebugEvaluateDataSetTableMoveCursor := LowerCase(Trim(DebugEvaluateDataSetTableMoveCursor));
  if not MatchText(DebugEvaluateDataSetTableMoveCursor, cDataSetTableMoveCursorValues) then
  begin
    DebugEvaluateDataSetTableMoveCursor := cDefaultDataSetTableMoveCursor;
  end;
  DebugLogpointPrefix := Trim(DebugLogpointPrefix);
  DebugLogpointsRecordLimit := EnsureRange(DebugLogpointsRecordLimit, cMinLogpointRecordLimit,
    cMaxLogpointRecordLimit);
  DebugAsyncOriginMaxPerSite := EnsureRange(DebugAsyncOriginMaxPerSite, cMinAsyncOriginPerSite,
    cMaxAsyncOriginPerSite);
  DebugNoSourceIgnoredUnits := Trim(DebugNoSourceIgnoredUnits);
  DebugInlineValuesPerLine := EnsureRange(DebugInlineValuesPerLine, cMinInlineValuesPerLine, cMaxInlineValuesPerLine);
  DebugMemoryTimelineIntervalMs := EnsureRange(DebugMemoryTimelineIntervalMs, cMinMemoryTimelineIntervalMs,
    cMaxMemoryTimelineIntervalMs);
  DebugProfilerIntervalMs := EnsureRange(DebugProfilerIntervalMs, cMinProfilerIntervalMs, cMaxProfilerIntervalMs);
  DebugWhyHereDepth := EnsureRange(DebugWhyHereDepth, cMinWhyHereDepth, cMaxWhyHereDepth);
  DebugVariablesSearchDepth := EnsureRange(DebugVariablesSearchDepth, cMinVariablesSearchDepth,
    cMaxVariablesSearchDepth);
  DebugVariablesSearchLimit := EnsureRange(DebugVariablesSearchLimit, cMinVariablesSearchLimit,
    cMaxVariablesSearchLimit);
  DebugPredictLines := EnsureRange(DebugPredictLines, cMinPredictLines, cMaxPredictLines);
  DebugHoverMaxChildren := EnsureRange(DebugHoverMaxChildren, cMinHoverMaxChildren, cMaxHoverMaxChildren);
  DebugStepIntoTargetKey := EnsureRange(DebugStepIntoTargetKey, 0, $FFFF);
  DebugReattachKey := EnsureRange(DebugReattachKey, 0, $FFFF);
  DebugReattachWaitIntervalMs := EnsureRange(DebugReattachWaitIntervalMs, cMinReattachWaitMs, cMaxReattachWaitMs);
  DebugVisualizerTypes := TAtlasVisualizerSettings.NormalizeKinds(DebugVisualizerTypes);
  DebugStepFilterKinds := TStepFilterNames.NormalizeKinds(DebugStepFilterKinds);
  DebugStepFilterPatterns := TStepFilterNames.NormalizePatterns(DebugStepFilterPatterns);
  DebugBreakOnNextEventExcluded := TAtlasEventBreakSettings.NormalizeExcluded(DebugBreakOnNextEventExcluded);
  DebugDataBreaksClasses := TAtlasDataBreakSettings.NormalizeClasses(DebugDataBreaksClasses);
  DebugVisualizerNameFields := TAtlasVisualizerSettings.NormalizeNameFields(DebugVisualizerNameFields);
  DebugVisualizerMaxLength := EnsureRange(DebugVisualizerMaxLength, TAtlasVisualizerSettings.cMinMaxLength,
    TAtlasVisualizerSettings.cMaxMaxLength);
  DebugVisualizerTimeoutMs := EnsureRange(DebugVisualizerTimeoutMs, TAtlasVisualizerSettings.cMinTimeoutMs,
    TAtlasVisualizerSettings.cMaxTimeoutMs);
  DebugVisualizerMaxImagePixels := EnsureRange(DebugVisualizerMaxImagePixels,
    TAtlasVisualizerSettings.cMinMaxImagePixels, TAtlasVisualizerSettings.cMaxMaxImagePixels);
  DebugVisualizerEvaluation := Choice(DebugVisualizerEvaluation, TAtlasVisualizerSettings.cEvaluationNames);
  DebugCloseOpenedFiles := Choice(DebugCloseOpenedFiles, cCloseOpenedFilesModes);
  TestsFromDebugStopMaxArray := EnsureRange(TestsFromDebugStopMaxArray, cMinTestsFromDebugStopMaxArray,
    cMaxTestsFromDebugStopMaxArray);
end;

procedure TAtlasPluginDebugSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TestDebug', TestDebug);
  AIo.Flag('TestBreakAtStart', TestBreakAtStart);
  AIo.Flag('TestsFromDebugStop', TestsFromDebugStop);
  AIo.Flag('TestsFromDebugStopFields', TestsFromDebugStopFields);
  AIo.Flag('TestsFromDebugStopProperties', TestsFromDebugStopProperties);
  AIo.Number('TestsFromDebugStopMaxArray', TestsFromDebugStopMaxArray);
  AIo.Flag('DebugHoverValues', DebugHoverValues);
  AIo.Flag('DebugVisualizers', DebugVisualizers);
  AIo.Text('DebugVisualizerTypes', DebugVisualizerTypes);
  AIo.Text('DebugVisualizerNameFields', DebugVisualizerNameFields);
  AIo.Number('DebugVisualizerMaxLength', DebugVisualizerMaxLength);
  AIo.Number('DebugVisualizerTimeoutMs', DebugVisualizerTimeoutMs);
  AIo.Number('DebugVisualizerMaxImagePixels', DebugVisualizerMaxImagePixels);
  AIo.Text('DebugVisualizerEvaluation', DebugVisualizerEvaluation);
  AIo.Flag('DebugDisplayRules', DebugDisplayRules);
  AIo.Flag('DebugDisplayRulesAllowCalls', DebugDisplayRulesAllowCalls);
  AIo.Flag('DebugStepIntoTarget', DebugStepIntoTarget);
  AIo.Flag('DebugStepFilters', DebugStepFilters);
  AIo.Text('DebugStepFilterKinds', DebugStepFilterKinds);
  AIo.Text('DebugStepFilterPatterns', DebugStepFilterPatterns);
  AIo.Number('DebugStepIntoTargetKey', DebugStepIntoTargetKey);
  ExchangeBreakpoints(AIo);
  AIo.Flag('DebugExplainUnavailable', DebugExplainUnavailable);
  AIo.Flag('DebugCompletionInDialogs', DebugCompletionInDialogs);
  AIo.Flag('DebugEvaluateWindow', DebugEvaluateWindow);
  AIo.Flag('DebugEvaluateReplaceCtrlF7', DebugEvaluateReplaceCtrlF7);
  AIo.Flag('DebugEvaluateQualifyWith', DebugEvaluateQualifyWith);
  AIo.Flag('DebugEvaluateDataSetTable', DebugEvaluateDataSetTable);
  AIo.Number('DebugEvaluateDataSetTablePageSize', DebugEvaluateDataSetTablePageSize);
  AIo.Text('DebugEvaluateDataSetTableMoveCursor', DebugEvaluateDataSetTableMoveCursor);
  AIo.Flag('DebugExplainAccessViolation', DebugExplainAccessViolation);
  AIo.Flag('DebugExplainAccessViolationAllowCalls', DebugExplainAccessViolationAllowCalls);
  AIo.Flag('DebugModuleOfAddress', DebugModuleOfAddress);
  AIo.Flag('DebugDeadlocks', DebugDeadlocks);
  AIo.Flag('DebugLeakReport', DebugLeakReport);
  AIo.Flag('DebugLeakReportCompare', DebugLeakReportCompare);
  AIo.Flag('DebugLeakReportWindow', DebugLeakReportWindow);
  AIo.Flag('DebugParallelStacks', DebugParallelStacks);
  AIo.Flag('DebugThreadsInSource', DebugThreadsInSource);
  AIo.Flag('DebugThreadFreeze', DebugThreadFreeze);
  AIo.Flag('DebugAsyncOrigin', DebugAsyncOrigin);
  AIo.Text('DebugParallelStacksWaitRoutines', DebugParallelStacksWaitRoutines);
  AIo.Number('DebugParallelStacksMaxThreads', DebugParallelStacksMaxThreads);
  AIo.Number('DebugAsyncOriginMaxPerSite', DebugAsyncOriginMaxPerSite);
  AIo.Flag('DebugExceptionHistory', DebugExceptionHistory);
  AIo.Flag('DebugJustMyCode', DebugJustMyCode);
  AIo.Flag('DebugExceptionBanner', DebugExceptionBanner);
  AIo.Flag('DebugExceptionBannerIgnoreAtLocation', DebugExceptionBannerIgnoreAtLocation);
  AIo.Flag('DebugExceptionMessageRules', DebugExceptionMessageRules);
  AIo.Flag('DebugExceptionRules', DebugExceptionRules);
  ExchangeStopAndLaunch(AIo);
end;

procedure TAtlasPluginDebugSettings.SetBreakpointDefaults;
begin
  DebugBreakOnNextEvent := True;
  DebugBreakOnNextEventExcluded := TAtlasEventBreakSettings.cDefaultExcluded;
  DebugDataBreaks := True;
  DebugDataBreaksClasses := TAtlasDataBreakSettings.cDefaultClasses;
  DebugCheckBreakpoints := True;
  DebugMethodBreakpoints := True;
  DebugInstanceBreakpoints := True;
  DebugDataBreakpoints := True;
  DebugBreakpointSetPerBranch := True;
  DebugRunToClick := True;
  // Ohne diese Zeilen hingen beide Werte vom Speicher ab (Vorgabe aus, #871; aufgefallen bei #3885/#3886).
  DebugDragNextStatement := False;
  DebugNextStatementNoticeShown := False;
  DebugBreakpointsWindow := True;
  DebugBreakpointAnchors := True;
  DebugBreakpointRules := True;
end;

procedure TAtlasPluginDebugSettings.ExchangeBreakpoints(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DebugBreakOnNextEvent', DebugBreakOnNextEvent);
  AIo.Text('DebugBreakOnNextEventExcluded', DebugBreakOnNextEventExcluded);
  AIo.Flag('DebugDataBreaks', DebugDataBreaks);
  AIo.Text('DebugDataBreaksClasses', DebugDataBreaksClasses);
  AIo.Flag('DebugCheckBreakpoints', DebugCheckBreakpoints);
  AIo.Flag('DebugMethodBreakpoints', DebugMethodBreakpoints);
  AIo.Flag('DebugInstanceBreakpoints', DebugInstanceBreakpoints);
  AIo.Flag('DebugDataBreakpoints', DebugDataBreakpoints);
  AIo.Flag('DebugBreakpointSetPerBranch', DebugBreakpointSetPerBranch);
  AIo.Flag('DebugRunToClick', DebugRunToClick);
  AIo.Flag('DebugDragNextStatement', DebugDragNextStatement);
  AIo.Flag('DebugNextStatementNoticeShown', DebugNextStatementNoticeShown);
  AIo.Flag('DebugBreakpointsWindow', DebugBreakpointsWindow);
  AIo.Flag('DebugBreakpointAnchors', DebugBreakpointAnchors);
  AIo.Flag('DebugBreakpointRules', DebugBreakpointRules);
end;

procedure TAtlasPluginDebugSettings.SetStopAndLaunchDefaults;
begin
  DebugInlineValues := True;
  DebugInlineValuesPerLine := cDefaultInlineValuesPerLine;
  DebugWhyHere := True;
  DebugWhyHereDepth := cDefaultWhyHereDepth;
  DebugShowElapsed := True;
  DebugReturnValues := False;
  DebugVariablesWindow := True;
  DebugVariablesSearchDepth := cDefaultVariablesSearchDepth;
  DebugVariablesSearchLimit := cDefaultVariablesSearchLimit;
  DebugVariablesScopedWatches := True;
  DebugObjectMarks := True;
  DebugParallelWatch := True;
  DebugPredictConditions := True;
  DebugPredictDimSkipped := True;
  DebugPredictLines := cDefaultPredictLines;
  DebugConditionBreakdown := True;
  DebugEditValues := True;
  DebugHoverExpand := True;
  DebugHoverChanges := True;
  DebugHoverMaxChildren := cDefaultHoverMaxChildren;
  DebugPinnedValues := True;
  DebugMemoryTimeline := True;
  DebugMemoryTimelineIntervalMs := cDefaultMemoryTimelineIntervalMs;
  DebugProfiler := False;
  DebugProfilerIntervalMs := cDefaultProfilerIntervalMs;
  DebugMemoryTimelineObjectCount := False;
  DebugNote := True;
  DebugNoteSaveFile := True;
  DebugCloseOpenedFiles := cCloseOpenedFilesModes[1];
  DebugPreviewTab := False;
  DebugCallStackWindow := True;
  DebugCallStackWindowEvaluateParams := True;
  DebugOwnCodeFolders := '';
  DebugEventLog := True;
  DebugEventLogColors := cDefaultEventLogColors;
  DebugEventLogFindOutputSite := True;
  DebugEventLogOutputRoutines := '';
  DebugLogpoints := True;
  DebugLogpointPrefix := cDefaultLogpointPrefix;
  DebugLogpointsRecordValues := True;
  DebugLogpointsRecordLimit := cDefaultLogpointRecordLimit;
  DebugNoSourcePage := True;
  DebugNoSourceIgnoredUnits := '';
  DebugRestart := True;
  DebugRestartReenableBreakpoints := False;
  DebugReattach := True;
  DebugReattachKey := cDefaultReattachKey;
  DebugReattachWaitIntervalMs := cDefaultReattachWaitMs;
  DebugLaunchGroups := True;
  DebugCaptureConsole := False;
  StartProfiles := True;
  StartProfilesStatusField := True;
  DebugEnabled := True;
end;

procedure TAtlasPluginDebugSettings.ExchangeStopAndLaunch(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DebugInlineValues', DebugInlineValues);
  AIo.Number('DebugInlineValuesPerLine', DebugInlineValuesPerLine);
  AIo.Flag('DebugWhyHere', DebugWhyHere);
  AIo.Number('DebugWhyHereDepth', DebugWhyHereDepth);
  AIo.Flag('DebugShowElapsed', DebugShowElapsed);
  AIo.Flag('DebugReturnValues', DebugReturnValues);
  AIo.Flag('DebugVariablesWindow', DebugVariablesWindow);
  AIo.Number('DebugVariablesSearchDepth', DebugVariablesSearchDepth);
  AIo.Number('DebugVariablesSearchLimit', DebugVariablesSearchLimit);
  AIo.Flag('DebugVariablesScopedWatches', DebugVariablesScopedWatches);
  AIo.Flag('DebugObjectMarks', DebugObjectMarks);
  AIo.Flag('DebugParallelWatch', DebugParallelWatch);
  AIo.Flag('DebugPredictConditions', DebugPredictConditions);
  AIo.Flag('DebugPredictDimSkipped', DebugPredictDimSkipped);
  AIo.Number('DebugPredictLines', DebugPredictLines);
  AIo.Flag('DebugConditionBreakdown', DebugConditionBreakdown);
  AIo.Flag('DebugEditValues', DebugEditValues);
  AIo.Flag('DebugHoverExpand', DebugHoverExpand);
  AIo.Flag('DebugHoverChanges', DebugHoverChanges);
  AIo.Number('DebugHoverMaxChildren', DebugHoverMaxChildren);
  AIo.Flag('DebugPinnedValues', DebugPinnedValues);
  AIo.Flag('DebugMemoryTimeline', DebugMemoryTimeline);
  AIo.Number('DebugMemoryTimelineIntervalMs', DebugMemoryTimelineIntervalMs);
  AIo.Flag('DebugProfiler', DebugProfiler);
  AIo.Number('DebugProfilerIntervalMs', DebugProfilerIntervalMs);
  AIo.Flag('DebugMemoryTimelineObjectCount', DebugMemoryTimelineObjectCount);
  AIo.Flag('DebugNote', DebugNote);
  AIo.Flag('DebugNoteSaveFile', DebugNoteSaveFile);
  AIo.Text('DebugCloseOpenedFiles', DebugCloseOpenedFiles);
  AIo.Flag('DebugPreviewTab', DebugPreviewTab);
  AIo.Flag('DebugCallStackWindow', DebugCallStackWindow);
  AIo.Flag('DebugCallStackWindowEvaluateParams', DebugCallStackWindowEvaluateParams);
  AIo.Text('DebugOwnCodeFolders', DebugOwnCodeFolders);
  AIo.Flag('DebugEventLog', DebugEventLog);
  AIo.Text('DebugEventLogColors', DebugEventLogColors);
  AIo.Flag('DebugEventLogFindOutputSite', DebugEventLogFindOutputSite);
  AIo.Text('DebugEventLogOutputRoutines', DebugEventLogOutputRoutines);
  AIo.Flag('DebugLogpoints', DebugLogpoints);
  AIo.Text('DebugLogpointPrefix', DebugLogpointPrefix);
  AIo.Flag('DebugLogpointsRecordValues', DebugLogpointsRecordValues);
  AIo.Number('DebugLogpointsRecordLimit', DebugLogpointsRecordLimit);
  AIo.Flag('DebugNoSourcePage', DebugNoSourcePage);
  AIo.Text('DebugNoSourceIgnoredUnits', DebugNoSourceIgnoredUnits);
  AIo.Flag('DebugRestart', DebugRestart);
  AIo.Flag('DebugRestartReenableBreakpoints', DebugRestartReenableBreakpoints);
  AIo.Flag('DebugReattach', DebugReattach);
  AIo.Number('DebugReattachKey', DebugReattachKey);
  AIo.Number('DebugReattachWaitIntervalMs', DebugReattachWaitIntervalMs);
  AIo.Flag('DebugLaunchGroups', DebugLaunchGroups);
  AIo.Flag('DebugCaptureConsole', DebugCaptureConsole);
  AIo.Flag('StartProfiles', StartProfiles);
  AIo.Flag('StartProfilesStatusField', StartProfilesStatusField);
  AIo.Flag('DebugEnabled', DebugEnabled);
end;

end.
