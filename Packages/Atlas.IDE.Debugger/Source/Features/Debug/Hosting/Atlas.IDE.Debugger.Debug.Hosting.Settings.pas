/// <summary>Einstellungen des Debuggers (debug.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Debugger.</summary>
  TAtlasDebuggerValues = record
    /// <summary>Zeitlimit je Auswertung in ms (debug.visualizers.timeoutMs).</summary>
    DebugVisualizerTimeoutMs: Integer;
    /// <summary>Eigene Wertdarstellungen (#854, debug.displayRules): Regeln aus // atlas-debug:,
    /// [AtlasDebugDisplay] und der Projektdatei .atlas im Hover, in Überwachten Ausdrücken und Lokalen Variablen;
    /// aus = die IDE zeigt ihre eigenen Werte.</summary>
    DebugDisplayRules: Boolean;
    /// <summary>Getter und Funktionsaufrufe in Vorlagen auswerten (debug.displayRules.allowCalls); aus = nur Felder
    /// und Eigenschaften mit direktem Feldzugriff.</summary>
    DebugDisplayRulesAllowCalls: Boolean;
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
    /// <summary>debug.leakReport.compare (#1875): mit dem letzten Lauf je Projekt und Konfiguration vergleichen.
    /// </summary>
    DebugLeakReportCompare: Boolean;
    /// <summary>debug.leakReport.window (#1875): Fenster „Atlas-Lecks“ bei Lecks öffnen.</summary>
    DebugLeakReportWindow: Boolean;
    /// <summary>debug.callStackWindow.evaluateParams (#843): Parameter einzeln auswerten statt nur den Rahmentext
    /// der IDE zu zeigen.</summary>
    DebugCallStackWindowEvaluateParams: Boolean;
    /// <summary>debug.threadsInSource (#852): beim Halt im Rand jeder Zeile, an der andere Threads stehen, ein
    /// Zeichen mit Anzahl; Threads markieren.</summary>
    DebugThreadsInSource: Boolean;
    /// <summary>debug.threadFreeze (#852, experimentell): Threads einfrieren und auftauen
    /// (SuspendThread/ResumeThread).</summary>
    DebugThreadFreeze: Boolean;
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
    /// <summary>Beim Neustart Haltepunkte wieder einschalten, die in der Sitzung abgeschaltet wurden (#872,
    /// debug.restart.reenableBreakpoints).</summary>
    DebugRestartReenableBreakpoints: Boolean;
    /// <summary>Abstand der Abfragen der Prozessliste beim Warten in ms (#2171, debug.reattach.waitIntervalMs).
    /// </summary>
    DebugReattachWaitIntervalMs: Integer;
    /// <summary>Startverbünde (#867, debug.launchGroups): Verbünde aus der Projektdatei .atlas ("launchGroups"),
    /// Fenster „Startverbünde“; F9 startet den aktiven Verbund, Strg+F2 beendet alle seine Programme. Aus = F9
    /// startet nur das aktive Projekt.</summary>
    DebugLaunchGroups: Boolean;
    /// <summary>Neu starten (#872, debug.restart): Befehl „Neu starten“ (Strg+Umschalt+F2) beendet das Programm, baut
    /// nur nach Änderungen, startet und kehrt an die Stelle im Editor zurück. Aus = kein Befehl, keine Taste.</summary>
    DebugRestart: Boolean;
    /// <summary>Ausgabe von Konsolenprogrammen andocken (#581, debug.captureConsole): Atlas startet
    /// Konsolenprogramme selbst mit Pipes, hängt den Debugger an und zeigt die Ausgabe im Fenster
    /// „Konsolenausgabe“ mit Eingabefeld. Aus = die IDE startet sie in einem eigenen Konsolenfenster.</summary>
    DebugCaptureConsole: Boolean;
  end;

  /// <summary>Zugang zu TAtlasDebuggerValues.</summary>
  TAtlasDebuggerSettings = class(TAtlasModuleSettings<TAtlasDebuggerValues>)
  private
    /// <summary>Anzeigeregeln, Haltepunkte, Schrittfilter und Auswerten-Fenster.</summary>
    class procedure ExchangeStops(var AValues: TAtlasDebuggerValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Zugriffsverletzungen, Threads, Ausnahmen und Speicherverlauf.</summary>
    class procedure ExchangeAnalysis(var AValues: TAtlasDebuggerValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Variablenfenster, Vorhersagen, Ereignisprotokoll und Logpoints.</summary>
    class procedure ExchangeViews(var AValues: TAtlasDebuggerValues; const AIo: TAtlasSettingsExchange); static;
  public const
    /// <summary>Mindestwert für debug.inlineValuesPerLine (#508).</summary>
    cMinInlineValuesPerLine = 1;
    /// <summary>Höchstwert für debug.memoryTimeline.intervalMs.</summary>
    cMaxMemoryTimelineIntervalMs = 10000;
    /// <summary>Abstand der Proben des Profilers (#2057) in Millisekunden.</summary>
    cMinProfilerIntervalMs = 1;
    /// <summary>Höchstwert für debug.whyHere.depth.</summary>
    cMaxWhyHereDepth = 10;
    /// <summary>Mindestwert für debug.variablesWindow.searchDepth (#853).</summary>
    cMinVariablesSearchDepth = 1;
    /// <summary>Höchstwert für debug.variablesWindow.searchLimit.</summary>
    cMaxVariablesSearchLimit = 10000;
    /// <summary>Mindestwert für debug.predictConditions.lines (#2169).</summary>
    cMinPredictLines = 1;
    /// <summary>Höchstwert für debug.hoverMaxChildren.</summary>
    cMaxHoverMaxChildren = 1000;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasDebuggerValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasDebuggerValues); override;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils,
  Atlas.Text.StepFilter,
  Atlas.IDE.Debugger.Framework.SettingLists.DataBreakClasses,
  Atlas.IDE.Debugger.Debug.Hosting.EventBreakNames,
  Atlas.Plugin.Settings.Values.Debug,
  Atlas.Plugin.Settings.VisualizerKinds;

const
  /// <summary>Höchstwert für debug.inlineValuesPerLine.</summary>
  cMaxInlineValuesPerLine = 20;
  /// <summary>Abstand der Messungen des Speicherverlaufs (#858) in Millisekunden.</summary>
  cMinMemoryTimelineIntervalMs = 250;
  /// <summary>Höchstwert für debug.profiler.intervalMs.</summary>
  cMaxProfilerIntervalMs = 100;
  /// <summary>Mindestwert für debug.whyHere.depth (#1878).</summary>
  cMinWhyHereDepth = 1;
  /// <summary>Höchstwert für debug.variablesWindow.searchDepth.</summary>
  cMaxVariablesSearchDepth = 10;
  /// <summary>Mindestwert für debug.variablesWindow.searchLimit.</summary>
  cMinVariablesSearchLimit = 10;
  /// <summary>Höchstwert für debug.predictConditions.lines.</summary>
  cMaxPredictLines = 200;
  /// <summary>Mindestwert für debug.hoverMaxChildren (#895).</summary>
  cMinHoverMaxChildren = 10;
  /// <summary>Grenzen und Vorgabe für debug.evaluateWindow.dataSetTable.pageSize (#3024).</summary>
  cMinDataSetTablePageSize = 1;
  cMaxDataSetTablePageSize = 1000;
  /// <summary>Vorgabe für debug.evaluateWindow.dataSetTable.moveCursor.</summary>
  cDefaultDataSetTableMoveCursor = 'ask';
  /// <summary>Grenzen für debug.parallelStacks.maxThreads (#837).</summary>
  cMinParallelStacksThreads = 1;
  cMaxParallelStacksThreads = 1024;
  /// <summary>Grenzen und Vorgabe für debug.asyncOrigin.maxPerSite (#859).</summary>
  cMinAsyncOriginPerSite = 1;
  cMaxAsyncOriginPerSite = 1000;
  /// <summary>Mindestwert für debug.reattach.waitIntervalMs.</summary>
  cMinReattachWaitMs = 20;
  cMaxReattachWaitMs = 2000;

{ TAtlasDebuggerSettings }

class procedure TAtlasDebuggerSettings.Exchange(var AValues: TAtlasDebuggerValues; const AIo: TAtlasSettingsExchange);
begin
  ExchangeStops(AValues, AIo);
  ExchangeAnalysis(AValues, AIo);
  ExchangeViews(AValues, AIo);
end;

class procedure TAtlasDebuggerSettings.ExchangeStops(var AValues: TAtlasDebuggerValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Number('DebugVisualizerTimeoutMs', AValues.DebugVisualizerTimeoutMs);
  AIo.Flag('DebugDisplayRules', AValues.DebugDisplayRules);
  AIo.Flag('DebugDisplayRulesAllowCalls', AValues.DebugDisplayRulesAllowCalls);
  AIo.Flag('DebugStepFilters', AValues.DebugStepFilters);
  AIo.Text('DebugStepFilterKinds', AValues.DebugStepFilterKinds);
  AIo.Text('DebugStepFilterPatterns', AValues.DebugStepFilterPatterns);
  AIo.Flag('DebugBreakOnNextEvent', AValues.DebugBreakOnNextEvent);
  AIo.Text('DebugBreakOnNextEventExcluded', AValues.DebugBreakOnNextEventExcluded);
  AIo.Flag('DebugDataBreaks', AValues.DebugDataBreaks);
  AIo.Text('DebugDataBreaksClasses', AValues.DebugDataBreaksClasses);
  AIo.Flag('DebugBreakpointSetPerBranch', AValues.DebugBreakpointSetPerBranch);
  AIo.Flag('DebugRunToClick', AValues.DebugRunToClick);
  AIo.Flag('DebugDragNextStatement', AValues.DebugDragNextStatement);
  AIo.Flag('DebugNextStatementNoticeShown', AValues.DebugNextStatementNoticeShown);
  AIo.Flag('DebugBreakpointsWindow', AValues.DebugBreakpointsWindow);
  AIo.Flag('DebugBreakpointAnchors', AValues.DebugBreakpointAnchors);
  AIo.Flag('DebugBreakpointRules', AValues.DebugBreakpointRules);
  AIo.Flag('DebugExplainUnavailable', AValues.DebugExplainUnavailable);
  AIo.Flag('DebugCompletionInDialogs', AValues.DebugCompletionInDialogs);
  AIo.Flag('DebugEvaluateWindow', AValues.DebugEvaluateWindow);
  AIo.Flag('DebugEvaluateReplaceCtrlF7', AValues.DebugEvaluateReplaceCtrlF7);
  AIo.Flag('DebugEvaluateQualifyWith', AValues.DebugEvaluateQualifyWith);
  AIo.Flag('DebugEvaluateDataSetTable', AValues.DebugEvaluateDataSetTable);
  AIo.Number('DebugEvaluateDataSetTablePageSize', AValues.DebugEvaluateDataSetTablePageSize);
  AIo.Text('DebugEvaluateDataSetTableMoveCursor', AValues.DebugEvaluateDataSetTableMoveCursor);
end;

class procedure TAtlasDebuggerSettings.ExchangeAnalysis(var AValues: TAtlasDebuggerValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DebugExplainAccessViolation', AValues.DebugExplainAccessViolation);
  AIo.Flag('DebugExplainAccessViolationAllowCalls', AValues.DebugExplainAccessViolationAllowCalls);
  AIo.Flag('DebugModuleOfAddress', AValues.DebugModuleOfAddress);
  AIo.Flag('DebugLeakReportCompare', AValues.DebugLeakReportCompare);
  AIo.Flag('DebugLeakReportWindow', AValues.DebugLeakReportWindow);
  AIo.Flag('DebugCallStackWindowEvaluateParams', AValues.DebugCallStackWindowEvaluateParams);
  AIo.Flag('DebugThreadsInSource', AValues.DebugThreadsInSource);
  AIo.Flag('DebugThreadFreeze', AValues.DebugThreadFreeze);
  AIo.Number('DebugAsyncOriginMaxPerSite', AValues.DebugAsyncOriginMaxPerSite);
  AIo.Text('DebugParallelStacksWaitRoutines', AValues.DebugParallelStacksWaitRoutines);
  AIo.Number('DebugParallelStacksMaxThreads', AValues.DebugParallelStacksMaxThreads);
  AIo.Flag('DebugExceptionHistory', AValues.DebugExceptionHistory);
  AIo.Flag('DebugJustMyCode', AValues.DebugJustMyCode);
  AIo.Flag('DebugExceptionBanner', AValues.DebugExceptionBanner);
  AIo.Flag('DebugExceptionBannerIgnoreAtLocation', AValues.DebugExceptionBannerIgnoreAtLocation);
  AIo.Flag('DebugExceptionMessageRules', AValues.DebugExceptionMessageRules);
  AIo.Flag('DebugExceptionRules', AValues.DebugExceptionRules);
  AIo.Flag('DebugInlineValues', AValues.DebugInlineValues);
  AIo.Number('DebugInlineValuesPerLine', AValues.DebugInlineValuesPerLine);
  AIo.Flag('DebugMemoryTimeline', AValues.DebugMemoryTimeline);
  AIo.Number('DebugMemoryTimelineIntervalMs', AValues.DebugMemoryTimelineIntervalMs);
  AIo.Flag('DebugProfiler', AValues.DebugProfiler);
  AIo.Number('DebugProfilerIntervalMs', AValues.DebugProfilerIntervalMs);
  AIo.Flag('DebugMemoryTimelineObjectCount', AValues.DebugMemoryTimelineObjectCount);
end;

class procedure TAtlasDebuggerSettings.ExchangeViews(var AValues: TAtlasDebuggerValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DebugNoteSaveFile', AValues.DebugNoteSaveFile);
  AIo.Text('DebugCloseOpenedFiles', AValues.DebugCloseOpenedFiles);
  AIo.Flag('DebugPreviewTab', AValues.DebugPreviewTab);
  AIo.Flag('DebugWhyHere', AValues.DebugWhyHere);
  AIo.Number('DebugWhyHereDepth', AValues.DebugWhyHereDepth);
  AIo.Flag('DebugShowElapsed', AValues.DebugShowElapsed);
  AIo.Flag('DebugReturnValues', AValues.DebugReturnValues);
  AIo.Flag('DebugVariablesWindow', AValues.DebugVariablesWindow);
  AIo.Number('DebugVariablesSearchDepth', AValues.DebugVariablesSearchDepth);
  AIo.Number('DebugVariablesSearchLimit', AValues.DebugVariablesSearchLimit);
  AIo.Flag('DebugVariablesScopedWatches', AValues.DebugVariablesScopedWatches);
  AIo.Flag('DebugObjectMarks', AValues.DebugObjectMarks);
  AIo.Flag('DebugParallelWatch', AValues.DebugParallelWatch);
  AIo.Flag('DebugPredictConditions', AValues.DebugPredictConditions);
  AIo.Flag('DebugPredictDimSkipped', AValues.DebugPredictDimSkipped);
  AIo.Number('DebugPredictLines', AValues.DebugPredictLines);
  AIo.Flag('DebugConditionBreakdown', AValues.DebugConditionBreakdown);
  AIo.Flag('DebugEditValues', AValues.DebugEditValues);
  AIo.Flag('DebugHoverExpand', AValues.DebugHoverExpand);
  AIo.Flag('DebugHoverChanges', AValues.DebugHoverChanges);
  AIo.Number('DebugHoverMaxChildren', AValues.DebugHoverMaxChildren);
  AIo.Flag('DebugPinnedValues', AValues.DebugPinnedValues);
  AIo.Text('DebugOwnCodeFolders', AValues.DebugOwnCodeFolders);
  AIo.Flag('DebugEventLog', AValues.DebugEventLog);
  AIo.Text('DebugEventLogColors', AValues.DebugEventLogColors);
  AIo.Flag('DebugEventLogFindOutputSite', AValues.DebugEventLogFindOutputSite);
  AIo.Text('DebugEventLogOutputRoutines', AValues.DebugEventLogOutputRoutines);
  AIo.Flag('DebugLogpoints', AValues.DebugLogpoints);
  AIo.Text('DebugLogpointPrefix', AValues.DebugLogpointPrefix);
  AIo.Flag('DebugLogpointsRecordValues', AValues.DebugLogpointsRecordValues);
  AIo.Number('DebugLogpointsRecordLimit', AValues.DebugLogpointsRecordLimit);
  AIo.Flag('DebugNoSourcePage', AValues.DebugNoSourcePage);
  AIo.Text('DebugNoSourceIgnoredUnits', AValues.DebugNoSourceIgnoredUnits);
  AIo.Flag('DebugRestartReenableBreakpoints', AValues.DebugRestartReenableBreakpoints);
  AIo.Number('DebugReattachWaitIntervalMs', AValues.DebugReattachWaitIntervalMs);
  AIo.Flag('DebugLaunchGroups', AValues.DebugLaunchGroups);
  AIo.Flag('DebugRestart', AValues.DebugRestart);
  AIo.Flag('DebugCaptureConsole', AValues.DebugCaptureConsole);
end;

class procedure TAtlasDebuggerSettings.Normalize(var AValues: TAtlasDebuggerValues);
begin
  // Bereinigt (Trenner, doppelte) wird beim Speichern der Seite und beim Lesen in TAtlasFolderList.Parse (#1455).
  AValues.DebugOwnCodeFolders := Trim(AValues.DebugOwnCodeFolders);
  AValues.DebugEventLogColors := Trim(AValues.DebugEventLogColors);
  AValues.DebugEventLogOutputRoutines := Trim(AValues.DebugEventLogOutputRoutines);
  AValues.DebugParallelStacksWaitRoutines := Trim(AValues.DebugParallelStacksWaitRoutines);
  AValues.DebugParallelStacksMaxThreads := EnsureRange(AValues.DebugParallelStacksMaxThreads,
    cMinParallelStacksThreads, cMaxParallelStacksThreads);
  AValues.DebugEvaluateDataSetTablePageSize := EnsureRange(AValues.DebugEvaluateDataSetTablePageSize,
    cMinDataSetTablePageSize, cMaxDataSetTablePageSize);
  AValues.DebugEvaluateDataSetTableMoveCursor := LowerCase(Trim(AValues.DebugEvaluateDataSetTableMoveCursor));
  if not MatchText(AValues.DebugEvaluateDataSetTableMoveCursor, cDataSetTableMoveCursorValues) then
  begin
    AValues.DebugEvaluateDataSetTableMoveCursor := cDefaultDataSetTableMoveCursor;
  end;
  AValues.DebugLogpointPrefix := Trim(AValues.DebugLogpointPrefix);
  AValues.DebugLogpointsRecordLimit := EnsureRange(AValues.DebugLogpointsRecordLimit, cMinLogpointRecordLimit,
    cMaxLogpointRecordLimit);
  AValues.DebugAsyncOriginMaxPerSite := EnsureRange(AValues.DebugAsyncOriginMaxPerSite, cMinAsyncOriginPerSite,
    cMaxAsyncOriginPerSite);
  AValues.DebugNoSourceIgnoredUnits := Trim(AValues.DebugNoSourceIgnoredUnits);
  AValues.DebugInlineValuesPerLine := EnsureRange(AValues.DebugInlineValuesPerLine, cMinInlineValuesPerLine,
    cMaxInlineValuesPerLine);
  AValues.DebugMemoryTimelineIntervalMs := EnsureRange(AValues.DebugMemoryTimelineIntervalMs,
    cMinMemoryTimelineIntervalMs, cMaxMemoryTimelineIntervalMs);
  AValues.DebugProfilerIntervalMs := EnsureRange(AValues.DebugProfilerIntervalMs, cMinProfilerIntervalMs,
    cMaxProfilerIntervalMs);
  AValues.DebugWhyHereDepth := EnsureRange(AValues.DebugWhyHereDepth, cMinWhyHereDepth, cMaxWhyHereDepth);
  AValues.DebugVariablesSearchDepth := EnsureRange(AValues.DebugVariablesSearchDepth, cMinVariablesSearchDepth,
    cMaxVariablesSearchDepth);
  AValues.DebugVariablesSearchLimit := EnsureRange(AValues.DebugVariablesSearchLimit, cMinVariablesSearchLimit,
    cMaxVariablesSearchLimit);
  AValues.DebugPredictLines := EnsureRange(AValues.DebugPredictLines, cMinPredictLines, cMaxPredictLines);
  AValues.DebugHoverMaxChildren := EnsureRange(AValues.DebugHoverMaxChildren, cMinHoverMaxChildren,
    cMaxHoverMaxChildren);
  AValues.DebugReattachWaitIntervalMs := EnsureRange(AValues.DebugReattachWaitIntervalMs, cMinReattachWaitMs,
    cMaxReattachWaitMs);
  AValues.DebugStepFilterKinds := TStepFilterNames.NormalizeKinds(AValues.DebugStepFilterKinds);
  AValues.DebugStepFilterPatterns := TStepFilterNames.NormalizePatterns(AValues.DebugStepFilterPatterns);
  AValues.DebugBreakOnNextEventExcluded := TAtlasEventBreakSettings.NormalizeExcluded(
    AValues.DebugBreakOnNextEventExcluded);
  AValues.DebugDataBreaksClasses := TAtlasDataBreakSettings.NormalizeClasses(AValues.DebugDataBreaksClasses);
  AValues.DebugVisualizerTimeoutMs := EnsureRange(AValues.DebugVisualizerTimeoutMs,
    TAtlasVisualizerSettings.cMinTimeoutMs, TAtlasVisualizerSettings.cMaxTimeoutMs);
  AValues.DebugCloseOpenedFiles := Choice(AValues.DebugCloseOpenedFiles, cCloseOpenedFilesModes);
end;

end.
