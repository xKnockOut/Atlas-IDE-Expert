# Einstellungen

*English version: [en/Settings.md](en/Settings.md)*

<!-- Erzeugt von Tools/Update-ConfigDoc.ps1 aus schemas/atlas.schema.json. Nicht von Hand bearbeiten. -->

Alle Einstellungen mit Seite und Bedienelement im Einstellungs-Plugin (#227). Einzelheiten zu Werten und Bedeutung stehen in [Konfiguration.md](Konfiguration.md).

| Seite | Einstellung | Standard | Quelle | Neustart | Bedienelement | Herkunft |
|---|---|---|---|---|---|---|
| Allgemein | `delphiVersion` | – | settings.json (Tools › Optionen › Atlas) | nein | Auswahl aus den installierten Versionen | #47, #258 |
| Projekt | `minDelphiVersion` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl aller bekannten Delphi-Versionen | #1126 |
| Allgemein | `language` | `""` | settings.json (Tools › Optionen › Atlas) | nein | Auswahl | #24, #1458 |
| Allgemein | `encoding` | `"utf-8"` | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl | #121 |
| Projekt | `project` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Vorgabe: aktives IDE-Projekt | #14, #24 |
| Projekt | `config` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl aus der .dproj | #14, #46 |
| Projekt | `platform` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl aus der .dproj | #14, #46 |
| Prüfregeln | `rules` | – | settings.json (Tools › Optionen › Atlas) und atlas.json (Atlas › Projekt-Einstellungen) | nein | Tabelle aus dem Regelkatalog | #41 |
| Prüfregeln | `profile` | `"standard"` | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl | #146 |
| Prüfregeln | `profiles` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Profil-Editor | #146 |
| Prüfregeln | `ruleChecks`: `enabled` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen „Prüfregeln“ (Modul-Schalter) | #1454 |
| Prüfregeln | `overrides` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Liste mit Mustern | #146 |
| Prüfregeln | `excludeTests` | `false` | settings.json (Tools › Optionen › Atlas) und atlas.json (Atlas › Projekt-Einstellungen) | nein | Kontrollkästchen | #146 |
| Prüfregeln | `testProfile` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl | #146 |
| Compiler | `compiler`: `onSave`, `backend`, `trapCatalog` | – | settings.json (Tools › Optionen › Atlas); `trapCatalog` in atlas.json | nein | Kontrollkästchen, Auswahl, Textfeld | #40, #261, #2618 |
| Versionsverwaltung | `vcs`: `provider`, `git`, `svn`, `projects`, `timeoutSeconds` | – | settings.json (Tools › Optionen › Atlas) | nein | Auswahl, Datei wählen mit „Prüfen“, Zahl, Tabelle Projekte | #571, #1285, #1286 |
| Vervollständigung | `completion`: `matching`, `interfaceSection`, `senderCast`, `offerTryFinally`, `freeStyle`, `keywords`, `postfixTemplates`, `genericConstraints`, `createAccessors`, `accessorSection`, `resourceStrings`, `resourceStringUnit`, `typeConversion` (experimentell), `assignAllFields` (experimentell), `usesDetails`, `inheritedCall`, `attributes`, `anonymousMethods`, `withOrigin`, `exceptionClasses`, `syntaxNotice`, `sameNameVariants`, `sameNameInsert`, `showFmxUnits`, `nameSuggestions`, `typeGuards`, `hiddenMembers`, `projectFrequency` | – | settings.json (Tools › Optionen › Atlas); `interfaceSection`, `senderCast`, `freeStyle`, `createAccessors`, `accessorSection`, `resourceStringUnit` in atlas.json | nein | Auswahl | #31, #188, #229, #450, #452, #466, #467, #469, #473, #475, #480, #482, #489, #490 |
| Vervollständigung | `refactoring`: `inlineVar`, `changeSignature`, `newParameter`, `virtualOverload`, `syncSignatures`, `forwardDeclaration`, `propertyFromAccessors`, `propertyFromAccessorsPrefixes`, `propertyFromAccessorsReplaceCalls`, `propertyFromAccessorsSection`, `propertyFromAccessorsHideAccessors`, `freeFields`, `freeFieldsStyle`, `suggestConst`, `invertBoolean`, `invertBooleanAntonyms`, `invertBooleanFallbackPrefix`, `invertBooleanIncludeDfm`, `ifCase`, `conditions`, `conditionalExpression`, `nestedRoutine`, `promoteVariable`, `anonymousMethod`, `anonymousMethodDeferredCapture`, `methodKind`, `methodKindMarker`, `methodKindStatic`, `outToResult`, `typeAlias`, `typeAliasScope`, `enumTables`, `enumTablesResourceStrings`, `overloads`, `varBlock`, `varBlockMerge`, `varBlockSort`, `extractInterface`, `extractSuperclass`, `extractSuperclassTarget`, `extractSuperclassNameSuffix`, `extractSuperclassMethodMode`, `extractSuperclassRaiseVisibility`, `extractClass`, `changeType`, `moveMember`, `inlineAccessor`, `inlineAccessorEqualityCheck`, `inlineAccessorBulk`, `inlineAccessorDiagnostic`, `raiseVisibility`, `safeDelete`, `safeDeletePreviewWhenUnused`, `safeDeleteCascade`, `safeDeleteIncludeOverrides`, `tryFinally`, `classActions`, `explicitType`, `compilerFixes`, `missingUnit`, `disableWarning`, `disableWarningReason`, `extract`, `extractMethodDuplicates`, `completeCase`, `resolveWith`, `inline` (experimentell), `moveClass` (experimentell), `splitUnit`, `unitRenameFollowUp` (experimentell), `createMethod`, `createMethodSection`, `createMethodCaret`, `constParameters` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Kontrollkästchen | #42, #50, #100, #188, #453, #472, #646, #656, #666, #682, #684, #685, #715 |
| Eingabehilfen | `usesCommand` | `true` | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen | #254 |
| Eingabehilfen | `completeBlocks`: `docComment` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen | #88 |
| Editor | `metrics` | `true` | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen | #66 |
| Allgemein | `experimental`: `enabled` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen „Experimentelle Funktionen erlauben“ | #834 |
| Eingabehilfen | `slashCommands`: `enabled`, `disabled`, `headerTemplate`, `logCall`, `componentPalette`, `todoOwner`, `todoCategory`, `sortUsesRemoveUnused`, `sortUsesOrder`, `enumHelper`, `setHelper` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen, Liste | #293 |
| Eingabehilfen | `sortUses` | `false` | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl | #182, #284, #2794 |
| Eingabehilfen | `usesGroupStyle` | `"comments"` | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl | #2794 |
| Eingabehilfen | `usesKeep` | `[]` | atlas.json (Atlas › Projekt-Einstellungen) | nein | Liste | #284 |
| Prüfregeln | `deadCode`: `keepAttributes`, `keepPatterns` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Liste mit Hinzufügen/Entfernen | #64 |
| Prüfregeln | `conditionals`: `external` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Liste mit Hinzufügen/Entfernen | #572 |
| Prüfregeln | `versions`: `minimum` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl aller bekannten Delphi-Versionen | #574 |
| Prüfregeln | `dfmPropertyRules` | `[]` | atlas.json (Atlas › Projekt-Einstellungen) | nein | Eigener Editor (Klasse und Property aus dem Index) | #309 |
| Speicher | `memoryBudgetMb` | `768` | settings.json (Tools › Optionen › Atlas) | nein | Zahlenfeld (MB) | #185, #492 |
| Speicher | `checkThreads` | `1` | settings.json (Tools › Optionen › Atlas) | nein | Zahlenfeld (0 = automatisch) | #2952 |
| Speicher | `check`: `cache` | – | settings.json (Tools › Optionen › Atlas) und atlas.json (Atlas › Projekt-Einstellungen) | nein | Kontrollkästchen | #3957 |
| Speicher | `index`: `projectGroup`, `searchPaths`, `libraryPaths`, `libraryNames`, `usages`, `coverage`, `removeOrphans`, `cacheMaxAgeDays`, `cacheMaxMb`, `exclude` | – | settings.json (Tools › Optionen › Atlas); `exclude` in atlas.json | nein | Kontrollkästchen, Liste mit Hinzufügen/Entfernen | #648, #492, #905, #2993 |
| Architektur | `architecture`: `enabled`, `scope`, `includeLibraryUnits`, `centralUnits`, `exclude`, `baseline`, `failOn`, `explainAssignment`, `grouping` | – | settings.json (Tools › Optionen › Atlas); `exclude`, `baseline`, `failOn` in atlas.json | nein | Kontrollkästchen, Auswahl, Kontrollkästchen, Zahl (5–100); exclude: Liste mit Hinzufügen/Entfernen in den Projekt-Einstellungen; baseline: Datei wählen, failOn: Liste (Projekt-Einstellungen, #1121); grouping: Gruppierung der Teilsysteme (#1366), keepPrevious: Farben und Namen halten (#1367) | #1118 |
| Allgemein | `query`: `enabled` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen „Code-Abfragen (Fenster Atlas-Abfrage, query_code)“ | #1351 |
| Allgemein | `queries` | `[]` | atlas.json (Atlas › Projekt-Einstellungen) | nein | Bearbeiten im Fenster „Atlas-Abfrage“ („Als Regel speichern …“) oder in atlas.json | #1351 |
| Hotspots | `hotspots`: `enabled`, `months`, `coupling` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen, Zahl (1–60), Zahl (2–1000) | #1354 |
| Robustheit | `requestTimeoutMs` | `10000` | settings.json (Tools › Optionen › Atlas) | nein | Zahlenfeld (ms) | #283 |
| Robustheit | `server`: `crashCases`, `crashSkip`, `statusFile`, `statusPort` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen, Zahlenfeld | #1355, #1901, #1902 |
| Robustheit | `diagnostics`: `log`, `logDays`, `logMapFile`, `usesCycleLive`, `usesCycleImplementation`, `librarySources` | – | settings.json (Tools › Optionen › Atlas); `usesCycleLive`, `usesCycleImplementation` in atlas.json | nein | Kontrollkästchen, Zahlenfeld (Tage) | #647 |
| Editor | `highlight`: `blockPairs`, `directives`, `exitPoints`, `exitKeywords` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen, Liste | #307 |
| Editor | `inlayHints`: `parameterNames`, `inferredTypes`, `endMarkers`, `endMarkerMinLines`, `includeDefines`, `controlChars` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen, Zahlenfeld | #35, #453, #860, #862 |
| Editor | `codeLens`: `metrics` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen | #66 |
| Eingabehilfen | `smartIndent`: `enabled`, `afterEnter`, `afterThenDo`, `outdentClosers`, `splitStrings`, `splitStringsIndent` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen, Auswahl | #1827, #1828, #1829, #1831, #3320 |
| Vervollständigung | `suggestions`: `patterns` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | JSON in atlas.json (Liste der Muster) | #1890 |
| Eingabehilfen | `classCompletion`: `typeComment`, `lifecycleFirst`, `bodyStubs`, `blankLines` | – | settings.json (Tools › Optionen › Atlas) | nein | Auswahl, Kontrollkästchen | #1834, #1835, #1836, #1837, #1839 |
| Befehle | `references`: `inferred`, `textMatches` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen | #1119 |
| Befehle | `navigation`: `symbolPath`, `impact`, `impactDepth`, `meaningSynonyms` | – | settings.json (Tools › Optionen › Atlas); `meaningSynonyms` in atlas.json | nein | Kontrollkästchen, Zahlenfeld | #1117, #1120, #2294 |
| Hints | `hints`: `xmlDocExpand`, `xmlDocFull`, `xmlDocMaxLines`, `publishedMembers`, `unitContents`, `rationale`, `xmlDocAtBody`, `genericBindings`, `eventBindings`, `typeMembers`, `raises`, `raisesDepth`, `effects`, `rationaleMarkers`, `adrFolder` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen, Zahlenfeld | #654 |
| Editor | `directives`: `completion`, `hover` | – | settings.json (Tools › Optionen › Atlas) | nein | Kontrollkästchen | #102 |
| Editor | `stringLiteral`: `style`, `lineBreak`, `maxLineLength` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl, Zahlenfeld | #312 |
| Editor | `memberOrder`: `sections`, `members`, `sortFields`, `sortPublished` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Liste, Kontrollkästchen | #89 |
| Projekt | `testUnits`: `pattern`, `folder`, `sourceRoot`, `project` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Textfeld, Dateiauswahl | #274, #2800 |
| Compiler | `tests`: `affected`, `leakSetup`, `affectedDepth`, `approvalFolder`, `benchmark`, `traces` | – | settings.json (Tools › Optionen › Atlas); `approvalFolder`, `benchmark`, `traces` in atlas.json | nein | Kontrollkästchen, Zahlenfeld, Textfeld | #1353, #1881, #2622, #2625 |
| Compiler | `testLists` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Bearbeiten im Fenster „Atlas-Tests“ (Reiter, „+“, Kontextmenü) | #2167 |
| Prüfregeln | `minConfidence` | `"medium"` | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl | #144 |
| Prüfregeln | `fix`: `minConfidence` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Auswahl | #1352 |
| Projekt | `exclude` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Liste mit Hinzufügen/Entfernen | #24 |
| Versionsverwaltung | `coChange` | `[]` | atlas.json (Atlas › Projekt-Einstellungen) | nein | JSON in atlas.json (Liste aus when, then, match, why) | #3921 |
| MCP | `mcp`: `disabledTools`, `globalSettings`, `prompts`, `statistics`, `reportFindingsAfterEdit`, `confirm`, `notes`, `openProjects`, `promptLanguage`, `customPrompts` | – | settings.json (Tools › Optionen › Atlas); `globalSettings`, `customPrompts` in atlas.json | nein | Liste mit Hinzufügen/Entfernen; globalSettings, prompts, reportFindingsAfterEdit: Kontrollkästchen; promptLanguage: Auswahl; customPrompts: JSON | #99, #1357, #2603 |
| MCP | `assistants`: `protected`, `instructions` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | protected: JSON in atlas.json (Liste aus path, reason, use); instructions.file, instructions.checks: Liste mit Hinzufügen/Entfernen | #2608, #2615 |
| Formatierung | `format`: `indentSize`, `useTabs`, `keywordCase`, `trimTrailingWhitespace`, `insertFinalNewline`, `spaceAroundAssignment`, `spaceAfterComma`, `endOfLine`, `reindent`, `beginPlacement`, `elsePlacement`, `maxLineLength`, `alignAssignments`, `alignDeclarations`, `alignComments`, `sortUses` | – | settings.json (Tools › Optionen › Atlas) und atlas.json (Atlas › Projekt-Einstellungen) | nein | Zahlenfeld, Kontrollkästchen, Auswahl | #43 |
| Projekt | `tasks` | – | settings.json (Tools › Optionen › Atlas) und atlas.json (Atlas › Projekt-Einstellungen) | nein | JSON in atlas.json bzw. settings.json (Liste der Aufgaben) | #900 |
| Compiler | `build`: `gateByBranch`, `sourceInfo` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | Textfeld Muster=Stufe | #2634 |
| Projekt | `sbom`: `components`, `licenses`, `vulnerabilities`, `vulnerabilityCacheHours`, `knownLibraries` | – | settings.json (Tools › Optionen › Atlas) und atlas.json (Atlas › Projekt-Einstellungen) | nein | JSON in atlas.json bzw. settings.json (Liste der Bibliotheken, Lizenzmuster, Abgleich mit OSV.dev) | #3614, #3615, #3616 |
| Compiler | `deployment`: `required` | – | atlas.json (Atlas › Projekt-Einstellungen) | nein | JSON in atlas.json (Plattform → Dateien) | #2659 |
| Issue-Tracker | `issues`: `connections`, `projects`, `queries` | – | settings.json (Tools › Optionen › Atlas) | nein | Tabellen Verbindungen, Projekte und Abfragen | #1260, #1261, #1262 |
| Protokoll | `logLevel` | `"info"` | settings.json (Tools › Optionen › Atlas), ``--log-level`` | ja | Auswahl | #76, #96 |
| Protokoll | `logFile` | `""` | settings.json (Tools › Optionen › Atlas), ``--log`` | ja | Datei wählen | #76, #96 |
| Protokoll | `traceFile` | `""` | settings.json (Tools › Optionen › Atlas), ``--trace`` | ja | Datei wählen | #76, #96 |
| Allgemein | Pfad zu `AtlasServer.exe` | – | Plugin (Registry `ServerPath`) | ja | Datei wählen, Version anzeigen | #12 |
| Prüfregeln | Unit-Zyklen beim Tippen (`diagnostics.usesCycleLive`): Regel `uses-cycle` im Editor mit kürzestem Pfad am auslösenden uses-Eintrag, Fehler, wenn jede Kante im interface liegt (F2047); jede Unit im Hover springt an ihren uses-Eintrag, „Graph zeigen“ öffnet die Unit-Beziehungen; Schnellkorrektur „In implementation-uses verschieben“ (sortiert mit `sortUses`), wenn kein Bezeichner der Unit im interface-Teil gebraucht wird, sonst Sprünge zu diesen Bezeichnern; auch Zyklen mit implementation-Kante als Hinweis (`diagnostics.usesCycleImplementation`); aus = keine Meldung im Editor, die projektweite Prüfung (#64) bleibt | an, aus | atlas.json (Atlas › Projekt-Einstellungen, Seite Prüfregeln) | nein | Kontrollkästchen, Kontrollkästchen | #896 |
| Compiler | Builds für KI-Assistenten (`compiler.mcpBuild`, Schnellschalter): Das MCP-Werkzeug `build_project` darf offene Projekte in dieser IDE über IOTAProjectBuilder bauen (make, build, check; Konfiguration und Plattform nur für diesen Build) und bekommt Ergebnis und Compilermeldungen, auch in der Starter Edition ohne Kommandozeilen-Compiler. Abgelehnt mit Grund, solange der Debugger, ein anderer Build oder die Compilerprüfung läuft; aus = die IDE nimmt keine Aufträge an | an | Plugin (Registry `McpBuild`) | nein | Kontrollkästchen | #261 |
| Compiler | DUnitX-Tests ausführen (#69, `tests.run`, Schnellschalter): Befehle „Tests ausführen“ (*Atlas.RunTests*) und „Fehlgeschlagene Tests erneut ausführen“ (*Atlas.RunFailedTests*) in der Befehlspalette; Testprojekt ist das aktive bzw. eines der Projektgruppe, dessen Hauptdatei `DUnitX.TestFramework` verwendet (für einen Test das Testprojekt, das seine Testunit enthält); bei mehreren fragt Atlas einmal und merkt sich die Wahl für genau diese Kandidaten (#585, lokal in `%LOCALAPPDATA%\Atlas\test-projects.json`); Plattform und Konfiguration aus dem Testprojekt; Ergebnis über den XML-Logger von DUnitX, fehlgeschlagene Tests als Probleme an der Testmethode (Quelle `DUnitX`, erwarteter und tatsächlicher Wert) und in der Meldungsansicht; aus = Befehle, Code Lens und Lauf nach dem Build verschwinden | an | Plugin (Registry `TestRun`) | nein | Kontrollkästchen | #69 |
| Compiler | Vor den Tests bauen (`tests.buildFirst`): „Tests ausführen“ baut das Testprojekt vorher (make) wie `build_project`; aus = die vorhandene Test-EXE läuft ohne Compiler | an | Plugin (Registry `TestsBuildFirst`) | nein | Kontrollkästchen | #69 |
| Compiler | Tests nach dem Build (`tests.afterBuild`, Schnellschalter): nach jedem erfolgreichen Build eines DUnitX-Testprojekts durch den Benutzer laufen dessen Tests (Compile-Ereignisse #527); nicht nach der Hintergrundprüfung und nicht nach Builds für KI-Assistenten | aus | Plugin (Registry `TestsAfterBuild`) | nein | Kontrollkästchen | #69 |
| Compiler | Betroffene Tests ausführen (#1353, `tests.affected` in settings.json, Schnellschalter; Tiefe `tests.affectedDepth`): Befehl „Betroffene Tests ausführen“ (*Atlas.RunAffectedTests*, Menü Atlas und Befehlspalette) fragt den Server nach den Tests, die die Änderungen gegenüber der Basis (Git: Merge-Base mit main, SVN: BASE; mit nicht eingecheckten Änderungen) erreichen, und führt nur diese wie „Tests ausführen“ aus; sind alle nötig (Projektdatei geändert, Analyse unvollständig), laufen alle. Vor dem Commit anbieten (`tests.affectedBeforeCommit`): Atlas legt einen pre-commit-Hook in `.git/hooks` an, der die betroffenen Tests nennt und im Terminal auf Wunsch ausführt (nur Git; einen fremden Hook lässt Atlas stehen) | an, 3, aus | settings.json (`tests.affected`, `tests.affectedDepth`), Plugin (Registry `TestsAffectedBeforeCommit`) | nein | Kontrollkästchen, Zahl, Kontrollkästchen | #1353 |
| Compiler | Build nur ohne Warnungen und Hinweise erfolgreich (`build.zeroHints`): ein Build mit gezählten Warnungen oder Hinweisen gilt als gescheitert (rote Zusammenfassung, roter Eintrag in der Benachrichtigungszentrale, keine Tests nach dem Build); Meldungen in der Basislinie zählen nicht | aus | Plugin (Registry `BuildZeroHints`) | nein | Kontrollkästchen | #530 |
| Compiler | Kosten einer interface-Änderung in der Statusleiste (#554, `build.showInterfaceCost`): Steht die Einfügemarke im interface-Teil einer Unit, zeigt das Zusatzfeld „interface-Änderung: N Units werden neu kompiliert“ (Hinweis: die ersten Units; Klick: „Abhängigkeiten dieser Unit“); im implementation-Teil, bei 0 Units und ohne Server kein Feld; braucht `architecture.enabled` (derselbe Uses-Graph); aus = kein Feld, die Befehle „Abhängigkeiten dieser Unit“ und „Teuerste Units bei interface-Änderungen“ bleiben | an | Plugin (Registry `ShowInterfaceCost`) | nein | Kontrollkästchen | #554 |
| Compiler | Zusammenfassung nach jedem Build (`build.summary`) in der Atlas-Gruppe des Meldungsfensters, z. B. „Build Kasse erfolgreich, aber 2 Warnungen, 1 Hinweis“, mit der ersten Meldung zum Anspringen; einen Build, den `build.zeroHints` oder `build.warningsAsErrors` scheitern lassen, meldet Atlas auch ohne sie | an | Plugin (Registry `BuildSummary`) | nein | Kontrollkästchen | #530 |
| Compiler | Vergleich mit dem letzten Build (`build.summary.compare`, #2637): Die Zusammenfassung nennt unter der Meldung die neuen Warnungen und Hinweise seit dem letzten erfolgreichen Build derselben Konfiguration und Plattform (nur build gegen build; eine verschobene Zeile ist nicht neu; Doppelklick springt hin), die weggefallenen, die Dauer (gegen den letzten Build gleicher Art) und die Größe der Ausgabe (gegen die neueste Ausgabe gleichen Namens); ab einer Zunahme um `build.summary.sizePercent` (Größe, 1 bis 1000 Prozent) bzw. `build.summary.durationPercent` (Dauer) beginnt die Zeile mit „!“. Der Stand liegt in der Projekt-Zusammenfassung; ein Build, den `build.zeroHints` oder `build.warningsAsErrors` scheitern lassen, wird verglichen, aber nicht gemerkt | an, 10, 50 | Plugin (Registry `BuildSummaryCompare`, `BuildSummarySizePercent`, `BuildSummaryDurationPercent`) | nein | Kontrollkästchen, Zahl, Zahl | #2637 |
| Compiler | Codes, die als Fehler zählen (`build.warningsAsErrors`): Warnungen und Hinweise wie `W1035, H2164`; enthält ein Build eine davon (außerhalb der Basislinie), gilt er als gescheitert | leer | Plugin (Registry `BuildWarningsAsErrors`) | nein | Textfeld | #530 |
| Compiler | Prüfung vor dem Compile (`build.gate`: off, warn, block): Vor jedem make und build, den der Benutzer startet (nicht Code Insight, Hintergrundprüfung, Syntaxprüfung oder Aufträge von KI-Assistenten (MCP)), prüft Atlas die seit dem letzten erfolgreichen Compile geänderten Units mit den Puffern der IDE (auch ungespeichert) auf Syntaxfehler und Regeltreffer mit Schweregrad Fehler; die Treffer stehen in der Atlas-Gruppe des Meldungsfensters (Doppelklick springt hin). off = keine Prüfung, warn = melden, block = Compile abbrechen; ein zweiter Compile ohne Änderung binnen 10 s läuft trotzdem (bewusst übergehen). Gilt ebenso für den Release-Build-Wächter (#533), bei dem off und warn nur melden | off | Plugin (Registry `BuildGate`) | nein | Auswahl | #529, #533 |
| Compiler | Zeitlimit der Prüfung vor dem Compile (`build.gateTimeoutMs`, 50 bis 10000 ms): dauert die Prüfung länger, läuft der Compile ungeprüft, und Atlas meldet das einmal je Sitzung | 300 | Plugin (Registry `BuildGateTimeoutMs`) | nein | Zahl | #529 |
| Compiler | Langen Build melden (`build.notifyAfterSeconds`, 0 bis 3600 s): dauert ein Build des Benutzers länger und ist die IDE beim Ende nicht im Vordergrund, blinkt die Taskleiste und Windows zeigt Ergebnis, Dauer und Zahl der Fehler, Warnungen und Hinweise; ein Klick holt die IDE nach vorn und springt zur ersten Fehlermeldung; 0 = aus | 20 | Plugin (Registry `BuildNotifyAfterSeconds`) | nein | Zahl (0–3600) | #535 |
| Compiler | Kompilierreihenfolge der Projektgruppe prüfen (`build.checkGroupOrder`): vor jedem Gruppen-Build, ob jedes genutzte Package davor gebaut wird oder als Abhängigkeit in der `.groupproj` steht; Zyklen mit Weg; Befehl „Projektgruppe prüfen“ trägt die Abhängigkeit ein | an | Plugin (Registry `BuildCheckGroupOrder`) | nein | Kontrollkästchen | #557 |
| Compiler | Ausgabeordner der Projektgruppe prüfen (`build.checkOutputDirs`): mit der Prüfung der Reihenfolge, ob zwei Kombinationen aus Projekt, Konfiguration und Plattform in denselben DCU-Ordner schreiben und sich in Symbolen, Plattform oder codewirksamen Schaltern unterscheiden, und ob zwei Projekte dieselbe Ausgabedatei schreiben | an | Plugin (Registry `BuildCheckOutputDirs`) | nein | Kontrollkästchen | #562 |
| Compiler | Sauber neu bauen, wenn der Make der IDE nicht reicht (`build.autoRebuild`, #569): Atlas merkt sich bei jedem erfolgreichen Build den Inhalt aller Units und Include-Dateien, die bedingten Symbole, codewirksamen Schalter, Suchpfade, Ausgabeordner und die Compilerversion und vergleicht vor dem nächsten Build. Bei geänderten Optionen, Suchpfaden oder Compiler wird alles neu übersetzt, sonst die geänderten Units und ihre Abhängigen (die .dcu werden gelöscht). `ask` bricht den Build ab, nennt den Grund und fragt einmal, `always` löscht ohne Rückfrage und meldet es, `never` greift nicht ein | ask | Plugin (Registry `BuildAutoRebuild`) | nein | Auswahl | #569 |
| Compiler | Veraltete und fremde .dcu nach Compilerfehlern prüfen (`build.checkDcus`): nach F2051, F2063 oder F2084 die .dcu im Suchpfad auf dieselbe Unit in mehreren Ordnern, eine .dcu älter als ihre .pas und eine .dcu aus einer anderen Delphi-Version prüfen; Fundstellen mit Datum in der Gruppe Atlas des Meldungsfensters; Befehl „DCUs prüfen“ verschiebt sie nach Rückfrage in den Papierkorb und baut neu; Dateien unter dem RAD-Studio-Ordner werden nie angeboten | an | Plugin (Registry `BuildCheckDcus`) | nein | Kontrollkästchen | #552 |
| Compiler | Kombinationen für „Alle Kombinationen bauen“ (`build.matrix`, #553): Konfiguration und Plattform getrennt durch `|`, mehrere durch Komma, z. B. `Debug|Win32, Release|Win64`; leer = alle Kombinationen, die das aktive Projekt kennt. Der Befehl baut sie nacheinander und zeigt am Ende je Kombination Ergebnis, Dauer und Meldungen; Meldungen, die nur in einer Kombination vorkommen, sind markiert | leer | Plugin (Registry `BuildMatrix`) | nein | Textfeld | #553 |
| Compiler | Schnappschüsse für „Was hat den Build kaputt gemacht?“ (`build.snapshots`, 0 bis 50): nach jedem erfolgreichen Build speichert Atlas die geänderten Unit-Quelltexte im Cache und behält die letzten so vielen Stände (0 = aus); nach einem Fehler zeigt der Befehl „Was hat den Build kaputt gemacht?“ die seit dem letzten erfolgreichen Build geänderten Dateien (Dateien mit Fehlern zuerst) und vergleicht eine Datei mit ihrem damaligen Stand; die Stände bleiben beim Schließen des Projekts | 5 | Plugin (Registry `BuildSnapshots`) | nein | Zahl | #555 |
| Compiler | Hinweis auf langsame Builds (`build.slowBuildPercent`, 0 bis 1000, Prozent): dauert ein erfolgreicher Build mehr als so viel Prozent des Medians der letzten 20 vergleichbaren Builds (gleiches Projekt, gleiche Konfiguration und Plattform, gleiche Art; mindestens fünf Werte), steht ein Hinweis mit den Änderungen seit dem letzten Build im Meldungsfenster; 200 = doppelt so lange; der Verlauf der Dauer im Fenster „Compilermeldungen“ | 200 | Plugin (Registry `BuildSlowBuildPercent`) | nein | Zahl | #570 |
| Compiler | Bau-Zwilling anbieten (`build.twin.enabled`, #2303): Der Befehl „Bau-Zwilling starten …“ baut die Projektgruppe im Hintergrund (Weg: `build.twin.way`) und zeigt das Ergebnis im Statusfeld und in einem Fenster. Aus = kein Befehl | an | Plugin (Registry `BuildTwinEnabled`) | nein | Kontrollkästchen | #2303 |
| Compiler | Bau-Zwilling: Bauen mit (`build.twin.way`): `auto` nimmt MSBuild mit dem Kommandozeilen-Compiler, wo die Delphi-Installation ihn erlaubt, sonst die zweite IDE; `compiler` nur MSBuild; `ide` nur eine zweite IDE im eigenen Registry-Profil (Skript `Tools/Build-Ide.ps1`; Community und Starter brauchen sie) | auto | Plugin (Registry `BuildTwinWay`) | nein | Auswahl | #2303 |
| Compiler | Bau-Zwilling: Pfad von `Build-Ide.ps1` für die zweite IDE (`build.twin.script`); leer = `Tools\Build-Ide.ps1` im Projektordner oder darüber | leer | Plugin (Registry `BuildTwinScript`) | nein | Textfeld | #2303 |
| Compiler | Bau-Zwilling: Ziele (`build.twin.targets`), Plattform und Konfiguration getrennt durch `/`, mehrere durch Komma, z. B. `Win64/Debug, Win32/Debug`; leer = wie im Projekt eingestellt | leer | Plugin (Registry `BuildTwinTargets`) | nein | Textfeld | #2303 |
| Compiler | Bau-Zwilling: Auslöser (`build.twin.trigger`): `manual` nur über den Befehl, `commit` bei neuem Stand der Arbeitskopie (Commit, Pull, Wechsel des Branchs), `idle` nach dem Speichern, sobald eine Minute lang keine Eingabe kam; nie beim Start der IDE und nie, solange in der eigenen IDE ein Build oder der Debugger läuft; ein laufender Zwilling beginnt bei neuem Stand von vorn | manual | Plugin (Registry `BuildTwinTrigger`) | nein | Auswahl | #2303 |
| Compiler | Bau-Zwilling: Kopie des Arbeitsstands bauen (`build.twin.snapshot`): Vor jedem Lauf gleicht Atlas eine Kopie der Arbeitskopie unter `%LOCALAPPDATA%\Atlas\twin` ab (nur geänderte Dateien, samt ungespeicherten Puffern der IDE) und baut dort; der Arbeitsordner bleibt unberührt, in einen festen Ausgabeordner außerhalb der Arbeitskopie schreiben Zwilling und eigene IDE beide. Aus = der gespeicherte Stand im Arbeitsordner | an | Plugin (Registry `BuildTwinSnapshot`) | nein | Kontrollkästchen | #2303 |
| Compiler | Bau-Zwilling: Testprojekte (`build.twin.tests`), deren Tests nach dem Bau laufen: Namen ohne Endung, auch mit `*`, mehrere durch Komma, z. B. `Atlas.Tests` oder `*.Tests`. Atlas startet das eben gebaute DUnitX-Programm und zeigt die roten Tests wie Meldungen; ein Projekt mit Fehlern läuft nicht. Leer = keine Tests | leer | Plugin (Registry `BuildTwinTests`) | nein | Textfeld | #2303 |
| Compiler | Stufe der Prüfung je Branch (`build.gateByBranch`, Zeilen „Muster=Stufe“ durch Semikolon, z. B. `main=block; release/*=block; claude/*=off`): Die Stufe von `build.gate` hängt vom Branch der Arbeitskopie ab. Muster mit `*` wie bei `issues.branchPattern`, Groß-/Kleinschreibung egal; die erste passende Zeile gilt, ohne Treffer, ohne Versionsverwaltung oder bei abgehängtem HEAD gilt `build.gate`. Git: Name des Branchs; SVN: Ordner unter `branches/` bzw. `trunk`. Prüfung vor dem Compile und Release-Wächter nutzen dieselbe Stufe, die Meldungen nennen Branch und Stufe; das Atlas-Statusfeld zeigt sie bei aktiver Zuordnung („Gate: block (main)“), Klick öffnet die Einstellung. Für den Branch wartet der Compile nie auf git oder svn: er kommt aus der Projekt-Zusammenfassung (im Hintergrund aufgefrischt). Im Team als Objekt `build.gateByBranch` in der `atlas.json` des Projekts; sie überdeckt die persönliche Zuordnung ganz | leer (es gilt `build.gate`) | Plugin (Registry `BuildGateByBranch`), überdeckt von `atlas.json` | nein | Textfeld | #2634 |
| Compiler | Blockierten Build einmal mit Grund übersteuern anbieten (`build.gateOverride`, #2639): Blockiert die Prüfung vor dem Compile oder der Release-Build-Wächter einen Build des Benutzers (`build.gate` = block), fragt Atlas nach dem Abbruch im Dialog „Build blockiert“ mit den Befundarten, einem Pflichtfeld „Grund“ und den Knöpfen „Einmal trotzdem bauen“, „Befunde zeigen“ und „Abbrechen“. „Einmal trotzdem bauen“ startet denselben Build erneut und lässt ihn ohne Abbruch laufen; das Gate bleibt an, der nächste Build prüft wieder. Vermerk im Meldungsfenster (mit Grund) und in der Projekt-Zusammenfassung (Abschnitt `gate`: Zeit, Branch, Commit, Befundarten, Grund; die letzten zehn), im Protokoll ohne Grund. Aufträge ohne Benutzer (KI-Assistenten, Schnellaktionen) bekommen keinen Dialog, dort bleibt der Abbruch. Mit dem Dialog entfällt das stille Übergehen binnen 10 s; aus = das Gate verhält sich wie bisher | an | Plugin (Registry `BuildGateOverride`) | nein | Kontrollkästchen | #2639 |
| Compiler | Fehlende Begleitänderungen (coChange) vor dem Compile melden (`build.gateCoChange`, #3921): Die Prüfung vor dem Compile (`build.gate` = warn oder block) vergleicht die Regeln aus `coChange` der `atlas.json` mit den nicht eingecheckten Änderungen der Arbeitskopie (Git oder SVN), auch wenn keine Unit geändert ist und mit den ungespeicherten Dateien im Editor; eigenes Zeitlimit 3 s je Build bzw. Gruppenlauf, mindestens der Rest von `build.gateTimeoutMs`. Fehlende Begleitänderungen stehen in der Atlas-Gruppe des Meldungsfensters, erneut erst, wenn eine dazukommt, und bei jedem Build als Zahl in seinem Ablauf. Nur mit Schweregrad Fehler (`rules.co-change-missing`) zählen sie wie jeder andere Fehler und stehen bei jedem Build da; die Vorgabe Warnung hält keinen Build auf. Aus = keine Prüfung der Begleitänderungen beim Bauen | an | Plugin (Registry `BuildGateCoChange`) | nein | Kontrollkästchen | #3921 |
| Compiler | SDK der Zielplattform vor dem Bauen prüfen (`buildPipeline.sdkCheck`, #2659): Für Linux64, macOS, Android und iOS fragt die Build-Pipeline vor dem Bauen die SDKs der IDE (SDK-Manager) ab und meldet, wenn für die Plattform kein SDK eingerichtet ist, das eingerichtete dem Profil nicht zugeordnet ist oder seine Pfade fehlen. Der Schritt „SDK Linux64“ erscheint im Ablauf des Builds; mit `build.gate` = block bricht ein fehlendes SDK den Lauf ab (einmal übersteuerbar wie bei #2639). Win32 und Win64 brauchen kein SDK, in der Starter-Edition bleibt der Schritt ohne Wirkung. Aus = kein Schritt | an | Plugin (Registry `BuildSdkCheck`) | nein | Kontrollkästchen | #2659 |
| Compiler | Befehl „Auslieferung prüfen“ anbieten (`buildPipeline.delivery`, #2661): Der Befehl fasst Release-Optionen, Version, Manifest (DPI), Symbol (16, 32, 48 und 256 Pixel), Ressourcen (doppelte Namen in .rc-Dateien) und Bereitstellung des aktiven Projekts mit einer Ampel je Punkt im Meldungsfenster zusammen, ohne zu bauen. Aus = Befehl nicht sichtbar | an | Plugin (Registry `BuildDelivery`) | nein | Kontrollkästchen | #2661 |
| Compiler | Punkte der Auslieferungsseite (`buildPipeline.delivery.checks`, #2661): `release`, `version`, `manifest`, `icon`, `resources`, `deployment` durch Komma; nur die genannten gelten, `-Name` schaltet einen Punkt ab; leer = alle | leer | Plugin (Registry `BuildDeliveryChecks`) | nein | Textfeld | #2661 |
| Compiler | Befehl „Build-Ereignisse anzeigen“ anbieten (`buildPipeline.buildEvents`, #3950): Der Befehl zeigt Pre-Build-, Pre-Link- und Post-Build-Ereignis des aktiven Projekts in der aktiven Konfiguration und Plattform im Meldungsfenster, ohne zu bauen: die Befehle, wie die IDE sie auswertet (sonst aus den Projektoptionen, die letzte Zeile nennt die Quelle), ob ein Fehler den Build abbricht, und die Befunde der Prüfung `buildEvents` (absoluter Pfad, ungeprüfter Dateibefehl, steht nur in einer der Konfigurationen Debug und Release). Aus = Befehl nicht sichtbar | an | Plugin (Registry `BuildEventsView`) | nein | Kontrollkästchen | #3950 |
| Compiler | Geladene Bibliotheken und Pflichtdateien prüfen (`buildPipeline.deploymentCheck`, #2659): Der Server sammelt aus dem Projekt die Bibliotheken, die zur Laufzeit geladen werden (`external 'x.dll'`, `LoadLibrary('x.dll')`, FireDAC-Treiber mit ihrer Client-Bibliothek; nur Literale, nichts wird geraten; Systembibliotheken nie), dazu `deployment.required` aus atlas.json. Für Plattformen mit Bereitstellung gleicht Atlas sie vor dem Bauen mit der Bereitstellung des Projekts (Deployment Manager) ab, für Windows nach dem Bauen mit dem Ordner der EXE. Eine fehlende Datei erscheint mit Fundstelle im Meldungsfenster und im Ablauf (Schritt „Bereitstellung Win64“); `warn` meldet nur, `block` bricht den Lauf ab (einmal übersteuerbar; nach dem Bauen gibt es nichts mehr abzubrechen), `off` = kein Schritt | warn | Plugin (Registry `BuildDeploymentCheck`) | nein | Auswahl | #2659 |
| Compiler | Quelltextstand vor dem Build in eine Include-Datei schreiben (`build.sourceInfo`, #2628): Vor `make` und `build` (nicht für Hintergrundprüfungen, Syntaxprüfung und Aufträge von KI-Assistenten) schreibt Atlas `<Projekt>.BuildInfo.inc` neben die .dproj mit den Konstanten `cBuildVcs`, `cBuildCommit` (kurzer Git-Commit bzw. SVN-Revision), `cBuildBranch`, `cBuildDirty` (geänderte Dateien), `cBuildDate` (UTC, ISO 8601), `cBuildConfig` und `cBuildPlatform`; das Programm bindet sie mit `{$I …}` ein (Befehl „BuildInfo.inc anlegen“). `make` schreibt nur bei geändertem Stand, `build` immer. Ohne Versionsverwaltung bleiben die Texte leer, `cBuildDirty` ist False | aus | Plugin (Registry `BuildSourceInfo`) | nein | Kontrollkästchen | #2628 |
| Compiler | Name der Include-Datei (`build.sourceInfo.file`, #2628): relativ zur .dproj oder vollständig; leer = `<Projekt>.BuildInfo.inc` | leer | Plugin (Registry `BuildSourceInfoFile`) | nein | Textfeld | #2628 |
| Compiler | Schlüssel der Versionsinformationen (`build.sourceInfo.versionKey`, #2628): z. B. `Comments`; trägt für den Build „Branch Commit“ (mit „ *“ bei geänderten Dateien) und wird danach auf den alten Wert zurückgesetzt, die .dproj auf der Platte bleibt unverändert. Leer = keiner | leer | Plugin (Registry `BuildSourceInfoVersionKey`) | nein | Textfeld | #2628 |
| Compiler | Build-Nummer bei jedem Build erhöhen (`build.sourceInfo.incrementBuild`, #532): `VerInfo_Build` der Versionsinformationen steigt vor jedem `make` und `build` um eins; die Projektdatei muss danach gespeichert werden | aus | Plugin (Registry `BuildSourceInfoIncrement`) | nein | Kontrollkästchen | #532 |
| Compiler | Fenster „Compiler-Schalter“ (`build.compilerSwitches`, Schnellschalter): Andockbares Fenster mit den wirksamen Compiler-Schaltern an der Cursorposition: `R`, `Q`, `O`, `C`, `I`, `A`, `HINTS`, `WARNINGS`, abgeschaltete bzw. als Fehler gemeldete Warnungen (`{$WARN … OFF}`), aktive Symbole sowie Plattform und Konfiguration. Je Wert die Herkunft: Projektoption (Eigenschaft der .dproj), Compiler-Vorgabe, Include-Datei oder Direktive mit Zeile (`R−, gesetzt in Zeile 10`). Abweichungen von der .dproj sind hervorgehoben. Berechnet vom Server über den Präprozessor bis zur Cursorzeile (`atlas/compilerSwitches`), 150 ms nach der letzten Cursorbewegung. Doppelklick oder Enter springt zur Direktive bzw. öffnet die Projektoptionen. Befehl `Atlas.CompilerSwitches` | an | Plugin (Registry `BuildCompilerSwitches`) | nein | Kontrollkästchen | #558 |
| Compiler | Abweichende Compiler-Schalter in der Statusleiste (`build.showSwitchesInStatusBar`): Zusatzfeld in der Statusleiste des Editors mit den Schaltern, die an der Cursorposition von der .dproj abweichen, etwa `R− Q− HINTS OFF` oder `WARN SYMBOL_PLATFORM OFF`; ohne Abweichung erscheint kein Feld. Der Tooltip nennt die Herkunft, ein Klick öffnet das Fenster „Compiler-Schalter“. Wirkt nur mit `build.compilerSwitches` | aus | Plugin (Registry `BuildSwitchesInStatusBar`) | nein | Kontrollkästchen | #558 |
| Compiler | Wahrscheinliche Folgefehler abschwächen (`build.dimFollowUpErrors`, #560): Im Fenster „Compilermeldungen“ werden Fehler, die sehr wahrscheinlich nur Folge eines früheren Fehlers in derselben Routine oder desselben Aufrufs sind (etwa nach einem fehlenden `end;` oder `)`), grau, kursiv und mit dem Hinweis „Folgefehler“ gezeigt; die Zusammenfassung zählt sie getrennt. Die Ursache bleibt hervorgehoben. Aus = alle Meldungen sehen gleich aus | an | Plugin (Registry `BuildDimFollowUpErrors`) | nein | Kontrollkästchen | #560 |
| Compiler | Error Insight nach dem Bauen mit dem Compiler vergleichen (`build.errorInsightCheck`, #567): Nach einem Build ohne Fehler (auch nach der Hintergrundprüfung) liest Atlas die Fehler der eingebauten Error Insight in den offenen Dateien des Projekts und zählt die, die der Compiler an derselben Stelle nicht bestätigt, im Statusfeld „Error Insight: n unbestätigt“; ein Klick öffnet die Liste mit Sprung zur Stelle. Beim ersten Fund bietet Atlas einmal an, die Error Insight abzuschalten (Wirkung ab dem nächsten Start der IDE, jederzeit umkehrbar). Aus = kein Vergleich, kein Statusfeld, kein Angebot | an | Plugin (Registry `BuildErrorInsightCheck`) | nein | Kontrollkästchen | #567 |
| Compiler | Compilermeldungen ohne passende Atlas-Regel sammeln (`build.ruleGaps`, #3933): Nach jedem Build vergleicht der laufende Server die Meldungen des Compilers mit den Befunden von Atlas und merkt sich, was keine Regel meldet, im Datenordner von Atlas auf diesem Rechner (90 Tage; Atlas sendet nichts). Meldungen in fremden Bibliotheken zählen nicht. Gibt es Lücken, steht eine Zeile in der Meldungsansicht; *Atlas › Build › Regellücken …* zeigt sie mit Stellen, Issue-Entwurf und Minimalfall. Dafür startet Atlas keinen Server. Aus = kein Vergleich, kein Befehl | an | Plugin (Registry `BuildRuleGaps`) | nein | Kontrollkästchen | #3933 |
| Compiler | Marken an den Editor-Reitern (`build.tabMarkers`, #563): Der Reiter einer Unit mit Fehlern bekommt eine rote Marke, einer mit Warnungen (ohne Fehler) eine gelbe; der Hinweis am Reiter nennt die Zahlen. `all` zählt Compilermeldungen und Atlas-Befunde (Syntax, Regeln mit Schweregrad Fehler oder Warnung), `compiler` nur die Meldungen des Compilers, `off` zeichnet nichts. Die Marken folgen dem Stand der Befunde: Befunde von Atlas ändern sich beim Tippen und Prüfen, Meldungen des Compilers mit dem nächsten Build oder der Prüfung im Hintergrund. Erkennt Atlas das Steuerelement der Reiter nicht sicher (andere IDE-Version), schaltet sich die Funktion ab | all | Plugin (Registry `BuildTabMarkers`) | nein | Auswahl | #563 |
| Compiler | Hilfe bei internen Compilerfehlern (`build.internalErrorHelp`, #566): Meldet der Compiler eines Builds einen internen Fehler (F2084 „Interner Fehler“, „Out of memory“ des Compilers), öffnet Atlas einen Dialog mit den Schritten, die meist helfen: DCUs der betroffenen Unit und ihrer abhängigen Units löschen (genau diese) und neu bauen; Projekt bereinigen und vollständig neu bauen; IDE neu starten (das Projekt bleibt offen, Ungespeichertes wird vorher gespeichert). Der Schritt, der bei einem Projekt zuletzt zu einem Build ohne internen Fehler geführt hat, steht beim nächsten Mal oben. „Fehlerbericht vorbereiten …“ legt einen Ordner für Embarcadero an (Meldung, Compilerversion, Unit, Projektdatei, kein Quelltext). Der Befehl „Atlas: Hilfe bei internem Compilerfehler …“ öffnet den Dialog erneut, solange es in der Sitzung einen internen Fehler gab. Die Hintergrundprüfung und Builds von KI-Assistenten öffnen ihn nie. Aus = keine Erkennung, kein Dialog, kein Befehl | an | Plugin (Registry `BuildInternalErrorHelp`); gewählter und erfolgreicher Schritt je Projekt nur lokal in `%LOCALAPPDATA%\Atlas\internal-fixes.txt` | nein | Kontrollkästchen | #566 |
| Compiler | Kosten einer Änderung im interface (`build.interfaceChangeCost`, #2636): Nach dem Speichern einer Unit vergleicht Atlas den interface-Teil mit dem Stand beim letzten Build und zeigt im Statusfeld „Neu übersetzen: n Units“, wie viele Units die Änderung neu übersetzen lässt (Uses-Graph des Servers, vereinigt über alle noch nicht gebauten Änderungen; der Tooltip nennt die ersten Namen). Nach gemessenen Builds (Dauer und neu übersetzte Units, gemerkt in `%LOCALAPPDATA%\Atlas\change-cost.json`) steht dort auch die geschätzte Zeit; streuen die Messungen zu stark, nur die Stufe niedrig, mittel oder hoch. Eine Änderung nur im implementation-Teil zeigt nichts. Aus = keine Anfrage an den Server, kein Feld | an | Plugin (Registry `BuildInterfaceChangeCost`) | nein | Kontrollkästchen | #2636 |
| Compiler | Startprofile (#575, `startProfiles.enabled`, Schnellschalter): Befehl „Startprofil: …“ (*Atlas.StartProfile*, Befehlspalette) und Klick auf das Feld in der Statusleiste wählen für das aktive Projekt ein Profil aus `startProfiles` der Projektdatei `.atlas` (gemeinsam, braucht `teamFile.enabled`) oder ein persönliches; Atlas setzt Parameter, Arbeitsordner, Host-Anwendung und Umgebungsvariablen der aktiven Konfiguration und Plattform (wie *Start › Parameter*), *Start* und *Ohne Debugger starten* nutzen sie dann; das aktive Profil gilt je Projekt und wird bei Wechsel von Projekt, Konfiguration oder Plattform wieder gesetzt; „Kein Startprofil“ stellt die Startoptionen von vor dem ersten Profil wieder her; „Aktuelle Startoptionen als persönliches Profil speichern …“; Feld „Startprofil: <Name>“ in der Statusleiste, sobald das Projekt Profile hat (`startProfiles.statusField`, Schnellschalter); aus = Befehl, Feld und Tipp verschwinden, die Startoptionen bleiben, wie sie sind | an, an | Plugin (Registry `StartProfiles`, `StartProfilesStatusField`); persönliche Profile, aktives Profil und die Startoptionen von vorher je Projekt nur lokal in `%LOCALAPPDATA%\Atlas\startprofiles\<Schlüssel>.json`; gemeinsame in `.atlas` | nein | Kontrollkästchen, Kontrollkästchen | #575 |
| Compiler | Beim Öffnen einmal bauen (`build.onOpen`, Schnellschalter; Art `build.onOpenKind`: `check` Syntaxprüfung, `make` Compilieren, `build` Erzeugen): Wird ein Projekt oder eine Projektgruppe geöffnet (auch das beim Start der IDE geladene), baut Atlas es einmal über den Compiler der IDE, sobald die IDE ruhig ist (keine Eingabe seit `build.onOpenDelayMs`, kein Build, kein Debugger, keine Compilerprüfung); mit eingeschalteter Hintergrundcompilierung der IDE ohne zu blockieren, sonst mit ihrem Fortschrittsdialog. Einmal je Öffnen; Tests nach dem Build laufen nicht, der Release-Wächter prüft wie bei jedem Build. Ergebnis je Projekt in der Benachrichtigungszentrale, bei mehreren Projekten zusätzlich eine Zusammenfassung (Quelle `openBuild`); aus = kein Bau beim Öffnen | aus, make | Plugin (Registry `BuildOnOpen`, `BuildOnOpenKind`) | nein | Auswahl „nicht bauen / Syntaxprüfung / Compilieren / Erzeugen“ |  |
| Compiler | Umfang in einer Projektgruppe (`build.onOpenScope`: `all` alle Projekte in der Reihenfolge der Gruppe, `active` nur das aktive Projekt) | all | Plugin (Registry `BuildOnOpenScope`) | nein | Auswahl |  |
| Compiler | Wartezeit beim Öffnen (`build.onOpenDelayMs`, 500 bis 60000 ms): so lange nach dem letzten Öffnen und nach der letzten Eingabe, bevor Atlas baut | 3000 | Plugin (Registry `BuildOnOpenDelayMs`) | nein | Zahl |  |
| Compiler | Beim Öffnen nicht bauen (`build.onOpenExclude`, Projektnamen ohne Endung, durch Komma getrennt), z. B. ein in dieser IDE installiertes Package | – | Plugin (Registry `BuildOnOpenExclude`) | nein | Textfeld |  |
| Compiler | Konfiguration beim Öffnen (`build.onOpenConfig`, z. B. Debug; leer = wie im Projekt): Atlas baut jedes Projekt mit dieser Konfiguration, egal was im Projekt eingestellt ist, und stellt danach die Auswahl wieder her; kennt ein Projekt sie nicht, gilt dort die Einstellung des Projekts (Hinweis in der Zusammenfassung) | – | Plugin (Registry `BuildOnOpenConfig`) | nein | Textfeld | #1293 |
| Compiler | Zielplattform beim Öffnen (`build.onOpenPlatform`, z. B. Win64; leer = wie im Projekt): wie die Konfiguration; ist die Plattform in einem Projekt nicht aktiviert, gilt dort die Einstellung des Projekts | – | Plugin (Registry `BuildOnOpenPlatform`) | nein | Textfeld | #1293 |
| Release-Build | Release-Build-Wächter (`build.releaseGuard`, Schnellschalter): vor make und build in einer Release-Konfiguration prüft Atlas die Projektoptionen, wie die laufende IDE sie für den Build verwendet (mit geerbten Werten, auch ungespeichert; nicht die .dproj auf der Platte), nach `build.releaseChecks`. Verstöße stehen in der Atlas-Gruppe des Meldungsfensters mit Regel-ID und Hinweis, wo die Option zu ändern ist. Gilt auch für Builds über den Läufer (Claude Code `build_project`, „Öffnen und bauen“ #764), nie für Debug-Konfigurationen, die Hintergrundprüfung, Syntaxprüfung, Clean oder Code Insight. Befehl „Release-Build prüfen“ (*Atlas.CheckRelease*, Befehlspalette) prüft das aktive Projekt ohne Build. Ergebnis und Version jedes erfolgreichen Release-Builds stehen im Abschnitt `release` der Projekt-Zusammenfassung; aus = keine Prüfung und kein Befehl | an | Plugin (Registry `ReleaseGuard`) | nein | Kontrollkästchen | #533 |
| Release-Build | Release-Konfigurationen (`build.releaseConfigs`, durch Komma getrennt; „Release“ gilt immer, Groß-/Kleinschreibung egal) | Release | Plugin (Registry `ReleaseConfigs`) | nein | Textfeld | #533 |
| Release-Build | Prüfungen des Wächters (`build.releaseChecks`, durch Komma getrennt; `-name` schaltet eine ab): `debugDefine` (Symbol DEBUG), `debugInfo` (Debug-Informationen; mit Sollwert aus auch „Mit Debug-Informationen linken“), `stackFrames`, `assertions`, `rangeChecks`, `overflowChecks`, `optimization` (Optimierung, Vorgabe Soll an), `debugDcus` („Debug-DCUs verwenden“, Soll aus), `runtimePackages` („Mit Laufzeit-Packages linken“; Sollwert `=asDebug` (Vorgabe) meldet jeden Unterschied zur Konfiguration Debug, `=off` und `=on` gelten fest) (je mit Sollwert `=off` oder `=on`; fehlt die Option, gilt die Vorgabe des Compilers), `memoryLeaks` (`ReportMemoryLeaksOnShutdown := True` im Projektquelltext außerhalb von `{$IFDEF DEBUG}` bzw. `{$IFNDEF RELEASE}`), `debugUnits` (Units nur zum Entwickeln in der `uses` der `.dpr` außerhalb von `{$IFDEF DEBUG}`: die Masken aus `build.releaseDebugUnits` und `FastMM4`, wenn `FullDebugMode` in den bedingten Symbolen steht), `versionInfo` (keine Versionsinformationen oder dieselbe Version wie beim letzten erfolgreichen Release-Build derselben Konfiguration und Plattform; nicht mit automatisch erhöhter Build-Nummer), `versionMatches` (Version der Projektoptionen gleich der Version aus `build.releaseVersionSource`; verglichen werden die Stellen, die beide haben; ohne Quelle keine Prüfung), `outputFolder` (Ausgabeordner gleich dem der Konfiguration Debug), `dpiAware` (Anwendung mit Manifest, deren DPI-Modus nicht Per-Monitor v2 ist: `AppDPIAwarenessMode` bei der Vorlage der IDE, sonst der Text des eigenen Manifests; Packages und Programme ohne Manifest nicht), `mapFile` (`DCC_MapFile` unter dem Sollwert `=detailed` (Vorgabe) bzw. `=publics`: Absturzberichte und `resolve_address` brauchen die Namen), `buildEvents` (Pre-Build-, Pre-Link- und Post-Build-Ereignis: absolute Pfade außerhalb des Projekts, `copy`/`xcopy`/`del`/`erase`/`move`/`robocopy` ohne Fehlerprüfung, Ereignis nur in Release oder nur in Debug; wie die Prüfregel `release-build-events`, bei laufendem Server auch mit deren Optionen `ignore`, `cases` und `configurations` aus `atlas.json`). Packages ohne `memoryLeaks`, `debugUnits`, `runtimePackages`, `outputFolder` und `dpiAware`. Regel-IDs `release-debug-define` bis `release-map-file` und `release-build-events` | alle an, Sollwerte aus (Optimierung an, Laufzeit-Packages wie Debug, Map-Datei detailliert) | Plugin (Registry `ReleaseChecks`) | nein | Kontrollkästchen bzw. Auswahl je Prüfung | #533, #2301, #2642, #3950 |
| Release-Build | Units nur zum Entwickeln (`build.releaseDebugUnits`, #2301): Masken mit `*`, durch Komma getrennt (auch `["TestInsight.*"]`), Groß-/Kleinschreibung egal. Steht eine passende Unit in der `uses` der `.dpr` außerhalb von `{$IFDEF DEBUG}` (auch `{$IFNDEF RELEASE}`, `{$IF Defined(DEBUG)}`), meldet der Wächter sie mit Datei und Zeile (Prüfung `debugUnits`). Leer = nur `FastMM4` mit `FullDebugMode` | TestInsight.* | Plugin (Registry `ReleaseDebugUnits`) | nein | Textfeld | #2301 |
| Release-Build | Quelle der Version, die das Programm führt (`build.releaseVersionSource`, #2642): eine Konstante `Unit.Typ.Name` bzw. `Unit.Name` (Zeichenketten und Zahlen, auch aus anderen Konstanten zusammengesetzt; der Server löst sie auf) oder `tag` (der Tag am HEAD der Git-Arbeitskopie, bei SVN der Tag-Ordner, aus dem gebaut wird). Die Prüfung `versionMatches` vergleicht sie mit der Version der Projektoptionen. Leer = keine Prüfung; lässt sich die Quelle nicht auflösen, steht einmal ein Hinweis im Meldungsfenster | leer | Plugin (Registry `ReleaseVersionSource`) | nein | Textfeld | #2642 |
| Release-Build | Stückliste (SBOM) nach dem Build (`build.sbom`, #3617): `afterRelease` schreibt nach jedem erfolgreichen Release-Build (Konfiguration aus `build.releaseConfigs`) die Stückliste des Projekts neben die Exe (`<Exe>.cdx.json` bzw. `<Exe>.spdx.json`), im Hintergrund und nur nach einem erfolgreichen Build; die Meldung nennt Pfad und Zahl der Komponenten. Der Abschnitt `release` der Projekt-Zusammenfassung nennt sie ebenfalls. Mit der Prüfung `sbom` in `build.releaseChecks` (Regel `release-sbom`) meldet der Wächter vor dem Build Bibliotheken ohne Version oder Lizenz und Lizenzen nach `sbom.licenses.deny`/`review`; mit `build.gate = block` bricht das den Build ab | off | Plugin (Registry `ReleaseSbom`) | nein | Auswahl (off, afterRelease) | #3617 |
| Release-Build | Format der Stückliste (`build.sbomFormat`, #3617): `cyclonedx` (CycloneDX 1.6, Vorgabe) oder `spdx` (SPDX 3.0.1) | cyclonedx | Plugin (Registry `ReleaseSbomFormat`) | nein | Auswahl (cyclonedx, spdx) | #3617 |
| Release-Build | Fenster „Atlas Components“ (`build.componentsWindow`, #3618): zeigt die Stückliste des aktiven Projekts mit Embarcadero-Komponenten, Bibliotheken, Projektgruppe und Laufzeitdateien samt Version, Lizenz und Lieferant; aus = weder Fenster noch Befehl | an | Plugin (Registry `BuildComponentsWindow`) | nein | Kontrollkästchen | #3618 |
| Release-Build | Trennzeichen des CSV-Exports im Fenster „Atlas Components“ (`build.componentsCsvSeparator`, #3886): ein Zeichen, z. B. `;` oder `,`, oder `\t` für den Tabulator; leer = Listentrennzeichen des Systems (`;` im deutschen Windows) | leer | Plugin (Registry `BuildComponentsCsvSeparator`) | nein | Textfeld | #3886 |
| Debuggen | Einzelnen Test debuggen (#585, `tests.debug`, Schnellschalter): Befehle „Test am Cursor debuggen“ (*Atlas.DebugTest*) und „Test am Cursor ausführen“ (*Atlas.RunTest*, mit `tests.run`) in der Befehlspalette, Einträge „Test debuggen“/„Test ausführen“ im Kontextmenü des Editors und Marke „Debuggen“ der Code Lens an `[TestFixture]`, `[Test]` und je `[TestCase]`; Atlas baut das Testprojekt (wie „Tests ausführen“), setzt über die Startprofile (#575) vorübergehend die Startparameter `--run:<Unit.Fixture.Methode[.Fall]>` (vorhandene Parameter bleiben, `--run`, `--include`, `--exclude`, `--xmlfile` und `--exitbehavior` weichen) und startet es im Debugger; danach gelten aktives Projekt und Startparameter wie vorher (auch nach einem Absturz beim nächsten Start), das Ergebnis erscheint wie bei „Tests ausführen“. Braucht „Tests ausführen“ und `codeLens.tests`; aus = Befehl, Eintrag, Marke und Tipp verschwinden | an | Plugin (Registry `TestDebug`) | nein | Kontrollkästchen | #585 |
| Debuggen | Beim Test-Debuggen am Anfang der Methode anhalten (`debug.testBreakAtStart`): einmaliger Haltepunkt auf der ersten Anweisung der Testmethode, den Atlas nach dem ersten Halt wieder entfernt (ein eigener Haltepunkt dort bleibt unberührt); nicht beim Debuggen einer ganzen Fixture | an | Plugin (Registry `TestBreakAtStart`) | nein | Kontrollkästchen | #585 |
| Debuggen | Variablenwerte im Hover (`debug.hoverValues`, Schnellschalter): Ist der Prozess angehalten, wertet Atlas den Ausdruck unter der Maus (Bezeichner samt Qualifizierern links davon, z. B. `FList.Count`; nichts in Strings, Kommentaren und mit Aufrufen) über den Debugger der IDE ohne Nebenwirkungen aus und zeigt den Wert oben im Atlas-Tooltip; antwortet der Debugger verzögert (Win64), steht dort „wird ausgewertet …“; mit eigenem Tooltip aus liefert Atlas den Wert an den Tooltip der IDE | an | Plugin (Registry `DebugHoverValues`) | nein | Kontrollkästchen | #891 |
| Debuggen | „kein Zugriff“ beim Debuggen erklären (`debug.explainUnavailable`, Schnellschalter): Scheitert die Auswertung eines Werts im Hover oder in den Werten im Editor mit einem bekannten Text der IDE (deutsch und englisch, etwa „Inaccessible value“ oder „… wegen der Optimierung nicht …“; eigene Ergänzungen in `%LOCALAPPDATA%\Atlas\debug-unavailable.txt`), steht dort `‹kein Zugriff›`. Der Hover nennt die Ursache in fester Reihenfolge: Start in einer Konfiguration ohne Debug-Informationen, `$D-`/`$L-` an der Stelle, `$O+` (Variable im Register), Lebensdauer überschritten oder noch nicht begonnen (Näherung), Routine `inline`, Bibliotheksrahmen ohne Debug-DCUs; dazu die Herkunft des Schalters und Korrekturen mit Vorschau: Mit Debug neu starten, `{$OPTIMIZATION OFF}`/`ON` um die Routine, `{$O-}` am Unit-Anfang, Debug-DCUs verwenden, zur Direktive. Ohne Treffer „Ursache unbekannt“ mit den geprüften Punkten | an | Plugin (Registry `DebugExplainUnavailable`) | nein | Kontrollkästchen | #840 |
| Debuggen | Vervollständigung in Debugger-Dialogen (`debug.completionInDialogs`, Schnellschalter): In „Auswerten/Ändern“ (Strg+F7), im Ausdruck einer Überwachung und in Bedingung und „Ausdruck auswerten“ eines Haltepunkts öffnet Atlas das eigene Popup mit Bezeichnern aus dem Gültigkeitsbereich: lokale Variablen, Parameter, Felder von `Self`, Units und globale Namen, nach `.` die Elemente. Gültigkeitsbereich ist bei angehaltenem Programm der Ausführungspunkt, im Haltepunktdialog dessen Zeile, sonst die Cursorzeile im Editor. Die Liste geht beim ersten Buchstaben eines Worts und nach `.` auf, Strg+Leer öffnet sie von Hand. Pfeil nach unten im leeren Feld zeigt die letzten 20 Ausdrücke des Projekts (`%LOCALAPPDATA%\Atlas\debug-expressions.json`) | an | Plugin (Registry `DebugCompletionInDialogs`) | nein | Kontrollkästchen | #538 |
| Debuggen | Fenster „Auswerten“ (`debug.evaluateWindow`, Schnellschalter): Andockbares Fenster „Atlas: Auswerten“ (Befehl `Atlas.DebugEvaluate`): Enter fügt einen Ausdruck an, Entf entfernt ihn; bei jedem Halt wertet Atlas alle Zeilen in Zeitscheiben neu aus und markiert Werte, die sich seit dem letzten Halt geändert haben. Objekte, Records und Arrays klappen auf, die Felder kommen aus dem Atlas-Index (ohne Server aus dem Ergebnis-String) und werden einzeln ausgewertet. Unten der gewählte Wert als Text (Steuerzeichen sichtbar), Zeilen (`Ausdruck.Text`), JSON oder Hex; „Ändern …“ (F2) setzt einen neuen Wert. Strg+Enter heftet einen Ausdruck fest (`%LOCALAPPDATA%\Atlas\debug-evaluate-pinned.json`, je Projekt); Pfeil nach unten im leeren Feld zeigt die letzten 50 Ausdrücke (`debug-evaluate-history.json`). „Nebenwirkungen erlauben“ (aus) lässt Funktionsaufrufe und Getter zu | an | Plugin (Registry `DebugEvaluateWindow`) | nein | Kontrollkästchen | #784 |
| Debuggen | Strg+F7 öffnet das Atlas-Fenster (`debug.evaluateWindow.replaceCtrlF7`): Atlas hängt sich in die IDE-Aktion „Auswerten/Ändern“: Strg+F7 öffnet das Fenster „Auswerten“ und wertet die einzeilige Markierung bzw. den Ausdruck unter dem Cursor (`Kunde.Adresse.Ort`) gleich aus wie der Dialog der IDE; steht der Ausdruck schon im Fenster, wählt es diese Zeile. Ohne Ausdruck steht der Cursor im Eingabefeld. Mit gedrückter Umschalttaste (auch beim Klick im Menü „Start“) und mit dem Befehl `Atlas.DebugEvaluateIdeDialog` öffnet die IDE ihren Dialog. Aus = Strg+F7 bleibt unverändert | an | Plugin (Registry `DebugEvaluateReplaceCtrlF7`) | nein | Kontrollkästchen | #784 |
| Debuggen | with-Variable ergänzen (`debug.evaluateWindow.qualifyWith`, Kind von `debug.evaluateWindow`): Steht der Ausdruck unter dem Cursor bzw. die Markierung bei Strg+F7 im Rumpf einer with-Anweisung und gehört sein erster Name zu einem Element dieser Anweisung, stellt Atlas das Element voran (`Caption` in `with Form1 do` → `Form1.Caption`, verschachtelt `Form1.Edit1.Text`). Ob der Name dazugehört, prüft die Namensauflösung des Servers; lokale Namen, ein Element mit unbekanntem Typ oder mit Aufruf lassen den Ausdruck unverändert. Aus = der Ausdruck bleibt, wie er im Editor steht | an | Plugin (Registry `DebugEvaluateQualifyWith`) | nein | Kontrollkästchen | #3491 |
| Debuggen | Datenmenge als Tabelle (`debug.evaluateWindow.dataSetTable`, Kind von `debug.evaluateWindow`): Knopf „Tabelle …“ im Fenster „Auswerten“ öffnet für ein TDataSet ein eigenes Fenster mit den Datensätzen als Raster (Spalten = Felder, aktueller Datensatz mit ▶), seitenweise, mit „Als CSV/JSON kopieren“. Standardmäßig nur anzeigen; „Zum Datensatz springen“ und „Wert ändern …“ fragen nach. Schnell und ohne Cursorbewegung mit der freiwilligen Unit `Atlas.Debug.DataSets` (Ordner `Vorlagen`) im Programm | an | Plugin (Registry `DebugEvaluateDataSetTable`) | nein | Kontrollkästchen | #3024 |
| Debuggen | Zeilen je Seite (`debug.evaluateWindow.dataSetTable.pageSize`, Kind von `debug.evaluateWindow.dataSetTable`): so viele Datensätze liest die Tabelle auf einmal, „Weitere n laden“ holt die nächsten (1 bis 1000) | 50 | Plugin (Registry `DebugEvaluateDataSetTablePageSize`) | nein | Zahl | #3024 |
| Debuggen | Cursor zum Lesen bewegen (`debug.evaluateWindow.dataSetTable.moveCursor`, Kind von `debug.evaluateWindow.dataSetTable`): Ohne `Atlas.Debug.DataSets` muss Atlas den Cursor bewegen (MoveBy), um mehr als den aktuellen Datensatz zu lesen; dabei laufen BeforeScroll, AfterScroll und OnCalcFields. `never` = nur der aktuelle Datensatz, `ask` = Hinweis mit Knopf „n Zeilen lesen“ (gilt bis zum nächsten Halt), `always` = ohne Rückfrage. Nie bei dsEdit/dsInsert und unidirektionalen Datenmengen; danach kehrt Atlas zum Ausgangsdatensatz zurück | ask | Plugin (Registry `DebugEvaluateDataSetTableMoveCursor`) | nein | Auswahl | #3024 |
| Debuggen | Zugriffsverletzungen erklären (`debug.explainAccessViolation`, Schnellschalter): Beim Halt wegen einer Zugriffsverletzung in eigenem Code wertet Atlas die Zugriffsketten der Zeile von links aus und nennt in der Exception-Leiste (sonst in den Meldungen) das nil-Glied mit Feld und Versatz, freigegebene Objekte (Füllmuster) und Indizes außerhalb eines dynamischen Arrays; das nil-Glied wird im Editor unterstrichen | an | Plugin (Registry `DebugExplainAccessViolation`) | nein | Kontrollkästchen | #865 |
| Debuggen | Getter und Funktionsaufrufe erlauben (`debug.explainAccessViolation.allowCalls`): Glieder mit Getter, Funktionsaufruf oder Default-Property wertet Atlas nur damit aus (der Debugger ruft dann Code im Prozess auf); aus stehen sie als „nicht ausgewertet“ in der Liste | aus | Plugin (Registry `DebugExplainAccessViolationAllowCalls`) | nein | Kontrollkästchen | #865 |
| Debuggen | Modul der Fehleradresse nennen (`debug.moduleOfAddress`, Kind von `debug.explainAccessViolation`): liest beim Halt die geladenen Module des Prozesses und nennt in der Erklärung das Modul der Fehleradresse: „Adresse liegt in deinem Programm“, „… in vcl290.bpl (RTL/VCL)“, „… (Windows)“ oder „… in Fremd.dll (keine Debug-Infos)“; außerhalb des eigenen Codes ist das die ganze Erklärung, dahinter die letzte eigene Stelle aus dem Aufrufstapel (der Ort in der Leiste springt dorthin); mit LoadLibrary nachgeladene DLLs zählen mit | an | Plugin (Registry `DebugModuleOfAddress`) | nein | Kontrollkästchen | #1820 |
| Debuggen | Befehl „Was wartet worauf?“ (`debug.deadlocks`): liest bei angehaltenem Programm die Aufrufstapel aller Threads und zeigt im Ergebnisfenster je Thread Kennung, Name, Wartepunkt (`TThread.WaitFor`, `Synchronize`, `TMonitor.Enter`/`Wait`, Critical Section, Ereignis, `Sleep`, Handle) und die erste eigene Codezeile mit Sprung (wechselt auch den Thread); benennt Muster: Hauptthread in `WaitFor` und Thread in `Synchronize` (Regel `synchronize-in-destructor`), `Synchronize` bei blockiertem Hauptthread, mehrere Threads an derselben Sperre, alle Threads wartend. Wer eine Sperre hält, liefert der Debugger nicht | an | Plugin (Registry `DebugDeadlocks`) | nein | Kontrollkästchen | #587 |
| Debuggen | Fenster „Parallele Aufrufstapel“ (`debug.parallelStacks`): zeigt bei jedem Halt die Aufrufstapel aller Threads zusammengeführt als Baum von unten (Thread-Start) nach oben; gleiche Rahmen (Routine an gleicher Stelle) stehen einmal da mit der Zahl der Threads, der Baum verzweigt, wo sich die Stapel trennen. Knoten des aktuellen Threads fett, Knoten, in denen alle Threads in einer Warte-Routine stehen, als „wartend“; Filter „Nur eigener Code“ und „Wartend“; Enter bzw. Doppelklick wechselt zum Thread (bei mehreren über eine Auswahlliste) und springt zur Zeile. Aus: kein Fenster und kein Menüpunkt | an | Plugin (Registry `DebugParallelStacks`) | nein | Kontrollkästchen | #837 |
| Debuggen | Threads im Quelltext (`debug.threadsInSource`): zeigt beim Halt im Rand an jeder Zeile, an der der oberste eigene Rahmen eines anderen Threads steht, ein Zeichen mit der Anzahl; Tooltip mit Kennung, Name, Wartepunkt, ⚑ für markierte und „eingefroren“, Links wechseln zum Thread und springen auf seine Zeile. Kontextmenü des Editors (Atlas > Debuggen): „Thread markieren“ für die Threads an der Zeile (sonst den aktuellen); markierte stehen in Tooltip, Auswahllisten und den parallelen Aufrufstapeln oben, die Markierung gilt für die Sitzung. Aus: kein Zeichen, keine Menüpunkte | an | Plugin (Registry `DebugThreadsInSource`) | nein | Kontrollkästchen | #852 |
| Debuggen | Threads einfrieren (`debug.threadFreeze`, experimentell): „Thread einfrieren“, „Thread auftauen“ und „Alle Threads auftauen“ im Kontextmenü des Editors; ein eingefrorener Thread läuft beim Fortsetzen nicht weiter (SuspendThread), im Rand grau, in der Statusleiste von Atlas „2 Threads eingefroren“ (Klick taut alle auf). Nur für Programme auf diesem Rechner; am Ende der Sitzung und beim Abschalten taut Atlas alle auf | aus | Plugin (Registry `DebugThreadFreeze`) | nein | Kontrollkästchen | #852 |
| Debuggen | Herkunft eingereihter Methoden (`debug.asyncOrigin`, experimentell): Atlas setzt beim Start der Sitzung auf jede Aufrufstelle von `TThread.Queue`, `Synchronize`, `ForceQueue`, `TTask.Run`, `TTask.Create` und `TParallel.For` im Projekt einen Haltepunkt der Gruppe Atlas.Herkunft, merkt dort Thread und Aufrufstapel und lässt das Programm sofort weiterlaufen. Hält das Programm später in der übergebenen anonymen Methode, zeigt das Ergebnisfenster „Eingereiht mit TThread.Queue von Thread 4120“ mit dem damaligen Stapel (Bibliothek zusammengefasst); Doppelklick springt zur Zeile. Das Programm läuft dadurch langsamer; die Atlas-Statusleiste zeigt das, solange es gilt | aus | Plugin (Registry `DebugAsyncOrigin`) | nein | Kontrollkästchen | #859 |
| Debuggen | Gemerkte Einreihungen je Aufrufstelle (`debug.asyncOrigin.maxPerSite`, Kind von `debug.asyncOrigin`): so viele Einreihungen merkt Atlas je Aufrufstelle, ältere fallen heraus | 20 (1 bis 1000) | Plugin (Registry `DebugAsyncOriginMaxPerSite`) | nein | Zahl | #859 |
| Debuggen | Warte-Routinen (`debug.parallelStacks.waitRoutines`, Kind von `debug.parallelStacks`): Enden von Routinennamen, die einen Thread als wartend kennzeichnen (`TMonitor.Enter`, `WaitForSingleObject`), durch ; getrennt; leer = Vorgabe (`TThread.WaitFor`, `Synchronize`, `TMonitor`, Critical Section, Ereignisse, `Sleep`, Handles) | leer | Plugin (Registry `DebugParallelStacksWaitRoutines`) | nein | Textfeld | #837 |
| Debuggen | Threads abschnittsweise lesen (`debug.parallelStacks.maxThreads`, Kind von `debug.parallelStacks`): ab so vielen Threads liest Atlas die Stapel in Abschnitten und zeigt den Baum dazwischen, damit die IDE bedienbar bleibt (1 bis 1024) | 64 | Plugin (Registry `DebugParallelStacksMaxThreads`) | nein | Zahl | #837 |
| Debuggen | Schrittfilter beim Hineinspringen (`debug.stepFilters`, Schnellschalter): F7 überspringt eigene Routinen der gewählten Arten (Getter und Setter mit einer Anweisung, triviale Routinen, Klassen-Operatoren, Konstruktoren und Destruktoren, die nur inherited aufrufen) und Methoden nach Muster: Atlas läuft die Routine bis zur Rückkehr durch und springt dann in den nächsten Aufruf derselben Anweisung bzw. auf die nächste Zeile. Umschalt+F7 (und „Trotzdem hineinspringen“ in der Befehlspalette) ignoriert die Filter für einen Schritt; Haltepunkte in übersprungenen Routinen greifen. Kontextmenü „Beim Hineinspringen überspringen“ / „Nicht mehr überspringen“, Fenster „Schrittfilter“ mit Treffern aus dem Index | an | Plugin (Registry `DebugStepFilters`) | nein | Kontrollkästchen | #850 |
| Debuggen | Exception-Verlauf beim Debuggen (`debug.exceptionHistory`, Schnellschalter): Jeder Halt wegen einer Exception landet im dockbaren Fenster „Atlas: Exceptions“ (Befehl `Atlas.DebugExceptions`) mit Zeit, Klasse, Meldung (aus dem Exception-Dialog der IDE), Anzahl, Ort (erster Rahmen mit Quelltext) und Thread; gleiche Exceptions am selben Ort werden gezählt; Filter nach Klasse und Text, Enter springt an den Ort, Strg+C kopiert Klasse, Meldung und Aufrufstapel; „Klasse künftig ignorieren“ (Liste `%LOCALAPPDATA%\Atlas\debug-ignore.json`) setzt bei dieser Klasse still über den Dialog fort; höchstens 1000 Einträge je Sitzung | an | Plugin (Registry `DebugExceptionHistory`) | nein | Kontrollkästchen | #517 |
| Debuggen | Nur eigener Code beim Debuggen (`debug.justMyCode`, Schnellschalter): Eigener Code sind Units unter den Projektordnern der Projektgruppe und unter `debug.ownCodeFolders`. Nach einer Exception in Bibliothekscode (RTL, VCL, Komponenten) springt Atlas nach dem Schließen des Exception-Dialogs zur ersten eigenen Zeile im Aufrufstapel und markiert sie; landet F7 (Einzelne Anweisung) in Code ohne Quelltext, setzt Atlas „Bis zur Rückkehr ausführen“ fort, bis wieder Quelltext erreicht ist (höchstens 16-mal); im Fenster „Atlas: Exceptions“ ist der Ort der erste eigene Rahmen, der Aufrufstapel zeigt Bibliotheksrahmen abgeschwächt und fasst zwei und mehr zu „… n Bibliotheksrahmen“ zusammen; Befehl `Atlas.DebugJustMyCode` schaltet um | an | Plugin (Registry `DebugJustMyCode`) | nein | Kontrollkästchen | #578 |
| Debuggen | Exception-Leiste statt Dialog (`debug.exceptionBanner`, Schnellschalter): Baut auf `debug.exceptionHistory` auf. Hält der Debugger wegen einer Exception, steht oben im Editor eine Leiste: Klasse, Meldung, Thread, wie oft die Klasse an dieser Stelle kam, Aufrufstapel gekürzt auf die erste eigene Zeile („n Ebenen ausgeblendet“, die Zeile ist markiert), Knöpfe Anhalten (F8/Esc), Fortsetzen (F9), Klasse ignorieren, Nur an dieser Stelle ignorieren, Meldung kopieren. In Delphi 12 und 13 schließt Atlas den Exception-Dialog der IDE über „Anhalten“; in anderen Versionen oder mit dem Befehl `Atlas.DebugExceptionIdeDialog` bleibt der Dialog, und die Leiste erscheint nach ihm (Hinweis im Statusfeld). Vorgabe aus, bis die Studie zu #783 positiv ist | aus | Plugin (Registry `DebugExceptionBanner`) | nein | Kontrollkästchen | #783 |
| Debuggen | Speicherverlauf beim Debuggen (`debug.memoryTimeline`, Schnellschalter): Während der Debug-Sitzung misst Atlas jede Sekunde privaten Speicher, Arbeitssatz, Handles, GDI- und USER-Objekte des Programms, ohne es anzuhalten, und zeigt den Verlauf im dockbaren Fenster „Atlas: Speicher“ (Befehl `Atlas.DebugMemory`). Marken bei jedem Halt, jeder Exception und per Knopf „Marke“ mit Namen; ein mit der Maus gezogener Bereich zeigt den Zuwachs je Wert („+38,0 MB privat, +120 Handles in 40 s“); „CSV kopieren“ legt den Verlauf in die Zwischenablage. Aus = nichts wird gemessen, kein Fenster | an | Plugin (Registry `DebugMemoryTimeline`) | nein | Kontrollkästchen | #858 |
| Debuggen | Abstand der Messungen in ms (`debug.memoryTimeline.intervalMs`) | 1000 (250 bis 10000) | Plugin (Registry `DebugMemoryTimelineIntervalMs`) | nein | Zahl | #858 |
| Debuggen | Stichproben-Profiler (`debug.profiler`, experimentell): Befehle `Atlas.DebugProfileRun` („Mit Profil ausführen“: aktives Projekt bei Bedarf übersetzen, ohne Debugger starten und messen) und `Atlas.DebugProfileToggle` („Profil starten/beenden“: für das gerade debuggte Programm). Der Server nimmt im Abstand `debug.profiler.intervalMs` die Aufrufstapel aller Threads, ohne das Programm anzuhalten, und löst sie über die Map-Datei auf (Linker-Option „Map-Datei = Detailliert“, sonst nur Module). Endet das Programm, endet auch die Messung. Das dockbare Fenster „Atlas: Profil“ (Befehl `Atlas.DebugProfile`) zeigt die letzten fünf Läufe: Methoden mit Eigen- und Gesamtanteil und heißester Zeile, Schalter „Nur eigener Code“ und „Mit vorigem Lauf vergleichen“; Doppelklick öffnet Datei und Zeile. Aus = keine Befehle, kein Fenster | aus | Plugin (Registry `DebugProfiler`) | nein | Kontrollkästchen | #2057 |
| Debuggen | Abstand der Proben in ms (`debug.profiler.intervalMs`; kleiner misst genauer und bremst stärker, 10 ms etwa 2 bis 3 %) | 10 (1 bis 100) | Plugin (Registry `DebugProfilerIntervalMs`) | nein | Zahl | #2057 |
| Debuggen | Objekte je Klasse zählen (`debug.memoryTimeline.objectCount`, experimentell): Bereich „Objekte zählen“ im Fenster „Atlas: Speicher“. Im angehaltenen Programm durchsucht Atlas den Speicher nach Verweisen auf Klassen und zeigt Anzahl und Größe je Klasse, unabhängig vom Speichermanager (Näherung: Klassenverweise in Feldern zählen mit). Jede Zählung wird mit der vorigen verglichen, Zuwächse oben; ein Filter schränkt auf Klassen ein. Aus = kein Bereich, nichts wird gelesen | aus | Plugin (Registry `DebugMemoryTimelineObjectCount`) | nein | Kontrollkästchen | #858 |
| Debuggen | Nur an dieser Stelle ignorieren (`debug.exceptionBanner.ignoreAtLocation`): Knopf der Exception-Leiste: merkt Klasse + Unit + Zeile je Projekt in `%LOCALAPPDATA%\Atlas\debug-ignore.json`; kommt dieselbe Kombination wieder, setzt Atlas still fort und zählt nur im Exception-Verlauf. An einer anderen Zeile hält der Debugger weiter. Aus = kein Knopf, gemerkte Orte wirken nicht | an | Plugin (Registry `DebugExceptionBannerIgnoreAtLocation`) | nein | Kontrollkästchen | #783 |
| Debuggen | Werte im Editor beim Debuggen (`debug.inlineValues`, Schnellschalter): Steht der Prozess (Haltepunkt, Einzelschritt, Pause), nennt der Server die lokalen Variablen, Parameter, Schleifenvariablen und Felder von `Self` der Routine mit dem Ausführungspunkt, vom Routinenanfang bis zur aktuellen Zeile (`textDocument/inlineValue`); Atlas wertet sie ohne Nebenwirkungen über den Debugger der IDE aus (nie Aufrufe, Eigenschaften oder Felder in `with`) und schreibt sie gedimmt hinter das Zeilenende: `Count = 3, Name = 'Meier'`. Seit dem letzten Halt geänderte Werte sind hervorgehoben, lange Werte gekürzt, `TDateTime`/`TDate`/`TTime` als Datum bzw. Uhrzeit. Ausgewertet wird in Zeitscheiben von höchstens 30 ms, damit F8 nicht spürbar langsamer wird; beim Fortsetzen verschwinden die Werte | an | Plugin (Registry `DebugInlineValues`) | nein | Kontrollkästchen | #508 |
| Debuggen | Weitere Ordner mit eigenem Code (`debug.ownCodeFolders`, durch „;“ getrennt, Groß-/Kleinschreibung egal; die Ordner der Projekte der Gruppe gelten immer, Unterordner zählen mit) | leer | Plugin (Registry `DebugOwnCodeFolders`) | nein | Textfeld | #578 |
| Baseline | `atlas-baseline.json` | – | Datei, `--baseline`, `--update-baseline` | nein | Anzahl Einträge, „Baseline neu erzeugen“, „Baseline löschen“ | #97 |
| Projektdatei | Projektdatei `.atlas` (#486) lesen (`teamFile.enabled`, Schnellschalter): Einstellungen des Plugins für alle im Team, im Ordner der .dproj, sonst in der Wurzel des Repositorys (nächster Ordner mit `.git`); JSON mit Kommentaren und `version` (1) mit `naming` (Präfixe `field`, `parameter`, `local`, #452, und `constant` für die Prüfregel naming-prefix, #1111), `snippets` (Ordner mit Projekt-Vorlagen, #51), `formatFunctions` (`name`, `formatIndex`, #451), `sqlTargets` (#462), `fileMethods` (#478), `mainThreadExceptions` (#484), `startProfiles` (`name`, `parameters`, `workingDir`, `host`, `environment`, `before` und `after` als Name einer Projektaufgabe vor dem Start bzw. nach dem Ende des Programms, #575, #2300), `ci` (`provider` jenkins, github, gitlab, teamcity, `url`, `job`, `multibranch`, #763, #1435) `tracker` (`provider` github oder youtrack, `url`, `project`, #765), `hidden` (am Element ausgeblendete Stellen: `setting` = Schlüssel der Einstellung des Elements, `file` relativ zur `.atlas`, `anchor` = Methode, Zeilentext o. Ä., ohne `anchor` gilt es für die ganze Datei; schreibt „Nur hier/In dieser Datei ausblenden“, #628) und `debugDisplayRules` (`debug.displayRules.project`: Typname → Vorlage oder `{template, children}`, Wertdarstellung beim Debuggen für fremde Klassen, #854). Werte aus `.atlas` haben Vorrang vor den persönlichen (Listen ergänzen sich), der Reiter *Projektdatei* zeigt jeden mit „aus .atlas“. Zugangsdaten, absolute Pfade und Pfade außerhalb des Repositorys werden ignoriert (ein Startprofil damit ganz), fehlerhafte Dateien und ignorierte Einträge in der Meldungsansicht gemeldet; dann gelten die persönlichen Einstellungen. Befehl *Projektdatei .atlas öffnen* (*Atlas.TeamFile*, Befehlspalette, Knopf auf dem Reiter) legt die Datei mit Gerüst an und öffnet sie | an | Plugin (Registry `TeamFile`); Datei `.atlas` im Repository | nein | Kontrollkästchen, Werte „aus .atlas“, Knopf „Projektdatei öffnen“ | #486 |
| Projektdatei | Projektdatei `.atlas` (#486) lesen (`teamFile.enabled`, Schnellschalter): Einstellungen des Plugins für alle im Team, im nächsten Ordner ab dem der .dproj aufwärts bis zur Wurzel des Repositorys (nächster Ordner mit `.git` oder `.svn`; ohne Repository bis zum Ordner der geöffneten .groupproj, sonst nur der Ordner der .dproj), danach neben der geöffneten .groupproj; JSON mit Kommentaren und `version` (1) mit `naming` (Präfixe `field`, `parameter`, `local`, #452, und `constant` für die Prüfregel naming-prefix, #1111), `snippets` (Ordner mit Projekt-Vorlagen, #51), `formatFunctions` (`name`, `formatIndex`, #451), `sqlTargets` (#462), `fileMethods` (#478), `mainThreadExceptions` (#484), `startProfiles` (`name`, `parameters`, `workingDir`, `host`, `environment`, `before` und `after` als Name einer Projektaufgabe vor dem Start bzw. nach dem Ende des Programms, #575, #2300), `ci` (`provider` jenkins, github, gitlab, teamcity, `url`, `job`, `multibranch`, #763, #1435) `tracker` (`provider` github oder youtrack, `url`, `project`, #765) und `hidden` (am Element ausgeblendete Stellen: `setting` = Schlüssel der Einstellung des Elements, `file` relativ zur `.atlas`, `anchor` = Methode, Zeilentext o. Ä., ohne `anchor` gilt es für die ganze Datei; schreibt „Nur hier/In dieser Datei ausblenden“, #628). Werte aus `.atlas` haben Vorrang vor den persönlichen (Listen ergänzen sich), der Reiter *Projektdatei* zeigt jeden mit „aus .atlas“. Zugangsdaten, absolute Pfade und Pfade außerhalb des Repositorys werden ignoriert (ein Startprofil damit ganz), fehlerhafte Dateien und ignorierte Einträge in der Meldungsansicht gemeldet; dann gelten die persönlichen Einstellungen. Befehl *Projektdatei .atlas öffnen* (*Atlas.TeamFile*, Befehlspalette, Knopf auf dem Reiter) legt die Datei mit Gerüst an und öffnet sie | an | Plugin (Registry `TeamFile`); Datei `.atlas` im Repository | nein | Kontrollkästchen, Werte „aus .atlas“, Knopf „Projektdatei öffnen“ | #486 |
| Baseline | Unterdrückungen `lsp-ignore` | – | `--suppression-stats` | nein | Übersicht je Regel (nur Anzeige) | #147 |
| Speicher | Index-Cache löschen | – | `--clear-cache`, Befehl `atlas.server.clearIndex` (löschen und neu indizieren), `atlas.server.rebuildIndex` (nur neu indizieren) | nein | Knöpfe „Index löschen“ und „Index neu aufbauen“ | #184, #492 |
| Allgemein | Atlas-Feld in der Statusleiste (`statusField.enabled`), Kurztext (`statusField.showSummary`), Schnellschalter öffnen mit (`statusField.openToggles`: both, rightClick, doubleClick), ausgeblendete Zeilen (`statusField.hidden`) | an, an, both, – | Plugin (Registry `StatusField`, `StatusFieldSummary`, `StatusFieldToggles`, `StatusFieldHidden`) | nein | Kontrollkästchen, Kontrollkästchen, Auswahl, Textfeld mit Kennungen | #591 |
| Allgemein | Fortschritt beim Aufbau des Symbol-Index (`statusField.indexProgress`: statusField, menu, off); mit abgeschaltetem Statusfeld steht er im Menütitel | statusField | Plugin (Registry `IndexProgressPlace`) | nein | Auswahl | #492, #591 |
| Allgemein | Schnellschalter (#604): Fenster über dem Statusfeld (Rechtsklick oder Doppelklick) und Tastenkürzel; Schalter = jede boolesche Einstellung mit `x-quickToggle` (Plugin-Katalog und `atlas.schema.json`) | Strg+Umschalt+Alt+A | Plugin (Registry `QuickToggleKey`, `QuickToggleKeyPriority`) | nein | Taste auf der Seite „Tastenkonflikte“; „Alles aus für diese Sitzung“ ändert keine Einstellung | #604 |
| Allgemein | Diagnosemodus (`diagnosticMode.enabled`, Schnellschalter): andockbares Fenster „Atlas-Diagnose“ mit der Dauer jedes Schritts der letzten Abfrage (Kontext, je Quelle mit Namen, Filtern und Sortieren, Zeichnen, bis zur Liste, Anzahl der Einträge) sowie Mittelwert und Maximum der letzten 50 Abfragen; Überschreitungen des Budgets aus #409 in Warnfarbe; „Bericht kopieren“ ohne Quelltext, Dateinamen nur mit Häkchen; gelbe Zeile im Statusfeld; Tastenkürzel (Strg+Alt+Umschalt+A gehört den Schnellschaltern) | aus, Strg+Umschalt+Alt+D | Plugin (Registry `DiagnosticMode`, `DiagnosticModeKey`, `DiagnosticModeKeyPriority`); letzte Diagnosedaten in `%LOCALAPPDATA%\Atlas\Logs\Diagnose\atlas-diagnosemodus.txt` | nein | Kontrollkästchen; Taste auf der Seite „Tastenkonflikte“ | #479 |
| Allgemein | Architekturübersicht (`architecture.enabled`, Schnellschalter; Unterpunkt „Architektur“): andockbares Fenster „Atlas-Architektur“ (*Ansicht › Atlas › Architektur*, Befehlspalette *Atlas.Architecture*) mit Karte der Teilsysteme, zentralen Units, Teilsystemen mit Ausreißern, Zyklen und Querverbindungen, Doppelklick springt zur Unit bzw. zum uses-Eintrag; „Bericht speichern …“ als HTML-Seite oder Markdown; Umfang (`architecture.scope`: projectGroup, project), Bibliotheks-Units mitzählen (`architecture.includeLibraryUnits`), Zahl der zentralen Units (`architecture.centralUnits`, 5–100); das Fenster legt sich beim ersten Öffnen einmal rechts neben die Projektverwaltung (Zustand `ui.architectureWindowPlaced`), danach gilt die Lage aus dem Desktop; dieselben Werte nutzen `--architecture` und das MCP-Werkzeug `get_architecture`; am selben Schalter hängt das Fenster „Unit-Beziehungen“ (*Ansicht › Atlas › Unit-Beziehungen*, Befehlspalette *Atlas.UnitRelations*; Zustand `ui.unitRelationsWindowPlaced`), dazu *Atlas.UnitDependencies* („Abhängigkeiten dieser Unit“) und *Atlas.InterfaceCostRanking* („Teuerste Units bei interface-Änderungen“, Reiter „Zentrale Units“ nach gesamt abhängig, #554); aus = kein Menüeintrag, kein Fenster, keine Befehle, kein Feld in der Statusleiste, kein MCP-Werkzeug | an, projectGroup, aus, 15 | `%APPDATA%\Atlas\settings.json` (`architecture.*`, wie der Server) | nein | Kontrollkästchen, Auswahl, Kontrollkästchen, Zahl | #1118, #593, #554 |
| Allgemein | Code-Abfragen (`query.enabled`, Schnellschalter; Unterpunkt „Code-Abfragen“): andockbares Fenster „Atlas-Abfrage“ (*Ansicht › Atlas › Abfrage*, *Atlas › Code abfragen*, Befehlspalette *Atlas.Query*) mit Eingabezeile (Vervollständigung von Mengen, Feldern, Prädikaten, Schlüsselwörtern und @name, hinter inherits, implements, calls und has attribute Symbolnamen aus der Symbolsuche, hinter uses die Units des aktiven Projekts; Enter führt aus), Auswahl gespeicherter Abfragen (`queries` in atlas.json), Ergebnisliste mit einer Spalte je Feld und „Datei“ (Spaltenklick sortiert, bei Gleichstand nach Pfad, Zeile und Spalte; Doppelklick springt zur Deklaration; erschlossene Treffer vermerkt; höchstens 5000 Zeilen), „Abbrechen“, „Als Regel speichern …“ (Name, Beschreibung, Meldung; schreibt `queries` in atlas.json mit `failIfAny` und `severity` warning, ein Eintrag gleichen Namens wird ersetzt) und „Als CSV kopieren“; Treffer und Laufzeit in der Statuszeile, ein Fehler mit Spalte und Vorschlag unter der Eingabe; derselbe Schlüssel schaltet im Server MCP `query_code`, `--query` und die Regeln `query:<name>` ab; aus = kein Menüeintrag, kein Fenster, kein Befehl | an | `%APPDATA%\Atlas\settings.json` (`query.enabled`, wie der Server) | nein | Kontrollkästchen | #1351 |
| Allgemein | Einrichtung mit Prüfliste (`ui.setupChecklist`): Fenster „Atlas-Einrichtung“ beim IDE-Start zeigen, solange nicht alles grün ist (beim ersten Start immer); prüft Server (gefunden, gestartet, Version passend), Delphi-Version und Plattform, Index der Projektgruppe je Projekt, Bibliotheks-Cache, Error Insight gegen doppelte Meldungen und Tastenkonflikte, jeder gelbe oder rote Punkt mit Knopf; aus = nur auf Abruf (*Atlas › Einrichtung prüfen …*, Befehlspalette, Zeile „Einrichtung“ im Statusfeld) | an | Plugin (Registry `SetupChecklist`; schon einmal gezeigt in `SetupChecklistSeen`) | nein | Kontrollkästchen, auch im Fenster selbst | #625 |
| Tastenkonflikte | Tastenkürzel-Übersicht (#520): Menüeintrag *Atlas › Tastenkürzel-Übersicht…* und Befehl der Befehlspalette (`keys.overview`) mit allen Kürzeln aus IDE, Atlas und anderen Erweiterungen, Konflikten in Rot und HTML-Export; beim Start die Atlas-Tasten prüfen und jeden Konflikt einmal in der Meldungsansicht melden (`keys.startupCheck`) | an, an | Plugin (Registry `KeyOverview`, `KeyStartupCheck`); Export in `%LOCALAPPDATA%\Atlas\Tastenkuerzel.html` | nein | Kontrollkästchen, Kontrollkästchen | #520 |
| Tastenkonflikte | Tasten für Befehle der IDE (#3759): Das Fenster „Atlas – Tastenkürzel“ zeigt mit „Auch Befehle ohne Taste“ dazu die Aktionen der IDE ohne Taste und gibt mit „Zuweisen …“ jedem Befehl der IDE eine zusätzliche Taste (`keys.assignIdeCommands`); die eingebaute Taste bleibt. Gewählte Tasten stehen in `keys.ideCommands` (`Aktion=Zahl`, mit Semikolon getrennt); aus = Atlas nimmt sie zurück und merkt sie sich | an, leer | Plugin (Registry `AssignIdeCommands`, `IdeCommandKeys`) | nein | Kontrollkästchen; Tasten im Fenster „Atlas – Tastenkürzel“ | #3759 |
| Allgemein | Tastenkürzel-Tipps (`shortcutTips.enabled`, Schnellschalter): wer eine IDE- oder Atlas-Aktion mit Kürzel per Maus (Hauptmenü, Kontextmenü, Werkzeugleiste, Befehlspalette) aufruft, sieht 4 s lang unten rechts im Editor das Kürzel mit Tastenkappen, „Nicht mehr zeigen“ und „Alle Kürzel“; höchstens ein Tipp je Aktion und Tag, keiner nach dreimaliger Nutzung des Kürzels, nicht bei angehaltener Debug-Sitzung oder offenem modalem Dialog, höchstens alle 30 s; für welche Befehle (`shortcutTips.scope`: atlas = nur Atlas-Befehle, all = auch die der IDE); Zählung je Befehl auch für die Spalte „Selten per Tastatur“ der Tastenkürzel-Übersicht und die Karte „Atlas entdecken“ (#757); Titel des Tipps aus `tips.json`, wenn es dort einen Tipp zum Befehl gibt | an, all | Plugin (Registry `ShortcutTips`, `ShortcutTipsScope`); Zählung je Befehl nur lokal in `%LOCALAPPDATA%\Atlas\usage.json` (#757), letzter Tipp und „Nicht mehr zeigen“ je Befehl in `%LOCALAPPDATA%\Atlas\shortcut-tips.json` | nein | Kontrollkästchen, Auswahl | #600 |
| Allgemein | Benachrichtigungszentrale (`notifications.enabled`, Schnellschalter): Build fertig, Hintergrundprüfung, neu geladene Dateien, Server-Neustarts und -Meldungen sowie Tastenkürzel-Tipps landen als Einträge in einer Liste über dem Atlas-Statusfeld (Klick auf die Zahl im Feld, Befehl *Atlas.Notifications*, Tastenkürzel); neueste zuerst mit Symbol nach Schwere, Titel, Text, Quelle und Zeit („vor 5 Min.“, „gestern, 16:40“), ungelesene mit Punkt und fettem Titel, gelesene gedämpft, Aktionen wie „Zum Fehler“, „Vergleichen“, „Protokoll öffnen“ als Links hinter dem Text; Filter nach Quelle und nach „Alle“, „Ungelesen“, „Gelesen“; „Als gelesen“ am Eintrag, „Alle als gelesen markieren“ und „Liste leeren“ für die gewählte Quelle, geleert wird auch deren gespeicherter Verlauf; gleichartige Hinweise innerhalb von 10 s werden zusammengefasst („3 × Server neu gestartet“); die Zahl im Statusfeld zählt die ungelesenen in der Farbe des schwersten; gilt für die IDE-Sitzung, nur die Meldungen zu meinen Issues bleiben bis zu ihrer Frist (`issues.notify.historyDays`, #3743); aus: jede Funktion zeigt ihre Hinweise wie bisher, die Liste bleibt leer | an | Plugin (Registry `Notifications`) | nein | Kontrollkästchen | #601, #3743 |
| Allgemein | Verhalten je Quelle (`notifications.sources`): `quelle=verhalten`, kommagetrennt; Quellen build, check, reload, server, buildServer (Build-Server rot geworden, #763), shortcutTips, openBuild (Zusammenfassung „Beim Öffnen gebaut“, `build.onOpen`), hidden (Hinweis „Ausgeblendet · Rückgängig“ und Ablehnungen beim Ausblenden am Element, #628), unitRename (Hinweis „N Units verwenden noch …“ nach dem Umbenennen einer Unit, #512), issues (Meldungen zu meinen Issues, #1271); Verhalten show = einblenden und sammeln, collect = nur sammeln (keine eigene Einblendung bzw. keine Zeile im Meldungsfenster), off = weder noch; auch im Kontextmenü eines Eintrags; „Build fertig“ hat noch keine eigene Einblendung (#535), dort wirken show und collect gleich | leer (alle show) | Plugin (Registry `NotificationsSources`) | nein | Auswahl (Quelle, Verhalten) | #601, #763, #628, #512, #1271 |
| Allgemein | Höchstzahl der Einträge in der Liste der Benachrichtigungen (`notifications.maxEntries`, 10–1000); ältere fallen weg, der Verlauf der Issues (`issues.notify.historyDays`) zählt nicht mit | 200 | Plugin (Registry `NotificationsMaxEntries`) | nein | Zahl | #601 |
| Allgemein | Abgesicherter Start nach einem Absturz: Rückfrage (`safeMode.askAfterCrash`), ohne Rückfrage nach zwei Abstürzen (`safeMode.autoAfterRepeatedCrash`), Taste beim Laden (`safeMode.startupKey`: shift, ctrl, none), langsamer Start ab (`safeMode.startupTimeoutMs`; Atlas nennt dann seine Startanteile im Meldungsfenster, abschaltbar mit `robustness.hangHint`, und im Protokoll; kein Absturz), gemerkte Einstellungsstände (`safeMode.keepSettingsHistory`) | an, an, shift, 30000, 5 | Plugin (Registry `SafeAskAfterCrash`, `SafeAutoAfterRepeatedCrash`, `SafeStartupKey`, `SafeStartupTimeoutMs`, `SafeKeepSettingsHistory`); Kommandozeile `-AtlasSafeMode`, Umgebungsvariable `ATLAS_SAFE_MODE=1` | nein | Kontrollkästchen, Kontrollkästchen, Auswahl, Zahl (1000–120000), Zahl (0–50) | #722 |
| Allgemein | Atlas-Änderungen über mehrere Dateien zurücknehmen: an/aus (`undo.multiFile`), Anzahl Sätze (`undo.multiFile.depth`), über Neustarts sichern (`undo.multiFile.persist`) bis höchstens MB (`undo.multiFile.maxSizeMb`), bei Konflikten (`undo.multiFile.onConflict`: partial, abort), neu angelegte Dateien (`undo.multiFile.newFiles`: recycleBin, delete, keep), Tasten Zurücknehmen und Wiederherstellen | an, 20, an, 50, partial, recycleBin, Strg+Alt+Z, Strg+Alt+Umschalt+Z | Plugin (Registry `UndoMultiFile`, `UndoMultiFileDepth`, `UndoMultiFilePersist`, `UndoMultiFileMaxSizeMb`, `UndoMultiFileOnConflict`, `UndoMultiFileNewFiles`, `UndoKey`, `RedoKey`); Sicherung in `%LOCALAPPDATA%\Atlas\undo` | nein | Kontrollkästchen, Zahl (1–200), Kontrollkästchen, Zahl (1–1024), Auswahl, Auswahl, Tastenkürzel, Tastenkürzel | #721 |
| Allgemein | Nach Zustimmung beim ersten Start höchstens alle zwölf Stunden auf eine neue Atlas-Version prüfen (`updates.check`); übertragen werden nur Atlas- und IDE-Version, ein Hinweis erscheint in der Meldungsansicht und als gelbe Zeile „Version“ im Statusfeld und in der Zustandskachel | aus | Plugin (Registry `UpdatesCheck`); Zustand (auch die gefundene neue Version) in `%LOCALAPPDATA%\Atlas\updates.json` | nein | Kontrollkästchen | #495 |
| Allgemein | Updates installieren (`updates.install`: off nur Hinweis wie bisher, ask auf Klick „Herunterladen und beim Beenden installieren“, auto gleich laden); Kanal (`updates.channel`: stable, prerelease auch Vorabversionen); neue Module eines Updates (`updates.newModules`: ask Auswahl zeigen, install mit installieren, skip nicht installieren). Geladen und geprüft wird im Hintergrund nach `%LOCALAPPDATA%\Atlas\Updates\<Version>`, getauscht beim Beenden der IDE von `AtlasUpdate.exe` mit Rückfall; gesperrt bei einer Installation über GetIt, ohne `AtlasUpdate.exe` oder ohne Schreibrechte im Atlas-Ordner. Wirkt nur mit `updates.check` | ask, stable, ask | Plugin (Registry `UpdatesInstall`, `UpdatesChannel`, `UpdatesNewModules`); abgelehnte neue Module in `%LOCALAPPDATA%\Atlas\Updates\declined.txt` | nein | Auswahllisten | #1519 |
| Allgemein | Fehlerbericht (*Atlas › Fehlerbericht erstellen…*) anonymisieren: Pfade unter dem Projekt zu `<ws>`, andere Pfade zu `<pfad>`, Benutzername und Bezeichner im Protokoll ersetzen (`diagnostics.bugReport.anonymize`) | an | Plugin (Registry `BugReportAnonymize`) | nein | Kontrollkästchen | #108 |
| Allgemein | Protokoll des Plugins (`atlas.log`) mit Klarnamen schreiben: Namen, Pfade und Meldungen im Klartext statt `name#N`, `datei#N.pas` und `text#N` (`diagnostics.log.names`) | aus | Plugin (Registry `LogNames`) | nein | Kontrollkästchen | #1478 |
| Allgemein | Einstellungen exportieren, importieren und zurücksetzen (`settings.exportImport`, Schnellschalter): Knöpfe unten auf *Tools › Optionen › Atlas* und Befehle *Atlas.SettingsExport*, *Atlas.SettingsImport*, *Atlas.SettingsProfile*, *Atlas.SettingsReset* (Befehlspalette); geänderte Werte mit Punkt am Feld (`settings.markModified`), Sicherung in `%APPDATA%\Atlas\Backups` vor jedem Import (`settings.backupBeforeImport`), Zugangsdaten auslassen oder als Platzhalter (`settings.exportSecrets`: omit, placeholder); Bereiche siehe unten | an, an, an, omit | Plugin (Registry `SettingsExportImport`, `SettingsMarkModified`, `SettingsBackupBeforeImport`, `SettingsExportSecrets`) | nein | Kontrollkästchen, Auswahl, Knöpfe „Exportieren…“, „Importieren…“, „Profil laden…“, „Seite zurücksetzen“, „Alles zurücksetzen…“, Kontextmenü „Auf Standard zurücksetzen“ | #723 |
| Vervollständigung | Favoriten anheften (`completion.favorites`, Schnellschalter): Strg+D in der offenen Liste oder Klick auf den Stern, der beim Überfahren einer Zeile erscheint, heftet den Eintrag an bzw. löst ihn; angeheftete Einträge stehen mit Stern links vor allen anderen Gruppen, unabhängig von Lernen und Rangfolge, aber nur, wenn sie zum getippten Präfix passen; je Paar (Typ, Member) wie die lernende Gewichtung, höchstens 5 je Typ (ein sechster ersetzt nichts, die Fußzeile nennt den Grund); Liste mit „Entfernen“ und „Alle entfernen“ auf der Optionsseite | an | Plugin (Registry `Favorites`); Favoriten in `%APPDATA%\Atlas\favorites.json` (Typ, Member, Art, Unit, Signatur, Zeitpunkt; lesbar ohne Server) | nein | Kontrollkästchen, Liste mit Knöpfen | #458 |
| Editor | Zwischen Unit und Testunit wechseln: Code Lens über der Zeile `unit …;` (`codeLens.testUnit`) und Tastenkürzel (Befehl auch im Atlas-Menü, Kontextmenü und in der Befehlspalette) | an, keins | Plugin (Registry `CodeLensTestUnit`, `TestUnitKey`) | nein | Kontrollkästchen, Tastenkürzel | #189 |
| Editor | Code Lens „Test ausführen“ (`codeLens.tests`, Schnellschalter; gemeinsamer Schlüssel mit „Test debuggen“ #585): hinter `[TestFixture]` und `[Test]`/`[TestCase]` (bzw. der Deklaration registrierter Fixtures und published-Methoden) eine Marke mit dem Ergebnis des letzten Laufs (bestanden grün, fehlgeschlagen rot, während eines Laufs „Tests laufen …“); Klick startet den Test bzw. alle Tests der Fixture; ein `[TestCase]` in eigener Zeile hat eine eigene Marke „Fall ausführen“ (#585); daneben „Debuggen“, wenn „Test debuggen“ an ist. Braucht „Tests ausführen“; aus = keine Marken und auch kein „Test am Cursor debuggen/ausführen“ über Befehl oder Kontextmenü (#585) | an | Plugin (Registry `CodeLensTests`) | nein | Kontrollkästchen | #69 |
| Editor | Code-Metriken (#66): Code Lens hinter dem Kopf jeder implementierten Methode mit Länge, Verschachtelungstiefe, zyklomatischer und kognitiver Komplexität und Parameteranzahl, Werte über dem Grenzwert markiert (`codeLens.metrics`, Schnellschalter; Grenzwerte als `max` der Regeln `metric-*` in atlas.json); Befehl „Metrikbericht des Projekts“ (*Atlas.MetricsReport*, Befehlspalette, abschaltbar mit `metrics.report`, Schnellschalter; aus = der Befehl verschwindet) schreibt den Markdown-Bericht des aktiven Projekts nach `%LOCALAPPDATA%\Atlas\Berichte\Metriken-<Projekt>.md` und öffnet ihn; nach jedem Build (nicht nach einer Hintergrundprüfung) legt das Plugin die Zusammenfassung im Abschnitt `metrics` der Projekt-Zusammenfassung ab (Projektverlauf #758) | an, an | Plugin (Registry `CodeLensMetrics`, umgeleitet nach settings.json `codeLens.metrics`; Registry `MetricsReport`); Zusammenfassung in `%LOCALAPPDATA%\Atlas\projects\<Schlüssel>.json` | nein | Kontrollkästchen, Kontrollkästchen | #66 |
| Editor | TODO-Übersicht (#68): Befehle „TODOs des Projekts“ (*Atlas.TodoList*) und „TODOs des Projekts filtern …“ (*Atlas.TodoListFilter*, Kategorie, Person, Unit, Marke, Erledigte) in der Befehlspalette (`todos.list`, Schnellschalter; aus = beide Befehle verschwinden) listen die offenen `// TODO`, `// FIXME` und `{ TODO … }` des aktiven Projekts nach Unit im Ergebnisfenster; Marken als `keywords` der Regel `todo-comment` in atlas.json (Vorgabe `TODO`, `FIXME`), Hinweise im Editor nur mit eingeschalteter Regel; nach jedem Build legt das Plugin die Zählung im Abschnitt `todos` der Projekt-Zusammenfassung ab (Projektverlauf #758) | an, Hinweise aus | Plugin (Registry `TodoList`); Server (atlas.json `rules.todo-comment`: Schweregrad und `keywords`); Zusammenfassung in `%LOCALAPPDATA%\Atlas\projects\<Schlüssel>.json` | nein | Kontrollkästchen; Regel und Marken nur in atlas.json | #68 |
| Editor | Baseline für Altprojekte (#97): Befehl „Baseline des Projekts aktualisieren“ (*Atlas.UpdateBaseline*, Befehlspalette, abschaltbar mit `baseline.update`, Schnellschalter; aus = der Befehl verschwindet, die Baseline wirkt weiter) lässt den Server (`atlas.updateBaseline`) alle Dateien des aktiven Projekts prüfen und `atlas-baseline.json` im Arbeitsbereich neu schreiben; vorher nennt er Einträge, deren Datei es nicht mehr gibt, und fragt nach, danach stehen die Zähler (neu, entfernt, unverändert) im Meldungsfenster; nach jedem Build und nach dem Aktualisieren legt das Plugin den Stand der Baseline im Abschnitt `baseline` der Projekt-Zusammenfassung ab (Projektverlauf #758, Einrichtung #759) | an | Plugin (Registry `BaselineUpdate`); Zusammenfassung in `%LOCALAPPDATA%\Atlas\projects\<Schlüssel>.json` | nein | Kontrollkästchen | #97 |
| Editor | Eigenschaftsregeln für Formulare (#309): Befehle „Eigenschaftsregeln anwenden: Formular“, „…: Projekt“ und „…: Projektgruppe“ (*Atlas.ApplyDfmRulesForm*, *Atlas.ApplyDfmRulesProject*, *Atlas.ApplyDfmRulesGroup*, Befehlspalette, abschaltbar mit `dfmRules.apply`, Schnellschalter; aus = die Befehle verschwinden, Regel `dfm-property` und Schnellkorrektur bleiben) lassen den Server (`atlas.server.applyDfmPropertyRules`) die Korrekturen aller Regeln aus `dfmPropertyRules` in den Formulardateien sammeln; eine Vorschau zeigt jede geänderte Zeile vorher und nachher, erst „Anwenden“ übernimmt sie (offene Formulare im Designer, die übrigen auf der Platte) | an | Plugin (Registry `DfmPropertyRules`) | nein | Kontrollkästchen | #309 |
| Editor | Persönliche Notizen an Codezeilen (`notes.enabled`, Schnellschalter): *Atlas › Notiz an dieser Zeile…* (Befehlspalette, Atlas-Untermenü im Editor-Kontextmenü; nach Rechtsklick in die Rinne für die angeklickte Zeile) legt eine ein- oder mehrzeilige Notiz an, ein Symbol in der Rinne zeigt sie, Überfahren zeigt den Text; *Atlas › Notizen des Projekts* listet alle im Ergebnisfenster (Datei, Zeile, Text, Doppelklick springt, verwaiste Notizen gesondert); die Notiz folgt ihrer Zeile über Inhalt und je zwei Nachbarzeilen | an | Plugin (Registry `Notes`); Notizen je Projekt in `%LOCALAPPDATA%\Atlas\Notes\<Schlüssel>.json`, nie im Repository | nein | Kontrollkästchen | #545 |
| Editor | Benannte Lesezeichen (`bookmarks.named`, Schnellschalter): *Atlas › Lesezeichen setzen…* (Strg+Alt+K, Befehlspalette, Atlas-Untermenü im Editor-Kontextmenü; nach Rechtsklick in die Rinne für die angeklickte Zeile) fragt nach dem Namen und schlägt Methode und Zeilenbeginn vor; ein Band in der Rinne zeigt das Lesezeichen, Überfahren zeigt den Namen; *Atlas › Gehe zu Lesezeichen…* sucht unscharf über Name, Datei und Methode; das Seitenfenster *Atlas › Lesezeichen-Fenster* listet Name, Datei, Methode und Zeilenvorschau mit Filter (Klick oder Enter springt, F2 benennt um, Entf löscht, Ziehen sortiert); das Lesezeichen sucht zuerst seine Methode und dann den Zeilentext darin, fehlt beides, steht es als „nicht gefunden“ in der Liste; aus: alles ruht, die IDE-Lesezeichen bleiben unberührt | an | Plugin (Registry `BookmarksNamed`) | nein | Kontrollkästchen | #622 |
| Editor | Lesezeichen im Repository für das Team (`bookmarks.shared`): `atlas-bookmarks.json` neben der .dproj zum Einchecken statt der persönlichen `.atlas-bookmarks.json` (die Atlas lokal in `.git/info/exclude` einträgt); gibt es die Team-Datei noch nicht, gelten zunächst die persönlichen Lesezeichen | aus | Plugin (Registry `BookmarksShared`) | nein | Kontrollkästchen | #622 |
| Editor | Tastenkürzel für „Lesezeichen setzen…“ (`bookmarks.key`, Reiter *Befehle*; leer = keins) | Strg+Alt+K | Plugin (Registry `BookmarkKey`) | nein | Tastenkürzel | #622 |
| Editor | Beschriftung hinter dem `end` langer Blöcke (`editor.blockEndLabels`, Schnellschalter): „// TKunde.Speichern“ bzw. „// if Kunde.Aktiv“ als leiser Text hinter dem `end` von Methoden und Blöcken ab einer Länge, die der Server meldet (Inlay-Hints vom Server, #401); läuft auch bei ausgeschalteten Inlay-Hints | an | Plugin (Registry `BlockEndLabels`) | nein | Kontrollkästchen | #620, #628 |
| Editor | Fehlertext am Zeilenende (`editor.inlineDiagnostics`: `off`, `errors`, `errorsAndWarnings`, `all`): hinter dem letzten Zeichen steht gekürzt der Text der schwersten Diagnose der Zeile in ihrer Farbe, gedimmt; weitere als „(+2)“; in der Cursorzeile erst nach 1 s Tipp-Pause; teilt den Platz mit Inlay-Hints und Blockende-Beschriftungen; nur mit `problems.enabled` | errors | Plugin (Registry `InlineDiagnostics`) | nein | Auswahl | #509 |
| Compiler | Zähler „Fehler/Warnungen/Hinweise“ in der Statusleiste (`problems.statusCounter`): zählt wie die Liste „Atlas-Probleme“ (ohne Compilermeldungen); ein Klick öffnet die Liste; ausgeblendet, solange die Atlas-Statusleiste am Editor ihre Befundzähler zeigt (#1155) | an | Plugin (Registry `ProblemsStatusCounter`) | nein | Kontrollkästchen | #509 |
| Befehle | Nächster bzw. vorheriger Befund in der Datei (`keys.nextProblem`, `keys.previousProblem`; leer = keins; auch Befehlspalette *Atlas.NextProblem*/*Atlas.PreviousProblem* und Atlas-Untermenü im Editor-Kontextmenü): springt über alle Atlas-Diagnosen der Datei, am Ende wieder von vorn | Strg+Alt+F8, Strg+Alt+Umschalt+F8 | Plugin (Registry `NextProblemKey`, `PreviousProblemKey`) | nein | Tastenkürzel | #509 |
| Befehle | Tastenkürzel für „Datei jetzt prüfen“ (`keys.checkFile`; leer = keins; auch Befehlspalette *Atlas.CheckFile*, Atlas-Untermenü im Editor-Kontextmenü und Tastenkürzel-Übersicht; Vorrang wie die Editorbefehle): prüft die offene Datei sofort, auch ungespeichert, in jedem Modus von `problems.update` (im Live-Modus ohne die Wartezeit); ohne `problems.enabled` bleibt das Kürzel frei | Strg+Umschalt+Alt+P | Plugin (Registry `CheckFileKey`) | nein | Tastenkürzel | #1744 |
| Editor | Ausblenden direkt am Element (#628): Rechtsklick auf Code Lens, Blockende-Beschriftung oder Inlay-Hint, für Unterstreichungen, Randsymbole (Notizen, Lesezeichen), Klammerfarben, Blocklinien, Abblendungen und die Vorschau der Vervollständigung der Eintrag „Element ausblenden …“ im Editor-Kontextmenü (gilt für die Stelle des Rechtsklicks) oder Strg+. (an der Cursorzeile) bietet „Nur hier ausblenden“ (bei Befunden mit Regel ein Unterdrückungskommentar `// lsp-ignore: <Regel>` über der Zeile, #147; sonst ein Eintrag im Abschnitt `hidden` der Projektdatei `.atlas`), „In dieser Datei ausblenden“ (`// lsp-ignore-file: <Regel>` am Dateianfang bzw. Eintrag ohne `anchor`; Elemente, die nur ganze Dateien kennen, bieten nur diesen und „überall“), „… überall ausblenden“ (schaltet die Einstellung des Elements aus, alle verschwinden sofort) und „Einstellungen dazu …“ (öffnet *Tools › Optionen › Atlas* mit der Zeile hervorgehoben); danach kurz „Ausgeblendet · Rückgängig“ (Benachrichtigungsquelle `hidden`); Befehl *Atlas.HideElement* in der Befehlspalette; Taste (`keys.hideElement`, Reiter *Befehle*; leer = keins; Vorrang wie die Editorbefehle, sonst bleibt Strg+. bei der IDE) | Strg+. | Plugin (Registry `HideElementKey`); „Nur hier“ und „In dieser Datei“ ohne Regel in `.atlas` (braucht `teamFile.enabled`) | nein | Tastenkürzel | #628 |
| Befehle | Erzeugen-Menü (`keys.generateMenu`, Schnellschalter): Alt+Einfg, *Atlas › Code › Erzeugen…*, Atlas-Untermenü im Editor-Kontextmenü und Befehlspalette (*Atlas.GenerateMenu*) öffnen am Cursor ein Menü mit den Gruppen Erzeugen (Schnellbefehle mit Ortsregel aus #293, „Interface implementieren“, Code-Aktionen der Art refactor), Umschließen (nur mit Markierung) und Vorlagen (Code-Vorlagen mit passendem `context:`); jede Zeile mit Ziffer 1–9 und `/name`, Tippen filtert unscharf, zuletzt gewählte stehen oben, Einträge mit Auswahl (Felder, Methoden) öffnen sie; Entf blendet einen Eintrag aus; aus: die Funktion ruht, Alt+Einfg bleibt frei | an | Plugin (Registry `GenerateMenu`); zuletzt gewählte in `%APPDATA%\Atlas\generate-recent.txt` | nein | Kontrollkästchen | #719 |
| Befehle | Tastenkürzel des Erzeugen-Menüs (`keys.generateMenu.key`; leer = keins) | Alt+Einfg | Plugin (Registry `GenerateMenuKey`) | nein | Tastenkürzel | #719 |
| Befehle | Gruppen des Erzeugen-Menüs in ihrer Reihenfolge (`keys.generateMenu.groups`: generate, surround, templates; fehlt eine, fehlt sie im Menü) | generate,surround,templates | Plugin (Registry `GenerateMenuGroups`) | nein | Textfeld | #719 |
| Befehle | Ausgeblendete Einträge des Erzeugen-Menüs (`keys.generateMenu.hidden`): Kennungen wie `slash:json`, `snippet:tryf`, `action:Titel` oder Namen wie `/json`, `tryf`, kommagetrennt; Entf im Menü ergänzt die Liste | leer | Plugin (Registry `GenerateMenuHidden`) | nein | Textfeld | #719 |
| Befehle | Zuletzt gewählte Einträge oben im Erzeugen-Menü, höchstens drei (`keys.generateMenu.recentFirst`) | an | Plugin (Registry `GenerateMenuRecentFirst`) | nein | Kontrollkästchen | #719 |
| Befehle | Befehlsnamen (`/ctor`, Kürzel der Vorlage) rechts in den Zeilen des Erzeugen-Menüs (`keys.generateMenu.showCommandNames`) | an | Plugin (Registry `GenerateMenuShowCommandNames`) | nein | Kontrollkästchen | #719 |
| Befehle | Tastenkürzel der Liste der Benachrichtigungen (`notifications.key`; leer = keins; Vorrang wie die Editorbefehle) | Strg+Umschalt+Alt+N | Plugin (Registry `NotificationsKey`) | nein | Tastenkürzel | #601 |
| Befehle | Treffersicherheit der Verwendungen (#1119): Verwendungen, Aufrufhierarchie, Einblenden und Umbenennen zeigen neben den sicheren Stellen erschlossene mit Grund (Interface, überschriebene Methode, unklare Überladung, unbekannter Typ, inaktiver Zweig; `references.inferred`, Schnellschalter); das Ergebnisfenster trennt „Sicher“ und „Erschlossen · vor dem Umbenennen prüfen“ und filtert mit „Nur sichere“, Umbenennen ändert nur sichere Stellen und listet die übrigen; Namen in String-Literalen als erschlossene Treffer (`references.textMatches`) | an, aus | Plugin (Registry `ReferencesInferred`, `ReferencesTextMatches`, umgeleitet nach settings.json `references.inferred`, `references.textMatches`) | nein | Kontrollkästchen, Kontrollkästchen | #1119 |
| Units suchen | Fenster „Units suchen“ von Atlas (`unitSearch.enabled`); aus: Strg+F12 bleibt beim IDE-Dialog | an | Plugin (Registry `UnitSearchEnabled`) | nein | Kontrollkästchen | #777 |
| Units suchen | Strg+F12 und *Ansicht › Units* öffnen das Atlas-Fenster; mit Umschalt bzw. Befehl *IDE-Dialog Units suchen* der IDE-Dialog (`unitSearch.replaceIdeDialog`) | an | Plugin (Registry `UnitSearchReplaceIdeDialog`) | nein | Kontrollkästchen | #777 |
| Units suchen | Alt+F11 und *Datei › Unit verwenden* öffnen das Atlas-Fenster im Modus „Unit verwenden in <Unit>“ (`unitSearch.replaceUseUnitDialog`): Umschalter interface / implementation (Strg+I, Vorgabe implementation), Units aus den uses ausgegraut mit „schon in uses“, „Kreis über X“ als Warnung, wenn der Compiler den Kreis im interface ablehnt, sonst als Hinweis (Uses-Graph, braucht `architecture.enabled`); Enter fügt die markierten Units ohne Duplikat als ein Rückgängig-Schritt ein; mit Umschalt bzw. Befehl *IDE-Dialog Unit verwenden* der IDE-Dialog | an | Plugin (Registry `UnitSearchReplaceUseUnitDialog`) | nein | Kontrollkästchen | #786 |
| Units suchen | Umschalt+F12 und *Ansicht › Formulare* öffnen das Atlas-Fenster „Formulare suchen“ mit Filter `t:form\|frame\|dm` (Formulare, Frames, Datenmodule); Enter öffnet den Designer, Umschalt+Enter den Quelltext; mit Umschalt bzw. Befehl *IDE-Dialog Formulare* der IDE-Dialog (`unitSearch.replaceFormsDialog`) | an | Plugin (Registry `UnitSearchReplaceFormsDialog`) | nein | Kontrollkästchen | #786 |
| Units suchen | Eigenes Tastenkürzel für das Fenster (`unitSearch.key`) | keins | Plugin (Registry `UnitSearchKey`) | nein | Tastenkürzel | #777 |
| Units suchen | Pfadanzeige: relativ zur Projektgruppe, in der Mitte gekürzt oder absolut (`unitSearch.pathStyle`) | relative | Plugin (Registry `UnitSearchPathStyle`) | nein | Auswahlliste | #777 |
| Units suchen | Gruppierung: Projekt, Ordner oder flach (`unitSearch.groupBy`) | project | Plugin (Registry `UnitSearchGroupBy`) | nein | Auswahlliste | #777 |
| Units suchen | Eingeklappte Gruppen je Projektgruppe merken (`unitSearch.rememberCollapsed`) | an | Plugin (Registry `UnitSearchRememberCollapsed`) | nein | Kontrollkästchen | #777 |
| Units suchen | Chipzeile Herkunft und Art (`unitSearch.filters`) | an | Plugin (Registry `UnitSearchFilters`) | nein | Kontrollkästchen | #777 |
| Units suchen | Vorgewählte Herkunft ohne gemerkte Wahl: Projektgruppe, aktives Projekt, Suchpfad, Bibliothek (`unitSearch.defaultScope`) | group | Plugin (Registry `UnitSearchDefaultScope`) | nein | Auswahlliste | #777 |
| Units suchen | Tippsyntax `p:` und `t:` im Suchfeld (`unitSearch.filterSyntax`) | an | Plugin (Registry `UnitSearchFilterSyntax`) | nein | Kontrollkästchen | #777 |
| Units suchen | Auch nach der Caption von Formularen suchen (`unitSearch.formCaptions`) | an | Plugin (Registry `UnitSearchFormCaptions`) | nein | Kontrollkästchen | #1310 |
| Units suchen | Vorschau rechts, F4 schaltet um (`unitSearch.preview`) | an | Plugin (Registry `UnitSearchPreview`) | nein | Kontrollkästchen | #777 |
| Units suchen | Formularskizze in der Vorschau (`unitSearch.preview.form`) | an | Plugin (Registry `UnitSearchPreviewForm`) | nein | Kontrollkästchen | #777 |
| Units suchen | „Verwendet von“ in der Vorschau (`unitSearch.preview.usedBy`) | an | Plugin (Registry `UnitSearchPreviewUsedBy`) | nein | Kontrollkästchen | #777 |
| Units suchen | Abschnitte der Vorschau einklappen, wenn sie nicht passen (`unitSearch.preview.autoCollapse`) | an | Plugin (Registry `UnitSearchPreviewAutoCollapse`) | nein | Kontrollkästchen | #876 |
| Units suchen | Häkchen und Mehrfachauswahl (`unitSearch.multiSelect`) | an | Plugin (Registry `UnitSearchMultiSelect`) | nein | Kontrollkästchen | #777 |
| Units suchen | Aktionsleiste (`unitSearch.actions`) | an | Plugin (Registry `UnitSearchActions`) | nein | Kontrollkästchen | #777 |
| Units suchen | Aktion „In uses aufnehmen“ (`unitSearch.actions.addUses`) | an | Plugin (Registry `UnitSearchActionsAddUses`) | nein | Kontrollkästchen | #777 |
| Willkommensseite | Atlas-Willkommensseite auf der Willkommensseite der IDE und im andockbaren Fenster „Atlas-Start“ (*Ansicht › Atlas-Start*, Atlas-Menü, *Atlas.WelcomeStart* in der Palette; der Desktop der IDE stellt es wieder her) (`welcomePage.enabled`, Schnellschalter), Atlas-Bereiche auf der Willkommensseite der IDE (`welcomePage.ideWelcomePage`, unabhängig vom Fenster; aus = Bereiche weg und Layout der IDE wiederhergestellt), Atlas-Layout dort (`welcomePage.layout`: off = einzelne Bereiche, atlas = ein Bereich „Atlas“ oben über alle Spalten; Befehle *Atlas-Layout anwenden* und *Atlas-Layout zurücksetzen*), Fenster „Atlas-Start“ beim Start der IDE öffnen (`welcomePage.openOnStart`), öffnen, sobald das letzte Projekt bzw. die Projektgruppe geschlossen ist (`welcomePage.openWhenNoProject`; nicht beim Beenden der IDE), Kopf mit Symbol und Version (`welcomePage.header`), Grußzeile (`welcomePage.greeting`), Suchfeld im Kopf (`welcomePage.search`), Gruppe „Symbole“ darin (`welcomePage.search.symbols`, braucht laufenden Server), Taste für das Suchfeld (`welcomePage.search.key`, auf der sichtbaren Willkommensseite der IDE bzw. bei Fokus im Fenster „Atlas-Start“), Karte „Neu in Atlas“ (`welcomePage.whatsNew`: off = nie, afterUpdate = einmalig nach einem Update, always = immer), Bereich „Weiterarbeiten“ mit den letzten Arbeitsständen (Reiter, zuletzt bearbeitete Datei und Methode, „Fortsetzen“ öffnet Projekt und Reiter und setzt den Cursor an die letzte Änderung; *Atlas.Continue* in der Palette) (`welcomePage.continue`; aus = kein Bereich, nichts wird mitgeschrieben), höchstens so viele Arbeitsstände (`welcomePage.continue.count`, 1–20), „Neu seit deinem letzten Öffnen“ mit eingehenden Commits zu den eigenen Dateien aus dem lokalen Stand der Remote-Branches (`welcomePage.continue.incoming`), vorher abrufen (`welcomePage.continue.fetch`: fetch im Hintergrund, 5 s, ohne Rückfrage nach Zugangsdaten), Reiter „Issues“ mit dem Arbeitsstand je aktivem Issue (gemerkt beim Wechsel des aktiven Issues, bei „Beenden“ und beim Schließen; nur offene Issues; „Fortsetzen“ wechselt nach Rückfrage auf den Branch des Issues; nur mit dem Modul Issue-Tracker) (`welcomePage.continue.issues`), höchstens so viele Arbeitsstände je Issue (`welcomePage.continue.issues.count`, 1–30), Reiter „Gemerkt“ mit Notizen, Lesezeichen und Favoriten aller Projekte (`welcomePage.saved`), Bereich „Projekte“ mit Zustand je Projekt (`welcomePage.projectStatus`), höchstens so viele Projekte (`welcomePage.maxProjects`, 1–30), Branch und Änderungen frisch abfragen (`welcomePage.refreshVcs`), Bereich „Projektverlauf“ mit einer Linie je Reihe über die letzten Builds des in „Projekte“ gewählten (sonst obersten) Projekts, letzter Wert, Vorwert, Lücke für unbekannte Werte, Klick auf einen Punkt zeigt Build, Datum, Branch und Commit; Klick auf eine Projektzeile wählt sie dann, Doppelklick öffnet (`welcomePage.trends`; aus = kein Bereich, keine neuen Messpunkte, Klick öffnet wieder), gespeicherte und gezeigte Builds je Projekt (`welcomePage.trends.points`, 2–100), gezeigte Reihen (`welcomePage.trends.series`: Liste aus warnings, ruleHits, todos, duration, methodLength), Bereich „Nicht gesichert“ mit nicht Committetem, nicht Gepushtem und Stashes je Projekt (`welcomePage.unsaved`), erst ab so vielen Stunden zeigen (`welcomePage.unsaved.minAgeHours`, 0–8760), gelb ab (`welcomePage.unsaved.warnHours`, 0–8760), rot ab (`welcomePage.unsaved.alertHours`, 0–8760, nie unter warnHours), Bereich ausblenden, wenn alles gesichert ist (`welcomePage.unsaved.hideWhenClean`; sonst Zeile „Alles gesichert“), Zustandskachel „Atlas“ mit Server, Version, Index, Einrichtung und Diagnosemodus (`welcomePage.statusTile`), Kachel nur bei einer gelben oder roten Zeile (`welcomePage.statusTile.onlyProblems`), Karte „Atlas entdecken“ mit einem Tipp je Start aus `tips.json` der Installation, Bild, tatsächlichem Kürzel und „Noch nie benutzt“/„Zuletzt vor 3 Wochen“, Knöpfe „Ausprobieren“, „Nächster Tipp“, „Nicht mehr zeigen“ (`welcomePage.discover`; zuerst eingeschaltete, nie benutzte Funktionen, dann lange nicht benutzte; abgeschaltete nie), Nutzung je Befehl lokal zählen (`tips.usageTracking`; aus = Tipps der Reihe nach, es wird nichts gezählt), Knöpfe „Zählung zurücksetzen“ und „Gesperrte Tipps wieder zeigen“, Bereich „Hilfe und Rückmeldung“ mit „Atlas-Doku“ (lokale HTML-Doku `Doku\index.html` der Installation, sonst die Doku-Seite des Repositorys), „Tastenkürzel“ (Übersicht aus #520, ausgegraut mit `keys.overview` aus) und „Problem melden …“ (Dialog: Kurzbeschreibung, Häkchen für Logs, Versionen, Einstellungen ohne Pfade und letzte Diagnosedaten, Vorschau jeder Datei, „ZIP anlegen“ schreibt `Atlas-Diagnose-<Datum>.zip` und zeigt sie im Explorer, „Issue-Seite öffnen“ legt die Vorlage in die Zwischenablage und öffnet die Seite im Browser; Atlas sendet nichts) (`welcomePage.help`), Ziel für „Issue-Seite öffnen“ (`welcomePage.help.reportUrl`, nur http:// oder https://, sonst die Vorgabe), Ordner für das Diagnosepaket (`welcomePage.help.reportFolder`, leer = Desktop), Karte „<Projekt> für Atlas einrichten“ für das aktive bzw. zuletzt geöffnete Projekt mit den Schritten atlas.json anlegen (Vorlage „Bestehendes Projekt“, „Neues Projekt, streng“ oder „Altprojekt mit Baseline“ aus dem Ordner `Vorlagen` der Installation, vorher gegen das Schema geprüft und gezeigt), Baseline erzeugen (#97) und Suchpfade und Defines prüfen (fehlende Units aus uses, Defines ohne Quelle; Klick öffnet die Projektoptionen), jeder Schritt nur auf Klick, „Für dieses Projekt nicht mehr fragen“ dauerhaft, *Atlas.ProjectSetup* in der Palette fragt wieder (`welcomePage.projectSetup`, Schnellschalter; aus = keine Karte, keine Knöpfe, kein Befehl), Knöpfe „Neu mit Atlas“ (Unit, Formular, Testklasse) öffnen das Erzeugen-Menü mit den Dateivorlagen und legen die Datei im aktuellen Projekt an (`welcomePage.newFromTemplate`), Bereich „Testergebnisse“ mit einer Zeile je Projekt aus dem letzten DUnitX-Lauf in der IDE (#69: Ampel, Marke „2 fehlgeschlagen“ bzw. „alle 57 ok“, bestanden, übersprungen, Dauer, Zeit), darunter die fehlgeschlagenen Tests des gewählten Projekts mit Meldung und Datei:Zeile, Doppelklick öffnet Projekt und Test, „Fehlgeschlagene erneut ausführen“ startet genau diese Tests, „Im Debugger“ den gewählten (#585) (`welcomePage.tests`), höchstens so viele Fehlschläge (`welcomePage.tests.maxFailures`, 1–50), Ergebnisse vom Build-Server (`welcomePage.tests.ci`; Server, Job und Multibranch aus dem Abschnitt `ci` der `.atlas`, bei Multibranch der Job des aktuellen Branches; REST des Anbieters, z. B. `…/lastCompletedBuild/api/json` und `…/testReport/api/json`; zweite Zeile „Jenkins #482 · 2 fehlgeschlagen · vor 40 Min. · main“, Server-Fehlschläge in derselben Liste mit Marke „Server“, „lokal grün, Server rot“ hervorgehoben, „Im Browser“ öffnet die Seite des Builds; abgefragt beim Anzeigen im Hintergrund mit 5 s Zeitgrenze; nicht erreichbar = letzter Stand mit „Stand vom …“, kein Dialog; aus = kein Netzzugriff, `.atlas` wird dafür nicht gelesen), Anbieter, wenn die `.atlas` keinen nennt (`welcomePage.tests.ci.provider`: jenkins, github, gitlab, teamcity; bei GitHub und GitLab ohne Abschnitt `ci` das Repository der Arbeitskopie), höchstens alle so viele Minuten je Job (`welcomePage.tests.ci.intervalMinutes`, 1–1440, auch nach einem Fehler und über einen Neustart hinweg), Hinweis in der Benachrichtigungszentrale, wenn ein neuer Build rot wird (`welcomePage.tests.ci.notify`, Quelle `buildServer`, mit „Im Browser“), Befehl „Zugang zum Build-Server hinterlegen …“ (*Atlas.CiLogin*, Schnellschalter; auch im Kontextmenü des Bereichs): Zugang für den Server aus der `.atlas` des aktiven Projekts im Anmeldespeicher von Windows (Ziel `Atlas:ci:<Server>`): Jenkins Benutzer und API-Token, TeamCity dasselbe oder nur ein Zugriffstoken, GitHub Actions (ohne eigenen Eintrag das Token des Issue-Trackers) und GitLab CI nur ein Token, verdeckt eingegeben, leer entfernt den Zugang; angemeldet wird nur über https und nur beim eingetragenen Server, Weiterleitungen nur auf denselben Rechner; Adresse, Job, Benutzer und Token kommen nie ins Protokoll, Schnellaktionen je Projekt in „Projekte“ und „Weiterarbeiten“: Knöpfe in der Zeile unter der Maus bzw. der Tastatur „Öffnen und bauen ▾“ (öffnet Projekt bzw. Gruppe wie die IDE und baut mit der zuletzt benutzten oder gewählten Konfiguration und Plattform, Release-Wächter #533 gilt), „Tests“ (baut das zugehörige DUnitX-Testprojekt und führt es aus, #69; Ergebnis auch in „Testergebnisse“), „Startprofil ▾“ (#575), „Pull“ bzw. bei SVN „Aktualisieren“ (nur vorwärts, gesperrt bei lokalen Änderungen: „Erst lokale Änderungen sichern“), „Ordner“ (Explorer) und „Konsole“; Fortschritt „baut … 12 s“ in der Zeile, Ergebnis als Marke; ohne Maus über Pfeiltasten, Enter, Alt+↓ und Kontextmenütaste (`welcomePage.quickActions`, Schnellschalter; aus = keine Knöpfe, die Tasten bleiben bei der IDE), gezeigte Knöpfe (`welcomePage.quickActions.items`: Liste aus build, tests, run, pull, folder, console), Programm für „Konsole“ im Projektordner (`welcomePage.quickActions.console`; ohne Windows-Terminal cmd.exe), Taste für „Öffnen und bauen“ (`welcomePage.quickActions.buildKey`) und für „Tests“ (`welcomePage.quickActions.testKey`), beide nur in einer Zeile mit Fokus, Bereich „Meine Issues · <Projekt>“ mit den mir zugewiesenen offenen Issues aus dem Tracker der `.atlas` des in „Projekte“ gewählten, sonst des aktiven Projekts (Abschnitt `tracker`; GitHub: Vorgabe-Abfrage `assignee:@me state:open`, Kennung `#123`, Labels und verknüpfter Pull Request mit CI-Ampel; YouTrack: Vorgabe `for: me #Unresolved`, Kennung `ATL-123`, Zustand, Priorität und Sprint), Klick auf die Kennung öffnet das Issue im Browser, abgefragt beim Anzeigen höchstens alle 10 Minuten im Hintergrund mit 5 s Zeitgrenze, nicht erreichbar = letzter Stand mit „Stand vom …“, kein Dialog; „Beginnen“ legt unter Git den Branch nach Muster von der Basis an und checkt ihn aus (vorhandener Branch: nur auschecken; bei lokalen Änderungen fragt Atlas vorher), unter SVN `svn copy ^/trunk ^/branches/<Name>` und `svn switch`, und öffnet danach das Projekt; das aktuelle Issue steht im Atlas-Statusfeld (Zeile `atlas.issue`, Klick beendet es nach Rückfrage) (`welcomePage.issues`, Schnellschalter; aus = kein Bereich, kein Netzzugriff); Tracker, Abfrage, Muster und Zugang stehen seit #1280 auf der Seite Issue-Tracker („Tracker-Einstellungen …“), frei anordnen mit „Seite anpassen“ (Leiste unter dem Kopf, Kontextmenü der Bereiche, *Atlas.WelcomeCustomize* in der Palette): Griff zum Ziehen und Strg+Pfeiltasten, Breite und Auge je Bereich, „Bereich hinzufügen“, „Zurücksetzen“, Leiste „Ausgeblendet“, benannte Layouts mit Umschalter im Kopf; Ausblenden schaltet die Einstellung des Bereichs (`welcomePage.customLayout`, Schnellschalter; aus = kein Bearbeitungsmodus, festes Atlas-Layout), Spalten der Seite (`welcomePage.columns`, 1–3), aktives Layout (`welcomePage.activeLayout`, leer = Standard), Layouts mit Plätzen, Breiten, Spalten und Sichtbarkeit (`welcomePage.layouts`, JSON, leer = ein Layout „Standard“ wie das Atlas-Layout); Bereich „Sprint“ (`welcomePage.sprint`, #1277): aktueller Sprint des Boards aus #1272 (YouTrack-Agile-Board bzw. GitHub-Projekt mit Iterationen) mit Name, Zeitraum und „noch n Tage“ (Arbeitstage laut YouTrack, sonst Montag bis Freitag), „meine offen“, „meine erledigt“ und „Team übrig“ (Punkte des Schätzfeldes, sonst Anzahl) und Burndown; Klick auf „meine offen“/„meine erledigt“ filtert „Meine Issues“ („Gefiltert: … · alle zeigen“), „Team übrig“ und Diagramm öffnen das Board, der Titel das Board im Browser; ohne Tracker „Kein Board für dieses Projekt – zuordnen …“; lädt beim Anzeigen und mit „Meine Issues“ höchstens alle 10 Minuten, letzter Stand in `%LOCALAPPDATA%\Atlas\issues\<Tracker>-sprint.json` mit „Stand vom …“ ohne Netz; Kachel „Versionen“ (`welcomePage.versions`, #2453): je unveröffentlichter Version (YouTrack: Werte des Versionsfelds, `issues.projects[].versionField`; GitHub: offene Meilensteine) Name, Release-Datum, Balken erledigt/offen/blockiert und Zahlen, früheste zuerst; Klick zeigt die offenen Issues in „Meine Issues“; „… als veröffentlicht markieren …“ bzw. „Meilenstein … schließen …“ und „… offene Issues verschieben …“ schreiben erst nach Rückfrage; lädt beim Anzeigen und mit „Meine Issues“ höchstens alle 10 Minuten, letzter Stand in `%LOCALAPPDATA%\Atlas\issues\<Tracker>-versions.json`; derselbe Abschnitt steht im Fenster „Atlas-Board“ und hängt nicht an diesem Schalter | an, aus, an, an, an, an, an, Strg+E, afterUpdate, an, 5, an, aus, an, an, 8, an, an, 30, alle fünf, an, 0, 24, 72, aus, an, aus, an, an, an, Issue-Seite des Atlas-Repositorys, Desktop, an, an, an, 5, aus, jenkins, 10, an, an, an, alle sechs, wt.exe, Strg+B, Strg+T, aus, an, 2, Standard, leer, an, an | Plugin (Registry `WelcomePage`, `WelcomePageIdePage`, `WelcomePageLayout`, `WelcomePageOpenOnStart`, `WelcomePageOpenWhenNoProject`, `WelcomePageHeader`, `WelcomePageGreeting`, `WelcomePageSearch`, `WelcomePageSearchSymbols`, `WelcomePageSearchKey`, `WelcomePageWhatsNew`, `WelcomePageContinue`, `WelcomePageContinueCount`, `WelcomePageContinueIncoming`, `WelcomePageContinueFetch`, `WelcomePageSaved`, `WelcomePageProjectStatus`, `WelcomePageMaxProjects`, `WelcomePageRefreshVcs`, `WelcomePageTrends`, `WelcomePageTrendsPoints`, `WelcomePageTrendsSeries`, `WelcomePageUnsaved`, `WelcomePageUnsavedMinAgeHours`, `WelcomePageUnsavedWarnHours`, `WelcomePageUnsavedAlertHours`, `WelcomePageUnsavedHideWhenClean`, `WelcomePageStatusTile`, `WelcomePageStatusTileOnlyProblems`, `WelcomePageDiscover`, `TipsUsageTracking`, `WelcomePageHelp`, `WelcomePageHelpReportUrl`, `WelcomePageHelpReportFolder`, `WelcomePageProjectSetup`, `WelcomePageNewFromTemplate`, `WelcomePageTests`, `WelcomePageTestsMaxFailures`, `WelcomePageTestsCi`, `WelcomePageTestsCiProvider`, `WelcomePageTestsCiIntervalMinutes`, `WelcomePageTestsCiNotify`, `CiLogin`, `WelcomePageQuickActions`, `WelcomePageQuickActionsItems`, `WelcomePageQuickActionsConsole`, `WelcomePageQuickActionsBuildKey`, `WelcomePageQuickActionsTestKey`, `WelcomePageIssues`, `WelcomePageSprint`, `WelcomePageVersions`, `WelcomePageCustomLayout`, `WelcomePageColumns`, `WelcomePageActiveLayout`, `WelcomePageLayouts`; gesehene Version in `WhatsNewSeen`); Zählung je Befehl (nur Kennung, Zähler, Datum, nichts wird versendet) in `%LOCALAPPDATA%\Atlas\usage.json`, gesperrte und zuletzt gezeigter Tipp im Abschnitt `discover` von `%LOCALAPPDATA%\Atlas\shortcut-tips.json`; eine Sicherung `%LOCALAPPDATA%\Atlas\welcomepage-layout-backup.json` früherer Fassungen schreibt Atlas beim Start einmal zurück und löscht sie, sonst nimmt es seine Bereiche aus dem Layout der IDE (Marke `welcomepage-layout-pending`, bis die IDE den Stand übernommen hat), Projektzustand (auch Abschnitte `unsaved`, `continue`, `trends`, `setup`, `tests`, `ci` und `issues`, die beiden letzten mit letztem Stand, Zeit des letzten Versuchs und Fehlerart, ohne Zugang; `issues` auch mit aktuellem Issue und Zustimmung zum Git-Hook) in `%LOCALAPPDATA%\Atlas\projects\<Schlüssel>.json`, letzter Index-Stand der Kachel („Stand vom …“) in `%LOCALAPPDATA%\Atlas\index-state.json` | nein | Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Tastenfeld, Auswahl, Kontrollkästchen, Zahl (1–20), Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Zahl (1–30), Kontrollkästchen, Kontrollkästchen, Zahl (2–100), fünf Kontrollkästchen, Kontrollkästchen, Zahl (0–8760), Zahl (0–8760), Zahl (0–8760), Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Knopf, Knopf, Kontrollkästchen, Textfeld, Textfeld mit „…“, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Zahl (1–50), Kontrollkästchen, Auswahl, Zahl (1–1440), Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, sechs Kontrollkästchen, Textfeld, Tastenfeld, Tastenfeld, Kontrollkästchen, Kontrollkästchen, Zahl (1–3), Auswahl mit „Neu …“, „Umbenennen …“ und „Löschen“, Bearbeitungsmodus der Seite, Kontrollkästchen, Kontrollkästchen | #753, #761, #1114, #760, #756, #755, #592, #758, #762, #754, #757, #766, #759, #763, #764, #765, #767, #1277, #2453 |
| Willkommensseite | Eigene Kacheln (#3807): auf der Atlas-Willkommensseite selbst angelegte Kacheln zeigen (`welcomePage.widgets.enabled`, Schnellschalter): Treffer einer benannten Abfrage oder gespeicherten Suche, Notiz in Markdown mit abhakbaren Kästchen, Knöpfe für Weblinks (nur http und https) und Atlas-Befehle, Zahlen des aktiven Projekts; höchstens 12, aus = keine eigene Kachel und kein Netzzugriff. Persönliche Kacheln stehen in `welcomePage.widgets.items`, gemeinsame in der `.atlas` unter `welcomeTiles` (in den Optionen nur lesbar, „Kopieren“ legt eine persönliche an); welche davon ausgeblendet sind, steht in `welcomePage.widgets.hidden` | an, leer, leer | Plugin (Registry `WelcomePageWidgets`, `WelcomePageWidgetsItems`, `WelcomePageWidgetsHidden`); gemeinsame in der `.atlas`; letzter Stand der Abfragen in `%LOCALAPPDATA%\Atlas\welcome` | nein | Kontrollkästchen, Tabelle mit „Neu ▾“, „Bearbeiten …“, „Kopieren“, „Entfernen“, „Hoch“, „Runter“ und Dialog „Kachel bearbeiten“, Häkchen in der Tabelle | #3807 |
| Issue-Tracker | Anbieter (`issues.tracker`: leer = aus der `.atlas`, github, youtrack), „Beginnen“ (`issues.start`: branch, remember = nur Kennung merken), Branch-Muster (`issues.branchPattern` mit `{kennung}`, `{nummer}` und `{kurztitel}` = erste drei Wörter, klein, Umlaute ersetzt, mit Bindestrichen; leer = `feature/{kennung}-{kurztitel}`, unter SVN `{kennung}-{kurztitel}`), Basis (`issues.branchBase`, leer = main, sonst master; SVN trunk), Präfix für Commit-Nachrichten, solange ein Issue aktuell ist (`issues.commitPattern`, leer = aus; im Commit-Dialog der IDE und nach einmaliger Zustimmung je Projekt über den Git-Hook `prepare-commit-msg`, der den Präfix aus `.git/atlas-commit-prefix` liest; einen fremden Hook ändert Atlas nie), Befehl „Zugang zum Issue-Tracker hinterlegen …“ (`issues.login`, *Atlas.TrackerLogin*, Schnellschalter; auch im Kontextmenü des Bereichs): Token für den Tracker aus der `.atlas` des aktiven Projekts im Anmeldespeicher von Windows (Ziel `Atlas:tracker:<Server>`), verdeckt eingegeben, leer entfernt es; gesendet als „Authorization: Bearer“ nur über https an den Tracker; Adresse, Projekt, Kennungen, Titel und Token kommen nie ins Protokoll; Tabelle „Verbindungen“ (`issues.connections`, #1260): mehrere persönliche Tracker je Name, Anbieter und https-Adresse in settings.json, Token je Server im Anmeldespeicher mit Zustand (fehlt, gespeichert, geprüft, abgelehnt, nicht erreichbar) und „Prüfen“ gegen den angemeldeten Benutzer; Verbindungen aus der `.atlas` erscheinen schreibgeschützt; Tabelle „Projekte“ (`issues.projects`, #1261): Delphi-Projekte ohne `tracker` in der `.atlas` persönlich einem Tracker-Projekt zuordnen („Gilt für“ = `.dproj`, `.groupproj` oder Ordner, Verbindung, Tracker-Projekt); es gilt die `.atlas`, sonst die Zeile für genau diese `.dproj`, sonst die für die geöffnete `.groupproj`, sonst der längste passende Ordner (Pfade ohne Groß-/Kleinschreibung, auch UNC); „Aktuelles Projekt hinzufügen“, „Hinzufügen …“, Entfernen; ohne Zuordnung bietet „Meine Issues“ „zuordnen …“ an; „Versionsfeld“ je Zeile (`versionField`, nur YouTrack) nennt das Feld der Kachel „Versionen“, leer = automatisch („Fix versions“ bzw. „Beheben in“, sonst das einzige Versionsfeld); Tabelle „Abfragen“ (`issues.queries`, #1262): benannte Abfragen (Name, Abfrage, Verbindung, Tracker-Projekt; leere Verbindung bzw. leeres Projekt = alle), in „Meine Issues“ nur die zur aufgelösten Verbindung und zum Projekt passenden; ohne passende gilt „Mir zugewiesen“ mit der Vorgabe des Anbieters; die frühere Einstellung `issues.query` übernimmt Atlas als Abfrage „Standard“ vorn (eine Zeile im Protokoll); Klappliste der Abfragen im Kopf von „Meine Issues“ mit Treffern je Abfrage, Auswahl je Projekt gemerkt, „Abfragen bearbeiten …“ öffnet diese Seite, Zeile „Abfrage: …“ unter der Liste (`issues.queryPicker`; aus = erste passende Abfrage, keine Klappliste); „Bearbeiten …“ bzw. Doppelklick öffnet den Dialog „Abfrage bearbeiten“ (#1263) mit Vorlagen (YouTrack auf Deutsch und Englisch: Mir zugewiesen, Aktueller Sprint, Von mir erstellt, Kürzlich geändert, Beobachtet, Erwähnt; GitHub mit englischen Suchbegriffen) und „Testen“: einmal an den Tracker (5 s), Ergebnis „N Issues gefunden“ mit den ersten Kennungen oder die Ursache (kein Token, abgelehnt, Projekt unbekannt, Abfrage abgelehnt mit der Meldung des Trackers, Antwort nicht lesbar, nicht erreichbar) samt gesendeter Abfrage ohne Token, bei leerer Liste und deutscher Oberfläche der Tipp auf die deutsche Vorlage; „Prüfen“ erkennt die Sprache der YouTrack-Oberfläche (`language` an der Verbindung), die Vorgabe „Mir zugewiesen“ folgt ihr; Befehl „Issue anlegen …“ (`issues.create`, #1268; *Atlas.CreateIssue* in Palette und Editor-Kontextmenü, Taste `keys.createIssue` ohne Vorgabe auf dem Reiter *Befehle*; im Fenster „Atlas-Prüfung“ „Für diesen Befund ein Issue anlegen …“, mehrere markierte Befunde ergeben ein Issue mit Liste): Titel aus der ersten Zeile der Auswahl bzw. dem TODO unter dem Cursor, Beschreibung mit Unit, Zeile, Methode, Branch und Commit, Codeausschnitt (Auswahl bzw. ±5 Zeilen) als eigenes Häkchen (`issues.create.includeCode`, Vorgabe an), bei GitHub die Issue-Vorlagen aus `.github/ISSUE_TEMPLATE` als Klappliste „Vorlage“ mit Formularfeldern, Pflichtfeldern, Präfix, Labels, Zuständigen, Typ und Projekten der Vorlage (`issues.create.templates`, #2137), Vorbelegung der Vorlagenfelder (`issues.github.templateFields`, Feld-ID=Wert mit `{version}`, `{ide}`, `{code}`, `{finding}`, `{log}`; `tracker.templateFields` der `.atlas` geht vor), Meilenstein, Typ und Issue-Felder nur, wenn das Repository sie hat, „Im Browser fortsetzen“ öffnet das Formular von GitHub mit den Werten, Tracker aus der Zuordnung bzw. `.atlas` mit Klappliste der übrigen Verbindungen, Typ, Priorität und Zuständig mit Listen vom Tracker, „mir zuweisen“, „gleich beginnen“; angelegt wird nur mit „Anlegen“, die Suche nach ähnlichen Issues (`issues.create.duplicates`) sendet vorher Begriffe an den gewählten Tracker; danach `// TODO ATL-130: …` (auch `{ TODO … }`, `(* TODO … *)`) bzw. auf Nachfrage `// ATL-130`, Kennung in der Zwischenablage, Benachrichtigung mit „Im Browser öffnen“; ein Fehler (z. B. 403) lässt den Code unverändert; Einstellungen unter `issues.*` (bis #1280 `welcomePage.issues.*`; gespeicherte Werte übernimmt Atlas beim ersten Start, eine Zeile je Übernahme im Protokoll); Issue-Vorschau (`issues.preview`, #1264, Schnellschalter): Klick auf ein Issue in „Meine Issues“ bzw. Befehl *Atlas.IssueShow* zeigt es im Dockfenster „Atlas-Issue“ mit Beschreibung (Markdown wie im Hover), Feldern, Anhängen, verknüpften Issues und Verlauf, Strg+Klick öffnet den Browser; Bilder und Anhänge nur vom Server des Tokens, Zwischenspeicher 7 Tage in `%LOCALAPPDATA%\Atlas\issues`; Kommentare laden (`issues.preview.comments`); Issue-Kennungen im Code (`issues.codeLinks`, #1265, Schnellschalter): `ATL-123`, `#42` und `owner/repo#42` in Kommentaren (in Literalen nur mit dem Commit-Präfix) gepunktet unterstrichen, Hover mit Titel, Zustand, Zuständig und Aktualisiert aus dem Zwischenspeicher der Vorschau (erst der Hover fragt den Tracker), Strg+Klick öffnet die Vorschau, Strg+Umschalt+Klick den Browser, Rechtsklick „Issue anzeigen“, „Im Browser öffnen“, „Kennung kopieren“, „Beginnen“, Issues in der Zeilenhistorie (`issues.blameLinks`, #1275, Schnellschalter): Kennungen aus der Commit-Nachricht hinter der Zeit der Zeilenhistorie („anna, vor 3 Mon. · ATL-97 · Betreff“; ganze Nachrichten lädt Atlas nach jedem blame im Hintergrund), Hover mit Titel und Zustand je Kennung aus dem Zwischenspeicher der Vorschau (sonst im Hintergrund geladen) und dem Link „Issues zu dieser Methode (n)“, Strg+Klick öffnet die Vorschau, Strg+Umschalt+Klick den Browser, Rechtsklick „Issue anzeigen“, „Im Browser öffnen“, „Kennung kopieren“, „Issues zu dieser Methode“; Befehl *Atlas.BlameIssues* „Issues zu dieser Methode“ (außerhalb einer Methode: Unit) listet im Ergebnisfenster je Issue Titel, Zustand, Zeit des letzten Commits und Anzahl der Commits (Git `log -L`, SVN `log --diff` rückwärts verfolgt), Klick öffnet die Vorschau, Doppelklick zeigt den Commit; höchstens durchsuchte Revisionen (`issues.blameLinks.maxRevisions`, 1–5000); Offene Issues zu einer Unit (`issues.mentions`, #2139, Schnellschalter, Vorgabe aus): Leiste über dem Editor, wenn offene Issues die Unit, eine Klasse, Methode oder Zeile nennen, Marken hinter den Köpfen genannter Klassen und Methoden, Befehl *Atlas.IssueMentions* „Offene Issues zu dieser Unit“ mit den Stellen im Ergebnisfenster; auch Kommentare (`issues.mentions.comments`), Genauigkeit der Marken (`issues.mentions.minimumKind`: unit, symbol, line); geholt höchstens stündlich im Hintergrund; Tracker beim Beginnen und Beenden nachführen (`issues.syncState`, #1266, Schnellschalter; aus = „Beginnen“ und „Beenden“ ändern im Tracker nichts): „Beginnen“ setzt nach dem Branch den Zustand (`issues.startState`, leer = nicht ändern; GitHub: Label), weist mir zu (`issues.assignOnStart`) und kommentiert (`issues.startComment`, leer = kein Kommentar), Ergebnis als Zeile in der Meldungsansicht, ein Fehler lässt den Branch stehen; „Beenden“ (Statusfeld, Kontextmenü, Knopf der Vorschau) zeigt den Dialog „ATL-123 beenden“ mit Zielzustand aus `issues.endStates` und „Zustand nicht ändern“, Kommentar aus `issues.endComment` (die unveränderte Vorgabe folgt der Sprache der IDE) mit `{branch}`, `{commits}`, `{pr}`, `{time}`, `{kennung}` (`\n` = neue Zeile) und „Zuständigkeit übergeben an …“; geschrieben wird in der Reihenfolge der Workflow-Regeln: Zeit (`issues.endTime`, #2123: erfasste Zeit mit Dauer und Arbeitstyp), Felder (`issues.endFields`, mit Komma getrennt, je Verbindung `endFields`, Werte vom Tracker; nur YouTrack), Kommentar, zuletzt Zustand bzw. Übergang; die Zeile über den Knöpfen zeigt die Schritte mit ✓/✗, Geschriebenes wird beim erneuten Senden übersprungen, nennt die Ablehnung ein Feld, wird es markiert oder mit „Feld hinzufügen“ angeboten; ohne „Senden“ wird nichts geschrieben, Fehler (403, 400) zeigt der Dialog mit dem Text des Trackers; in der Vorschau „Kommentar schreiben …“ (Markdown, Strg+Enter sendet); YouTrack über `POST /api/commands` mit Zustandsfeld (`issues.stateField`) und Benutzerfeld (`issues.assigneeField`), GitHub über Kommentar und PATCH (Labels, Zuständige, „Erledigt“ schließt); Zustandsfeld, Benutzerfeld, Zustand beim Beginnen und Zielzustände je Verbindung in `issues.connections` (`stateField`, `assigneeField`, `startState`, `endStates`, `endFields`), sonst die globalen Werte; Klapplisten „Werte vom Tracker laden“; Zeit je Issue erfassen (`issues.timeTracking`, #1267, Schnellschalter, aus = weder Anzeige noch Datei noch Dialog): die Uhr läuft, solange ein Issue aktuell und die IDE aktiv ist (Eingabe, Debugger-Lauf), Leerlauf über `issues.idleMinutes` hält sie an und wird nicht gezählt; Statusfeld „ATL-123 · 1:25“ mit Pause/Weiter, Zurücksetzen, Korrigieren; Speicher je Issue und Tag in `%LOCALAPPDATA%\Atlas\time.json` (Dateisperre, mehrere IDEs zählen nicht doppelt); beim Beenden bzw. Wechsel „… buchen?“ mit Dauer (gerundet auf `issues.timeRounding` Minuten), Arbeitstyp und Beschreibung, Knöpfe Buchen, Später, Verwerfen; YouTrack als Work Item, GitHub optional als Kommentar „Aufwand: …“; Befehl *Offene Zeitbuchungen …*, mit YouTrack dort auch der Reiter „Diese Woche“ (`issues.timeWeek`, #2441): gebuchte Zeit je Issue, Arbeitstyp und Tag, geladen erst beim Öffnen und nicht gespeichert; Checklisten in der Vorschau (`issues.preview.checklists`, #1273): Aufgabenlisten der Beschreibung (`- [ ]`, `* [x]`, `1. [ ]`, auch eingerückt, nicht in Codeblöcken) als Häkchen mit „3/5“ im Kopf; Abhaken lädt die aktuelle Beschreibung, prüft die Zeile (Text und Position), ändert nur `[ ]`/`[x]` und schreibt zurück (YouTrack `POST /api/issues/<Kennung>`, GitHub `PATCH …/issues/<n>`), wurde sie inzwischen geändert, schreibt Atlas nichts und lädt neu; „Punkt hinzufügen …“ hängt `- [ ] Text` an; ohne Schreibrecht nur lesend, Checklisten in Kommentaren nur lesend; aus = Liste als Text; Fortschritt des aktuellen Issues im Statusfeld (`issues.checklistStatus`, Zeile `atlas.issue.checklist` „ATL-131 · 3/5“, Klick öffnet die Vorschau an der Liste, ohne Checkliste keine Zeile); Zustand des aktuellen Issues im Statusfeld (`issues.statusState`, #2124: „ATL-2052 · In Bearbeitung · 1:25“, lange Namen gekürzt; Klick zeigt die beim Öffnen frisch gelesenen erlaubten Übergänge bzw. ohne Zustandsmaschine die Werte des Zustandsfeldes, „Mit Kommentar …“, „Beenden …“ und die Einträge der Zeiterfassung; dieselben Übergänge in der Befehlspalette als „ATL-2052: Zur Prüfung geben“; Ergebnis als Zeile in der Meldungsansicht; braucht `issues.syncState`); laufender Sprint beim Beginnen (`issues.sprintOnStart`, #2128: ask = fragen „In den laufenden Sprint 47 (bis 19.11.) aufnehmen?“ mit „Aufnehmen und beginnen“, „Ohne Sprint beginnen“ und „Nicht mehr fragen“, always, never; nur YouTrack-Agile-Boards, maßgeblich ist der letzte Stand von Board bzw. Sprint-Kachel); Verknüpfungen als Baum (`issues.preview.links`, #1279): hängt ab von, blockiert, Unteraufgaben mit Fortschritt (2/3), übergeordnet, Duplikate, „bezieht sich auf“ und Erwähnungen eingeklappt, je Zeile Symbol (offen, erledigt, blockiert), Kennung, Titel und Zustand, dazu „Unteraufgabe anlegen …“ und „Verknüpfen …“ (YouTrack und GitHub; aus: flache Liste); Warnung beim „Beginnen“, solange ein „hängt ab von“-Issue offen ist (`issues.warnBlocked`); Board (`issues.board`, #1272, *Atlas.Board*, Ansicht › Atlas › Board): Dockfenster „Atlas-Board“ mit den Spalten des Agile-Boards (YouTrack, Board und Sprint wählbar, „aktueller Sprint“ vorgewählt) bzw. des GitHub-Projekts (Status-Feld, Iterationen als Sprints; ohne Projekt oder ohne Berechtigung `read:project` Offen/Geschlossen mit Hinweis), Karten mit Kennung, Titel, Kürzel des Zuständigen, Prioritätsstreifen, Checklisten-Fortschritt und Schloss; „Nur meine“/„Alle“ (`issues.board.onlyMine` = Filter beim Öffnen), Suche, Aktualisieren; Ziehen in eine andere Spalte fragt nach (`issues.board.confirmMove`, „Nicht mehr fragen“ schaltet ab) mit optionalem Kommentar und schreibt über dieselben Wege wie „Beenden“ (YouTrack `POST /api/commands`, GitHub `updateProjectV2ItemFieldValue` bzw. Schließen/Öffnen), bei Fehler springt die Karte zurück; Doppelklick öffnet die Vorschau, Kontextmenü Beginnen, Im Browser öffnen, Mir zuweisen; das aktuelle Issue ist hervorgehoben; schmal (unter 360 Pixel) als Liste nach Spalten gruppiert; letzter Stand in `%LOCALAPPDATA%\Atlas\issues\<Tracker>-board.json`, offline mit Hinweis; Sprint-Kachel (#1277): Burndown mit Ist-Linie, gestrichelter Ideallinie, Marke „heute“ und Tooltip je Tag (`issues.sprint.burndown`), bei YouTrack aus dem Burndown-Bericht des Sprints (`issues.sprint.report`, #2441; nur gelesen, der Tooltip nennt ihn; ohne lesbaren Bericht die eigene Rechnung aus den Karten), Vergleich mit dem vorherigen Sprint (blasse Linie auf Sprinttage normiert, „erledigt 5 · Vorsprint 4 am selben Tag ▲1“) und Velocity der letzten drei Sprints als Balken (`issues.sprint.compare`; aus = kein früherer Sprint wird gefragt; abgeschlossene Sprints einmal gefragt und als `<Tracker>-sprint-<Board>-<Sprint>.json` zwischengespeichert); Issues in der Befehlspalette suchen (`issues.paletteSearch`, #1270): `#Text` bzw. `ATL-Text` sucht im Tracker, `#42` bzw. `ATL-12` liest das Issue direkt, ein leeres `#` zeigt die zuletzt geöffneten ohne Netzabfrage; Enter Vorschau, Strg+Enter Beginnen, Umschalt+Enter Browser, Strg+C Kennung kopieren; Kommentar-Editor (`issues.commentEditor`, #1278) in der Vorschau und im Beenden-Dialog: „@“ schlägt Benutzer des Trackers vor (YouTrack Login und Name, GitHub zuweisbare Benutzer), „#“ bzw. `ATL-` Issues; Pfeile, Enter oder Tab, Esc; Strg+B fett, Strg+I kursiv, Strg+Umschalt+K Code-Block, „Vorschau“ mit dem Renderer der Issue-Vorschau; Entwürfe je Tracker, Issue und Feld in `%LOCALAPPDATA%\Atlas\issues\drafts.json` (2 s nach der letzten Änderung und beim Schließen, nach dem Senden gelöscht); aus = einfaches Textfeld; Tabelle „Textbausteine“ (`issues.commentSnippets`, Name und Text mit `{issue}`, `{branch}`, `{commit}`, `{version}`), einzufügen mit Strg+Leer oder „Textbaustein ▾“; die unveränderten Vorgaben folgen der Sprache der IDE (#1458); Reiter „Entwicklung“ mit Branches und Commits zur Kennung, Pull Requests mit CI-Ampel bzw. verknüpften Änderungen und geänderten Units, gesucht erst beim Öffnen des Reiters (`issues.preview.development`); Feldleiste mit allen Feldern des Issues (YouTrack: eigene Felder, Boards und Projekt; GitHub: Zuständige, Labels und Meilenstein), jeder Wert per Klick änderbar und sofort geschrieben (`issues.preview.fields`), ohne die Felder aus `issues.preview.hiddenFields` (Namen, mit Komma getrennt); Reiter „Verlauf“ mit den Änderungen an Feldern, Verknüpfungen, Anhängen, Sprints und Kommentaren, gelesen erst beim Öffnen des Reiters (`issues.preview.history`); Bilder der Personen in Vorschau, Board, „Meine Issues“, Personensuche und Meldungen, ohne Bild ein Kreis mit Initialen (`issues.avatars`); Stimmen und Reaktionen in der Vorschau, per Klick gesetzt oder zurückgenommen (`issues.reactions`); Meldungen zu meinen Issues (`issues.notify`, #1271, Schnellschalter): jede Verbindung (Tracker der `.atlas` und `issues.connections`) wird im Hintergrund nach Änderungen gefragt (YouTrack: geänderte Issues und ihre Aktivitäten, GitHub: `/notifications` bedingt mit If-Modified-Since), neue Kommentare anderer, Zuweisungen und Zustandswechsel erscheinen je Issue zusammengefasst in der Benachrichtigungszentrale (Quelle „Issues“, einblenden, nur sammeln oder aus wie andere Quellen), „Öffnen“ zeigt das Issue in „Atlas-Issue“ am ersten neuen Kommentar, betroffene Issues tragen in „Meine Issues“ einen Punkt, bis sie geöffnet wurden; eigene Änderungen meldet Atlas nicht, beim ersten Einschalten gilt „jetzt“; nur bei aktiver IDE (minimiert oder 30 min ohne Eingabe setzt aus, danach einmal nachgeholt), zusätzlich beim Öffnen von „Meine Issues“; ein Fehler (Token abgelehnt, nicht erreichbar) kommt einmal, bis zum nächsten Erfolg nicht wieder; Abstand (`issues.notify.intervalMinutes`, 2–1440; nach Fehlern verdoppelt bis 60 Minuten, GitHub mindestens X-Poll-Interval), Umfang (`issues.notify.scope`: assigned, created, starred, mentioned), Aufbewahrung in der Zentrale auch über einen Neustart (`issues.notify.historyDays`, #3743, 0–365 Tage, Vorgabe 30; 0 = nur für diese Sitzung); „An Issue anhängen …“ (`issues.attach`, #1276, Schnellschalter; Atlas-Menü, *Atlas.IssueAttach* in der Palette, „Anhängen …“ im Fenster „Atlas-Issue“, Zeile `atlas.issue.attach` im Statusfeld unter dem aktuellen Issue): Bildschirmfoto des laufenden Programms (Hauptfenster des debuggten Prozesses oder per Klick gewählt) und Formular im Designer mit Rahmen, Pfeil und Schwärzen, Logdatei (auf Wunsch nur die letzten Zeilen), Debug-Notiz (Ort, Ausschnitt, Aufrufstapel, letzte Exception; Werte geheimer Namen als ***) und Exception-Verlauf in einem Schritt; der Dialog zeigt Namen und Größen, gesendet wird erst mit „Senden“; YouTrack lädt die Dateien hoch (`POST /api/issues/<Kennung>/attachments`) und schreibt auf Wunsch einen Kommentar mit Verweisen, GitHub bekommt Texte als Codeblock im Kommentar, Bilder liegen in der Zwischenablage (Hinweis „In GitHub mit Strg+V einfügen“) und der Browser öffnet das Issue; Dateien liegen nur bis zum Senden bzw. Abbrechen in `%TEMP%\Atlas\attach`; Logdateien zum Vorschlagen (`issues.attach.logFiles`, getrennt durch „;“, mit `$(ProjectDir)`, `$(ProjectName)`, Umgebungsvariablen und `*`), Bilder höchstens so breit (`issues.attach.maxImageWidth`, 320–7680), „Per Klick wählen“ holt das Hauptfenster des debuggten Programms vor dem Klick nach vorn und danach den Dialog zurück (`issues.attach.raiseProgram`), Fenster „Atlas-Ablauf“ (`issues.flowMap`, nur YouTrack): genutzte Übergänge mit Anzahl, Verweildauer je Zustand und die Liste „Liegt lange“ aus den Zustandswechseln der letzten Tage (`issues.flowMap.days`, 7–365) über `/api/activitiesPage`, liegt lange ab `issues.flowMap.stuckDays` Tagen (1–90); Zwischenspeicher in `%LOCALAPPDATA%\Atlas\issues` | leer, branch, leer, leer, `{kennung} `, an, keine, keine, keine, an, an, an, an, an, an, an, 200, an, an, State, Assignee, leer, aus, leer, leer, `Erledigt in {branch}.\n{commits}` (englische IDE: `Done in {branch}.\n{commits}`), leer, an, aus, 10, 5, an, an, an, an, an, an, an, an, an, an, an, zwei Bausteine („Bitte mit aktuellem Build prüfen“, „Behoben in {commit}“; englische IDE: „Please check with the current build“, „Fixed in {commit}“), an, an, leer, an, aus, 10, assignedOrCreated, an, leer, 1920, an, aus, 90, 5 | Plugin (Registry `IssuesTracker`, `IssuesStart`, `IssuesBranchPattern`, `IssuesBranchBase`, `IssuesCommitPattern`, `TrackerLogin`, `IssuesQueryPicker`, `IssuesCreate`, `IssuesCreateIncludeCode`, `CreateIssueKey`, `IssuesPreview`, `IssuesPreviewComments`, `IssuesCodeLinks`, `IssuesBlameLinks`, `IssuesBlameMaxRevisions`, `IssuesSyncState`, `IssuesStateField`, `IssuesAssigneeField`, `IssuesStartState`, `IssuesAssignOnStart`, `IssuesStartComment`, `IssuesEndStates`, `IssuesEndComment`, `IssuesEndFields`, `IssuesEndTime`, `IssuesTimeTracking`, `IssuesIdleMinutes`, `IssuesTimeRounding`, `IssuesPreviewChecklists`, `IssuesChecklistStatus`, `IssuesPreviewLinks`, `IssuesWarnBlocked`, `IssuesBoard`, `IssuesBoardConfirmMove`, `IssuesBoardOnlyMine`, `IssuesSprintBurndown`, `IssuesSprintReport`, `IssuesSprintCompare`, `IssuesPaletteSearch`, `IssuesCommentEditor`, `IssuesCommentSnippets`, `IssuesPreviewDevelopment`, `IssuesPreviewFields`, `IssuesPreviewHiddenFields`, `IssuesPreviewHistory`, `IssuesNotify`, `IssuesNotifyIntervalMinutes`, `IssuesNotifyHistoryDays`, `IssuesNotifyScope`, `IssuesAttach`, `IssuesAttachLogFiles`, `IssuesAttachMaxImageWidth`, `IssuesAttachRaiseProgram`, `IssuesFlowMap`, `IssuesFlowMapDays`, `IssuesFlowMapStuckDays`; `issues.connections`, `issues.projects` und `issues.queries` in settings.json; Stand der Meldungen je Verbindung in `%LOCALAPPDATA%\Atlas\issues\notify.json`, ihr Verlauf in `notify-history.json` daneben) | nein | Auswahl, Auswahl, Textfeld, Textfeld, Textfeld, Kontrollkästchen, Tabelle, Tabelle, Tabelle, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Zahl, Kontrollkästchen, Klappliste, Klappliste, Klappliste, Kontrollkästchen, Textfeld, Textfeld, Textfeld, Textfeld, Kontrollkästchen, Kontrollkästchen, Zahl (1–120), Zahl (1–60), Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Kontrollkästchen, Tabelle, Kontrollkästchen, Kontrollkästchen, Textfeld, Kontrollkästchen, Kontrollkästchen, Zahl (2–1440), Zahl (0–365), Auswahl, Kontrollkästchen, Textfeld, Zahl (320–7680), Kontrollkästchen, Kontrollkästchen, Zahl (7–365), Zahl (1–90) | #765, #1280, #1260, #1261, #1262, #1268, #1264, #1265, #1275, #1266, #1267, #1273, #1279, #1272, #1277, #1270, #1278, #1269, #1271, #1276, #2123, #2125, #2434, #2451, #3743 |

## Bereiche für Export, Import und Zurücksetzen

*Tools › Optionen › Atlas* und die Befehlspalette exportieren, importieren und setzen Einstellungen je Bereich zurück (#723, abschaltbar mit `settings.exportImport`). Den Bereich bestimmt `x-area` im Schema: je Plugin-Einstellung im Katalog `schemas/atlas-plugin.schema.json`, je globalem Schlüssel in `atlas.schema.json`. Neue Einstellungen gehören damit ohne weitere Liste dazu. Die Exportdatei `atlas-settings.json` enthält nur geänderte Werte, keine Zugangsdaten (`settings.exportSecrets`: auslassen oder Platzhalter) und keine Pfade mit Benutzernamen (Benutzerordner werden zu `$(APPDATA)`, `$(LOCALAPPDATA)`, `$(USERPROFILE)`). Projekt- und Teamwerte (`atlas.json`, `.atlas`) werden weder exportiert noch beim Import überschrieben.

| Bereich | Schlüssel |
|---|---|
| Editor (`editor`) | `editor.dimUnusedUses`, `editor.highlightMovableUses`, `editor.recursionMarkers`, `editor.recursionMarkers.depth`, `problems.enabled`, `inlayHints.parameterNames`, `inlayHints.inferredTypes`, `inlayHints.includeDefines`, `inlayHints.controlChars`, `inlayHints.methodKind`, `editor.blockEndLabels`, `editor.blockEndLabels.minLines`, `notes.enabled`, `codeLens.metrics`, `metrics`, `codeLens.tests`, `codeLens.coveredBy`, `codeLens.untested`, `tests.coverage`, `tests.coverage.branches`, `todos.list`, `baseline.update`, `metrics.report`, `dfmRules.apply`, `editor.ownershipHints`, `editor.ownershipHints.onlyProblems`, `editor.hoverTooltip`, `editor.reloadExternal`, `editor.openForEdits`, `search.enabled`, `search.replaceIdeSearch`, `search.fromFirstHit`, `search.resultsInMessages`, `search.resultsByRoutine`, `search.formHitsInDesigner`, `search.replace`, `search.regex`, `search.history`, `search.keptResults`, `search.multiFile`, `search.fileMasks`, `search.preserveCase`, `search.selectAll`, `search.value`, `search.valueSystemColors`, `search.history.vcs`, `search.meaning`, `search.output`, `search.regexSnippets`, `search.fileMasks.default`, `problems.statusCounter`, `problems.hideWhileDebugging`, `hover.problemActions`, `hover.explainMessages`, `hover.explainAtLocation`, `hover.ruleExamples`, `hover.membersMaxLines`, `hover.signatureParams`, `editor.inlineDiagnostics`, `editor.trackLines`, `editor.continueComments`, `editor.continueComments.lineComments`, `editor.continueComments.lists`, `editor.completeStatement`, `editor.completeStatement.beginEnd`, `editor.completeStatement.tryKind`, `editor.completeStatement.methodBody`, `editor.pasteAs.objectKind`, `editor.format`, `editor.continuePattern`, `editor.continuePattern.minLines`, `editor.multiCursor`, `editor.linkedEditing`, `editor.smartPaste`, `editor.multiCursorModifier`, `editor.multiCursor.box`, `editor.multiCursor.boxShortLines`, `editor.shiftWheelHScroll`, `editor.selectWhileWheel`, `editor.undoSingleStep`, `editor.templateScripts`, `editor.templateScripts.builtins`, `editor.unitTab`, `editor.unitTab.sections`, `editor.continueComments.blockPrefix`, `editor.wrapSelection`, `editor.wrapSelection.chars`, `codeLens.testUnit`, `hints.xmlDocExpand`, `hints.xmlDocMaxLines`, `undo.multiFile`, `undo.multiFile.depth`, `undo.multiFile.persist`, `undo.multiFile.maxSizeMb`, `undo.multiFile.onConflict`, `undo.multiFile.newFiles`, `unitSearch.enabled`, `unitSearch.replaceIdeDialog`, `unitSearch.replaceUseUnitDialog`, `unitSearch.replaceFormsDialog`, `unitSearch.rememberCollapsed`, `unitSearch.filters`, `unitSearch.filterSyntax`, `unitSearch.formCaptions`, `unitSearch.preview`, `unitSearch.preview.form`, `unitSearch.preview.usedBy`, `unitSearch.preview.autoCollapse`, `unitSearch.multiSelect`, `unitSearch.actions`, `unitSearch.actions.addUses`, `unitSearch.pathStyle`, `unitSearch.groupBy`, `unitSearch.defaultScope`, `unitSearch.recent`, `quickOpen.enabled`, `quickOpen.librarySources`, `quickOpen.signatureSearch`, `navHistory.enabled`, `navigation.mouseButtons`, `peek.enabled`, `references.inferred`, `references.textMatches`, `references.access`, `callHierarchy.diagram`, `navigation.impact`, `navigation.impactDepth`, `peek.heightLines`, `peek.showImplementation`, `navigation.dataFlow`, `navigation.dataFlow.maxDepth`, `navigation.dataFlow.excludeTests`, `editor.counterpartView.position`, `editor.counterpartView.width`, `outline.enabled`, `navigation.symbolPath`, `outline.sort`, `outline.followCursor`, `outline.conditions`, `outline.inherited`, `outline.dragMembers`, `outline.changeMarks`, `outline.structureView`, `outline.structureView.findings`, `editor.breadcrumbs`, `editor.breadcrumbsShowUnit`, `editor.breadcrumbsVisibility`, `editor.breadcrumbsMemberBlocks`, `editor.breadcrumbsVisibilityMark`, `editor.breadcrumbsDeclarationBlocks`, `editor.breadcrumbsConditionals`, `editor.breadcrumbsRegions`, `editor.breadcrumbsStatements`, `editor.breadcrumbsSectionCounts`, `editor.breadcrumbsSectionAppend`, `editor.breadcrumbsSectionCreate`, `editor.breadcrumbsContextMenu`, `editor.breadcrumbsOverloads`, `editor.breadcrumbsInterfaces`, `editor.breadcrumbsMetrics`, `editor.breadcrumbsIdeColors`, `editor.breadcrumbsHideIdeToolbar`, `editor.toolbar`, `editor.toolbar.position`, `editor.toolbar.items`, `editor.toolbar.returnButton`, `editor.toolbar.labels`, `editor.statusBar`, `designer.enabled`, `editor.designerBar`, `editor.designerBar.searchKey`, `editor.designerBar.searchStyle`, `designer.fuzzySearch`, `editor.designerBar.tabOrderClick`, `designer.tabOrderOverlay`, `designer.tabOrderPaths`, `designer.tabOrderColors`, `editor.designerBar.align`, `designer.selectSimilar`, `designer.selectSimilar.includeDescendants`, `designer.selectSimilar.scope`, `designer.selectionSets`, `designer.selectionSets.shortcuts`, `designer.selectionSets.storage`, `designer.selectionSets.saveKey`, `designer.showInDesigner`, `designer.showInDesigner.key`, `designer.propertySearch`, `designer.usages`, `designer.usages.statusCount`, `designer.usages.scope`, `designer.usages.key`, `designer.spatialNavigation`, `designer.spatialNavigation.crossContainers`, `designer.measureDistances`, `designer.measureAltKey`, `designer.resizePreview`, `designer.resizePreviewSizes`, `designer.resizePreviewShowAnchors`, `designer.scalePreview`, `designer.scalePreviewLevels`, `designer.scalePreviewScreens`, `designer.longTextFactor`, `designer.nameSuggest`, `designer.nameSuggestSources`, `designer.nameSuggestUmlauts`, `designer.nameSuggestRenameHandlers`, `designer.nameSuggestPrefixes`, `designer.structure`, `designer.structureHideOnForm`, `designer.structureReparent`, `designer.dataBindings`, `designer.extractFrame`, `designer.eventMap`, `designer.rememberButtons`, `designer.layout`, `designer.layout.name`, `designer.layout.returnTo`, `designer.layout.skipWhileDebugging`, `designer.fitToText`, `designer.fitToText.minWidth`, `designer.fitToText.padding`, `designer.fitToText.sources`, `designer.buttonBar`, `designer.buttonBar.order`, `designer.buttonBar.position`, `designer.buttonBar.gap`, `designer.buttonBar.margin`, `designer.buttonBar.setModalResult`, `designer.buttonBar.roles`, `designer.duplicateRow`, `designer.duplicateRow.shareEvents`, `designer.duplicateRow.defaultGap`, `designer.insertSpace`, `designer.insertSpace.growParent`, `designer.fitContainer`, `designer.fitContainer.padding`, `designer.fitContainer.alignTopLeft`, `designer.nearAlignment`, `designer.nearAlignment.tolerance`, `designer.nearAlignment.baseline`, `designer.nearAlignment.ignoreClasses`, `designer.defaultSizes`, `designer.defaultSizes.table`, `designer.defaultSizes.applyOnInsert`, `designer.defaultSizes.markDeviations`, `designer.zOrder`, `designer.zOrder.shortcuts`, `designer.zOrder.includeParents`, `designer.propertyPainter`, `designer.propertyPainter.defaultGroups`, `designer.propertyPainter.rememberPerClass`, `designer.suggestAnchors`, `designer.suggestAnchors.edgeDistance`, `designer.suggestAnchors.keepExisting`, `designer.suggestAnchors.fillClasses`, `designer.textTable`, `designer.textTable.checks`, `designer.textTable.synonyms`, `designer.textTable.excludeProperties`, `designer.labelPairs`, `designer.labelPairs.baseline`, `designer.labelPairs.focusControl`, `designer.labelPairs.moveTogether`, `designer.labelPairs.pairDistance`, `designer.labelPairs.newLabelPosition`, `designer.labelPairs.abbreviations`, `designer.arrangeForm`, `designer.arrangeForm.rowGap`, `designer.arrangeForm.labelGap`, `designer.arrangeForm.labelAlign`, `designer.arrangeForm.equalFieldWidth`, `designer.arrangeForm.twoPerRow`, `designer.arrangeForm.setTabOrder`, `designer.wrapInContainer`, `designer.wrapInContainer.padding`, `designer.wrapInContainer.defaultClass`, `designer.wrapInContainer.classes`, `designer.fontsColors`, `designer.fontsColors.restoreParent`, `designer.fontsColors.ignoreColors`, `designer.groups`, `designer.groups.memberClick`, `designer.groups.storage`, `designer.inlineCaption`, `designer.inlineCaption.slowDoubleClick`, `designer.inlineCaption.autoWidth`, `designer.inlineCaption.key`, `designer.inlineCaption.properties`, `designer.gapHandles`, `designer.gapHandles.snapValues`, `designer.gapHandles.anchor`, `designer.multiResize`, `designer.multiResize.mode`, `designer.multiResize.leftTopHandles`, `designer.selectionBar`, `designer.selectionBar.mode`, `designer.selectionBar.delayMs`, `designer.selectionBar.items`, `designer.selectionBar.key`, `designer.magnifier`, `designer.magnifier.zoom`, `designer.magnifier.grid`, `designer.magnifier.edges`, `designer.magnifier.key`, `designer.undo`, `designer.undoSteps`, `editor.statusBar.items`, `editor.statusBar.tests`, `editor.stickyScroll`, `editor.stickyScrollMaxLines`, `editor.stickyScrollTypes`, `editor.stickyScrollRoutines`, `editor.stickyScrollBlocks`, `editor.stickyScrollLoops`, `editor.stickyScrollTry`, `editor.stickyScrollCase`, `editor.stickyScrollWith`, `editor.stickyScrollBlockMinLines`, `editor.minimap`, `editor.minimap.render`, `editor.minimap.width`, `editor.minimap.scale`, `editor.minimap.maxColumn`, `editor.minimap.side`, `editor.minimap.showSlider`, `editor.minimap.sectionHeaders`, `editor.minimap.highlightMethod`, `editor.minimap.markers`, `editor.minimap.clickJumps`, `editor.gitGutter`, `editor.gitGutter.base`, `editor.gitInlineDiff`, `editor.gitStageHunks`, `editor.shelveHunks`, `editor.gitBlame`, `editor.gutterColumn`, `editor.gutterColumn.problems`, `editor.gutterColumn.codeActions`, `editor.gutterColumn.overrides`, `hints.expressionType`, `hints.expressionType.conversions`, `hints.expressionType.constValue`, `hints.expressionType.radix`, `editor.methodPlacement`, `editor.regionFolds`, `editor.blockFolds`, `editor.blockFolds.minLines`, `editor.overviewRuler`, `editor.overviewRulerKinds`, `inlayHints.endMarkers`, `inlayHints.endMarkerMinLines`, `hints.xmlDocFull`, `hints.publishedMembers`, `hints.unitContents`, `hints.rationale`, `hints.xmlDocAtBody`, `hints.genericBindings`, `hints.eventBindings`, `hints.typeMembers`, `hints.raises`, `hints.raisesDepth`, `hints.effects`, `hints.rationaleMarkers`, `hints.adrFolder`, `directives.completion`, `directives.hover`, `format.indentSize`, `format.useTabs`, `format.keywordCase`, `format.trimTrailingWhitespace`, `format.insertFinalNewline`, `format.spaceAroundAssignment`, `format.spaceAfterComma`, `format.endOfLine`, `format.reindent`, `format.beginPlacement`, `format.elsePlacement`, `format.maxLineLength`, `format.alignAssignments`, `format.alignDeclarations`, `format.alignComments`, `format.sortUses` |
| Vervollständigung (`completion`) | `completion.enabled`, `completion.filterChips`, `completion.preview`, `suggestions.learned`, `suggestions.delayMs`, `suggestions.minShare`, `suggestions.minCount`, `suggestions.learnFromUsage`, `suggestions.guard`, `completion.groupInherited`, `completion.variantBranch`, `completion.expectedTypeGroups`, `completion.listMode`, `completion.listMode.scope`, `completion.learning`, `completion.favorites`, `completion.visibleRows`, `completion.panelCollapsed`, `completion.selectionMarker`, `completion.autoParentheses`, `completion.fixCase`, `completion.commitCharacters`, `completion.autoUses`, `completion.parameterHints`, `completion.formatPlaceholders`, `completion.parameterValues`, `completion.formatSpecifiers`, `completion.openDelayMs`, `completion.matching`, `completion.offerTryFinally`, `completion.keywords`, `completion.genericConstraints`, `completion.resourceStrings`, `completion.typeConversion`, `completion.assignAllFields`, `completion.usesDetails`, `completion.inheritedCall`, `completion.attributes`, `completion.anonymousMethods`, `completion.withOrigin`, `completion.exceptionClasses`, `completion.syntaxNotice`, `completion.sameNameVariants`, `completion.sameNameInsert`, `completion.showFmxUnits`, `completion.nameSuggestions`, `completion.typeGuards`, `completion.hiddenMembers`, `completion.projectFrequency` |
| Hervorhebung (`highlighting`) | `highlight.pairColors`, `highlight.pairGuides`, `highlight.pairOwners`, `highlight.nestedRoutines`, `highlight.nestedRoutineBand`, `highlight.inactiveDim`, `highlight.pairGuideWidth`, `highlight.pairGuideOpacity`, `highlight.pairColorsLight`, `highlight.pairColorsDark`, `highlight.nestedRoutineColorLight`, `highlight.nestedRoutineColorDark`, `highlight.selectionMatches`, `highlight.selectionMatches.minLength`, `highlight.selectionMatches.caseSensitive`, `highlight.selectionMatches.wholeWord`, `highlight.selectionMatches.navigateF3`, `highlight.selectionMatches.maxMatches`, `editor.exitPoints`, `editor.exitPoints.exceptions`, `editor.exitPoints.loops`, `editor.exitPoints.badge`, `highlight.reassigned`, `highlight.reassigned.targets`, `highlight.reassigned.style`, `highlight.reassigned.color`, `highlight.blockPairs`, `highlight.directives`, `highlight.exitPoints`, `highlight.exitKeywords` |
| Tastenkürzel (`keys`) | `keys.palette`, `keys.check`, `keys.palettePriority`, `keys.checkPriority`, `keys.completion`, `keys.signature`, `keys.completionPriority`, `keys.signaturePriority`, `bookmarks.key`, `bookmarks.quick.keyPriority`, `bookmarks.quick.setKey`, `bookmarks.quick.setKeyPriority`, `bookmarks.quick.jumpKey`, `bookmarks.quick.jumpKeyPriority`, `keys.nextBookmark`, `keys.previousBookmark`, `keys.bookmarks.nextOpen`, `keys.placeStack.push`, `keys.placeStack.pop`, `keys.hideElement`, `keys.nextProblem`, `keys.previousProblem`, `keys.searchReplace`, `keys.search`, `keys.searchNext`, `keys.searchPrevious`, `keys.searchInMethod`, `keys.searchKeepResults`, `keys.searchSelectAll`, `keys.createIssue`, `keys.problemsWindow`, `keys.checkFile`, `keys.gotoInterface`, `keys.gotoImplementation`, `keys.codeActions`, `keys.expandSelection`, `keys.shrinkSelection`, `keys.implementations`, `keys.typeDefinition`, `keys.methodToggleUp`, `keys.methodToggleDown`, `keys.jumpToMatch`, `keys.jumpToMatchShortcut`, `keys.jumpToMatchSelect`, `keys.moveLines`, `keys.moveLinesUp`, `keys.moveLinesDown`, `keys.duplicateLinesUp`, `keys.duplicateLinesDown`, `keys.toggleBlockComment`, `keys.toggleBlockComment.key`, `keys.toggleBlockComment.style`, `keys.toggleBlockComment.fallback`, `keys.toggleBlockComment.ownLines`, `keys.toggleBlockComment.withoutSelection`, `keys.newLineAround`, `keys.newLineAround.belowKey`, `keys.newLineAround.aboveKey`, `keys.newLineAround.statementAware`, `keys.unwrap`, `keys.unwrap.key`, `keys.safeDelete`, `keys.safeDelete.key`, `keys.completeStatement`, `keys.pasteAs`, `keys.format`, `keys.multiCursor.next`, `keys.multiCursor.skip`, `keys.multiCursor.lineEnds`, `keys.multiCursor.above`, `keys.multiCursor.below`, `keys.multiCursor.boxUp`, `keys.multiCursor.boxDown`, `keys.multiCursor.boxLeft`, `keys.multiCursor.boxRight`, `keys.multiCursor.sequence`, `keys.commands`, `keys.assignIdeCommands`, `keys.ideCommands`, `keys.testUnit`, `keys.editorPriority`, `keys.generateMenu.key`, `keys.quickToggles`, `keys.quickTogglesPriority`, `keys.diagnosticMode`, `keys.diagnosticModePriority`, `keys.overview`, `keys.startupCheck`, `keys.undoChange`, `keys.redoChange`, `unitSearch.key`, `keys.quickOpen`, `keys.navBack`, `keys.navForward`, `keys.lastEdit`, `keys.peekDefinition`, `keys.peekReferences`, `keys.counterpartView`, `keys.breadcrumbs`, `keys.sectionAppend`, `keys.expressionType`, `keys.nextChange`, `keys.previousChange`, `welcomePage.search.key`, `welcomePage.quickActions.buildKey`, `welcomePage.quickActions.testKey`, `notifications.key` |
| Code-Aktionen (`codeActions`) | `keys.generateMenu`, `codeActions.methodToggle`, `slashCommands.enabled`, `keys.generateMenu.groups`, `keys.generateMenu.hidden`, `keys.generateMenu.recentFirst`, `keys.generateMenu.showCommandNames`, `commands.projectContextMenu`, `generate.galleryWizards`, `commands.editorContextMenu.contextual`, `commands.editorContextMenu.groups`, `commands.atlasMenu.contextual`, `commands.viewMenu.windows`, `usesCommand`, `completeBlocks.docComment`, `slashCommands.disabled`, `slashCommands.headerTemplate`, `slashCommands.logCall`, `slashCommands.componentPalette`, `slashCommands.todoOwner`, `slashCommands.todoCategory`, `slashCommands.sortUsesRemoveUnused`, `slashCommands.sortUsesOrder`, `slashCommands.enumHelper`, `slashCommands.setHelper`, `smartIndent.enabled`, `smartIndent.afterEnter`, `smartIndent.afterThenDo`, `smartIndent.outdentClosers`, `smartIndent.splitStrings`, `smartIndent.splitStringsIndent`, `classCompletion.typeComment`, `classCompletion.lifecycleFirst`, `classCompletion.bodyStubs`, `classCompletion.blankLines` |
| Prüfregeln (`rules`) | `problems.newCode.base`, `problems.newCode.days`, `problems.newCode`, `problems.window`, `problems.window.scope`, `problems.window.scopeProjects`, `problems.window.scopeProject`, `problems.window.groupBy`, `problems.window.columns`, `problems.window.hiddenControls`, `problems.window.compiler`, `problems.window.followCursor`, `problems.window.openFirst`, `problems.window.closedUnits`, `problems.window.showCleanActive`, `problems.window.hints`, `problems.compilerMerge`, `problems.showCompilerCode`, `ruleChecks.enabled`, `problems.update`, `problems.liveDelayMs`, `fix.compilerBulk`, `fix.bulk`, `rules.preview`, `problems.reportFalseAlarm`, `ruleChecks.suppressionPatterns`, `ruleChecks.baselineView`, `rules.fromExample`, `problems.list`, `problems.findingPath`, `problems.unitSummary`, `problems.unitSummaryMin`, `problems.typingHoldMs`, `problems.typingHoldSeverity`, `problems.ideErrors`, `rules`, `excludeTests` |
| Build (`build`) | `tests.stale`, `tests.stale.units`, `tests.coveredBy.depth`, `tests.coveredBy.private`, `tests.untested.warnPercent`, `build.checkOnSave`, `assistants.enabled`, `assistants.edit`, `assistants.banner`, `assistants.context`, `assistants.context.selection`, `assistants.context.selectionMax`, `assistants.instructionsHint`, `assistants.link`, `assistants.link.shareSelection`, `assistants.link.diffPreview`, `assistants.link.mentionKey`, `assistants.editHoldModified`, `assistants.editMarks`, `assistants.questionsInIde`, `assistants.log`, `assistants.log.max`, `compiler.mcpBuild`, `debug.mcp`, `debug.mcp.sideEffects`, `debug.mcp.modify`, `debug.mcp.attach`, `debug.mcp.banner`, `buildTools.enabled`, `buildPipeline.enabled`, `build.onOpen`, `tests.enabled`, `tests.run`, `tests.afterBuild`, `tests.affected`, `tests.leakSetup`, `tests.affectedDepth`, `tests.affectedBeforeCommit`, `tests.onSave`, `tests.onSave.max`, `tests.failureAtAssert`, `tests.failureInline`, `tests.compare`, `tests.compare.format`, `tests.approvalFiles`, `tests.showDuration`, `tests.slowMs`, `tests.testTimeoutSec`, `tests.flaky`, `tests.flaky.runs`, `tests.benchmark.runs`, `tests.runChanges`, `tests.slowdown`, `tests.slowdown.factor`, `tests.slowdown.minMs`, `tests.bisect`, `tests.bisect.repeats`, `tests.breakingCommit`, `tests.breakingChange`, `tests.window`, `tests.window.openOnFailure`, `tests.failedFirst`, `tests.groupByCause`, `tests.lists`, `tests.lists.runKey`, `tests.log`, `tests.log.maxLines`, `tests.lastRun`, `tests.testCaseTable`, `tests.boundaryCases`, `tests.boundaryCases.maxCases`, `tests.mutation`, `tests.mutation.marks`, `tests.mutation.timeoutSec`, `tests.mutation.suggest`, `tests.profile.wideUnits`, `tests.mutation.operators`, `tests.mutation.tests`, `tests.leaks`, `tests.repeat.count`, `tests.buildFirst`, `build.releaseGuard`, `build.zeroHints`, `build.showInterfaceCost`, `taskRunner.enabled`, `taskRunner.problemsFromOutput`, `taskRunner.beforeBuild`, `taskRunner.saveBeforeRun`, `taskRunner.runChecksParallel`, `taskRunner.onlyFindings`, `taskRunner.suggestSetup`, `taskRunner.runOnSave`, `taskRunner.startProfiles`, `build.summary`, `build.summary.compare`, `build.summary.sizePercent`, `build.summary.durationPercent`, `build.warningsAsErrors`, `build.compilerSwitches`, `build.runtimeFilesAfterRelease`, `build.analyzeExeSize`, `build.reloadPackages`, `build.showSwitchesInStatusBar`, `build.dimFollowUpErrors`, `build.errorInsightCheck`, `build.ruleGaps`, `build.tabMarkers`, `build.internalErrorHelp`, `build.interfaceChangeCost`, `dialogs.projectOptionsSearch`, `dialogs.pathEditor`, `build.searchPathDoctor`, `build.conditionalSymbols`, `build.obsoleteBranches`, `build.checkOnSaveDelayMs`, `build.checkOnSaveMaxMs`, `build.onOpenKind`, `build.onOpenScope`, `build.onOpenDelayMs`, `build.onOpenExclude`, `build.onOpenConfig`, `build.onOpenPlatform`, `build.stopRunningProgram`, `build.autoRebuild`, `dialogs.versionInfo`, `dialogs.versionInfo.autoIncrement`, `compiler.onSave`, `build.gate`, `build.gateTimeoutMs`, `build.notifyAfterSeconds`, `build.checkGroupOrder`, `build.checkOutputDirs`, `build.checkDcus`, `build.matrix`, `build.snapshots`, `build.slowBuildPercent`, `build.twin.enabled`, `build.twin.way`, `build.twin.script`, `build.twin.targets`, `build.twin.trigger`, `build.twin.snapshot`, `build.twin.tests`, `build.gateByBranch`, `build.gateOverride`, `build.gateCoChange`, `buildPipeline.sdkCheck`, `buildPipeline.delivery`, `buildPipeline.delivery.checks`, `buildPipeline.buildEvents`, `buildPipeline.deploymentCheck`, `build.sourceInfo`, `build.sourceInfo.file`, `build.sourceInfo.versionKey`, `build.sourceInfo.incrementBuild`, `build.releaseConfigs`, `build.releaseChecks`, `build.releaseDebugUnits`, `build.releaseVersionSource`, `build.sbom`, `build.sbomFormat`, `build.componentsWindow`, `build.componentsCsvSeparator`, `compiler.backend`, `mcp.disabledTools`, `mcp.prompts`, `mcp.statistics`, `mcp.reportFindingsAfterEdit`, `mcp.confirm`, `mcp.notes`, `mcp.openProjects`, `mcp.promptLanguage`, `tasks`, `sbom.components`, `sbom.licenses`, `sbom.vulnerabilities`, `sbom.vulnerabilityCacheHours`, `sbom.knownLibraries` |
| Debug (`debug`) | `startProfiles.enabled`, `startProfiles.statusField`, `tests.debug`, `tests.fromDebugStop`, `tests.fromDebugStop.fields`, `tests.fromDebugStop.properties`, `tests.fromDebugStop.maxArray`, `debug.testBreakAtStart`, `debug.enabled`, `debug.hoverValues`, `debug.explainUnavailable`, `debug.completionInDialogs`, `debug.evaluateWindow`, `debug.evaluateWindow.replaceCtrlF7`, `debug.evaluateWindow.qualifyWith`, `debug.evaluateWindow.dataSetTable`, `debug.evaluateWindow.dataSetTable.pageSize`, `debug.evaluateWindow.dataSetTable.moveCursor`, `debug.explainAccessViolation`, `debug.explainAccessViolation.allowCalls`, `debug.moduleOfAddress`, `debug.deadlocks`, `debug.leakReport`, `debug.leakReport.compare`, `debug.leakReport.window`, `debug.parallelStacks`, `debug.callStackWindow`, `debug.callStackWindow.evaluateParams`, `debug.threadsInSource`, `debug.threadFreeze`, `debug.asyncOrigin`, `debug.asyncOrigin.maxPerSite`, `debug.parallelStacks.waitRoutines`, `debug.parallelStacks.maxThreads`, `debug.exceptionHistory`, `debug.justMyCode`, `debug.exceptionBanner`, `debug.exceptionBanner.ignoreAtLocation`, `debug.exceptionMessageRules`, `debug.exceptionRules`, `debug.inlineValues`, `debug.inlineValuesPerLine`, `debug.memoryTimeline`, `debug.memoryTimeline.intervalMs`, `debug.profiler`, `debug.profiler.intervalMs`, `debug.memoryTimeline.objectCount`, `debug.note`, `debug.note.saveFile`, `debug.closeOpenedFiles`, `debug.previewTab`, `debug.whyHere`, `debug.whyHere.depth`, `debug.showElapsed`, `debug.returnValues`, `debug.predictConditions`, `debug.predictConditions.dimSkipped`, `debug.predictConditions.lines`, `debug.conditionBreakdown`, `debug.editValues`, `debug.variablesWindow`, `debug.variablesWindow.searchDepth`, `debug.variablesWindow.searchLimit`, `debug.variablesWindow.scopedWatches`, `debug.objectMarks`, `debug.parallelWatch`, `debug.hoverExpand`, `debug.hoverChanges`, `debug.hoverMaxChildren`, `debug.pinnedValues`, `debug.ownCodeFolders`, `debug.eventLog`, `debug.eventLogColors`, `debug.eventLog.findOutputSite`, `debug.eventLog.outputRoutines`, `debug.logpoints`, `debug.logpointPrefix`, `debug.logpoints.recordValues`, `debug.logpoints.recordLimit`, `debug.noSourcePage`, `debug.noSourcePage.ignoredUnits`, `debug.restart`, `debug.restart.reenableBreakpoints`, `debug.reattach`, `debug.reattach.key`, `debug.reattach.waitIntervalMs`, `debug.launchGroups`, `debug.captureConsole`, `debug.visualizers`, `debug.visualizers.types`, `debug.visualizers.nameFields`, `debug.visualizers.maxLength`, `debug.visualizers.timeoutMs`, `debug.visualizers.maxImagePixels`, `debug.visualizers.evaluation`, `debug.displayRules`, `debug.displayRules.allowCalls`, `debug.stepIntoTarget`, `debug.stepFilters`, `debug.stepFilters.kinds`, `debug.stepFilters.patterns`, `debug.stepIntoTarget.key`, `debug.breakOnNextEvent`, `debug.breakOnNextEvent.excluded`, `debug.dataBreaks`, `debug.dataBreaks.classes`, `debug.checkBreakpoints`, `debug.methodBreakpoints`, `debug.instanceBreakpoints`, `debug.dataBreakpoints`, `debug.breakpointSetPerBranch`, `debug.runToClick`, `debug.dragNextStatement`, `debug.breakpointsWindow`, `debug.breakpointAnchors`, `debug.breakpointRules` |
| KI-Assistenten (`assistants`) | `assistants.inlineSuggestions`, `assistants.provider`, `assistants.model`, `assistants.contextLines`, `assistants.exclude`, `assistants.dailyLimit`, `assistants.openaiCompatible.url`, `assistants.openaiCompatible.model`, `assistants.openaiCompatible.timeoutMs`, `assistants.textSource`, `assistants.ideProvider`, `assistants.ideProvider.name`, `assistants.registerInIde`, `assistants.finishCheck` |
| Vorlagen/Snippets (`snippets`) | `snippets.enabled`, `snippets.importIdeTemplates`, `completion.postfixTemplates` |
| Lesezeichen (`bookmarks`) | `bookmarks.enabled`, `bookmarks.hoverPreview`, `bookmarks.tours`, `bookmarks.named`, `bookmarks.shared`, `bookmarks.quick`, `bookmarks.quick.gutter`, `bookmarks.quick.gutterClick`, `bookmarks.quick.numberedKeys`, `bookmarks.quick.key`, `bookmarks.quick.chordWait`, `bookmarks.quick.scope`, `bookmarks.quick.importIde`, `bookmarks.groups.autoDone`, `notes.reminders`, `notes.keepAfterHandoff`, `navHistory.placeStack` |
| Willkommensseite (`welcome`) | `welcomePage.enabled`, `welcomePage.projectSetup`, `welcomePage.tests.ci.login`, `welcomePage.quickActions`, `welcomePage.ideWelcomePage`, `welcomePage.layout`, `welcomePage.openOnStart`, `welcomePage.openWhenNoProject`, `welcomePage.header`, `welcomePage.greeting`, `welcomePage.search`, `welcomePage.search.symbols`, `welcomePage.whatsNew`, `welcomePage.projectStatus`, `welcomePage.maxProjects`, `welcomePage.refreshVcs`, `welcomePage.unsaved`, `welcomePage.unsaved.minAgeHours`, `welcomePage.unsaved.warnHours`, `welcomePage.unsaved.alertHours`, `welcomePage.unsaved.hideWhenClean`, `welcomePage.statusTile`, `welcomePage.statusTile.onlyProblems`, `welcomePage.discover`, `tips.usageTracking`, `welcomePage.help`, `welcomePage.help.reportUrl`, `welcomePage.help.reportFolder`, `welcomePage.newFromTemplate`, `welcomePage.continue`, `welcomePage.continue.count`, `welcomePage.continue.incoming`, `welcomePage.continue.fetch`, `welcomePage.continue.issues`, `welcomePage.continue.issues.count`, `welcomePage.saved`, `welcomePage.trends`, `welcomePage.trends.points`, `welcomePage.trends.series`, `welcomePage.tests`, `welcomePage.tests.maxFailures`, `welcomePage.tests.ci`, `welcomePage.tests.ci.provider`, `welcomePage.tests.ci.intervalMinutes`, `welcomePage.tests.ci.notify`, `welcomePage.quickActions.items`, `welcomePage.quickActions.console`, `welcomePage.issues`, `welcomePage.sprint`, `welcomePage.versions`, `welcomePage.customLayout`, `welcomePage.columns`, `welcomePage.layouts`, `welcomePage.activeLayout`, `welcomePage.widgets.enabled`, `welcomePage.widgets.items`, `welcomePage.widgets.hidden` |
| Issue-Tracker (`issues`) | `issues.enabled`, `issues.tracker`, `issues.start`, `issues.branchPattern`, `issues.branchBase`, `issues.commitPattern`, `issues.login`, `issues.connections`, `issues.projects`, `issues.queries`, `issues.queryPicker`, `issues.savedQueries`, `issues.counts.queries`, `issues.queryAssist`, `issues.tags`, `issues.bulkCommands`, `issues.projectPicker`, `issues.welcomeProject`, `issues.allProjects`, `issues.allTogether`, `issues.allProjects.perGroup`, `issues.suggestPaths`, `issues.create`, `issues.create.includeCode`, `issues.create.templates`, `issues.create.fromCrash`, `issues.create.bugCheck`, `issues.create.duplicates`, `issues.github.templateFields`, `issues.preview`, `issues.rights`, `issues.preview.issueLinks`, `issues.preview.comments`, `issues.codeLinks`, `issues.blameLinks`, `issues.blame.pullRequests`, `issues.blameLinks.maxRevisions`, `issues.syncState`, `issues.stateField`, `issues.assigneeField`, `issues.startState`, `issues.assignOnStart`, `issues.startComment`, `issues.endStates`, `issues.endComment`, `issues.endFields`, `issues.endTime`, `issues.reviewStates`, `issues.reviewComment`, `issues.github.stateTarget`, `issues.github.project`, `issues.github.addToProject`, `issues.github.linkBranch`, `issues.github.createPr`, `issues.github.prBase`, `issues.github.prBody`, `issues.github.prDraft`, `issues.timeTracking`, `issues.idleMinutes`, `issues.timeRounding`, `issues.timeWeek`, `issues.preview.checklists`, `issues.checklistTests`, `issues.checklistTests.autoCheck`, `issues.finishCheck`, `issues.finishCheck.tests`, `issues.finishCheck.findings`, `issues.finishCheck.timeoutSeconds`, `issues.checklistStatus`, `issues.debugKnownErrors`, `issues.shareWithAssistants`, `issues.statusState`, `issues.sprintOnStart`, `issues.mentions`, `issues.counts.editor`, `issues.mentions.comments`, `issues.mentions.minimumKind`, `issues.preview.links`, `issues.warnBlocked`, `issues.board`, `issues.board.confirmMove`, `issues.board.onlyMine`, `issues.ideColors`, `issues.flowMap`, `issues.flowMap.days`, `issues.flowMap.stuckDays`, `issues.sprint.burndown`, `issues.sprint.report`, `issues.sprint.compare`, `issues.paletteSearch`, `issues.commentEditor`, `issues.commentSnippets`, `issues.preview.development`, `issues.preview.fields`, `issues.preview.hiddenFields`, `issues.preview.history`, `issues.preview.textFields`, `issues.preview.hiddenTextFields`, `issues.acceptanceFields`, `issues.avatars`, `issues.reactions`, `issues.aiSummary`, `issues.aiSummary.minComments`, `issues.notify`, `issues.notify.intervalMinutes`, `issues.notify.historyDays`, `issues.notify.scope`, `issues.reopened`, `issues.reviewBuild`, `issues.attach`, `issues.attach.logFiles`, `issues.attach.maxImageWidth`, `issues.attach.raiseProgram` |
| Versionsverwaltung (`vcs`) | `vcs.enabled`, `vcs.provider`, `vcs.git.path`, `vcs.svn.path`, `vcs.timeoutSeconds`, `vcs.structureView`, `vcs.sessionPerBranch`, `vcs.projects`, `vcs.generatedFiles`, `vcs.branch.confirm`, `vcs.branches.show`, `vcs.commitMessage.fillDialog`, `vcs.checkChanges.beforeCommit`, `vcs.checkChanges.changedLinesOnly`, `vcs.commitSplit`, `vcs.structuredDiff`, `vcs.structuredDiff.hideMoved`, `vcs.branch.svn.location`, `vcs.branch.svn.source`, `vcs.branch.svn.after`, `vcs.branch.svn.checkoutFolder`, `vcs.branch.svn.message`, `vcs.externals.onBranch`, `vcs.externals.suggestBranch`, `vcs.externals.rules`, `vcs.externals.show`, `vcs.externals.update`, `vcs.conflicts.enabled`, `vcs.conflicts.blockBuild`, `vcs.conflicts.markResolved`, `vcs.branch.git.base`, `vcs.branch.git.push`, `vcs.branch.git.uncommitted`, `vcs.branch.git.worktree`, `vcs.branch.git.worktreeFolder`, `vcs.mergeRisks`, `vcs.localHistory`, `vcs.localHistory.days`, `vcs.localHistory.maxMB`, `vcs.localHistory.exclude`, `vcs.git`, `vcs.svn` |
| Allgemein (`general`) | `diagnosticMode.enabled`, `diagnosticMode.pluginTimings`, `diagnosticMode.slowThresholdMs`, `diagnostics.processes`, `diagnostics.hangAnalysis`, `diagnostics.packageLoadTimes`, `diagnostics.mainThreadByModule`, `diagnostics.stabilityLog`, `diagnostics.stabilityDays`, `diagnostics.hangGuard`, `diagnostics.hangGuardThresholdMs`, `diagnostics.handleWarnPercent`, `server.statusWindow`, `analysis.enabled`, `architecture.enabled`, `architecture.scope`, `architecture.includeLibraryUnits`, `architecture.centralUnits`, `query.enabled`, `hotspots.enabled`, `hotspots.months`, `hotspots.coupling.minCommits`, `experimental.enabled`, `teamFile.enabled`, `settings.exportImport`, `shortcutTips.enabled`, `notifications.enabled`, `statusField.showSummary`, `robustness.hangThresholdMs`, `robustness.providerTimeLimitMs`, `robustness.hangHint`, `palette.settingsPrefix`, `index.projectGroup`, `index.searchPaths`, `index.libraryPaths`, `index.usages`, `memoryBudgetMb`, `checkThreads`, `server.statusPort`, `statusField.enabled`, `statusField.hidden`, `statusField.openToggles`, `statusField.indexProgress`, `ui.setupChecklist`, `ui.activityBar.enabled`, `ui.activityBar.mode`, `ui.activityBar.items`, `ui.activityBar.badges`, `ui.windowBars.hiddenControls`, `shortcutTips.scope`, `safeMode.askAfterCrash`, `safeMode.autoAfterRepeatedCrash`, `safeMode.startupKey`, `safeMode.startupTimeoutMs`, `safeMode.keepSettingsHistory`, `updates.check`, `updates.install`, `updates.channel`, `updates.newModules`, `diagnostics.bugReport.anonymize`, `diagnostics.log.names`, `notifications.sources`, `notifications.maxEntries`, `settings.markModified`, `settings.search`, `help.enabled`, `help.source`, `help.docBrowser`, `help.docBrowser.linkWithEditor`, `help.docBrowser.visibility`, `diagnostics.editionCheck`, `settings.backupBeforeImport`, `settings.exportSecrets`, `language`, `check.cache`, `index.libraryNames`, `index.coverage`, `index.removeOrphans`, `index.cacheMaxAgeDays`, `index.cacheMaxMb`, `architecture.explainAssignment`, `architecture.grouping`, `hotspots.coupling`, `requestTimeoutMs`, `server.crashCases`, `server.crashSkip`, `server.statusFile`, `diagnostics.log`, `diagnostics.logDays`, `diagnostics.logMapFile`, `diagnostics.librarySources`, `logLevel`, `logFile`, `traceFile` |
| nicht exportiert (Zustand, nur dieser Rechner) | `ui.architectureWindowPlaced`, `ui.hotspotsWindowPlaced`, `ui.branchesWindowPlaced`, `ui.unitRelationsWindowPlaced`, `debug.dragNextStatement.noticeShown`, `build.errorInsightOffered`, `build.ruleGapsSize`, `completion.listWidth`, `completion.panelWidth`, `server.path`, `problems.ideErrorsSlowIn`, `ui.setupChecklistSeen`, `designer.barButtons`, `editor.minimap.noticeShown`, `welcomePage.whatsNewSeen`, `ui.docBrowserWindowPlaced`, `ui.docBrowserByFolder`, `ui.editionNoticeShown`, `delphiVersion` |

## Experimentelle Funktionen

Riskante oder unreife Funktionen kommen als **experimentell** (#834): Sie haben einen eigenen Schalter, sind auf der Optionsseite und im Schnellschalter (#604) mit „Experimentell“ gekennzeichnet und nach der Installation aus. Der Hauptschalter `experimental.enabled` (*Tools › Optionen › Atlas › Allgemein*, Schnellschalter „Experimentelle Funktionen erlauben“, Vorgabe aus) gibt sie frei: Ist er aus, wirkt keine experimentelle Funktion, auch wenn ihr Schalter an ist; die Schalter behalten ihren Wert. Das Profil „Alles an“ (#723) schaltet sie nicht ein, dafür gibt es „Alles an, auch experimentell“. Statusfeld (Tooltip), Fehlerbericht und Diagnoselog nennen die wirksamen experimentellen Schalter (nur Schlüssel). Wird eine Funktion stabil, fällt `x-experimental` weg; ein gespeicherter Wert bleibt.

| Schlüssel | Ort | Seite | Herkunft |
|---|---|---|---|
| `tests.mutation` | Plugin (Registry `TestsMutation`) | Compiler | #1460 |
| `debug.threadFreeze` | Plugin (Registry `DebugThreadFreeze`) | Debuggen | #852 |
| `debug.asyncOrigin` | Plugin (Registry `DebugAsyncOrigin`) | Debuggen | #859 |
| `debug.profiler` | Plugin (Registry `DebugProfiler`) | Debuggen | #2057 |
| `debug.memoryTimeline.objectCount` | Plugin (Registry `DebugMemoryTimelineObjectCount`) | Debuggen | #858 |
| `debug.returnValues` | Plugin (Registry `DebugReturnValues`) | Debuggen | #844 |
| `debug.dragNextStatement` | Plugin (Registry `DebugDragNextStatement`) | Debuggen | #871 |
| `editor.multiCursor` | Plugin (Registry `MultiCursor`) | Editor | #589 |
| `editor.linkedEditing` | Plugin (Registry `LinkedEditing`) | Editor | #658 |
| `editor.smartPaste` | Plugin (Registry `SmartPaste`) | Editor | #515 |
| `editor.designerBar.align` | Plugin (Registry `DesignerAlign`) | Editor | #1442 |
| `designer.undo` | Plugin (Registry `DesignerUndo`) | Editor | #1887 |
| `editor.minimap` | Plugin (Registry `Minimap`) | Editor | #873 |
| `vcs.commitSplit` | Plugin (Registry `VcsCommitSplit`) | Versionsverwaltung | #2589 |
| `completion.typeConversion` | global (settings.json) | Vervollständigung | #490 |
| `completion.assignAllFields` | global (settings.json) | Vervollständigung | #491 |
| `refactoring.inline` | Projekt (atlas.json) | Vervollständigung | #103 |
| `refactoring.moveClass` | Projekt (atlas.json) | Vervollständigung | #103 |
| `refactoring.unitRenameFollowUp` | Projekt (atlas.json) | Vervollständigung | #512 |

## Optionsseite: Unterpunkte und Hauptschalter

*Tools › Optionen › Atlas* zeigt links einen Baum (#890): oben die Bereiche, darunter die Unterpunkte je Funktion. Der Hauptknoten eines Bereichs trägt dessen allgemeine Optionen und eine Übersicht aller Hauptschalter seiner Unterpunkte (mit „Details“). Jede Funktion mit Hauptschalter steht in einem eigenen Rahmen, der Schalter oben, die Unteroptionen eingerückt darunter. Ist ein Hauptschalter aus, sind alle Bedienelemente seiner Gruppe gesperrt (auch verschachtelte Gruppen); die Werte bleiben erhalten und werden mit gespeichert. Experimentelle Funktionen samt Hauptschalter sind gesperrt, solange `experimental.enabled` aus ist. Den Hauptschalter bestimmt `x-parent` im Plugin-Katalog, sonst die Präfixregel (längstes Präfix `P` mit boolescher Einstellung `P` oder `P.enabled`); den Unterpunkt `x-node` (Kennungen in `x-nodes`), sonst der Unterpunkt des Hauptschalters. Gliederung nach Seite (`x-page`) und Unterpunkt; eingerückt = Unteroption des Schalters darüber.

### Allgemein

- **Hauptknoten**
  - <a id="setting-completion.enabled"></a>`completion.enabled`
    - <a id="setting-teamFile.enabled"></a>`teamFile.enabled`
  - <a id="setting-diagnosticMode.enabled"></a>`diagnosticMode.enabled`
    - <a id="setting-diagnosticMode.pluginTimings"></a>`diagnosticMode.pluginTimings`
    - <a id="setting-diagnosticMode.slowThresholdMs"></a>`diagnosticMode.slowThresholdMs`
  - <a id="setting-diagnostics.processes"></a>`diagnostics.processes`
  - <a id="setting-diagnostics.hangAnalysis"></a>`diagnostics.hangAnalysis`
  - <a id="setting-diagnostics.packageLoadTimes"></a>`diagnostics.packageLoadTimes`
  - <a id="setting-diagnostics.mainThreadByModule"></a>`diagnostics.mainThreadByModule`
  - <a id="setting-diagnostics.stabilityLog"></a>`diagnostics.stabilityLog`
    - <a id="setting-diagnostics.stabilityDays"></a>`diagnostics.stabilityDays`
  - <a id="setting-server.statusWindow"></a>`server.statusWindow`
  - <a id="setting-analysis.enabled"></a>`analysis.enabled`
  - <a id="setting-experimental.enabled"></a>`experimental.enabled`
  - <a id="setting-editor.reloadExternal"></a>`editor.reloadExternal`
  - <a id="setting-editor.openForEdits"></a>`editor.openForEdits`
  - <a id="setting-server.path"></a>`server.path`
  - <a id="setting-ui.setupChecklist"></a>`ui.setupChecklist`
  - <a id="setting-ui.windowBars.hiddenControls"></a>`ui.windowBars.hiddenControls`
  - <a id="setting-settings.markModified"></a>`settings.markModified`
  - <a id="setting-settings.search"></a>`settings.search`
  - <a id="setting-help.enabled"></a>`help.enabled`
    - <a id="setting-help.source"></a>`help.source`
    - <a id="setting-help.docBrowser"></a>`help.docBrowser`
      - <a id="setting-help.docBrowser.linkWithEditor"></a>`help.docBrowser.linkWithEditor`
      - <a id="setting-help.docBrowser.visibility"></a>`help.docBrowser.visibility`
  - <a id="setting-vcs.sessionPerBranch"></a>`vcs.sessionPerBranch` – hängt an `vcs.enabled`

- **Statusfeld** (`general.statusField`)
  - <a id="setting-statusField.enabled"></a>`statusField.enabled`
    - <a id="setting-statusField.showSummary"></a>`statusField.showSummary`
    - <a id="setting-statusField.hidden"></a>`statusField.hidden`
    - <a id="setting-statusField.openToggles"></a>`statusField.openToggles`
    - <a id="setting-statusField.indexProgress"></a>`statusField.indexProgress`

- **Tastenkürzel-Tipps** (`general.shortcutTips`)
  - <a id="setting-shortcutTips.enabled"></a>`shortcutTips.enabled`
    - <a id="setting-shortcutTips.scope"></a>`shortcutTips.scope`

- **Benachrichtigungen** (`general.notifications`)
  - <a id="setting-notifications.enabled"></a>`notifications.enabled`
    - <a id="setting-notifications.sources"></a>`notifications.sources`
    - <a id="setting-notifications.maxEntries"></a>`notifications.maxEntries`

- **Einstellungen übertragen** (`general.transfer`)
  - <a id="setting-settings.exportImport"></a>`settings.exportImport`
    - <a id="setting-settings.backupBeforeImport"></a>`settings.backupBeforeImport`
    - <a id="setting-settings.exportSecrets"></a>`settings.exportSecrets`

- **Architektur** (`general.architecture`)
  - <a id="setting-architecture.enabled"></a>`architecture.enabled` – hängt an `analysis.enabled`
    - <a id="setting-architecture.scope"></a>`architecture.scope`
    - <a id="setting-architecture.includeLibraryUnits"></a>`architecture.includeLibraryUnits`
    - <a id="setting-architecture.centralUnits"></a>`architecture.centralUnits`

- **Code-Abfragen** (`general.query`)
  - <a id="setting-query.enabled"></a>`query.enabled` – hängt an `search.enabled`

- **Hotspots** (`general.hotspots`)
  - <a id="setting-hotspots.enabled"></a>`hotspots.enabled` – hängt an `analysis.enabled`
    - <a id="setting-hotspots.months"></a>`hotspots.months`
    - <a id="setting-hotspots.coupling.minCommits"></a>`hotspots.coupling.minCommits`

- **Aktivitätsleisten** (`general.activityBar`)
  - <a id="setting-ui.activityBar.enabled"></a>`ui.activityBar.enabled`
    - <a id="setting-ui.activityBar.mode"></a>`ui.activityBar.mode`
    - <a id="setting-ui.activityBar.items"></a>`ui.activityBar.items`
    - <a id="setting-ui.activityBar.badges"></a>`ui.activityBar.badges`

### Robustheit

- **Hauptknoten**
  - <a id="setting-diagnostics.hangGuard"></a>`diagnostics.hangGuard`
    - <a id="setting-diagnostics.hangGuardThresholdMs"></a>`diagnostics.hangGuardThresholdMs`
  - <a id="setting-diagnostics.handleWarnPercent"></a>`diagnostics.handleWarnPercent`
  - <a id="setting-robustness.hangThresholdMs"></a>`robustness.hangThresholdMs`
  - <a id="setting-robustness.providerTimeLimitMs"></a>`robustness.providerTimeLimitMs`
  - <a id="setting-robustness.hangHint"></a>`robustness.hangHint`
  - <a id="setting-server.statusPort"></a>`server.statusPort`

### Editor

- **Hauptknoten**
  - <a id="setting-highlight.inactiveDim"></a>`highlight.inactiveDim` – hängt an `completion.enabled`
  - <a id="setting-editor.dimUnusedUses"></a>`editor.dimUnusedUses` – hängt an `completion.enabled`
  - <a id="setting-editor.highlightMovableUses"></a>`editor.highlightMovableUses` – hängt an `completion.enabled`
  - <a id="setting-editor.recursionMarkers"></a>`editor.recursionMarkers`
    - <a id="setting-editor.recursionMarkers.depth"></a>`editor.recursionMarkers.depth`
  - <a id="setting-inlayHints.parameterNames"></a>`inlayHints.parameterNames`
  - <a id="setting-inlayHints.inferredTypes"></a>`inlayHints.inferredTypes`
  - <a id="setting-inlayHints.includeDefines"></a>`inlayHints.includeDefines`
  - <a id="setting-inlayHints.controlChars"></a>`inlayHints.controlChars`
  - <a id="setting-inlayHints.methodKind"></a>`inlayHints.methodKind`
  - <a id="setting-editor.blockEndLabels"></a>`editor.blockEndLabels`
    - <a id="setting-editor.blockEndLabels.minLines"></a>`editor.blockEndLabels.minLines`
  - <a id="setting-bookmarks.enabled"></a>`bookmarks.enabled`
    - <a id="setting-bookmarks.hoverPreview"></a>`bookmarks.hoverPreview`
    - <a id="setting-bookmarks.tours"></a>`bookmarks.tours`
  - <a id="setting-tests.coverage"></a>`tests.coverage` – hängt an `tests.enabled`
    - <a id="setting-tests.coverage.branches"></a>`tests.coverage.branches`
  - <a id="setting-navHistory.placeStack"></a>`navHistory.placeStack` – hängt an `navHistory.enabled`
  - <a id="setting-editor.inlineDiagnostics"></a>`editor.inlineDiagnostics`
  - <a id="setting-editor.trackLines"></a>`editor.trackLines`
  - <a id="setting-editor.pasteAs.objectKind"></a>`editor.pasteAs.objectKind`
  - <a id="setting-keys.pasteAs"></a>`keys.pasteAs`
  - <a id="setting-editor.continuePattern"></a>`editor.continuePattern` – hängt an `completion.enabled`
    - <a id="setting-editor.continuePattern.minLines"></a>`editor.continuePattern.minLines`
  - <a id="setting-editor.linkedEditing"></a>`editor.linkedEditing` (experimentell) – hängt an `completion.enabled`
  - <a id="setting-editor.smartPaste"></a>`editor.smartPaste` (experimentell) – hängt an `completion.enabled`
  - <a id="setting-hints.xmlDocExpand"></a>`hints.xmlDocExpand`
  - <a id="setting-hints.xmlDocMaxLines"></a>`hints.xmlDocMaxLines`
  - <a id="setting-navigation.mouseButtons"></a>`navigation.mouseButtons` – hängt an `navHistory.enabled`
  - <a id="setting-callHierarchy.diagram"></a>`callHierarchy.diagram`
  - <a id="setting-editor.breadcrumbsIdeColors"></a>`editor.breadcrumbsIdeColors`
  - <a id="setting-editor.breadcrumbsHideIdeToolbar"></a>`editor.breadcrumbsHideIdeToolbar`
  - <a id="setting-designer.enabled"></a>`designer.enabled`
  - <a id="setting-editor.methodPlacement"></a>`editor.methodPlacement`
  - <a id="setting-editor.regionFolds"></a>`editor.regionFolds`
  - <a id="setting-editor.blockFolds"></a>`editor.blockFolds`
    - <a id="setting-editor.blockFolds.minLines"></a>`editor.blockFolds.minLines`

- **Paarfärbung** (`editor.pairs`)
  - <a id="setting-highlight.pairColors"></a>`highlight.pairColors` – hängt an `completion.enabled`
    - <a id="setting-highlight.pairGuides"></a>`highlight.pairGuides`
    - <a id="setting-highlight.pairOwners"></a>`highlight.pairOwners`
    - <a id="setting-highlight.nestedRoutines"></a>`highlight.nestedRoutines`
    - <a id="setting-highlight.nestedRoutineBand"></a>`highlight.nestedRoutineBand`
    - <a id="setting-highlight.pairGuideWidth"></a>`highlight.pairGuideWidth`
    - <a id="setting-highlight.pairGuideOpacity"></a>`highlight.pairGuideOpacity`

- **Brotkrumenleiste** (`editor.breadcrumbs`)
  - <a id="setting-editor.breadcrumbs"></a>`editor.breadcrumbs`
    - <a id="setting-editor.breadcrumbsShowUnit"></a>`editor.breadcrumbsShowUnit`
    - <a id="setting-editor.breadcrumbsVisibility"></a>`editor.breadcrumbsVisibility`
    - <a id="setting-editor.breadcrumbsMemberBlocks"></a>`editor.breadcrumbsMemberBlocks`
    - <a id="setting-editor.breadcrumbsVisibilityMark"></a>`editor.breadcrumbsVisibilityMark`
    - <a id="setting-editor.breadcrumbsDeclarationBlocks"></a>`editor.breadcrumbsDeclarationBlocks`
    - <a id="setting-editor.breadcrumbsConditionals"></a>`editor.breadcrumbsConditionals`
    - <a id="setting-editor.breadcrumbsRegions"></a>`editor.breadcrumbsRegions`
    - <a id="setting-editor.breadcrumbsStatements"></a>`editor.breadcrumbsStatements`
    - <a id="setting-editor.breadcrumbsSectionCounts"></a>`editor.breadcrumbsSectionCounts`
    - <a id="setting-editor.breadcrumbsSectionAppend"></a>`editor.breadcrumbsSectionAppend`
    - <a id="setting-editor.breadcrumbsSectionCreate"></a>`editor.breadcrumbsSectionCreate`
    - <a id="setting-editor.breadcrumbsContextMenu"></a>`editor.breadcrumbsContextMenu`
    - <a id="setting-editor.breadcrumbsOverloads"></a>`editor.breadcrumbsOverloads`
    - <a id="setting-editor.breadcrumbsInterfaces"></a>`editor.breadcrumbsInterfaces`
    - <a id="setting-editor.breadcrumbsMetrics"></a>`editor.breadcrumbsMetrics`
    - <a id="setting-keys.breadcrumbs"></a>`keys.breadcrumbs`
    - <a id="setting-keys.sectionAppend"></a>`keys.sectionAppend`

- **Editorleiste** (`editor.toolbar`)
  - <a id="setting-editor.toolbar"></a>`editor.toolbar`
    - <a id="setting-editor.toolbar.position"></a>`editor.toolbar.position`
    - <a id="setting-editor.toolbar.items"></a>`editor.toolbar.items`
    - <a id="setting-editor.toolbar.returnButton"></a>`editor.toolbar.returnButton`
    - <a id="setting-editor.toolbar.labels"></a>`editor.toolbar.labels`

- **Atlas-Statusleiste** (`editor.statusBar`)
  - <a id="setting-editor.statusBar"></a>`editor.statusBar`
    - <a id="setting-editor.statusBar.items"></a>`editor.statusBar.items`
    - <a id="setting-editor.statusBar.tests"></a>`editor.statusBar.tests`

- **Designer-Leiste** (`editor.designerBar`)
  - <a id="setting-editor.designerBar"></a>`editor.designerBar` – hängt an `designer.enabled`
    - <a id="setting-editor.designerBar.searchKey"></a>`editor.designerBar.searchKey`
    - <a id="setting-editor.designerBar.searchStyle"></a>`editor.designerBar.searchStyle`
    - <a id="setting-designer.fuzzySearch"></a>`designer.fuzzySearch`
    - <a id="setting-editor.designerBar.tabOrderClick"></a>`editor.designerBar.tabOrderClick`
    - <a id="setting-designer.tabOrderOverlay"></a>`designer.tabOrderOverlay`
    - <a id="setting-designer.tabOrderPaths"></a>`designer.tabOrderPaths`
    - <a id="setting-designer.tabOrderColors"></a>`designer.tabOrderColors`
    - <a id="setting-editor.designerBar.align"></a>`editor.designerBar.align` (experimentell)
    - <a id="setting-designer.selectSimilar"></a>`designer.selectSimilar`
      - <a id="setting-designer.selectSimilar.includeDescendants"></a>`designer.selectSimilar.includeDescendants`
      - <a id="setting-designer.selectSimilar.scope"></a>`designer.selectSimilar.scope`
    - <a id="setting-designer.selectionSets"></a>`designer.selectionSets`
      - <a id="setting-designer.selectionSets.shortcuts"></a>`designer.selectionSets.shortcuts`
      - <a id="setting-designer.selectionSets.storage"></a>`designer.selectionSets.storage`
      - <a id="setting-designer.selectionSets.saveKey"></a>`designer.selectionSets.saveKey`
    - <a id="setting-designer.propertySearch"></a>`designer.propertySearch`
    - <a id="setting-designer.usages"></a>`designer.usages`
      - <a id="setting-designer.usages.statusCount"></a>`designer.usages.statusCount`
      - <a id="setting-designer.usages.scope"></a>`designer.usages.scope`
      - <a id="setting-designer.usages.key"></a>`designer.usages.key`
    - <a id="setting-designer.spatialNavigation"></a>`designer.spatialNavigation`
      - <a id="setting-designer.spatialNavigation.crossContainers"></a>`designer.spatialNavigation.crossContainers`
    - <a id="setting-designer.fitToText"></a>`designer.fitToText`
      - <a id="setting-designer.fitToText.minWidth"></a>`designer.fitToText.minWidth`
      - <a id="setting-designer.fitToText.padding"></a>`designer.fitToText.padding`
      - <a id="setting-designer.fitToText.sources"></a>`designer.fitToText.sources`
    - <a id="setting-designer.buttonBar"></a>`designer.buttonBar`
      - <a id="setting-designer.buttonBar.order"></a>`designer.buttonBar.order`
      - <a id="setting-designer.buttonBar.position"></a>`designer.buttonBar.position`
      - <a id="setting-designer.buttonBar.gap"></a>`designer.buttonBar.gap`
      - <a id="setting-designer.buttonBar.margin"></a>`designer.buttonBar.margin`
      - <a id="setting-designer.buttonBar.setModalResult"></a>`designer.buttonBar.setModalResult`
      - <a id="setting-designer.buttonBar.roles"></a>`designer.buttonBar.roles`
    - <a id="setting-designer.gapHandles"></a>`designer.gapHandles`
      - <a id="setting-designer.gapHandles.snapValues"></a>`designer.gapHandles.snapValues`
      - <a id="setting-designer.gapHandles.anchor"></a>`designer.gapHandles.anchor`
    - <a id="setting-designer.multiResize"></a>`designer.multiResize`
      - <a id="setting-designer.multiResize.mode"></a>`designer.multiResize.mode`
      - <a id="setting-designer.multiResize.leftTopHandles"></a>`designer.multiResize.leftTopHandles`
    - <a id="setting-designer.selectionBar"></a>`designer.selectionBar`
      - <a id="setting-designer.selectionBar.mode"></a>`designer.selectionBar.mode`
      - <a id="setting-designer.selectionBar.delayMs"></a>`designer.selectionBar.delayMs`
      - <a id="setting-designer.selectionBar.items"></a>`designer.selectionBar.items`
      - <a id="setting-designer.selectionBar.key"></a>`designer.selectionBar.key`
    - <a id="setting-designer.magnifier"></a>`designer.magnifier`
      - <a id="setting-designer.magnifier.zoom"></a>`designer.magnifier.zoom`
      - <a id="setting-designer.magnifier.grid"></a>`designer.magnifier.grid`
      - <a id="setting-designer.magnifier.edges"></a>`designer.magnifier.edges`
      - <a id="setting-designer.magnifier.key"></a>`designer.magnifier.key`
    - <a id="setting-designer.undo"></a>`designer.undo` (experimentell)
      - <a id="setting-designer.undoSteps"></a>`designer.undoSteps`
  - <a id="setting-designer.showInDesigner"></a>`designer.showInDesigner` – hängt an `designer.enabled`
    - <a id="setting-designer.showInDesigner.key"></a>`designer.showInDesigner.key`
  - <a id="setting-designer.measureDistances"></a>`designer.measureDistances` – hängt an `designer.enabled`
    - <a id="setting-designer.measureAltKey"></a>`designer.measureAltKey`
  - <a id="setting-designer.resizePreview"></a>`designer.resizePreview` – hängt an `designer.enabled`
    - <a id="setting-designer.resizePreviewSizes"></a>`designer.resizePreviewSizes`
    - <a id="setting-designer.resizePreviewShowAnchors"></a>`designer.resizePreviewShowAnchors`
  - <a id="setting-designer.scalePreview"></a>`designer.scalePreview` – hängt an `designer.enabled`
    - <a id="setting-designer.scalePreviewLevels"></a>`designer.scalePreviewLevels`
    - <a id="setting-designer.scalePreviewScreens"></a>`designer.scalePreviewScreens`
    - <a id="setting-designer.longTextFactor"></a>`designer.longTextFactor`
  - <a id="setting-designer.nameSuggest"></a>`designer.nameSuggest` – hängt an `designer.enabled`
    - <a id="setting-designer.nameSuggestSources"></a>`designer.nameSuggestSources`
    - <a id="setting-designer.nameSuggestUmlauts"></a>`designer.nameSuggestUmlauts`
    - <a id="setting-designer.nameSuggestRenameHandlers"></a>`designer.nameSuggestRenameHandlers`
    - <a id="setting-designer.nameSuggestPrefixes"></a>`designer.nameSuggestPrefixes`
  - <a id="setting-designer.structure"></a>`designer.structure` – hängt an `designer.enabled`
    - <a id="setting-designer.structureHideOnForm"></a>`designer.structureHideOnForm`
  - <a id="setting-designer.structureReparent"></a>`designer.structureReparent` – hängt an `designer.enabled`
  - <a id="setting-designer.dataBindings"></a>`designer.dataBindings` – hängt an `designer.enabled`
  - <a id="setting-designer.extractFrame"></a>`designer.extractFrame` – hängt an `designer.enabled`
  - <a id="setting-designer.eventMap"></a>`designer.eventMap` – hängt an `designer.enabled`
  - <a id="setting-designer.rememberButtons"></a>`designer.rememberButtons` – hängt an `designer.enabled`
  - <a id="setting-designer.layout"></a>`designer.layout` – hängt an `designer.enabled`
    - <a id="setting-designer.layout.name"></a>`designer.layout.name`
    - <a id="setting-designer.layout.returnTo"></a>`designer.layout.returnTo`
    - <a id="setting-designer.layout.skipWhileDebugging"></a>`designer.layout.skipWhileDebugging`
  - <a id="setting-designer.duplicateRow"></a>`designer.duplicateRow` – hängt an `designer.enabled`
    - <a id="setting-designer.duplicateRow.shareEvents"></a>`designer.duplicateRow.shareEvents`
    - <a id="setting-designer.duplicateRow.defaultGap"></a>`designer.duplicateRow.defaultGap`
  - <a id="setting-designer.insertSpace"></a>`designer.insertSpace` – hängt an `designer.enabled`
    - <a id="setting-designer.insertSpace.growParent"></a>`designer.insertSpace.growParent`
  - <a id="setting-designer.fitContainer"></a>`designer.fitContainer` – hängt an `designer.enabled`
    - <a id="setting-designer.fitContainer.padding"></a>`designer.fitContainer.padding`
    - <a id="setting-designer.fitContainer.alignTopLeft"></a>`designer.fitContainer.alignTopLeft`
  - <a id="setting-designer.nearAlignment"></a>`designer.nearAlignment` – hängt an `designer.enabled`
    - <a id="setting-designer.nearAlignment.tolerance"></a>`designer.nearAlignment.tolerance`
    - <a id="setting-designer.nearAlignment.baseline"></a>`designer.nearAlignment.baseline`
    - <a id="setting-designer.nearAlignment.ignoreClasses"></a>`designer.nearAlignment.ignoreClasses`
  - <a id="setting-designer.defaultSizes"></a>`designer.defaultSizes` – hängt an `designer.enabled`
    - <a id="setting-designer.defaultSizes.table"></a>`designer.defaultSizes.table`
    - <a id="setting-designer.defaultSizes.applyOnInsert"></a>`designer.defaultSizes.applyOnInsert`
    - <a id="setting-designer.defaultSizes.markDeviations"></a>`designer.defaultSizes.markDeviations`
  - <a id="setting-designer.zOrder"></a>`designer.zOrder` – hängt an `designer.enabled`
    - <a id="setting-designer.zOrder.shortcuts"></a>`designer.zOrder.shortcuts`
    - <a id="setting-designer.zOrder.includeParents"></a>`designer.zOrder.includeParents`
  - <a id="setting-designer.propertyPainter"></a>`designer.propertyPainter` – hängt an `designer.enabled`
    - <a id="setting-designer.propertyPainter.defaultGroups"></a>`designer.propertyPainter.defaultGroups`
    - <a id="setting-designer.propertyPainter.rememberPerClass"></a>`designer.propertyPainter.rememberPerClass`
  - <a id="setting-designer.suggestAnchors"></a>`designer.suggestAnchors` – hängt an `designer.enabled`
    - <a id="setting-designer.suggestAnchors.edgeDistance"></a>`designer.suggestAnchors.edgeDistance`
    - <a id="setting-designer.suggestAnchors.keepExisting"></a>`designer.suggestAnchors.keepExisting`
    - <a id="setting-designer.suggestAnchors.fillClasses"></a>`designer.suggestAnchors.fillClasses`
  - <a id="setting-designer.textTable"></a>`designer.textTable` – hängt an `designer.enabled`
    - <a id="setting-designer.textTable.checks"></a>`designer.textTable.checks`
    - <a id="setting-designer.textTable.synonyms"></a>`designer.textTable.synonyms`
    - <a id="setting-designer.textTable.excludeProperties"></a>`designer.textTable.excludeProperties`
  - <a id="setting-designer.labelPairs"></a>`designer.labelPairs` – hängt an `designer.enabled`
    - <a id="setting-designer.labelPairs.baseline"></a>`designer.labelPairs.baseline`
    - <a id="setting-designer.labelPairs.focusControl"></a>`designer.labelPairs.focusControl`
    - <a id="setting-designer.labelPairs.moveTogether"></a>`designer.labelPairs.moveTogether`
    - <a id="setting-designer.labelPairs.pairDistance"></a>`designer.labelPairs.pairDistance`
    - <a id="setting-designer.labelPairs.newLabelPosition"></a>`designer.labelPairs.newLabelPosition`
    - <a id="setting-designer.labelPairs.abbreviations"></a>`designer.labelPairs.abbreviations`
  - <a id="setting-designer.arrangeForm"></a>`designer.arrangeForm` – hängt an `designer.enabled`
    - <a id="setting-designer.arrangeForm.rowGap"></a>`designer.arrangeForm.rowGap`
    - <a id="setting-designer.arrangeForm.labelGap"></a>`designer.arrangeForm.labelGap`
    - <a id="setting-designer.arrangeForm.labelAlign"></a>`designer.arrangeForm.labelAlign`
    - <a id="setting-designer.arrangeForm.equalFieldWidth"></a>`designer.arrangeForm.equalFieldWidth`
    - <a id="setting-designer.arrangeForm.twoPerRow"></a>`designer.arrangeForm.twoPerRow`
    - <a id="setting-designer.arrangeForm.setTabOrder"></a>`designer.arrangeForm.setTabOrder`
  - <a id="setting-designer.wrapInContainer"></a>`designer.wrapInContainer` – hängt an `designer.enabled`
    - <a id="setting-designer.wrapInContainer.padding"></a>`designer.wrapInContainer.padding`
    - <a id="setting-designer.wrapInContainer.defaultClass"></a>`designer.wrapInContainer.defaultClass`
    - <a id="setting-designer.wrapInContainer.classes"></a>`designer.wrapInContainer.classes`
  - <a id="setting-designer.fontsColors"></a>`designer.fontsColors` – hängt an `designer.enabled`
    - <a id="setting-designer.fontsColors.restoreParent"></a>`designer.fontsColors.restoreParent`
    - <a id="setting-designer.fontsColors.ignoreColors"></a>`designer.fontsColors.ignoreColors`
  - <a id="setting-designer.groups"></a>`designer.groups` – hängt an `designer.enabled`
    - <a id="setting-designer.groups.memberClick"></a>`designer.groups.memberClick`
    - <a id="setting-designer.groups.storage"></a>`designer.groups.storage`
  - <a id="setting-designer.inlineCaption"></a>`designer.inlineCaption` – hängt an `designer.enabled`
    - <a id="setting-designer.inlineCaption.slowDoubleClick"></a>`designer.inlineCaption.slowDoubleClick`
    - <a id="setting-designer.inlineCaption.autoWidth"></a>`designer.inlineCaption.autoWidth`
    - <a id="setting-designer.inlineCaption.key"></a>`designer.inlineCaption.key`
    - <a id="setting-designer.inlineCaption.properties"></a>`designer.inlineCaption.properties`

- **Mitlaufender Kopf** (`editor.stickyScroll`)
  - <a id="setting-editor.stickyScroll"></a>`editor.stickyScroll` – hängt an `completion.enabled`
    - <a id="setting-editor.stickyScrollMaxLines"></a>`editor.stickyScrollMaxLines`
    - <a id="setting-editor.stickyScrollTypes"></a>`editor.stickyScrollTypes`
    - <a id="setting-editor.stickyScrollRoutines"></a>`editor.stickyScrollRoutines`
    - <a id="setting-editor.stickyScrollBlocks"></a>`editor.stickyScrollBlocks`
    - <a id="setting-editor.stickyScrollLoops"></a>`editor.stickyScrollLoops`
    - <a id="setting-editor.stickyScrollTry"></a>`editor.stickyScrollTry`
    - <a id="setting-editor.stickyScrollCase"></a>`editor.stickyScrollCase`
    - <a id="setting-editor.stickyScrollWith"></a>`editor.stickyScrollWith`
    - <a id="setting-editor.stickyScrollBlockMinLines"></a>`editor.stickyScrollBlockMinLines`

- **Minimap** (`editor.minimap`)
  - <a id="setting-editor.minimap"></a>`editor.minimap` (experimentell)
    - <a id="setting-editor.minimap.render"></a>`editor.minimap.render`
    - <a id="setting-editor.minimap.width"></a>`editor.minimap.width`
    - <a id="setting-editor.minimap.scale"></a>`editor.minimap.scale`
    - <a id="setting-editor.minimap.maxColumn"></a>`editor.minimap.maxColumn`
    - <a id="setting-editor.minimap.side"></a>`editor.minimap.side`
    - <a id="setting-editor.minimap.showSlider"></a>`editor.minimap.showSlider`
    - <a id="setting-editor.minimap.sectionHeaders"></a>`editor.minimap.sectionHeaders`
    - <a id="setting-editor.minimap.highlightMethod"></a>`editor.minimap.highlightMethod`
    - <a id="setting-editor.minimap.markers"></a>`editor.minimap.markers`
    - <a id="setting-editor.minimap.clickJumps"></a>`editor.minimap.clickJumps`

- **Änderungsmarken** (`editor.gitGutter`)
  - <a id="setting-editor.gitGutter"></a>`editor.gitGutter`
    - <a id="setting-editor.gitGutter.base"></a>`editor.gitGutter.base`
    - <a id="setting-editor.gitInlineDiff"></a>`editor.gitInlineDiff`
    - <a id="setting-editor.gitStageHunks"></a>`editor.gitStageHunks`
    - <a id="setting-keys.nextChange"></a>`keys.nextChange`
    - <a id="setting-keys.previousChange"></a>`keys.previousChange`
  - <a id="setting-editor.shelveHunks"></a>`editor.shelveHunks`
  - <a id="setting-editor.gitBlame"></a>`editor.gitBlame`

- **Atlas-Spalte** (`editor.gutterColumn`)
  - <a id="setting-editor.gutterColumn"></a>`editor.gutterColumn`
    - <a id="setting-editor.gutterColumn.problems"></a>`editor.gutterColumn.problems`
    - <a id="setting-editor.gutterColumn.codeActions"></a>`editor.gutterColumn.codeActions`
    - <a id="setting-editor.gutterColumn.overrides"></a>`editor.gutterColumn.overrides`

- **Gleichen Text hervorheben** (`editor.selectionMatches`)
  - <a id="setting-highlight.selectionMatches"></a>`highlight.selectionMatches`
    - <a id="setting-highlight.selectionMatches.minLength"></a>`highlight.selectionMatches.minLength`
    - <a id="setting-highlight.selectionMatches.caseSensitive"></a>`highlight.selectionMatches.caseSensitive`
    - <a id="setting-highlight.selectionMatches.wholeWord"></a>`highlight.selectionMatches.wholeWord`
    - <a id="setting-highlight.selectionMatches.navigateF3"></a>`highlight.selectionMatches.navigateF3`
    - <a id="setting-highlight.selectionMatches.maxMatches"></a>`highlight.selectionMatches.maxMatches`

- **Austrittspunkte** (`editor.exitPoints`)
  - <a id="setting-editor.exitPoints"></a>`editor.exitPoints`
    - <a id="setting-editor.exitPoints.exceptions"></a>`editor.exitPoints.exceptions`
    - <a id="setting-editor.exitPoints.loops"></a>`editor.exitPoints.loops`
    - <a id="setting-editor.exitPoints.badge"></a>`editor.exitPoints.badge`

- **Neu zugewiesene Variablen** (`highlight.reassigned`)
  - <a id="setting-highlight.reassigned"></a>`highlight.reassigned`
    - <a id="setting-highlight.reassigned.targets"></a>`highlight.reassigned.targets`
    - <a id="setting-highlight.reassigned.style"></a>`highlight.reassigned.style`
    - <a id="setting-highlight.reassigned.color"></a>`highlight.reassigned.color`

- **Typ des Ausdrucks** (`hints.expressionType`)
  - <a id="setting-hints.expressionType"></a>`hints.expressionType`
    - <a id="setting-hints.expressionType.conversions"></a>`hints.expressionType.conversions`
    - <a id="setting-hints.expressionType.constValue"></a>`hints.expressionType.constValue`
    - <a id="setting-hints.expressionType.radix"></a>`hints.expressionType.radix`
    - <a id="setting-keys.expressionType"></a>`keys.expressionType`

- **Übersichtsleiste** (`editor.overviewRuler`)
  - <a id="setting-editor.overviewRuler"></a>`editor.overviewRuler`
    - <a id="setting-editor.overviewRulerKinds"></a>`editor.overviewRulerKinds`

- **Kommentare fortsetzen** (`editor.continueComments`)
  - <a id="setting-editor.continueComments"></a>`editor.continueComments` – hängt an `completion.enabled`
    - <a id="setting-editor.continueComments.lineComments"></a>`editor.continueComments.lineComments`
    - <a id="setting-editor.continueComments.lists"></a>`editor.continueComments.lists`
    - <a id="setting-editor.continueComments.blockPrefix"></a>`editor.continueComments.blockPrefix`

- **Markierung umschließen** (`editor.wrapSelection`)
  - <a id="setting-editor.wrapSelection"></a>`editor.wrapSelection`
    - <a id="setting-editor.wrapSelection.chars"></a>`editor.wrapSelection.chars`

- **Anweisung vervollständigen** (`editor.completeStatement`)
  - <a id="setting-editor.completeStatement"></a>`editor.completeStatement`
    - <a id="setting-keys.completeStatement"></a>`keys.completeStatement`
    - <a id="setting-editor.completeStatement.beginEnd"></a>`editor.completeStatement.beginEnd`
    - <a id="setting-editor.completeStatement.tryKind"></a>`editor.completeStatement.tryKind`
    - <a id="setting-editor.completeStatement.methodBody"></a>`editor.completeStatement.methodBody`

- **Formatieren** (`editor.format`)
  - <a id="setting-editor.format"></a>`editor.format`
    - <a id="setting-keys.format"></a>`keys.format`

- **Mehrere Einfügemarken** (`editor.multiCursor`)
  - <a id="setting-editor.multiCursor"></a>`editor.multiCursor` (experimentell) – hängt an `completion.enabled`
    - <a id="setting-editor.multiCursorModifier"></a>`editor.multiCursorModifier`
    - <a id="setting-editor.multiCursor.box"></a>`editor.multiCursor.box`
      - <a id="setting-editor.multiCursor.boxShortLines"></a>`editor.multiCursor.boxShortLines`
      - <a id="setting-keys.multiCursor.boxUp"></a>`keys.multiCursor.boxUp`
      - <a id="setting-keys.multiCursor.boxDown"></a>`keys.multiCursor.boxDown`
      - <a id="setting-keys.multiCursor.boxLeft"></a>`keys.multiCursor.boxLeft`
      - <a id="setting-keys.multiCursor.boxRight"></a>`keys.multiCursor.boxRight`
    - <a id="setting-keys.multiCursor.next"></a>`keys.multiCursor.next`
    - <a id="setting-keys.multiCursor.skip"></a>`keys.multiCursor.skip`
    - <a id="setting-keys.multiCursor.lineEnds"></a>`keys.multiCursor.lineEnds`
    - <a id="setting-keys.multiCursor.above"></a>`keys.multiCursor.above`
    - <a id="setting-keys.multiCursor.below"></a>`keys.multiCursor.below`
    - <a id="setting-keys.multiCursor.sequence"></a>`keys.multiCursor.sequence`

- **Notizen und Lesezeichen** (`editor.notes`)
  - <a id="setting-notes.enabled"></a>`notes.enabled` – hängt an `bookmarks.enabled`
    - <a id="setting-notes.reminders"></a>`notes.reminders`
    - <a id="setting-notes.keepAfterHandoff"></a>`notes.keepAfterHandoff`
  - <a id="setting-bookmarks.named"></a>`bookmarks.named` – hängt an `bookmarks.enabled`
    - <a id="setting-bookmarks.shared"></a>`bookmarks.shared`
    - <a id="setting-bookmarks.groups.autoDone"></a>`bookmarks.groups.autoDone`

- **Schnelle Lesezeichen** (`editor.quickBookmarks`)
  - <a id="setting-bookmarks.quick"></a>`bookmarks.quick` – hängt an `bookmarks.enabled`
    - <a id="setting-bookmarks.quick.gutter"></a>`bookmarks.quick.gutter`
      - <a id="setting-bookmarks.quick.gutterClick"></a>`bookmarks.quick.gutterClick`
    - <a id="setting-bookmarks.quick.numberedKeys"></a>`bookmarks.quick.numberedKeys`
    - <a id="setting-bookmarks.quick.key"></a>`bookmarks.quick.key`
    - <a id="setting-bookmarks.quick.chordWait"></a>`bookmarks.quick.chordWait`
    - <a id="setting-bookmarks.quick.scope"></a>`bookmarks.quick.scope`
    - <a id="setting-bookmarks.quick.importIde"></a>`bookmarks.quick.importIde`

- **Code Lens und Kennzahlen** (`editor.codeLens`)
  - <a id="setting-codeLens.metrics"></a>`codeLens.metrics` – hängt an `analysis.enabled`
  - <a id="setting-metrics"></a>`metrics` – hängt an `completion.enabled`
  - <a id="setting-codeLens.tests"></a>`codeLens.tests` – hängt an `tests.run`
    - <a id="setting-tests.stale"></a>`tests.stale`
      - <a id="setting-tests.stale.units"></a>`tests.stale.units`
  - <a id="setting-codeLens.coveredBy"></a>`codeLens.coveredBy` – hängt an `tests.run`
    - <a id="setting-tests.coveredBy.depth"></a>`tests.coveredBy.depth`
    - <a id="setting-tests.coveredBy.private"></a>`tests.coveredBy.private`
  - <a id="setting-codeLens.untested"></a>`codeLens.untested` – hängt an `tests.run`
    - <a id="setting-tests.untested.warnPercent"></a>`tests.untested.warnPercent`
  - <a id="setting-todos.list"></a>`todos.list`
  - <a id="setting-baseline.update"></a>`baseline.update` – hängt an `ruleChecks.enabled`
  - <a id="setting-metrics.report"></a>`metrics.report`
  - <a id="setting-dfmRules.apply"></a>`dfmRules.apply` – hängt an `ruleChecks.enabled`
  - <a id="setting-codeLens.testUnit"></a>`codeLens.testUnit` – hängt an `completion.enabled`

- **Wer gibt das frei?** (`editor.ownershipHints`)
  - <a id="setting-editor.ownershipHints"></a>`editor.ownershipHints` – hängt an `ruleChecks.enabled`
    - <a id="setting-editor.ownershipHints.onlyProblems"></a>`editor.ownershipHints.onlyProblems`

- **Mausrad und Rückgängig** (`editor.wheelUndo`)
  - <a id="setting-editor.shiftWheelHScroll"></a>`editor.shiftWheelHScroll`
  - <a id="setting-editor.selectWhileWheel"></a>`editor.selectWhileWheel`
  - <a id="setting-editor.undoSingleStep"></a>`editor.undoSingleStep`

- **Code-Vorlagen** (`editor.codeTemplates`)
  - <a id="setting-editor.templateScripts"></a>`editor.templateScripts`
    - <a id="setting-editor.templateScripts.builtins"></a>`editor.templateScripts.builtins`

- **Reiter „Atlas“** (`editor.unitTab`)
  - <a id="setting-editor.unitTab"></a>`editor.unitTab`
    - <a id="setting-editor.unitTab.sections"></a>`editor.unitTab.sections`

### Compiler

- **Hauptknoten**
  - <a id="setting-buildTools.enabled"></a>`buildTools.enabled`
    - <a id="setting-build.compilerSwitches"></a>`build.compilerSwitches`
      - <a id="setting-build.showSwitchesInStatusBar"></a>`build.showSwitchesInStatusBar`
    - <a id="setting-build.runtimeFilesAfterRelease"></a>`build.runtimeFilesAfterRelease`
    - <a id="setting-build.analyzeExeSize"></a>`build.analyzeExeSize`
    - <a id="setting-build.reloadPackages"></a>`build.reloadPackages`
    - <a id="setting-build.tabMarkers"></a>`build.tabMarkers`
    - <a id="setting-build.internalErrorHelp"></a>`build.internalErrorHelp`
    - <a id="setting-build.interfaceChangeCost"></a>`build.interfaceChangeCost`
    - <a id="setting-dialogs.projectOptionsSearch"></a>`dialogs.projectOptionsSearch`
    - <a id="setting-dialogs.pathEditor"></a>`dialogs.pathEditor`
    - <a id="setting-build.searchPathDoctor"></a>`build.searchPathDoctor`
    - <a id="setting-build.conditionalSymbols"></a>`build.conditionalSymbols`
    - <a id="setting-build.obsoleteBranches"></a>`build.obsoleteBranches`
    - <a id="setting-build.stopRunningProgram"></a>`build.stopRunningProgram`
    - <a id="setting-build.autoRebuild"></a>`build.autoRebuild`
    - <a id="setting-dialogs.versionInfo"></a>`dialogs.versionInfo`
      - <a id="setting-dialogs.versionInfo.autoIncrement"></a>`dialogs.versionInfo.autoIncrement`
  - <a id="setting-buildPipeline.enabled"></a>`buildPipeline.enabled`
    - <a id="setting-build.zeroHints"></a>`build.zeroHints`
    - <a id="setting-build.summary"></a>`build.summary`
      - <a id="setting-build.summary.compare"></a>`build.summary.compare`
        - <a id="setting-build.summary.sizePercent"></a>`build.summary.sizePercent`
        - <a id="setting-build.summary.durationPercent"></a>`build.summary.durationPercent`
    - <a id="setting-build.warningsAsErrors"></a>`build.warningsAsErrors`
    - <a id="setting-build.gate"></a>`build.gate`
    - <a id="setting-build.gateTimeoutMs"></a>`build.gateTimeoutMs`
    - <a id="setting-build.gateByBranch"></a>`build.gateByBranch`
    - <a id="setting-build.gateOverride"></a>`build.gateOverride`
    - <a id="setting-build.gateCoChange"></a>`build.gateCoChange`
    - <a id="setting-buildPipeline.sdkCheck"></a>`buildPipeline.sdkCheck`
    - <a id="setting-buildPipeline.delivery"></a>`buildPipeline.delivery`
      - <a id="setting-buildPipeline.delivery.checks"></a>`buildPipeline.delivery.checks`
    - <a id="setting-buildPipeline.buildEvents"></a>`buildPipeline.buildEvents`
    - <a id="setting-buildPipeline.deploymentCheck"></a>`buildPipeline.deploymentCheck`
    - <a id="setting-build.sourceInfo"></a>`build.sourceInfo`
      - <a id="setting-build.sourceInfo.file"></a>`build.sourceInfo.file`
      - <a id="setting-build.sourceInfo.versionKey"></a>`build.sourceInfo.versionKey`
      - <a id="setting-build.sourceInfo.incrementBuild"></a>`build.sourceInfo.incrementBuild`
  - <a id="setting-tests.enabled"></a>`tests.enabled`
    - <a id="setting-tests.leakSetup"></a>`tests.leakSetup`
  - <a id="setting-build.showInterfaceCost"></a>`build.showInterfaceCost`
  - <a id="setting-build.dimFollowUpErrors"></a>`build.dimFollowUpErrors`
  - <a id="setting-build.errorInsightCheck"></a>`build.errorInsightCheck`
  - <a id="setting-build.ruleGaps"></a>`build.ruleGaps`
  - <a id="setting-build.notifyAfterSeconds"></a>`build.notifyAfterSeconds`
  - <a id="setting-build.checkGroupOrder"></a>`build.checkGroupOrder`
  - <a id="setting-build.checkOutputDirs"></a>`build.checkOutputDirs`
  - <a id="setting-build.checkDcus"></a>`build.checkDcus`
  - <a id="setting-build.matrix"></a>`build.matrix`
  - <a id="setting-build.snapshots"></a>`build.snapshots`
  - <a id="setting-build.slowBuildPercent"></a>`build.slowBuildPercent`
  - <a id="setting-build.twin.enabled"></a>`build.twin.enabled`
    - <a id="setting-build.twin.way"></a>`build.twin.way`
    - <a id="setting-build.twin.script"></a>`build.twin.script`
    - <a id="setting-build.twin.targets"></a>`build.twin.targets`
    - <a id="setting-build.twin.trigger"></a>`build.twin.trigger`
    - <a id="setting-build.twin.snapshot"></a>`build.twin.snapshot`
    - <a id="setting-build.twin.tests"></a>`build.twin.tests`

- **Probleme** (`compiler.problems`)
  - <a id="setting-problems.enabled"></a>`problems.enabled` – hängt an `completion.enabled`
    - <a id="setting-problems.statusCounter"></a>`problems.statusCounter`
    - <a id="setting-problems.hideWhileDebugging"></a>`problems.hideWhileDebugging`

- **Nach dem Speichern** (`compiler.afterSave`)
  - <a id="setting-build.checkOnSave"></a>`build.checkOnSave`
    - <a id="setting-build.checkOnSaveDelayMs"></a>`build.checkOnSaveDelayMs`
    - <a id="setting-build.checkOnSaveMaxMs"></a>`build.checkOnSaveMaxMs`
  - <a id="setting-compiler.onSave"></a>`compiler.onSave`

- **Tests** (`compiler.tests`)
  - <a id="setting-tests.run"></a>`tests.run` – hängt an `tests.enabled`
    - <a id="setting-tests.afterBuild"></a>`tests.afterBuild`
    - <a id="setting-tests.affected"></a>`tests.affected`
      - <a id="setting-tests.affectedDepth"></a>`tests.affectedDepth`
      - <a id="setting-tests.affectedBeforeCommit"></a>`tests.affectedBeforeCommit`
      - <a id="setting-tests.onSave"></a>`tests.onSave`
        - <a id="setting-tests.onSave.max"></a>`tests.onSave.max`
    - <a id="setting-tests.failureAtAssert"></a>`tests.failureAtAssert`
      - <a id="setting-tests.failureInline"></a>`tests.failureInline`
    - <a id="setting-tests.compare"></a>`tests.compare`
      - <a id="setting-tests.compare.format"></a>`tests.compare.format`
      - <a id="setting-tests.approvalFiles"></a>`tests.approvalFiles`
    - <a id="setting-tests.showDuration"></a>`tests.showDuration`
      - <a id="setting-tests.slowMs"></a>`tests.slowMs`
    - <a id="setting-tests.testTimeoutSec"></a>`tests.testTimeoutSec`
    - <a id="setting-tests.flaky"></a>`tests.flaky`
      - <a id="setting-tests.flaky.runs"></a>`tests.flaky.runs`
    - <a id="setting-tests.benchmark.runs"></a>`tests.benchmark.runs`
    - <a id="setting-tests.runChanges"></a>`tests.runChanges`
    - <a id="setting-tests.slowdown"></a>`tests.slowdown`
      - <a id="setting-tests.slowdown.factor"></a>`tests.slowdown.factor`
      - <a id="setting-tests.slowdown.minMs"></a>`tests.slowdown.minMs`
    - <a id="setting-tests.bisect"></a>`tests.bisect`
      - <a id="setting-tests.bisect.repeats"></a>`tests.bisect.repeats`
    - <a id="setting-tests.breakingCommit"></a>`tests.breakingCommit`
    - <a id="setting-tests.breakingChange"></a>`tests.breakingChange`
    - <a id="setting-tests.window"></a>`tests.window`
      - <a id="setting-tests.window.openOnFailure"></a>`tests.window.openOnFailure`
      - <a id="setting-tests.groupByCause"></a>`tests.groupByCause`
      - <a id="setting-tests.lists"></a>`tests.lists`
        - <a id="setting-tests.lists.runKey"></a>`tests.lists.runKey`
    - <a id="setting-tests.failedFirst"></a>`tests.failedFirst`
    - <a id="setting-tests.log"></a>`tests.log`
      - <a id="setting-tests.log.maxLines"></a>`tests.log.maxLines`
    - <a id="setting-tests.lastRun"></a>`tests.lastRun`
    - <a id="setting-tests.testCaseTable"></a>`tests.testCaseTable`
    - <a id="setting-tests.boundaryCases"></a>`tests.boundaryCases`
      - <a id="setting-tests.boundaryCases.maxCases"></a>`tests.boundaryCases.maxCases`
    - <a id="setting-tests.mutation"></a>`tests.mutation` (experimentell)
      - <a id="setting-tests.mutation.marks"></a>`tests.mutation.marks`
      - <a id="setting-tests.mutation.timeoutSec"></a>`tests.mutation.timeoutSec`
      - <a id="setting-tests.mutation.suggest"></a>`tests.mutation.suggest`
      - <a id="setting-tests.mutation.operators"></a>`tests.mutation.operators`
      - <a id="setting-tests.mutation.tests"></a>`tests.mutation.tests`
    - <a id="setting-tests.profile.wideUnits"></a>`tests.profile.wideUnits`
    - <a id="setting-tests.leaks"></a>`tests.leaks`
    - <a id="setting-tests.repeat.count"></a>`tests.repeat.count`
    - <a id="setting-tests.buildFirst"></a>`tests.buildFirst`

- **Startprofile** (`compiler.startProfiles`)
  - <a id="setting-startProfiles.enabled"></a>`startProfiles.enabled` – hängt an `buildTools.enabled`
    - <a id="setting-startProfiles.statusField"></a>`startProfiles.statusField`

- **Beim Öffnen bauen** (`compiler.openBuild`)
  - <a id="setting-build.onOpen"></a>`build.onOpen` – hängt an `buildTools.enabled`
    - <a id="setting-build.onOpenKind"></a>`build.onOpenKind`
    - <a id="setting-build.onOpenScope"></a>`build.onOpenScope`
    - <a id="setting-build.onOpenDelayMs"></a>`build.onOpenDelayMs`
    - <a id="setting-build.onOpenExclude"></a>`build.onOpenExclude`
    - <a id="setting-build.onOpenConfig"></a>`build.onOpenConfig`
    - <a id="setting-build.onOpenPlatform"></a>`build.onOpenPlatform`

- **Projektaufgaben** (`compiler.tasks`)
  - <a id="setting-taskRunner.enabled"></a>`taskRunner.enabled` – hängt an `buildTools.enabled`
    - <a id="setting-taskRunner.problemsFromOutput"></a>`taskRunner.problemsFromOutput`
    - <a id="setting-taskRunner.beforeBuild"></a>`taskRunner.beforeBuild`
    - <a id="setting-taskRunner.saveBeforeRun"></a>`taskRunner.saveBeforeRun`
    - <a id="setting-taskRunner.runChecksParallel"></a>`taskRunner.runChecksParallel`
    - <a id="setting-taskRunner.onlyFindings"></a>`taskRunner.onlyFindings`
    - <a id="setting-taskRunner.suggestSetup"></a>`taskRunner.suggestSetup`
    - <a id="setting-taskRunner.runOnSave"></a>`taskRunner.runOnSave`
    - <a id="setting-taskRunner.startProfiles"></a>`taskRunner.startProfiles`

### Prüfregeln

- **Hauptknoten**
  - <a id="setting-ruleChecks.enabled"></a>`ruleChecks.enabled`
    - <a id="setting-rules.preview"></a>`rules.preview`
    - <a id="setting-rules.fromExample"></a>`rules.fromExample`

- **Prüffenster** (`rules.window`)
  - <a id="setting-problems.window"></a>`problems.window` – hängt an `problems.enabled`
    - <a id="setting-problems.newCode.base"></a>`problems.newCode.base`
    - <a id="setting-problems.newCode.days"></a>`problems.newCode.days`
    - <a id="setting-problems.newCode"></a>`problems.newCode`
    - <a id="setting-problems.window.scope"></a>`problems.window.scope`
    - <a id="setting-problems.window.scopeProjects"></a>`problems.window.scopeProjects`
      - <a id="setting-problems.window.scopeProject"></a>`problems.window.scopeProject`
    - <a id="setting-problems.window.groupBy"></a>`problems.window.groupBy`
    - <a id="setting-problems.window.columns"></a>`problems.window.columns`
    - <a id="setting-problems.window.hiddenControls"></a>`problems.window.hiddenControls`
    - <a id="setting-problems.window.compiler"></a>`problems.window.compiler`
    - <a id="setting-problems.window.followCursor"></a>`problems.window.followCursor`
    - <a id="setting-problems.window.openFirst"></a>`problems.window.openFirst`
      - <a id="setting-problems.window.closedUnits"></a>`problems.window.closedUnits`
      - <a id="setting-problems.window.showCleanActive"></a>`problems.window.showCleanActive`
    - <a id="setting-problems.window.hints"></a>`problems.window.hints`
  - <a id="setting-problems.update"></a>`problems.update` – hängt an `problems.enabled`
  - <a id="setting-problems.liveDelayMs"></a>`problems.liveDelayMs` – hängt an `problems.enabled`
  - <a id="setting-fix.compilerBulk"></a>`fix.compilerBulk` – hängt an `ruleChecks.enabled`
  - <a id="setting-fix.bulk"></a>`fix.bulk` – hängt an `ruleChecks.enabled`
  - <a id="setting-problems.reportFalseAlarm"></a>`problems.reportFalseAlarm` – hängt an `ruleChecks.enabled`
  - <a id="setting-ruleChecks.suppressionPatterns"></a>`ruleChecks.suppressionPatterns` – hängt an `ruleChecks.enabled`
  - <a id="setting-ruleChecks.baselineView"></a>`ruleChecks.baselineView` – hängt an `ruleChecks.enabled`
  - <a id="setting-problems.list"></a>`problems.list` – hängt an `problems.enabled`
  - <a id="setting-problems.findingPath"></a>`problems.findingPath` – hängt an `problems.enabled`
  - <a id="setting-problems.unitSummary"></a>`problems.unitSummary` – hängt an `problems.enabled`
  - <a id="setting-problems.unitSummaryMin"></a>`problems.unitSummaryMin` – hängt an `problems.enabled`
  - <a id="setting-problems.typingHoldMs"></a>`problems.typingHoldMs` – hängt an `problems.enabled`
  - <a id="setting-problems.typingHoldSeverity"></a>`problems.typingHoldSeverity` – hängt an `problems.enabled`
  - <a id="setting-problems.ideErrors"></a>`problems.ideErrors` – hängt an `problems.enabled`

- **Compiler vorab** (`rules.group.compiler`)
  - <a id="setting-problems.compilerMerge"></a>`problems.compilerMerge` – hängt an `problems.enabled`
  - <a id="setting-problems.showCompilerCode"></a>`problems.showCompilerCode` – hängt an `problems.enabled`

### Befehle

- **Hauptknoten**
  - <a id="setting-bookmarks.key"></a>`bookmarks.key` – hängt an `bookmarks.named`
  - <a id="setting-keys.nextBookmark"></a>`keys.nextBookmark` – hängt an `bookmarks.quick`
  - <a id="setting-keys.previousBookmark"></a>`keys.previousBookmark` – hängt an `bookmarks.quick`
  - <a id="setting-keys.bookmarks.nextOpen"></a>`keys.bookmarks.nextOpen` – hängt an `bookmarks.named`
  - <a id="setting-keys.placeStack.push"></a>`keys.placeStack.push` – hängt an `navHistory.placeStack`
  - <a id="setting-keys.placeStack.pop"></a>`keys.placeStack.pop` – hängt an `navHistory.placeStack`
  - <a id="setting-keys.hideElement"></a>`keys.hideElement`
  - <a id="setting-keys.nextProblem"></a>`keys.nextProblem`
  - <a id="setting-keys.previousProblem"></a>`keys.previousProblem`
  - <a id="setting-keys.searchReplace"></a>`keys.searchReplace`
  - <a id="setting-keys.search"></a>`keys.search`
  - <a id="setting-keys.searchNext"></a>`keys.searchNext`
  - <a id="setting-keys.searchPrevious"></a>`keys.searchPrevious`
  - <a id="setting-keys.searchInMethod"></a>`keys.searchInMethod`
  - <a id="setting-keys.searchKeepResults"></a>`keys.searchKeepResults`
  - <a id="setting-keys.searchSelectAll"></a>`keys.searchSelectAll`
  - <a id="setting-keys.createIssue"></a>`keys.createIssue`
  - <a id="setting-keys.problemsWindow"></a>`keys.problemsWindow`
  - <a id="setting-keys.checkFile"></a>`keys.checkFile`
  - <a id="setting-keys.gotoInterface"></a>`keys.gotoInterface`
  - <a id="setting-keys.gotoImplementation"></a>`keys.gotoImplementation`
  - <a id="setting-keys.codeActions"></a>`keys.codeActions`
  - <a id="setting-keys.expandSelection"></a>`keys.expandSelection`
  - <a id="setting-keys.shrinkSelection"></a>`keys.shrinkSelection`
  - <a id="setting-keys.implementations"></a>`keys.implementations`
  - <a id="setting-keys.typeDefinition"></a>`keys.typeDefinition`
  - <a id="setting-keys.commands"></a>`keys.commands`
  - <a id="setting-keys.testUnit"></a>`keys.testUnit`
  - <a id="setting-keys.editorPriority"></a>`keys.editorPriority`
  - <a id="setting-slashCommands.enabled"></a>`slashCommands.enabled` – hängt an `completion.enabled`
  - <a id="setting-palette.settingsPrefix"></a>`palette.settingsPrefix`
  - <a id="setting-commands.projectContextMenu"></a>`commands.projectContextMenu`
  - <a id="setting-generate.galleryWizards"></a>`generate.galleryWizards`
  - <a id="setting-commands.editorContextMenu.contextual"></a>`commands.editorContextMenu.contextual`
    - <a id="setting-commands.editorContextMenu.groups"></a>`commands.editorContextMenu.groups`
  - <a id="setting-commands.atlasMenu.contextual"></a>`commands.atlasMenu.contextual`
  - <a id="setting-commands.viewMenu.windows"></a>`commands.viewMenu.windows`
  - <a id="setting-keys.undoChange"></a>`keys.undoChange`
  - <a id="setting-keys.redoChange"></a>`keys.redoChange`
  - <a id="setting-notifications.key"></a>`notifications.key` – hängt an `notifications.enabled`

- **Deklaration ⇄ Implementierung** (`commands.methodToggle`)
  - <a id="setting-codeActions.methodToggle"></a>`codeActions.methodToggle`
    - <a id="setting-keys.methodToggleUp"></a>`keys.methodToggleUp`
    - <a id="setting-keys.methodToggleDown"></a>`keys.methodToggleDown`

- **Sprung zum Gegenstück** (`commands.jumpToMatch`)
  - <a id="setting-keys.jumpToMatch"></a>`keys.jumpToMatch`
    - <a id="setting-keys.jumpToMatchShortcut"></a>`keys.jumpToMatchShortcut`
    - <a id="setting-keys.jumpToMatchSelect"></a>`keys.jumpToMatchSelect`

- **Blockkommentar umschalten** (`commands.toggleBlockComment`)
  - <a id="setting-keys.toggleBlockComment"></a>`keys.toggleBlockComment`
    - <a id="setting-keys.toggleBlockComment.key"></a>`keys.toggleBlockComment.key`
    - <a id="setting-keys.toggleBlockComment.style"></a>`keys.toggleBlockComment.style`
    - <a id="setting-keys.toggleBlockComment.fallback"></a>`keys.toggleBlockComment.fallback`
    - <a id="setting-keys.toggleBlockComment.ownLines"></a>`keys.toggleBlockComment.ownLines`
    - <a id="setting-keys.toggleBlockComment.withoutSelection"></a>`keys.toggleBlockComment.withoutSelection`

- **Neue Zeile ober-/unterhalb** (`commands.newLineAround`)
  - <a id="setting-keys.newLineAround"></a>`keys.newLineAround`
    - <a id="setting-keys.newLineAround.belowKey"></a>`keys.newLineAround.belowKey`
    - <a id="setting-keys.newLineAround.aboveKey"></a>`keys.newLineAround.aboveKey`
    - <a id="setting-keys.newLineAround.statementAware"></a>`keys.newLineAround.statementAware`

- **Umschließung entfernen** (`commands.unwrap`)
  - <a id="setting-keys.unwrap"></a>`keys.unwrap`
    - <a id="setting-keys.unwrap.key"></a>`keys.unwrap.key`

- **Sicher löschen** (`commands.safeDelete`)
  - <a id="setting-keys.safeDelete"></a>`keys.safeDelete`
    - <a id="setting-keys.safeDelete.key"></a>`keys.safeDelete.key`

- **Zeilen verschieben** (`commands.moveLines`)
  - <a id="setting-keys.moveLines"></a>`keys.moveLines`
    - <a id="setting-keys.moveLinesUp"></a>`keys.moveLinesUp`
    - <a id="setting-keys.moveLinesDown"></a>`keys.moveLinesDown`
    - <a id="setting-keys.duplicateLinesUp"></a>`keys.duplicateLinesUp`
    - <a id="setting-keys.duplicateLinesDown"></a>`keys.duplicateLinesDown`

- **Navigationsverlauf** (`commands.navHistory`)
  - <a id="setting-navHistory.enabled"></a>`navHistory.enabled`
    - <a id="setting-keys.navBack"></a>`keys.navBack`
    - <a id="setting-keys.navForward"></a>`keys.navForward`
    - <a id="setting-keys.lastEdit"></a>`keys.lastEdit`

- **Einblenden** (`commands.peek`)
  - <a id="setting-peek.enabled"></a>`peek.enabled`
    - <a id="setting-peek.heightLines"></a>`peek.heightLines`
    - <a id="setting-peek.showImplementation"></a>`peek.showImplementation`
    - <a id="setting-keys.peekDefinition"></a>`keys.peekDefinition`
    - <a id="setting-keys.peekReferences"></a>`keys.peekReferences`
    - <a id="setting-keys.counterpartView"></a>`keys.counterpartView`
    - <a id="setting-editor.counterpartView.position"></a>`editor.counterpartView.position`
    - <a id="setting-editor.counterpartView.width"></a>`editor.counterpartView.width`

- **Verwendungen** (`commands.references`)
  - <a id="setting-references.inferred"></a>`references.inferred`
    - <a id="setting-references.textMatches"></a>`references.textMatches`
  - <a id="setting-references.access"></a>`references.access`

- **Auswirkungen** (`commands.impact`)
  - <a id="setting-navigation.impact"></a>`navigation.impact`
    - <a id="setting-navigation.impactDepth"></a>`navigation.impactDepth`

- **Datenfluss** (`commands.dataFlow`)
  - <a id="setting-navigation.dataFlow"></a>`navigation.dataFlow`
    - <a id="setting-navigation.dataFlow.maxDepth"></a>`navigation.dataFlow.maxDepth`
    - <a id="setting-navigation.dataFlow.excludeTests"></a>`navigation.dataFlow.excludeTests`

- **Gliederung** (`commands.outline`)
  - <a id="setting-outline.enabled"></a>`outline.enabled`
    - <a id="setting-outline.sort"></a>`outline.sort`
    - <a id="setting-outline.followCursor"></a>`outline.followCursor`
    - <a id="setting-outline.conditions"></a>`outline.conditions`
    - <a id="setting-outline.inherited"></a>`outline.inherited`
    - <a id="setting-outline.dragMembers"></a>`outline.dragMembers`
    - <a id="setting-outline.changeMarks"></a>`outline.changeMarks`
    - <a id="setting-outline.structureView"></a>`outline.structureView`
    - <a id="setting-outline.structureView.findings"></a>`outline.structureView.findings`

- **Weg zwischen Symbolen** (`commands.symbolPath`)
  - <a id="setting-navigation.symbolPath"></a>`navigation.symbolPath` – hängt an `analysis.enabled`

- **Erzeugen-Menü** (`commands.generateMenu`)
  - <a id="setting-keys.generateMenu"></a>`keys.generateMenu`
    - <a id="setting-keys.generateMenu.key"></a>`keys.generateMenu.key`
    - <a id="setting-keys.generateMenu.groups"></a>`keys.generateMenu.groups`
    - <a id="setting-keys.generateMenu.hidden"></a>`keys.generateMenu.hidden`
    - <a id="setting-keys.generateMenu.recentFirst"></a>`keys.generateMenu.recentFirst`
    - <a id="setting-keys.generateMenu.showCommandNames"></a>`keys.generateMenu.showCommandNames`

### Hints

- **Hauptknoten**
  - <a id="setting-editor.hoverTooltip"></a>`editor.hoverTooltip` – hängt an `completion.enabled`
    - <a id="setting-hover.problemActions"></a>`hover.problemActions`
      - <a id="setting-hover.ruleExamples"></a>`hover.ruleExamples`
    - <a id="setting-hover.explainMessages"></a>`hover.explainMessages`
      - <a id="setting-hover.explainAtLocation"></a>`hover.explainAtLocation`
    - <a id="setting-hover.membersMaxLines"></a>`hover.membersMaxLines`
    - <a id="setting-hover.signatureParams"></a>`hover.signatureParams`

### Vervollständigung

- **Hauptknoten**
  - <a id="setting-completion.filterChips"></a>`completion.filterChips` – hängt an `completion.enabled`
  - <a id="setting-completion.preview"></a>`completion.preview` – hängt an `completion.enabled`
  - <a id="setting-suggestions.learned"></a>`suggestions.learned` – hängt an `completion.enabled`
    - <a id="setting-suggestions.delayMs"></a>`suggestions.delayMs`
    - <a id="setting-suggestions.minShare"></a>`suggestions.minShare`
    - <a id="setting-suggestions.minCount"></a>`suggestions.minCount`
    - <a id="setting-suggestions.learnFromUsage"></a>`suggestions.learnFromUsage`
  - <a id="setting-suggestions.guard"></a>`suggestions.guard`
  - <a id="setting-completion.groupInherited"></a>`completion.groupInherited` – hängt an `completion.enabled`
  - <a id="setting-completion.variantBranch"></a>`completion.variantBranch` – hängt an `completion.enabled`
  - <a id="setting-completion.expectedTypeGroups"></a>`completion.expectedTypeGroups` – hängt an `completion.enabled`
  - <a id="setting-completion.listMode"></a>`completion.listMode` – hängt an `completion.enabled`
  - <a id="setting-completion.listMode.scope"></a>`completion.listMode.scope` – hängt an `completion.enabled`
  - <a id="setting-completion.learning"></a>`completion.learning` – hängt an `completion.enabled`
  - <a id="setting-completion.favorites"></a>`completion.favorites` – hängt an `completion.enabled`
  - <a id="setting-completion.visibleRows"></a>`completion.visibleRows` – hängt an `completion.enabled`
  - <a id="setting-completion.panelCollapsed"></a>`completion.panelCollapsed` – hängt an `completion.enabled`
  - <a id="setting-completion.selectionMarker"></a>`completion.selectionMarker` – hängt an `completion.enabled`
  - <a id="setting-completion.formatSpecifiers"></a>`completion.formatSpecifiers` – hängt an `completion.enabled`
  - <a id="setting-completion.openDelayMs"></a>`completion.openDelayMs` – hängt an `completion.enabled`

### KI-Assistenten

- **Hauptknoten**
  - <a id="setting-assistants.enabled"></a>`assistants.enabled`
    - <a id="setting-assistants.edit"></a>`assistants.edit`
      - <a id="setting-assistants.editHoldModified"></a>`assistants.editHoldModified`
      - <a id="setting-assistants.editMarks"></a>`assistants.editMarks`
    - <a id="setting-assistants.inlineSuggestions"></a>`assistants.inlineSuggestions`
      - <a id="setting-assistants.contextLines"></a>`assistants.contextLines`
      - <a id="setting-assistants.dailyLimit"></a>`assistants.dailyLimit`
      - <a id="setting-assistants.openaiCompatible.timeoutMs"></a>`assistants.openaiCompatible.timeoutMs`
    - <a id="setting-assistants.provider"></a>`assistants.provider`
    - <a id="setting-assistants.model"></a>`assistants.model`
    - <a id="setting-assistants.exclude"></a>`assistants.exclude`
    - <a id="setting-assistants.banner"></a>`assistants.banner`
    - <a id="setting-assistants.context"></a>`assistants.context`
      - <a id="setting-assistants.context.selection"></a>`assistants.context.selection`
        - <a id="setting-assistants.context.selectionMax"></a>`assistants.context.selectionMax`
    - <a id="setting-assistants.openaiCompatible.url"></a>`assistants.openaiCompatible.url`
    - <a id="setting-assistants.openaiCompatible.model"></a>`assistants.openaiCompatible.model`
    - <a id="setting-assistants.textSource"></a>`assistants.textSource`
    - <a id="setting-assistants.ideProvider"></a>`assistants.ideProvider`
      - <a id="setting-assistants.ideProvider.name"></a>`assistants.ideProvider.name`
    - <a id="setting-assistants.registerInIde"></a>`assistants.registerInIde`
    - <a id="setting-assistants.finishCheck"></a>`assistants.finishCheck`
    - <a id="setting-assistants.instructionsHint"></a>`assistants.instructionsHint`
    - <a id="setting-assistants.link"></a>`assistants.link`
      - <a id="setting-assistants.link.shareSelection"></a>`assistants.link.shareSelection`
      - <a id="setting-assistants.link.diffPreview"></a>`assistants.link.diffPreview`
      - <a id="setting-assistants.link.mentionKey"></a>`assistants.link.mentionKey`
    - <a id="setting-assistants.questionsInIde"></a>`assistants.questionsInIde`
    - <a id="setting-assistants.log"></a>`assistants.log`
      - <a id="setting-assistants.log.max"></a>`assistants.log.max`
    - <a id="setting-compiler.mcpBuild"></a>`compiler.mcpBuild`
    - <a id="setting-debug.mcp"></a>`debug.mcp`
      - <a id="setting-debug.mcp.sideEffects"></a>`debug.mcp.sideEffects`
      - <a id="setting-debug.mcp.modify"></a>`debug.mcp.modify`
      - <a id="setting-debug.mcp.attach"></a>`debug.mcp.attach`
      - <a id="setting-debug.mcp.banner"></a>`debug.mcp.banner`

### Debuggen

- **Hauptknoten**
  - <a id="setting-tests.debug"></a>`tests.debug` – hängt an `tests.enabled`
    - <a id="setting-debug.testBreakAtStart"></a>`debug.testBreakAtStart`
  - <a id="setting-tests.fromDebugStop"></a>`tests.fromDebugStop` – hängt an `tests.enabled`
    - <a id="setting-tests.fromDebugStop.fields"></a>`tests.fromDebugStop.fields`
    - <a id="setting-tests.fromDebugStop.properties"></a>`tests.fromDebugStop.properties`
    - <a id="setting-tests.fromDebugStop.maxArray"></a>`tests.fromDebugStop.maxArray`
  - <a id="setting-debug.enabled"></a>`debug.enabled`
    - <a id="setting-debug.hoverValues"></a>`debug.hoverValues`
    - <a id="setting-debug.explainUnavailable"></a>`debug.explainUnavailable`
    - <a id="setting-debug.completionInDialogs"></a>`debug.completionInDialogs`
    - <a id="setting-debug.evaluateWindow"></a>`debug.evaluateWindow`
      - <a id="setting-debug.evaluateWindow.replaceCtrlF7"></a>`debug.evaluateWindow.replaceCtrlF7`
      - <a id="setting-debug.evaluateWindow.qualifyWith"></a>`debug.evaluateWindow.qualifyWith`
      - <a id="setting-debug.evaluateWindow.dataSetTable"></a>`debug.evaluateWindow.dataSetTable`
        - <a id="setting-debug.evaluateWindow.dataSetTable.pageSize"></a>`debug.evaluateWindow.dataSetTable.pageSize`
        - <a id="setting-debug.evaluateWindow.dataSetTable.moveCursor"></a>`debug.evaluateWindow.dataSetTable.moveCursor`
    - <a id="setting-debug.explainAccessViolation"></a>`debug.explainAccessViolation`
      - <a id="setting-debug.explainAccessViolation.allowCalls"></a>`debug.explainAccessViolation.allowCalls`
      - <a id="setting-debug.moduleOfAddress"></a>`debug.moduleOfAddress`
    - <a id="setting-debug.deadlocks"></a>`debug.deadlocks`
    - <a id="setting-debug.leakReport"></a>`debug.leakReport`
      - <a id="setting-debug.leakReport.compare"></a>`debug.leakReport.compare`
      - <a id="setting-debug.leakReport.window"></a>`debug.leakReport.window`
    - <a id="setting-debug.parallelStacks"></a>`debug.parallelStacks`
      - <a id="setting-debug.parallelStacks.waitRoutines"></a>`debug.parallelStacks.waitRoutines`
      - <a id="setting-debug.parallelStacks.maxThreads"></a>`debug.parallelStacks.maxThreads`
    - <a id="setting-debug.callStackWindow"></a>`debug.callStackWindow`
      - <a id="setting-debug.callStackWindow.evaluateParams"></a>`debug.callStackWindow.evaluateParams`
    - <a id="setting-debug.threadsInSource"></a>`debug.threadsInSource`
      - <a id="setting-debug.threadFreeze"></a>`debug.threadFreeze` (experimentell)
    - <a id="setting-debug.asyncOrigin"></a>`debug.asyncOrigin` (experimentell)
      - <a id="setting-debug.asyncOrigin.maxPerSite"></a>`debug.asyncOrigin.maxPerSite`
    - <a id="setting-debug.exceptionHistory"></a>`debug.exceptionHistory`
      - <a id="setting-debug.exceptionBanner"></a>`debug.exceptionBanner`
        - <a id="setting-debug.exceptionBanner.ignoreAtLocation"></a>`debug.exceptionBanner.ignoreAtLocation`
      - <a id="setting-debug.exceptionMessageRules"></a>`debug.exceptionMessageRules`
      - <a id="setting-debug.exceptionRules"></a>`debug.exceptionRules`
    - <a id="setting-debug.justMyCode"></a>`debug.justMyCode`
      - <a id="setting-debug.ownCodeFolders"></a>`debug.ownCodeFolders`
    - <a id="setting-debug.inlineValues"></a>`debug.inlineValues`
      - <a id="setting-debug.inlineValuesPerLine"></a>`debug.inlineValuesPerLine`
    - <a id="setting-debug.memoryTimeline"></a>`debug.memoryTimeline`
      - <a id="setting-debug.memoryTimeline.intervalMs"></a>`debug.memoryTimeline.intervalMs`
      - <a id="setting-debug.memoryTimeline.objectCount"></a>`debug.memoryTimeline.objectCount` (experimentell)
    - <a id="setting-debug.profiler"></a>`debug.profiler` (experimentell)
      - <a id="setting-debug.profiler.intervalMs"></a>`debug.profiler.intervalMs`
    - <a id="setting-debug.note"></a>`debug.note`
      - <a id="setting-debug.note.saveFile"></a>`debug.note.saveFile`
    - <a id="setting-debug.closeOpenedFiles"></a>`debug.closeOpenedFiles`
    - <a id="setting-debug.previewTab"></a>`debug.previewTab`
    - <a id="setting-debug.whyHere"></a>`debug.whyHere`
      - <a id="setting-debug.whyHere.depth"></a>`debug.whyHere.depth`
    - <a id="setting-debug.showElapsed"></a>`debug.showElapsed`
    - <a id="setting-debug.returnValues"></a>`debug.returnValues` (experimentell)
    - <a id="setting-debug.predictConditions"></a>`debug.predictConditions`
      - <a id="setting-debug.predictConditions.dimSkipped"></a>`debug.predictConditions.dimSkipped`
      - <a id="setting-debug.predictConditions.lines"></a>`debug.predictConditions.lines`
    - <a id="setting-debug.conditionBreakdown"></a>`debug.conditionBreakdown`
    - <a id="setting-debug.editValues"></a>`debug.editValues`
    - <a id="setting-debug.variablesWindow"></a>`debug.variablesWindow`
      - <a id="setting-debug.variablesWindow.searchDepth"></a>`debug.variablesWindow.searchDepth`
      - <a id="setting-debug.variablesWindow.searchLimit"></a>`debug.variablesWindow.searchLimit`
      - <a id="setting-debug.variablesWindow.scopedWatches"></a>`debug.variablesWindow.scopedWatches`
    - <a id="setting-debug.objectMarks"></a>`debug.objectMarks`
    - <a id="setting-debug.parallelWatch"></a>`debug.parallelWatch`
    - <a id="setting-debug.hoverExpand"></a>`debug.hoverExpand`
      - <a id="setting-debug.hoverMaxChildren"></a>`debug.hoverMaxChildren`
    - <a id="setting-debug.hoverChanges"></a>`debug.hoverChanges`
    - <a id="setting-debug.pinnedValues"></a>`debug.pinnedValues`
    - <a id="setting-debug.eventLog"></a>`debug.eventLog`
      - <a id="setting-debug.eventLogColors"></a>`debug.eventLogColors`
      - <a id="setting-debug.eventLog.findOutputSite"></a>`debug.eventLog.findOutputSite`
        - <a id="setting-debug.eventLog.outputRoutines"></a>`debug.eventLog.outputRoutines`
    - <a id="setting-debug.logpoints"></a>`debug.logpoints`
      - <a id="setting-debug.logpointPrefix"></a>`debug.logpointPrefix`
      - <a id="setting-debug.logpoints.recordValues"></a>`debug.logpoints.recordValues`
        - <a id="setting-debug.logpoints.recordLimit"></a>`debug.logpoints.recordLimit`
    - <a id="setting-debug.noSourcePage"></a>`debug.noSourcePage`
      - <a id="setting-debug.noSourcePage.ignoredUnits"></a>`debug.noSourcePage.ignoredUnits`
    - <a id="setting-debug.restart"></a>`debug.restart`
      - <a id="setting-debug.restart.reenableBreakpoints"></a>`debug.restart.reenableBreakpoints`
    - <a id="setting-debug.reattach"></a>`debug.reattach`
      - <a id="setting-debug.reattach.key"></a>`debug.reattach.key`
      - <a id="setting-debug.reattach.waitIntervalMs"></a>`debug.reattach.waitIntervalMs`
    - <a id="setting-debug.launchGroups"></a>`debug.launchGroups`
    - <a id="setting-debug.captureConsole"></a>`debug.captureConsole`
    - <a id="setting-debug.visualizers"></a>`debug.visualizers`
      - <a id="setting-debug.visualizers.types"></a>`debug.visualizers.types`
      - <a id="setting-debug.visualizers.nameFields"></a>`debug.visualizers.nameFields`
      - <a id="setting-debug.visualizers.maxLength"></a>`debug.visualizers.maxLength`
      - <a id="setting-debug.visualizers.timeoutMs"></a>`debug.visualizers.timeoutMs`
      - <a id="setting-debug.visualizers.maxImagePixels"></a>`debug.visualizers.maxImagePixels`
      - <a id="setting-debug.visualizers.evaluation"></a>`debug.visualizers.evaluation`
    - <a id="setting-debug.displayRules"></a>`debug.displayRules`
      - <a id="setting-debug.displayRules.allowCalls"></a>`debug.displayRules.allowCalls`
    - <a id="setting-debug.stepIntoTarget"></a>`debug.stepIntoTarget`
      - <a id="setting-debug.stepIntoTarget.key"></a>`debug.stepIntoTarget.key`
    - <a id="setting-debug.stepFilters"></a>`debug.stepFilters`
      - <a id="setting-debug.stepFilters.kinds"></a>`debug.stepFilters.kinds`
      - <a id="setting-debug.stepFilters.patterns"></a>`debug.stepFilters.patterns`
    - <a id="setting-debug.breakOnNextEvent"></a>`debug.breakOnNextEvent`
      - <a id="setting-debug.breakOnNextEvent.excluded"></a>`debug.breakOnNextEvent.excluded`
    - <a id="setting-debug.dataBreaks"></a>`debug.dataBreaks`
      - <a id="setting-debug.dataBreaks.classes"></a>`debug.dataBreaks.classes`
    - <a id="setting-debug.checkBreakpoints"></a>`debug.checkBreakpoints`
    - <a id="setting-debug.methodBreakpoints"></a>`debug.methodBreakpoints`
    - <a id="setting-debug.instanceBreakpoints"></a>`debug.instanceBreakpoints`
    - <a id="setting-debug.dataBreakpoints"></a>`debug.dataBreakpoints`
    - <a id="setting-debug.breakpointSetPerBranch"></a>`debug.breakpointSetPerBranch`
    - <a id="setting-debug.runToClick"></a>`debug.runToClick`
    - <a id="setting-debug.dragNextStatement"></a>`debug.dragNextStatement` (experimentell)
    - <a id="setting-debug.breakpointsWindow"></a>`debug.breakpointsWindow`
    - <a id="setting-debug.breakpointAnchors"></a>`debug.breakpointAnchors`
    - <a id="setting-debug.breakpointRules"></a>`debug.breakpointRules`

### Release-Build

- **Hauptknoten**
  - <a id="setting-build.releaseGuard"></a>`build.releaseGuard` – hängt an `buildPipeline.enabled`
    - <a id="setting-build.releaseConfigs"></a>`build.releaseConfigs`
    - <a id="setting-build.releaseChecks"></a>`build.releaseChecks`
    - <a id="setting-build.releaseDebugUnits"></a>`build.releaseDebugUnits`
    - <a id="setting-build.releaseVersionSource"></a>`build.releaseVersionSource`
  - <a id="setting-build.sbom"></a>`build.sbom`
  - <a id="setting-build.sbomFormat"></a>`build.sbomFormat`
  - <a id="setting-build.componentsWindow"></a>`build.componentsWindow` – hängt an `buildTools.enabled`
    - <a id="setting-build.componentsCsvSeparator"></a>`build.componentsCsvSeparator`

### Willkommensseite

- **Hauptknoten**
  - <a id="setting-welcomePage.enabled"></a>`welcomePage.enabled`
    - <a id="setting-welcomePage.ideWelcomePage"></a>`welcomePage.ideWelcomePage`
    - <a id="setting-welcomePage.layout"></a>`welcomePage.layout`
    - <a id="setting-welcomePage.openOnStart"></a>`welcomePage.openOnStart`
    - <a id="setting-welcomePage.openWhenNoProject"></a>`welcomePage.openWhenNoProject`
    - <a id="setting-welcomePage.whatsNew"></a>`welcomePage.whatsNew`
  - <a id="setting-welcomePage.tests.ci"></a>`welcomePage.tests.ci` – hängt an `issues.enabled`
    - <a id="setting-welcomePage.tests.ci.login"></a>`welcomePage.tests.ci.login`
    - <a id="setting-welcomePage.tests.ci.provider"></a>`welcomePage.tests.ci.provider`
    - <a id="setting-welcomePage.tests.ci.intervalMinutes"></a>`welcomePage.tests.ci.intervalMinutes`
    - <a id="setting-welcomePage.tests.ci.notify"></a>`welcomePage.tests.ci.notify`

- **Kopf** (`welcome.header`)
  - <a id="setting-welcomePage.header"></a>`welcomePage.header` – hängt an `welcomePage.enabled`
  - <a id="setting-welcomePage.greeting"></a>`welcomePage.greeting` – hängt an `welcomePage.enabled`

- **Suche** (`welcome.search`)
  - <a id="setting-welcomePage.search"></a>`welcomePage.search` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.search.symbols"></a>`welcomePage.search.symbols`
    - <a id="setting-welcomePage.search.key"></a>`welcomePage.search.key`

- **Weiterarbeiten** (`welcome.continue`)
  - <a id="setting-welcomePage.continue"></a>`welcomePage.continue` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.continue.count"></a>`welcomePage.continue.count`
    - <a id="setting-welcomePage.continue.incoming"></a>`welcomePage.continue.incoming`
    - <a id="setting-welcomePage.continue.fetch"></a>`welcomePage.continue.fetch`
    - <a id="setting-welcomePage.continue.issues"></a>`welcomePage.continue.issues`
      - <a id="setting-welcomePage.continue.issues.count"></a>`welcomePage.continue.issues.count`
  - <a id="setting-welcomePage.saved"></a>`welcomePage.saved` – hängt an `welcomePage.enabled`

- **Projekte** (`welcome.projects`)
  - <a id="setting-welcomePage.projectStatus"></a>`welcomePage.projectStatus` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.maxProjects"></a>`welcomePage.maxProjects`
    - <a id="setting-welcomePage.refreshVcs"></a>`welcomePage.refreshVcs`

- **Projektverlauf** (`welcome.trends`)
  - <a id="setting-welcomePage.trends"></a>`welcomePage.trends` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.trends.points"></a>`welcomePage.trends.points`
    - <a id="setting-welcomePage.trends.series"></a>`welcomePage.trends.series`

- **Testergebnisse** (`welcome.tests`)
  - <a id="setting-welcomePage.tests"></a>`welcomePage.tests` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.tests.maxFailures"></a>`welcomePage.tests.maxFailures`

- **Meine Issues** (`welcome.issues`)
  - <a id="setting-welcomePage.issues"></a>`welcomePage.issues` – hängt an `issues.enabled`

- **Sprint** (`welcome.sprint`)
  - <a id="setting-welcomePage.sprint"></a>`welcomePage.sprint` – hängt an `issues.enabled`

- **Versionen** (`welcome.versions`)
  - <a id="setting-welcomePage.versions"></a>`welcomePage.versions` – hängt an `issues.enabled`

- **Schnellaktionen** (`welcome.quickActions`)
  - <a id="setting-welcomePage.quickActions"></a>`welcomePage.quickActions` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.quickActions.items"></a>`welcomePage.quickActions.items`
    - <a id="setting-welcomePage.quickActions.console"></a>`welcomePage.quickActions.console`
    - <a id="setting-welcomePage.quickActions.buildKey"></a>`welcomePage.quickActions.buildKey`
    - <a id="setting-welcomePage.quickActions.testKey"></a>`welcomePage.quickActions.testKey`

- **Nicht gesichert** (`welcome.unsaved`)
  - <a id="setting-welcomePage.unsaved"></a>`welcomePage.unsaved` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.unsaved.minAgeHours"></a>`welcomePage.unsaved.minAgeHours`
    - <a id="setting-welcomePage.unsaved.warnHours"></a>`welcomePage.unsaved.warnHours`
    - <a id="setting-welcomePage.unsaved.alertHours"></a>`welcomePage.unsaved.alertHours`
    - <a id="setting-welcomePage.unsaved.hideWhenClean"></a>`welcomePage.unsaved.hideWhenClean`

- **Zustandskachel** (`welcome.statusTile`)
  - <a id="setting-welcomePage.statusTile"></a>`welcomePage.statusTile` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.statusTile.onlyProblems"></a>`welcomePage.statusTile.onlyProblems`

- **Atlas entdecken** (`welcome.discover`)
  - <a id="setting-welcomePage.discover"></a>`welcomePage.discover` – hängt an `welcomePage.enabled`
    - <a id="setting-tips.usageTracking"></a>`tips.usageTracking`

- **Hilfe und Rückmeldung** (`welcome.help`)
  - <a id="setting-welcomePage.help"></a>`welcomePage.help` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.help.reportUrl"></a>`welcomePage.help.reportUrl`
    - <a id="setting-welcomePage.help.reportFolder"></a>`welcomePage.help.reportFolder`

- **Projekt einrichten** (`welcome.projectSetup`)
  - <a id="setting-welcomePage.projectSetup"></a>`welcomePage.projectSetup` – hängt an `welcomePage.enabled`
  - <a id="setting-welcomePage.newFromTemplate"></a>`welcomePage.newFromTemplate` – hängt an `welcomePage.enabled`

- **Freies Layout** (`welcome.customLayout`)
  - <a id="setting-welcomePage.customLayout"></a>`welcomePage.customLayout` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.columns"></a>`welcomePage.columns`
    - <a id="setting-welcomePage.layouts"></a>`welcomePage.layouts`
    - <a id="setting-welcomePage.activeLayout"></a>`welcomePage.activeLayout`

- **Eigene Kacheln** (`welcome.ownTiles`)
  - <a id="setting-welcomePage.widgets.enabled"></a>`welcomePage.widgets.enabled` – hängt an `welcomePage.enabled`
    - <a id="setting-welcomePage.widgets.items"></a>`welcomePage.widgets.items`
    - <a id="setting-welcomePage.widgets.hidden"></a>`welcomePage.widgets.hidden`

### Einfügen

- **Hauptknoten**
  - <a id="setting-completion.autoParentheses"></a>`completion.autoParentheses` – hängt an `completion.enabled`
  - <a id="setting-completion.fixCase"></a>`completion.fixCase` – hängt an `completion.enabled`
  - <a id="setting-completion.commitCharacters"></a>`completion.commitCharacters` – hängt an `completion.enabled`
  - <a id="setting-completion.autoUses"></a>`completion.autoUses` – hängt an `completion.enabled`
  - <a id="setting-completion.parameterHints"></a>`completion.parameterHints` – hängt an `completion.enabled`
    - <a id="setting-completion.formatPlaceholders"></a>`completion.formatPlaceholders`
    - <a id="setting-completion.parameterValues"></a>`completion.parameterValues`
  - <a id="setting-snippets.enabled"></a>`snippets.enabled`
    - <a id="setting-snippets.importIdeTemplates"></a>`snippets.importIdeTemplates`

### Tastenkonflikte

- **Hauptknoten**
  - <a id="setting-keys.palette"></a>`keys.palette`
  - <a id="setting-keys.check"></a>`keys.check`
  - <a id="setting-keys.palettePriority"></a>`keys.palettePriority`
  - <a id="setting-keys.checkPriority"></a>`keys.checkPriority`
  - <a id="setting-keys.completion"></a>`keys.completion`
  - <a id="setting-keys.signature"></a>`keys.signature`
  - <a id="setting-keys.completionPriority"></a>`keys.completionPriority`
  - <a id="setting-keys.signaturePriority"></a>`keys.signaturePriority`
  - <a id="setting-bookmarks.quick.keyPriority"></a>`bookmarks.quick.keyPriority`
  - <a id="setting-bookmarks.quick.setKey"></a>`bookmarks.quick.setKey`
  - <a id="setting-bookmarks.quick.setKeyPriority"></a>`bookmarks.quick.setKeyPriority`
  - <a id="setting-bookmarks.quick.jumpKey"></a>`bookmarks.quick.jumpKey`
  - <a id="setting-bookmarks.quick.jumpKeyPriority"></a>`bookmarks.quick.jumpKeyPriority`
  - <a id="setting-keys.assignIdeCommands"></a>`keys.assignIdeCommands`
  - <a id="setting-keys.ideCommands"></a>`keys.ideCommands`
  - <a id="setting-keys.quickToggles"></a>`keys.quickToggles`
  - <a id="setting-keys.quickTogglesPriority"></a>`keys.quickTogglesPriority`
  - <a id="setting-keys.diagnosticMode"></a>`keys.diagnosticMode`
  - <a id="setting-keys.diagnosticModePriority"></a>`keys.diagnosticModePriority`
  - <a id="setting-keys.overview"></a>`keys.overview`
  - <a id="setting-keys.startupCheck"></a>`keys.startupCheck`

### Units suchen

- **Hauptknoten**
  - <a id="setting-search.enabled"></a>`search.enabled`
    - <a id="setting-search.replaceIdeSearch"></a>`search.replaceIdeSearch`
    - <a id="setting-search.fromFirstHit"></a>`search.fromFirstHit`
    - <a id="setting-search.resultsInMessages"></a>`search.resultsInMessages`
    - <a id="setting-search.resultsByRoutine"></a>`search.resultsByRoutine`
    - <a id="setting-search.formHitsInDesigner"></a>`search.formHitsInDesigner`
    - <a id="setting-search.replace"></a>`search.replace`
    - <a id="setting-search.regex"></a>`search.regex`
    - <a id="setting-search.history"></a>`search.history`
    - <a id="setting-search.keptResults"></a>`search.keptResults`
    - <a id="setting-search.multiFile"></a>`search.multiFile`
    - <a id="setting-search.fileMasks"></a>`search.fileMasks`
      - <a id="setting-search.fileMasks.default"></a>`search.fileMasks.default`
    - <a id="setting-search.preserveCase"></a>`search.preserveCase`
    - <a id="setting-search.selectAll"></a>`search.selectAll`
    - <a id="setting-search.value"></a>`search.value`
    - <a id="setting-search.valueSystemColors"></a>`search.valueSystemColors`
    - <a id="setting-search.history.vcs"></a>`search.history.vcs`
    - <a id="setting-search.meaning"></a>`search.meaning`
    - <a id="setting-search.output"></a>`search.output`
    - <a id="setting-search.regexSnippets"></a>`search.regexSnippets`
    - <a id="setting-unitSearch.enabled"></a>`unitSearch.enabled`
      - <a id="setting-unitSearch.replaceIdeDialog"></a>`unitSearch.replaceIdeDialog`
      - <a id="setting-unitSearch.replaceUseUnitDialog"></a>`unitSearch.replaceUseUnitDialog`
      - <a id="setting-unitSearch.replaceFormsDialog"></a>`unitSearch.replaceFormsDialog`
      - <a id="setting-unitSearch.rememberCollapsed"></a>`unitSearch.rememberCollapsed`
      - <a id="setting-unitSearch.filters"></a>`unitSearch.filters`
      - <a id="setting-unitSearch.filterSyntax"></a>`unitSearch.filterSyntax`
      - <a id="setting-unitSearch.formCaptions"></a>`unitSearch.formCaptions`
      - <a id="setting-unitSearch.preview"></a>`unitSearch.preview`
        - <a id="setting-unitSearch.preview.form"></a>`unitSearch.preview.form`
        - <a id="setting-unitSearch.preview.usedBy"></a>`unitSearch.preview.usedBy`
        - <a id="setting-unitSearch.preview.autoCollapse"></a>`unitSearch.preview.autoCollapse`
      - <a id="setting-unitSearch.multiSelect"></a>`unitSearch.multiSelect`
      - <a id="setting-unitSearch.actions"></a>`unitSearch.actions`
        - <a id="setting-unitSearch.actions.addUses"></a>`unitSearch.actions.addUses`
      - <a id="setting-unitSearch.pathStyle"></a>`unitSearch.pathStyle`
      - <a id="setting-unitSearch.groupBy"></a>`unitSearch.groupBy`
      - <a id="setting-unitSearch.defaultScope"></a>`unitSearch.defaultScope`
      - <a id="setting-unitSearch.recent"></a>`unitSearch.recent`
      - <a id="setting-unitSearch.key"></a>`unitSearch.key`

- **Schnell öffnen** (`unitSearch.quickOpen`)
  - <a id="setting-quickOpen.enabled"></a>`quickOpen.enabled`
    - <a id="setting-quickOpen.librarySources"></a>`quickOpen.librarySources`
    - <a id="setting-quickOpen.signatureSearch"></a>`quickOpen.signatureSearch`
    - <a id="setting-keys.quickOpen"></a>`keys.quickOpen`

### Farben

- **Hauptknoten**
  - <a id="setting-highlight.pairColorsLight"></a>`highlight.pairColorsLight` – hängt an `highlight.pairColors`
  - <a id="setting-highlight.pairColorsDark"></a>`highlight.pairColorsDark` – hängt an `highlight.pairColors`
  - <a id="setting-highlight.nestedRoutineColorLight"></a>`highlight.nestedRoutineColorLight` – hängt an `highlight.pairColors`
  - <a id="setting-highlight.nestedRoutineColorDark"></a>`highlight.nestedRoutineColorDark` – hängt an `highlight.pairColors`

### Index

- **Hauptknoten**
  - <a id="setting-index.projectGroup"></a>`index.projectGroup`
  - <a id="setting-index.searchPaths"></a>`index.searchPaths`
  - <a id="setting-index.libraryPaths"></a>`index.libraryPaths`
  - <a id="setting-index.usages"></a>`index.usages`
  - <a id="setting-memoryBudgetMb"></a>`memoryBudgetMb`
  - <a id="setting-checkThreads"></a>`checkThreads`

### Start und Updates

- **Hauptknoten**
  - <a id="setting-safeMode.askAfterCrash"></a>`safeMode.askAfterCrash`
  - <a id="setting-safeMode.autoAfterRepeatedCrash"></a>`safeMode.autoAfterRepeatedCrash`
  - <a id="setting-safeMode.startupKey"></a>`safeMode.startupKey`
  - <a id="setting-safeMode.startupTimeoutMs"></a>`safeMode.startupTimeoutMs`
  - <a id="setting-safeMode.keepSettingsHistory"></a>`safeMode.keepSettingsHistory`
  - <a id="setting-updates.check"></a>`updates.check`
  - <a id="setting-updates.install"></a>`updates.install`
  - <a id="setting-updates.channel"></a>`updates.channel`
  - <a id="setting-updates.newModules"></a>`updates.newModules`
  - <a id="setting-diagnostics.bugReport.anonymize"></a>`diagnostics.bugReport.anonymize`
  - <a id="setting-diagnostics.log.names"></a>`diagnostics.log.names`
  - <a id="setting-diagnostics.editionCheck"></a>`diagnostics.editionCheck`

### Rückgängig

- **Hauptknoten**
  - <a id="setting-undo.multiFile"></a>`undo.multiFile`
    - <a id="setting-undo.multiFile.depth"></a>`undo.multiFile.depth`
    - <a id="setting-undo.multiFile.persist"></a>`undo.multiFile.persist`
    - <a id="setting-undo.multiFile.maxSizeMb"></a>`undo.multiFile.maxSizeMb`
    - <a id="setting-undo.multiFile.onConflict"></a>`undo.multiFile.onConflict`
    - <a id="setting-undo.multiFile.newFiles"></a>`undo.multiFile.newFiles`

### Issue-Tracker

- **Hauptknoten**
  - <a id="setting-issues.enabled"></a>`issues.enabled`
    - <a id="setting-issues.tracker"></a>`issues.tracker`
    - <a id="setting-issues.login"></a>`issues.login`
    - <a id="setting-issues.connections"></a>`issues.connections`
    - <a id="setting-issues.projects"></a>`issues.projects`
    - <a id="setting-issues.queries"></a>`issues.queries`
    - <a id="setting-issues.queryPicker"></a>`issues.queryPicker`
      - <a id="setting-issues.savedQueries"></a>`issues.savedQueries`
      - <a id="setting-issues.counts.queries"></a>`issues.counts.queries`
    - <a id="setting-issues.queryAssist"></a>`issues.queryAssist`
    - <a id="setting-issues.tags"></a>`issues.tags`
    - <a id="setting-issues.bulkCommands"></a>`issues.bulkCommands`
    - <a id="setting-issues.projectPicker"></a>`issues.projectPicker`
    - <a id="setting-issues.welcomeProject"></a>`issues.welcomeProject`
    - <a id="setting-issues.allProjects"></a>`issues.allProjects`
      - <a id="setting-issues.allProjects.perGroup"></a>`issues.allProjects.perGroup`
    - <a id="setting-issues.allTogether"></a>`issues.allTogether`
    - <a id="setting-issues.suggestPaths"></a>`issues.suggestPaths`
    - <a id="setting-issues.create"></a>`issues.create`
      - <a id="setting-issues.create.includeCode"></a>`issues.create.includeCode`
      - <a id="setting-issues.create.templates"></a>`issues.create.templates`
      - <a id="setting-issues.create.fromCrash"></a>`issues.create.fromCrash`
      - <a id="setting-issues.create.bugCheck"></a>`issues.create.bugCheck`
      - <a id="setting-issues.create.duplicates"></a>`issues.create.duplicates`
    - <a id="setting-issues.github.templateFields"></a>`issues.github.templateFields`
    - <a id="setting-issues.preview"></a>`issues.preview`
      - <a id="setting-issues.preview.issueLinks"></a>`issues.preview.issueLinks`
      - <a id="setting-issues.preview.comments"></a>`issues.preview.comments`
      - <a id="setting-issues.preview.checklists"></a>`issues.preview.checklists`
      - <a id="setting-issues.preview.links"></a>`issues.preview.links`
      - <a id="setting-issues.preview.development"></a>`issues.preview.development`
      - <a id="setting-issues.preview.fields"></a>`issues.preview.fields`
        - <a id="setting-issues.preview.hiddenFields"></a>`issues.preview.hiddenFields`
      - <a id="setting-issues.preview.history"></a>`issues.preview.history`
      - <a id="setting-issues.preview.textFields"></a>`issues.preview.textFields`
        - <a id="setting-issues.preview.hiddenTextFields"></a>`issues.preview.hiddenTextFields`
        - <a id="setting-issues.acceptanceFields"></a>`issues.acceptanceFields`
    - <a id="setting-issues.rights"></a>`issues.rights`
    - <a id="setting-issues.codeLinks"></a>`issues.codeLinks`
    - <a id="setting-issues.blameLinks"></a>`issues.blameLinks`
      - <a id="setting-issues.blameLinks.maxRevisions"></a>`issues.blameLinks.maxRevisions`
    - <a id="setting-issues.blame.pullRequests"></a>`issues.blame.pullRequests`
    - <a id="setting-issues.syncState"></a>`issues.syncState`
    - <a id="setting-issues.stateField"></a>`issues.stateField`
    - <a id="setting-issues.assigneeField"></a>`issues.assigneeField`
    - <a id="setting-issues.startState"></a>`issues.startState`
    - <a id="setting-issues.assignOnStart"></a>`issues.assignOnStart`
    - <a id="setting-issues.startComment"></a>`issues.startComment`
    - <a id="setting-issues.endStates"></a>`issues.endStates`
    - <a id="setting-issues.endComment"></a>`issues.endComment`
    - <a id="setting-issues.endFields"></a>`issues.endFields`
    - <a id="setting-issues.endTime"></a>`issues.endTime`
    - <a id="setting-issues.reviewStates"></a>`issues.reviewStates`
    - <a id="setting-issues.reviewComment"></a>`issues.reviewComment`
    - <a id="setting-issues.github.stateTarget"></a>`issues.github.stateTarget`
    - <a id="setting-issues.github.project"></a>`issues.github.project`
    - <a id="setting-issues.github.addToProject"></a>`issues.github.addToProject`
    - <a id="setting-issues.github.linkBranch"></a>`issues.github.linkBranch`
    - <a id="setting-issues.github.createPr"></a>`issues.github.createPr`
    - <a id="setting-issues.github.prBase"></a>`issues.github.prBase`
    - <a id="setting-issues.github.prBody"></a>`issues.github.prBody`
    - <a id="setting-issues.github.prDraft"></a>`issues.github.prDraft`
    - <a id="setting-issues.timeTracking"></a>`issues.timeTracking`
      - <a id="setting-issues.idleMinutes"></a>`issues.idleMinutes`
      - <a id="setting-issues.timeRounding"></a>`issues.timeRounding`
      - <a id="setting-issues.timeWeek"></a>`issues.timeWeek`
    - <a id="setting-issues.checklistTests"></a>`issues.checklistTests`
      - <a id="setting-issues.checklistTests.autoCheck"></a>`issues.checklistTests.autoCheck`
    - <a id="setting-issues.finishCheck"></a>`issues.finishCheck`
      - <a id="setting-issues.finishCheck.tests"></a>`issues.finishCheck.tests`
      - <a id="setting-issues.finishCheck.findings"></a>`issues.finishCheck.findings`
      - <a id="setting-issues.finishCheck.timeoutSeconds"></a>`issues.finishCheck.timeoutSeconds`
    - <a id="setting-issues.checklistStatus"></a>`issues.checklistStatus`
    - <a id="setting-issues.debugKnownErrors"></a>`issues.debugKnownErrors`
    - <a id="setting-issues.shareWithAssistants"></a>`issues.shareWithAssistants`
    - <a id="setting-issues.statusState"></a>`issues.statusState`
    - <a id="setting-issues.sprintOnStart"></a>`issues.sprintOnStart`
    - <a id="setting-issues.mentions"></a>`issues.mentions`
      - <a id="setting-issues.mentions.comments"></a>`issues.mentions.comments`
      - <a id="setting-issues.mentions.minimumKind"></a>`issues.mentions.minimumKind`
    - <a id="setting-issues.counts.editor"></a>`issues.counts.editor`
    - <a id="setting-issues.warnBlocked"></a>`issues.warnBlocked`
    - <a id="setting-issues.board"></a>`issues.board`
      - <a id="setting-issues.board.confirmMove"></a>`issues.board.confirmMove`
      - <a id="setting-issues.board.onlyMine"></a>`issues.board.onlyMine`
    - <a id="setting-issues.ideColors"></a>`issues.ideColors`
    - <a id="setting-issues.flowMap"></a>`issues.flowMap`
      - <a id="setting-issues.flowMap.days"></a>`issues.flowMap.days`
      - <a id="setting-issues.flowMap.stuckDays"></a>`issues.flowMap.stuckDays`
    - <a id="setting-issues.sprint.burndown"></a>`issues.sprint.burndown`
      - <a id="setting-issues.sprint.report"></a>`issues.sprint.report`
    - <a id="setting-issues.sprint.compare"></a>`issues.sprint.compare`
    - <a id="setting-issues.paletteSearch"></a>`issues.paletteSearch`
    - <a id="setting-issues.commentEditor"></a>`issues.commentEditor`
    - <a id="setting-issues.commentSnippets"></a>`issues.commentSnippets`
    - <a id="setting-issues.avatars"></a>`issues.avatars`
    - <a id="setting-issues.reactions"></a>`issues.reactions`
    - <a id="setting-issues.aiSummary"></a>`issues.aiSummary`
      - <a id="setting-issues.aiSummary.minComments"></a>`issues.aiSummary.minComments`
    - <a id="setting-issues.notify"></a>`issues.notify`
      - <a id="setting-issues.notify.intervalMinutes"></a>`issues.notify.intervalMinutes`
      - <a id="setting-issues.notify.historyDays"></a>`issues.notify.historyDays`
      - <a id="setting-issues.notify.scope"></a>`issues.notify.scope`
    - <a id="setting-issues.reopened"></a>`issues.reopened`
    - <a id="setting-issues.reviewBuild"></a>`issues.reviewBuild`
    - <a id="setting-issues.attach"></a>`issues.attach`
      - <a id="setting-issues.attach.logFiles"></a>`issues.attach.logFiles`
      - <a id="setting-issues.attach.maxImageWidth"></a>`issues.attach.maxImageWidth`
      - <a id="setting-issues.attach.raiseProgram"></a>`issues.attach.raiseProgram`

- **Versionsverwaltung** (`issues.vcs`)
  - <a id="setting-issues.start"></a>`issues.start` – hängt an `issues.enabled`
  - <a id="setting-issues.branchPattern"></a>`issues.branchPattern` – hängt an `issues.enabled`
  - <a id="setting-issues.branchBase"></a>`issues.branchBase` – hängt an `issues.enabled`
  - <a id="setting-issues.commitPattern"></a>`issues.commitPattern` – hängt an `issues.enabled`

### Versionsverwaltung

- **Hauptknoten**
  - <a id="setting-vcs.enabled"></a>`vcs.enabled`
    - <a id="setting-vcs.provider"></a>`vcs.provider`
    - <a id="setting-vcs.git.path"></a>`vcs.git.path`
    - <a id="setting-vcs.svn.path"></a>`vcs.svn.path`
    - <a id="setting-vcs.timeoutSeconds"></a>`vcs.timeoutSeconds`
    - <a id="setting-vcs.structureView"></a>`vcs.structureView`
    - <a id="setting-vcs.projects"></a>`vcs.projects`
    - <a id="setting-vcs.generatedFiles"></a>`vcs.generatedFiles`
    - <a id="setting-vcs.commitMessage.fillDialog"></a>`vcs.commitMessage.fillDialog`
    - <a id="setting-vcs.checkChanges.beforeCommit"></a>`vcs.checkChanges.beforeCommit`
    - <a id="setting-vcs.checkChanges.changedLinesOnly"></a>`vcs.checkChanges.changedLinesOnly`
    - <a id="setting-vcs.commitSplit"></a>`vcs.commitSplit` (experimentell)
    - <a id="setting-vcs.structuredDiff"></a>`vcs.structuredDiff`
      - <a id="setting-vcs.structuredDiff.hideMoved"></a>`vcs.structuredDiff.hideMoved`
    - <a id="setting-vcs.localHistory"></a>`vcs.localHistory`
      - <a id="setting-vcs.localHistory.days"></a>`vcs.localHistory.days`
      - <a id="setting-vcs.localHistory.maxMB"></a>`vcs.localHistory.maxMB`
      - <a id="setting-vcs.localHistory.exclude"></a>`vcs.localHistory.exclude`

- **Branches** (`vcs.branches`)
  - <a id="setting-vcs.branch.confirm"></a>`vcs.branch.confirm` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branches.show"></a>`vcs.branches.show` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.svn.location"></a>`vcs.branch.svn.location` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.svn.source"></a>`vcs.branch.svn.source` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.svn.after"></a>`vcs.branch.svn.after` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.svn.checkoutFolder"></a>`vcs.branch.svn.checkoutFolder` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.svn.message"></a>`vcs.branch.svn.message` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.git.base"></a>`vcs.branch.git.base` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.git.push"></a>`vcs.branch.git.push` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.git.uncommitted"></a>`vcs.branch.git.uncommitted` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.git.worktree"></a>`vcs.branch.git.worktree` – hängt an `vcs.enabled`
  - <a id="setting-vcs.branch.git.worktreeFolder"></a>`vcs.branch.git.worktreeFolder` – hängt an `vcs.enabled`
  - <a id="setting-vcs.mergeRisks"></a>`vcs.mergeRisks` – hängt an `vcs.enabled`

- **Externals** (`vcs.externals`)
  - <a id="setting-vcs.externals.onBranch"></a>`vcs.externals.onBranch` – hängt an `vcs.enabled`
  - <a id="setting-vcs.externals.suggestBranch"></a>`vcs.externals.suggestBranch` – hängt an `vcs.enabled`
  - <a id="setting-vcs.externals.rules"></a>`vcs.externals.rules` – hängt an `vcs.enabled`
  - <a id="setting-vcs.externals.show"></a>`vcs.externals.show` – hängt an `vcs.enabled`
  - <a id="setting-vcs.externals.update"></a>`vcs.externals.update` – hängt an `vcs.enabled`

- **Merge-Konflikte** (`vcs.conflicts`)
  - <a id="setting-vcs.conflicts.enabled"></a>`vcs.conflicts.enabled` – hängt an `vcs.enabled`
    - <a id="setting-vcs.conflicts.blockBuild"></a>`vcs.conflicts.blockBuild`
    - <a id="setting-vcs.conflicts.markResolved"></a>`vcs.conflicts.markResolved`
