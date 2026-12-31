/// <summary>Einstellungen der Tests (tests.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Tests.Testing.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Tests.</summary>
  TAtlasTestingValues = record
    /// <summary>Tests nach jedem erfolgreichen Build des Testprojekts automatisch ausführen (#69, über die
    /// Compile-Ereignisse #527).</summary>
    TestsAfterBuild: Boolean;
    /// <summary>Vor „Tests ausführen“ das Testprojekt bauen (make); aus = die vorhandene Test-EXE läuft.</summary>
    TestsBuildFirst: Boolean;
    /// <summary>Befehl „Betroffene Tests ausführen“ (#1353, Atlas.RunAffectedTests); tests.affected in settings.json,
    /// der Server liest denselben Wert (--affected-tests, get_affected_tests).</summary>
    TestsAffected: Boolean;
    /// <summary>Vor jedem git commit die betroffenen Tests anbieten (#1353): Atlas legt dafür einen
    /// pre-commit-Hook an (Atlas.IDE.Tests.Testing.Internals.AffectedHook).</summary>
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
    /// <summary>Andockbares Fenster „Atlas-Tests“ mit allen Tests des Testprojekts (#1776, tests.window).</summary>
    TestsWindow: Boolean;
    /// <summary>Fenster „Atlas-Tests“ nach einem Lauf mit Fehlschlägen oder Abbruch zeigen (#2467,
    /// tests.window.openOnFailure).</summary>
    TestsWindowOnFailure: Boolean;
    /// <summary>Zuletzt rote Tests zuerst ausführen, den Rest danach (#2401, tests.failedFirst).</summary>
    TestsFailedFirst: Boolean;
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
    /// <summary>Code Lens „Test ausführen“ an Fixtures und Tests von DUnitX (#69, codeLens.tests; gemeinsamer
    /// Schlüssel mit „Test debuggen“ #585).</summary>
    CodeLensTests: Boolean;
    /// <summary>Marke „getestet von“ an den Methoden normaler Units (#1778, codeLens.coveredBy): Zahl und Stand der
    /// Tests, die die Methode aufrufen; Klick führt genau diese aus.</summary>
    CodeLensCoveredBy: Boolean;
    /// <summary>Marke „n von m Methoden getestet“ an der unit-Zeile normaler Units mit Testunit (#1783,
    /// codeLens.untested); Klick listet die ungetesteten Methoden.</summary>
    CodeLensUntested: Boolean;
    /// <summary>Zweigabdeckung neben dem Zeilenbalken (#2617, tests.coverage.branches): aus dem Zeilenbericht
    /// abgeleitet, welche Seite von if, case und while nie lief; halb gefüllte bzw. hohle Marke.</summary>
    TestCoverageBranches: Boolean;
    /// <summary>Feld „Tests 41/42“ mit Ampelpunkt für das Testprojekt der aktuellen Datei (#1777,
    /// editor.statusBar.tests).</summary>
    EditorStatusBarTests: Boolean;
  end;

  /// <summary>Zugang zu TAtlasTestingValues.</summary>
  TAtlasTestingSettings = class(TAtlasModuleSettings<TAtlasTestingValues>)
  private
    /// <summary>Auswahl der Tests, Fenster, Protokoll und Fälle.</summary>
    class procedure ExchangeRuns(var AValues: TAtlasTestingValues; const AIo: TAtlasSettingsExchange); static;
    /// <summary>Wiederholen, Messen, Mutationen, Debugger und Anzeigen im Editor.</summary>
    class procedure ExchangeAnalysis(var AValues: TAtlasTestingValues; const AIo: TAtlasSettingsExchange); static;
  public const
    /// <summary>Grenzen für tests.coveredBy.depth (#1778).</summary>
    cMinTestsCoveredByDepth = 1;
    cMaxTestsCoveredByDepth = 5;
    /// <summary>Grenzen für tests.untested.warnPercent (#1783).</summary>
    cMinTestsUntestedWarnPercent = 0;
    cMaxTestsUntestedWarnPercent = 100;
    /// <summary>Grenzen für tests.onSave.max (#1775).</summary>
    cMinTestsOnSaveMax = 1;
    cMaxTestsOnSaveMax = 1000;
    /// <summary>Grenzen und Vorgabe für tests.slowMs (#1772).</summary>
    cMinTestsSlowMs = 50;
    cMaxTestsSlowMs = 60000;
    /// <summary>Grenzen und Vorgabe für tests.testTimeoutSec (#2397); 0 schaltet die Zeitgrenze je Test ab.</summary>
    cMinTestsTestTimeoutSec = 0;
    cMaxTestsTestTimeoutSec = 3600;
    /// <summary>Grenzen und Vorgabe für tests.repeat.count (#1782).</summary>
    cMinTestsRepeatCount = 2;
    cMaxTestsRepeatCount = 1000;
    /// <summary>Grenzen und Vorgabe für tests.flaky.runs (#1773).</summary>
    cMinTestsFlakyRuns = 3;
    cMaxTestsFlakyRuns = 50;
    /// <summary>Grenzen und Vorgabe für tests.benchmark.runs (#2622).</summary>
    cMinTestsBenchmarkRuns = 3;
    cMaxTestsBenchmarkRuns = 50;
    /// <summary>Grenzen und Vorgaben für tests.slowdown.factor und tests.slowdown.minMs (#2398).</summary>
    cMinTestsSlowdownFactor = 2;
    cMaxTestsSlowdownFactor = 20;
    /// <summary>Mindestwert für tests.slowdown.minMs.</summary>
    cMinTestsSlowdownMinMs = 10;
    cMaxTestsSlowdownMinMs = 60000;
    /// <summary>Grenzen und Vorgabe für tests.bisect.repeats (#2400).</summary>
    cMinTestsBisectRepeats = 1;
    cMaxTestsBisectRepeats = 3;
    /// <summary>Grenzen und Vorgabe für tests.mutation.timeoutSec (#1460).</summary>
    cMinTestsMutationTimeoutSec = 5;
    cMaxTestsMutationTimeoutSec = 3600;
    /// <summary>Grenzen und Vorgabe für tests.profile.wideUnits (#2627).</summary>
    cMinTestsProfileWideUnits = 1;
    cMaxTestsProfileWideUnits = 200;
    /// <summary>Grenzen und Vorgabe für tests.boundaryCases.maxCases (#2173).</summary>
    cMinTestsBoundaryMax = 1;
    cMaxTestsBoundaryMax = 200;
    /// <summary>Grenzen und Vorgabe für tests.log.maxLines (#2168).</summary>
    cMinTestsLogMaxLines = 100;
    cMaxTestsLogMaxLines = 100000;
    /// <summary>Grenzen für tests.fromDebugStop.maxArray (#1873).</summary>
    cMinTestsFromDebugStopMaxArray = 0;
    cMaxTestsFromDebugStopMaxArray = 1000;
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasTestingValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasTestingValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

{ TAtlasTestingSettings }

class procedure TAtlasTestingSettings.Exchange(var AValues: TAtlasTestingValues; const AIo: TAtlasSettingsExchange);
begin
  ExchangeRuns(AValues, AIo);
  ExchangeAnalysis(AValues, AIo);
end;

class procedure TAtlasTestingSettings.ExchangeRuns(var AValues: TAtlasTestingValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TestsAfterBuild', AValues.TestsAfterBuild);
  AIo.Flag('TestsBuildFirst', AValues.TestsBuildFirst);
  AIo.Flag('TestsAffected', AValues.TestsAffected);
  AIo.Flag('TestsAffectedBeforeCommit', AValues.TestsAffectedBeforeCommit);
  AIo.Flag('TestsStale', AValues.TestsStale);
  AIo.Flag('TestsStaleUnits', AValues.TestsStaleUnits);
  AIo.Number('TestsCoveredByDepth', AValues.TestsCoveredByDepth);
  AIo.Flag('TestsCoveredByPrivate', AValues.TestsCoveredByPrivate);
  AIo.Number('TestsUntestedWarnPercent', AValues.TestsUntestedWarnPercent);
  AIo.Flag('TestsOnSave', AValues.TestsOnSave);
  AIo.Number('TestsOnSaveMax', AValues.TestsOnSaveMax);
  AIo.Flag('TestsFailureAtAssert', AValues.TestsFailureAtAssert);
  AIo.Flag('TestsFailureInline', AValues.TestsFailureInline);
  AIo.Flag('TestsCompare', AValues.TestsCompare);
  AIo.Flag('TestsCompareFormat', AValues.TestsCompareFormat);
  AIo.Flag('TestsApprovalFiles', AValues.TestsApprovalFiles);
  AIo.Flag('TestsWindow', AValues.TestsWindow);
  AIo.Flag('TestsWindowOnFailure', AValues.TestsWindowOnFailure);
  AIo.Flag('TestsFailedFirst', AValues.TestsFailedFirst);
  AIo.Flag('TestsLog', AValues.TestsLog);
  AIo.Number('TestsLogMaxLines', AValues.TestsLogMaxLines);
  AIo.Flag('TestsLastRun', AValues.TestsLastRun);
  AIo.Number('TestsSlowMs', AValues.TestsSlowMs);
  AIo.Number('TestsTestTimeoutSec', AValues.TestsTestTimeoutSec);
  AIo.Flag('TestsCaseTable', AValues.TestsCaseTable);
  AIo.Flag('TestsBoundaryCases', AValues.TestsBoundaryCases);
  AIo.Number('TestsBoundaryMax', AValues.TestsBoundaryMax);
end;

class procedure TAtlasTestingSettings.ExchangeAnalysis(var AValues: TAtlasTestingValues;
  const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TestsLeaks', AValues.TestsLeaks);
  AIo.Number('TestsRepeatCount', AValues.TestsRepeatCount);
  AIo.Flag('TestsFlaky', AValues.TestsFlaky);
  AIo.Number('TestsFlakyRuns', AValues.TestsFlakyRuns);
  AIo.Number('TestsBenchmarkRuns', AValues.TestsBenchmarkRuns);
  AIo.Flag('TestsRunChanges', AValues.TestsRunChanges);
  AIo.Flag('TestsGroupByCause', AValues.TestsGroupByCause);
  AIo.Flag('TestsSlowdown', AValues.TestsSlowdown);
  AIo.Number('TestsSlowdownFactor', AValues.TestsSlowdownFactor);
  AIo.Number('TestsSlowdownMinMs', AValues.TestsSlowdownMinMs);
  AIo.Flag('TestsBisect', AValues.TestsBisect);
  AIo.Number('TestsBisectRepeats', AValues.TestsBisectRepeats);
  AIo.Flag('TestsBreakingCommit', AValues.TestsBreakingCommit);
  AIo.Flag('TestsBreakingChange', AValues.TestsBreakingChange);
  AIo.Flag('TestsMutation', AValues.TestsMutation);
  AIo.Flag('TestsMutationMarks', AValues.TestsMutationMarks);
  AIo.Flag('TestsMutationSuggest', AValues.TestsMutationSuggest);
  AIo.Number('TestsMutationTimeoutSec', AValues.TestsMutationTimeoutSec);
  AIo.Number('TestsProfileWideUnits', AValues.TestsProfileWideUnits);
  AIo.Text('TestsMutationOperators', AValues.TestsMutationOperators);
  AIo.Text('TestsMutationTests', AValues.TestsMutationTests);
  AIo.Flag('TestDebug', AValues.TestDebug);
  AIo.Flag('TestBreakAtStart', AValues.TestBreakAtStart);
  AIo.Flag('TestsFromDebugStop', AValues.TestsFromDebugStop);
  AIo.Flag('TestsFromDebugStopFields', AValues.TestsFromDebugStopFields);
  AIo.Flag('TestsFromDebugStopProperties', AValues.TestsFromDebugStopProperties);
  AIo.Number('TestsFromDebugStopMaxArray', AValues.TestsFromDebugStopMaxArray);
  AIo.Flag('CodeLensTests', AValues.CodeLensTests);
  AIo.Flag('CodeLensCoveredBy', AValues.CodeLensCoveredBy);
  AIo.Flag('CodeLensUntested', AValues.CodeLensUntested);
  AIo.Flag('TestCoverageBranches', AValues.TestCoverageBranches);
  AIo.Flag('EditorStatusBarTests', AValues.EditorStatusBarTests);
end;

class procedure TAtlasTestingSettings.Normalize(var AValues: TAtlasTestingValues);
begin
  AValues.TestsCoveredByDepth := EnsureRange(AValues.TestsCoveredByDepth, cMinTestsCoveredByDepth,
    cMaxTestsCoveredByDepth);
  AValues.TestsUntestedWarnPercent := EnsureRange(AValues.TestsUntestedWarnPercent, cMinTestsUntestedWarnPercent,
    cMaxTestsUntestedWarnPercent);
  AValues.TestsOnSaveMax := EnsureRange(AValues.TestsOnSaveMax, cMinTestsOnSaveMax, cMaxTestsOnSaveMax);
  AValues.TestsSlowMs := EnsureRange(AValues.TestsSlowMs, cMinTestsSlowMs, cMaxTestsSlowMs);
  AValues.TestsTestTimeoutSec := EnsureRange(AValues.TestsTestTimeoutSec, cMinTestsTestTimeoutSec,
    cMaxTestsTestTimeoutSec);
  AValues.TestsRepeatCount := EnsureRange(AValues.TestsRepeatCount, cMinTestsRepeatCount, cMaxTestsRepeatCount);
  AValues.TestsFlakyRuns := EnsureRange(AValues.TestsFlakyRuns, cMinTestsFlakyRuns, cMaxTestsFlakyRuns);
  AValues.TestsBenchmarkRuns := EnsureRange(AValues.TestsBenchmarkRuns, cMinTestsBenchmarkRuns, cMaxTestsBenchmarkRuns);
  AValues.TestsSlowdownFactor := EnsureRange(AValues.TestsSlowdownFactor, cMinTestsSlowdownFactor,
    cMaxTestsSlowdownFactor);
  AValues.TestsSlowdownMinMs := EnsureRange(AValues.TestsSlowdownMinMs, cMinTestsSlowdownMinMs, cMaxTestsSlowdownMinMs);
  AValues.TestsBisectRepeats := EnsureRange(AValues.TestsBisectRepeats, cMinTestsBisectRepeats, cMaxTestsBisectRepeats);
  AValues.TestsMutationTimeoutSec := EnsureRange(AValues.TestsMutationTimeoutSec, cMinTestsMutationTimeoutSec,
    cMaxTestsMutationTimeoutSec);
  AValues.TestsProfileWideUnits := EnsureRange(AValues.TestsProfileWideUnits, cMinTestsProfileWideUnits,
    cMaxTestsProfileWideUnits);
  AValues.TestsMutationOperators := Trim(AValues.TestsMutationOperators);
  AValues.TestsMutationTests := Choice(AValues.TestsMutationTests, ['reaching', 'all']);
  AValues.TestsBoundaryMax := EnsureRange(AValues.TestsBoundaryMax, cMinTestsBoundaryMax, cMaxTestsBoundaryMax);
  AValues.TestsLogMaxLines := EnsureRange(AValues.TestsLogMaxLines, cMinTestsLogMaxLines, cMaxTestsLogMaxLines);
  AValues.TestsFromDebugStopMaxArray := EnsureRange(AValues.TestsFromDebugStopMaxArray,
    cMinTestsFromDebugStopMaxArray, cMaxTestsFromDebugStopMaxArray);
end;

end.
