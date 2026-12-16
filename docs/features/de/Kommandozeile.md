# Kommandozeile

Zurück zum [README](../../../README_DE.md)

| Parameter | Bedeutung |
|---|---|
| `--log <Datei>` | Logdatei, wird fortgeschrieben; Pfade, Projekt-, Unit- und Benutzernamen sowie Meldungen stehen als Kennungen (`datei#3`, `name#2`, `wert#1`, #1478) |
| `--log-names` | Logdatei und `--timings` mit echten Pfaden und Namen (nur zur lokalen Fehlersuche) |
| `--log-level <Stufe>` | `debug`, `info` (Standard), `warning`, `error`; gilt für Logdatei und `window/logMessage` |
| `--trace <Datei>` | Mitschnitt aller JSON-Nachrichten (`-->` empfangen, `<--` gesendet) |

Werte gehen auch mit `=` (`--log=server.log`). `--stdio` und `--clientProcessId`, die Editoren anhängen, werden ignoriert.

`AtlasServer.exe --clear-cache` löscht alle Index-Caches unter `%LOCALAPPDATA%\Atlas`, die keine laufende Instanz nutzt. Der Ordner wird ohnehin auf 1024 MB begrenzt (`index.cacheMaxMb`), die am längsten nicht benutzten Caches gehen zuerst.

## Linter-Modus

`AtlasServer.exe --check <Ziel>` prüft ohne Editor. Das Ziel kann eine `.dproj` (Hauptdatei und Units), ein Ordner (alle `.pas`, `.dpr` und `.dpk` darunter) oder eine Datei sein. `atlas.json` im Ordner des Ziels gilt wie im Editor. Fehlt sie, gilt die frühere `delphi-lsp.json` (ebenso `delphi-lsp-baseline.json` für die Baseline).

Der Linter lädt denselben Symbolindex wie der Editor (#1112): das Projekt des Ziels und mit `index.projectGroup` die übrigen Projekte der Gruppe, aus dem Index-Cache, wenn er aktuell ist. Regeln, die Typen aus anderen Units brauchen (etwa der Besitz von Feldern, deren Typ anderswo deklariert ist, oder `case` über eine Aufzählung aus einer anderen Unit), melden darum dasselbe wie in der IDE. Ohne Projektdatei prüft er ohne Index (Hinweis auf stderr). Der MCP-Server prüft mit demselben Index (`get_diagnostics`, `check_code`, `explain_finding`); solange er noch lädt, sagt `get_diagnostics`, dass Befunde, die den Index brauchen, noch fehlen können.

### Laufzeit

- Ein Prüflauf wertet jede Unit einmal aus und teilt das Ergebnis mit allen Regeln (#1322).
  - Vorher extrahierten Regeln, die für viele Ausdrücke den Typ erfragen (Besitz, Typumwandlungen, typisierte Ausdrücke), die ganze Unit bei jeder Frage neu, und große Units brauchten quadratisch lange.
  - In der IDE kostete das bei jeder Änderung ebenfalls CPU.
- Das Token an einer Position sucht Atlas binär statt ab Dateianfang (#1323); auch das machte große Konstanten-Arrays quadratisch.
- Suchen, die ein Prüflauf ständig wiederholt, beginnen nicht mehr von vorn (#1342):
  - Projekt-Units und die Typsuche über die uses-Units laufen über Namenstabellen und werden je Resolver gemerkt.
  - Ja/Nein-Fragen an den Symbolindex enden beim ersten Treffer.
  - Token-Suchen springen binär an den Anfang ihres Bereichs.

Gemessen mit dem Linux-Bau (vorher → #1322 → #1323), Befunde unverändert:

| Projekt | vorher | #1322 | #1323 |
|---|---|---|---|
| SynEdit | 353 s | 135 s | 113 s |
| VirtualTreeView | 676 s | 93 s | 78 s |
| HtmlViewer | 987 s | 708 s | 116 s |

Ein Prüflauf über die Atlas-Quellen selbst (1.917 Units, Linux-Bau) brauchte 912 s und braucht jetzt 594 s, weiter auf einem Kern und mit denselben Befunden.

Mehrere Threads (#2952):

- `--threads <N>` (Einstellung `checkThreads`, Standard 1) verteilt die Dateien eines Prüflaufs auf N Arbeitsthreads; 0 wählt automatisch (Kerne minus 1, mindestens 1), höchstens 64, nie mehr als Dateien. `--threads` übersteuert die Einstellung.
- Die Ausgabe hängt nicht von der Zahl der Threads ab: Befunde, Metriken, Todos, Unterdrückungsstatistik und Baseline kommen in der Reihenfolge der Dateien, wie mit einem Thread. Parallel rechnen nur die Regeln je Datei; Fehlermeldungen, Fortschritt und alles, was die Ausgabe bestimmt, übernimmt ein Thread in Dateireihenfolge. Die Arbeitsthreads laufen höchstens acht Dateien je Thread vor der zuletzt übernommenen voraus, damit nicht die Texte und Befunde einer ganzen großen Prüfung zugleich im Speicher liegen.
- Gemessen mit dem Linux-Bau auf vier Kernen (Package `Atlas.IDE.Tests`, ohne Index-Aufbau, Befunde gleich): 72 s mit einem Thread, 40 s mit vier. Die Zeit je Datei steigt mit der Zahl der Threads (1,0 → 1,4 → 2,3 bei 1, 2, 4 Threads; ein Teil davon sind geteilte Kerne, ein Teil der Heap von Free Pascal), mehr Threads als Kerne bringen deshalb nichts. Der Aufbau des Symbolindex ist davon nicht betroffen.
- In der IDE gilt dieselbe Einstellung für die Projektprüfung (Tools › Optionen › Atlas › Index): Sie prüft mit mehreren Dateien zugleich. Tippen, Pausen (Kompilieren, Debuggen) und Vordergrundprüfungen halten alle Threads an bzw. brechen deren Dateien ab. Eine Datei, die während ihrer Prüfung neu eingestellt wird, wartet auf deren Ende. Die Zahl lässt sich auch während einer laufenden Projektprüfung ändern; überzählige Threads beenden sich nach ihrer Datei, fehlende starten sofort.
- Im AtlasMonitor wählt die Auswahl „Threads“ der Prüfseite den Wert: „aus der Einstellung“, automatisch oder 2, 4, 8 (`--threads`, Schlüssel `threads` in der Zielliste).

### Parameter

| Parameter | Bedeutung |
|---|---|
| `--no-index` | ohne Symbolindex prüfen (schneller, aber Regeln, die andere Units brauchen, schweigen) |
| `--index-cache <Ordner>` | Ordner für den Index-Cache statt `%LOCALAPPDATA%\Atlas`, z. B. ein Cache-Ordner, der zwischen CI-Läufen erhalten bleibt (`linux-server.yml`, #2995); die Meldung „Symbolindex: N Units in X s (M aus dem Cache)“ auf stderr zeigt, wie viel der Cache sparte |
| `--threads <N>` | Arbeitsthreads der Prüfung (#2952): 1 = ein Thread, 0 = automatisch (Kerne minus 1), höchstens 64; übersteuert die Einstellung `checkThreads`. Die Ausgabe ist von der Zahl unabhängig; ungültige Werte melden eine Warnung und die Einstellung gilt |
| `--no-findings-cache` | ohne Befund-Cache prüfen (#3957). Sonst übernimmt `--check` die Befunde jeder Datei aus dem letzten Lauf (Datei `findings-<Format>.atlasidx` neben dem Index-Cache), solange Server, Einstellungen (`settings.json`, `atlas.json`, Profil), der Index und die Delphi-Dateien unter dem Ziel unverändert sind; Einstellung `check.cache`. Ändert sich eine Datei, prüft der Lauf im ersten Teil noch alles neu. Nur mit Index; schreiben darf nur der Prozess, der den Index-Cache gesperrt hat; `--clear-cache` leert ihn mit |
| `--verify-findings-cache[=<N>]` | prüft N Dateien (Vorgabe 20, gleichmäßig verteilt), deren Befunde aus dem Befund-Cache kommen, trotzdem und meldet jede Abweichung mit Datei, Regel und Zeile auf stderr; der Lauf nimmt dann das neue Ergebnis, berichtigt den Cache und endet mit mindestens 1 |
| `--format <Art>` | `text` (Standard, wie Compilermeldungen), `json`, `sarif` (SARIF 2.1.0 für GitHub Code Scanning, Jenkins Warnings NG); für CI ohne SARIF-Leser (#1432, #1433): `github` (je Befund ein Workflow-Befehl `::error`/`::warning`/`::notice file=…,line=…,col=…,endLine=…,endColumn=…,title=<Regel>::<Meldung>`, als Anmerkung an der Zeile im Pull Request; ist `GITHUB_STEP_SUMMARY` gesetzt, hängt der Lauf eine Markdown-Zusammenfassung an: Anzahl je Regel und Schweregrad, die ersten 100 Befunde mit Link auf die Zeile), `gitlab` (GitLab Code Quality; Fingerabdruck wie `atlasBaseline/v1` in SARIF, Schweregrade critical/major/minor/info), `checkstyle` (Checkstyle-XML), `junit` (JUnit-XML: je Regel eine `testsuite`, je Befund ab `--fail-on` ein `testcase` mit `failure`, je geprüfte Datei ohne solchen Befund ein bestandener `testcase` in der Suite `files`). Pfade relativ zu `--source-root` mit `/`; Baseline, `--changed-lines`, `--fail-on` und Exit-Code wie bei den anderen Formaten. Beispiele: [GitHub-Anmerkungen](../../../docs/Beispiele/github-action-annotations.yml), [GitLab](../../../docs/Beispiele/.gitlab-ci.yml), [Jenkins](../../../docs/Beispiele/Jenkinsfile), [Azure Pipelines](../../../docs/Beispiele/azure-pipelines.yml) |
| `--output <Datei>` | Ergebnis in eine Datei statt auf stdout |
| `--rules <a,b>` | nur diese Regeln, z. B. `syntax` |
| `--units <a,b>` | nur diese Units: Name oder Glob-Muster für Pfade |
| `--min-severity <S>` | `hint`, `info`, `warning`, `error` |
| `--locale <de\|en>` | Sprache der Texte (#1458); ohne Angabe `language` aus `%APPDATA%\Atlas\settings.json`, sonst Englisch |
| `--fail-on <S>` | ab welchem Treffer der Exit-Code 1 ist: `error` (Standard), `warning` oder `never`. So brechen Warnungen in Altprojekten keinen Pre-Commit-Hook ab |
| `--source-root <Ordner>` | Wurzel der Pfade in SARIF und den CI-Formaten; Standard ist die Git-Wurzel über dem Ziel, sonst der Ordner des Ziels. Pfade darunter tragen `uriBaseId` `%SRCROOT%`, Dateien außerhalb erscheinen als absoluter `file:`-URI |
| `--profile <Name>` | Regelprofil (`standard`, `fast`, `strict`, `security`, `style` oder eigenes aus `profiles`); geht `profile` in `atlas.json` vor |
| `--baseline <Datei>` | bekannte Treffer ausblenden; ohne Angabe gilt `atlas-baseline.json` neben `atlas.json`, falls vorhanden. Der Editor blendet sie ebenso aus |
| `--update-baseline` | Baseline aus den aktuellen Treffern neu schreiben, Exit-Code 0. Auf stderr stehen zuerst die Einträge ohne Datei mit Pfad (umbenannte, verschobene oder gelöschte Dateien; sie fallen heraus), dann die Zähler: Treffer, Dateien, neu, entfernt, unverändert |
| `--changed [<Basis>]` | nur Dateien, die sich laut Git (bzw. SVN, siehe unten) gegenüber der Merge-Base mit `<Basis>` (Standard `main`) geändert haben; geänderte `.dfm`/`.fmx` prüfen ihre Unit, geänderte `.inc` alle Units, die sie einbinden, geänderte `.dproj`/`.dpk`/`.dpr`/`atlas.json` alles |
| `--diff <Ref>` | wie `--changed`, aber direkt gegenüber `<Ref>` |
| `--include-uncommitted` | mit `--changed`/`--diff` auch Index, Arbeitsverzeichnis und neue Dateien |
| `--changed-lines` | nur Treffer in geänderten Zeilen; zusammen mit der Baseline nur neue Treffer in geänderten Zeilen |
| `--fix <Regeln\|all>` | Sammelkorrektur (#1352): wendet die sicheren Korrekturen der Regeln an (Konfidenz ab `fix.minConfidence`, Vorgabe hoch; nur Regeln mit `safeFix` im Katalog, keine Korrektur mit Auswahl), überlappende von hinten nach vorn in bis zu drei Durchgängen (auch Treffer, die erst eine Korrektur erzeugt, bekommen einen Durchgang); eine Datei, die danach mehr Syntaxfehler hätte, bleibt unverändert, ebenso eine, deren Korrekturen kreisen (zwei Regeln heben einander auf, #2612). Schreibt alle geänderten Dateien oder keine, in ihrer Kodierung und mit ihren Zeilenenden. Es gelten `--units`, `--changed`, `--diff`, `--changed-lines` (nur Treffer in geänderten Zeilen), `--baseline` (deren Treffer bleiben) und `--profile`. Zusammenfassung auf stderr (Korrekturen je Regel, übersprungen nach Konfidenz, unsicher, Konflikt, Kreis: `Kreis in 1 Datei: A ↔ B (Datei), nicht korrigiert`); Exit-Code 1, wenn danach noch Treffer `--fail-on` erreichen |
| `--fix-dry-run` | mit `--fix`: nichts schreiben, nur den vereinigten Diff ausgeben (stdout oder `--output`) |
| `--timings [<Datei>]` | Zeitprofil des Laufs (#1356): Indexzeit, die 10 langsamsten Units und Regeln (Summe ms, Aufrufe) und Speicher je Bereich, dazu der Heap zu festen Zeitpunkten (#1480): wenn der Index des Zielprojekts fertig ist, wenn der aller Projekte der Gruppe fertig ist, der Gipfel über den ganzen Lauf und am Ende (JSON `memory.ready`, `memory.allProjects`, `memory.peak`, `memory.total`; `-1` = nicht gemessen; unter Linux statt des Heaps der belegte Speicher des Prozesses, weil der Heap von Free Pascal je Thread zählt), als Markdown bzw. mit Endung `.json` als JSON; ohne Datei auf stderr. Die Treffer auf stdout bzw. `--output` bleiben dieselben (heißt `--timings`, weil `--profile` das Regelprofil wählt) |
| `--suppression-stats` | statt der Treffer: wie oft jede Regel per `lsp-ignore` unterdrückt wird (häufigste zuerst, mit ungenutzten), als Text oder JSON; Exit-Code 0 |
| `--suppression-patterns` | statt der Treffer (#2614): Muster in den Unterdrückungen (`lsp-ignore`, auch mit Begründung nach `--`) und in der Baseline. Je Regel ab `--min-pattern-size` Fällen (Vorgabe 10) Gruppen mit gemeinsamen Merkmalen aus dem Syntaxbaum: Rumpf des Handlers und was der geschützte Teil tut (liest eine Datei, schreibt, wertet Text aus), umgebender Aufruf mit der Stelle des Arguments, Zahl, Begründung, Ordner. Je Gruppe drei Beispielstellen und ein Vorschlag: Zahlen in die Option `allowed`, eine Pfadausnahme `exclude`, eine neue Option der Regel oder „Muster als Fehlalarm melden“. Die Treffer hinter der Baseline zählen nur mit, wenn eine geladen ist (`--baseline` oder `atlas-baseline.json`; die Regeln laufen dann). Text oder JSON; Exit-Code 0 |
| `--min-pattern-size <N>` | mit `--suppression-patterns`: kleinste Gruppe im Bericht (ganze Zahl ab 1, Vorgabe 10) |
| `--baseline-report` | statt der Treffer (#2606): was in der Baseline (`--baseline` oder `atlas-baseline.json`) steht und wie es sich abbauen lässt. Je Regel die Zahl der Einträge, der Dateien und der automatisch behebbaren, je Datei und Routine die Zeile des ersten Treffers; „automatisch behebbar“ rechnet wie `--fix` (`fix.minConfidence`, Regeln mit `safeFix`, eine eindeutige Korrektur), ändert aber nichts und lässt die Baseline außen vor. Einträge ohne Treffer (Code geändert, Regel abgeschaltet, Datei weg) stehen als eigene Gruppen, Compilermeldungen (#530) getrennt. Geprüft werden nur Dateien mit Einträgen, immer alle (`--changed` gilt nicht); ohne Baseline Exit-Code 3. Text oder JSON (`--format`), `--output`; Exit-Code 0 |
| `--prune-baseline` | statt der Treffer (#2606): entfernt genau die Einträge der Baseline ohne Treffer (wie `--baseline-report` sie nennt); alle übrigen Einträge, auch die von Dateien außerhalb des Laufs, bleiben unverändert in der Datei. Ohne solche Einträge wird die Datei nicht angefasst. Auf stderr die Zahlen, mit `--format json` auf stdout bzw. in `--output` dieselben Zähler wie `atlas.updateBaseline`; Exit-Code 0, ohne Baseline 3 |
| `--metrics` | statt der Treffer: Code-Metriken je Methode (Länge, Verschachtelungstiefe, zyklomatische und kognitive Komplexität, Parameter, Operanden, lokale Variablen, Ausstiege; #66, #980) mit den Grenzwerten aus `atlas.json` (`"max"` der Regeln `metric-*`); `--format text` schreibt einen Markdown-Bericht, `json` die Metrikdaten; Exit-Code 0 |
| `--todos` | statt der Treffer: offene TODO-Einträge (#68) aus `// TODO`, `// FIXME` und dem Format der IDE-To-Do-Liste `{ TODO 1 -oPerson -cKategorie : Text }` mit Priorität, Person und Kategorie; weitere Marken über die Option `"keywords"` der Regel `todo-comment`; `--format text` schreibt eine Markdown-Übersicht, `json` die Daten; Exit-Code 0 |
| `--check-duplicates` | statt der Treffer: Routinen mit wortgleichem Rumpf in verschiedenen Units (verglichen wird die Token-Folge ohne Kommentare, Leerraum und Groß-/Kleinschreibung; Name und Parameter zählen nicht; erzeugte Units und Rümpfe unter `minLines` Zeilen, Vorgabe 6, fehlen) gegen die Baseline `atlas-duplicates.json` neben `atlas.json` (oder `--baseline`); Optionen `minLines` und `exclude` der Regel `duplicate-routine-body`; `--update-baseline` schreibt sie neu; `--format text` oder `json`; Exit-Code 1 bei neuen Kopien und bei Einträgen der Baseline, die es nicht mehr gibt, sonst 0 |
| `--check-duplicates=structure` | wie `--check-duplicates`, zusätzlich strukturgleiche Rümpfe (#3922): Kopien mit umbenannten lokalen Namen und Parametern (Platzhalter je erster Verwendung) oder anderen Literalen (nur ihr Typ zählt); Aufrufe fremder Routinen, Felder und Typen müssen gleich sein. Mindestgröße `minTokens` der Regel `duplicate-routine-body` (Vorgabe 50); Gruppen aus lauter wortgleichen Fassungen meldet nur der wortgleiche Teil. Die Ausgabe nennt je Fassung die Zuordnung der Namen zur ersten (`Namen: AFileName -> APath`), JSON mit `structure`, `tokens` und `names`. Dieselbe Baseline: strukturgleiche Gruppen haben einen Fingerabdruck mit `s` am Anfang und `minTokens` steht darin; der wortgleiche Lauf vergleicht und schreibt nur seinen Teil. `--check-duplicates=identical` ist die Vorgabe |
| `--check-ci` | statt der Prüfung, ohne `--check` (#3854): was die CI-Jobs `pruefen (k/3)` melden würden, im Git-Repository des aktuellen Ordners. Je Plugin-Package (`Packages/Atlas.IDE.*`), das die Änderungen seit dem Vergleichsstand betreffen (samt Arbeitsverzeichnis und neuen Dateien), ein Prüflauf wie `Tools/Linux/Check-PluginPackages.sh --seit`: nur Treffer außerhalb der Package-Baseline und nur in geänderten Dateien (geänderte `atlas.json` bzw. `atlas-baseline.json` eines Packages: alle; Dateien außerhalb von Doku, Workflows, `Tools/` und den gemeinsamen Quellen: alle Packages), nach Regel gruppiert mit Datei:Zeile und Lösungshinweis. Dazu die Prüfskripte (`Tools/Check-*.ps1`), die für die Art der Änderung noch auszuführen sind (uses geändert, neue Unit, Quelldatei, Test, Projektdatei, Einstellung, Baseline, Formular; Tabelle `Tools/CI/check-ci.json`); Atlas führt sie nicht aus. Dazu die geänderten erzeugten Dateien samt erzeugendem Skript (#3855, Liste `Tools/CI/generated-files.json`). `--since <Stand>` Vergleichsstand (Standard: Abzweig von `origin/main-merging`, sonst `main-merging`, sonst `main`), `--packages <a,b>` nur diese Packages, `--index-cache` wie bei `--check`, `--format text` (Standard) oder `json`, `--output`. Exit-Code 0 ohne neue Treffer, 1 mit neuen Treffern oder geänderten erzeugten Dateien, 3 bei Fehlern (kein Repository, kein Vergleichsstand, Prüflauf gescheitert, Liste der erzeugten Dateien ungültig) |
| `--architecture <Datei>` | statt der Treffer: Architekturübersicht (#1118) des Ziels aus `--check` (ohne `--check` des aktuellen Ordners) als `.html` (eigenständige Karte zum Zoomen mit Tabellen) oder `.md`: Teilsysteme, zentrale Units, Zyklen mit Fundstellen, Querverbindungen und Ausreißer; Umfang, Bibliotheks-Units und Ausschlüsse aus `architecture.*` in `atlas.json` bzw. `settings.json`; Exit-Code 0, 3 bei ausgeschalteter Übersicht; `.json` speichert den Stand für einen Vergleich (#1121) |
| `--compare <alt.json>` | mit `--architecture`: vergleicht mit einem gespeicherten Stand (#1121) und gibt die Abschnitte als Text aus (oder nach `--output`); Exit-Code 1, wenn eine Art aus `--fail-on newCycle,newCrossLink,subsystemChange,centralGrowth` vorkommt (Vorgabe `architecture.failOn`), 3 bei unlesbarem Stand |
| `--affected-tests [<Basis>]` | statt der Treffer: betroffene Tests der Änderungen gegenüber der Merge-Base mit `<Basis>` (Git, Standard `main`) bzw. der Revision (SVN, Standard `BASE`), mit `--include-uncommitted` samt Index, Arbeitsverzeichnis und neuen Dateien (#1353). Ziel aus `--check` ist das Testprojekt bzw. die Projektgruppe. `--format text` (Tests mit Gründen), `json` (wie `get_affected_tests`) oder `dunitx` (nur das Argument `--run:…` für die Test-EXE, Zusammenfassung auf stderr); `--output` schreibt in eine Datei. Exit-Code 0 mit Liste, 2 wenn alle Tests nötig sind (Testprogramm geändert, Analyse unvollständig), 3 wenn `tests.affected` aus ist |
| `--query "<Abfrage>"` | statt der Treffer: Code-Abfrage (#1351) über das Ziel aus `--check` (ohne Projekt über die Dateien des Ordners), auch `@name` einer gespeicherten Abfrage aus `queries`; `--format text` (Standard), `json` oder `csv`, `--output`; Exit-Code 0, 3 bei einem Fehler in der Abfrage (Meldung mit Spalte auf stderr), unbekanntem `@name` oder `query.enabled` aus |
| `--fail-on-match` | mit `--query`: Exit-Code 1, sobald die Abfrage etwas findet (gilt auch für `@name` mit `failIfAny`) |
| `--doc-coverage <Pfad>` | statt der Prüfung: Doku-Abdeckung (#2428) von Package, Ordner oder Unit mit Symbolindex wie `--check`: gesamt, je Ordner bzw. Unit und die 20 wichtigsten Lücken nach Verwendungen (Sichtbarkeit `public`, Doku am Rumpf nach `hints.xmlDocAtBody`); `--format text` (Markdown, Standard) oder `json`, `--output`; mit `--fail-on <Prozent>` (z. B. `80`) Exit-Code 1 unterhalb der Untergrenze, sonst 0; 3 bei Aufruffehlern |
| `--resolve-address <Meldung>` | statt der Prüfung: Absturzadresse zur Quelltextzeile (#3856). Nimmt die Meldung des Fehlerdialogs („Exception ERangeError in Modul X.bpl bei 0089CDC2“) oder eine Adresse (`0089CDC2`, `$…`, `0x…`, `Modul+$Offset`) und gibt über `--map <Datei>` (Pflicht, Map „Detailliert“) Segment 0001 und Offset, Routine, Datei und Zeile aus; bei `ERangeError`/`EIntOverflow` die Laufzeitprüfung (Rücksprung hinter `System.@BoundErr`, R+, bzw. `@IntOver`, Q+). `--base <Ladeadresse>` (hex) für BPLs und Win64, sonst Vorzugsbasis der Map bzw. `$400000`. Adressen außerhalb des Codesegments meldet es mit Hinweis auf Modul und Ladeadresse; `--output`; Exit-Code 0, 3 bei Aufruffehlern. Nur lesend |
| `--leak-gaps <Bericht>` | statt der Prüfung: Leck-Rückspiel (#3840). Liest den Leckbericht eines Testlaufs (`ATLAS_LEAK_TRACE=1`, der Text hinter dem Fehlschlag des Leckmonitors), ordnet die Stapel den Create-Stellen im Quelltext des Ziels aus `--check` zu (am besten das Testprojekt) und nennt je Stelle Blöcke und Bytes und ob eine Prüfregel dort meldet (Befund im Abstand von höchstens 2 Zeilen). Stapel ohne Stelle im Projekt werden gezählt und ausgewiesen. `--map <Datei>` löst Rahmen auf, die der Bericht nicht aufgelöst hat; `--format text` (Standard) oder `json`, `--output`; mit `--fail-on-match` Exit-Code 1, wenn es Stellen ohne Befund gibt, sonst 0; 3 bei Aufruffehlern. Nur lesend |
| `--rule-gaps <Ausgabe>` | statt der Prüfung: Regellücken (#3933). Liest die Compilerausgabe eines Delphi-Baus (dcc oder MSBuild), prüft das Ziel aus `--check` wie `--check` und nennt die Meldungen, zu denen keine passende Regel dort meldet: Die Regeln einer Meldung sind die von `explain_compiler_message` (Fallen und `compilerCodes` des Regelkatalogs), der Befund muss in derselben Datei höchstens 2 Zeilen von der Meldung oder ihrer verschobenen Stelle entfernt liegen. Codes ohne Regel sind immer Lücken; Folgefehler, Meldungen ohne Datei und fehlende Dateien, Units oder Packages (F1026, F1027, F2039, F2613, E1026, E2202) nicht. Relative Pfade gelten zum Ziel. `--format text` (Standard, je Code mit Stellen), `json` (Format des Speichers) oder `markdown` (Issue-Entwurf je Code), `--output`; `--rule-gaps-store <Datei>` führt die Lücken in einen lokalen Speicher zusammen (gleiche Stelle ersetzt, ältere als 90 Tage fallen weg). Mit `--fail-on-match` Exit-Code 1 bei Lücken, sonst 0; 3 bei Aufruffehlern. Sendet nichts |
| `--index-coverage [<Datei>]` | zusätzlich zur Prüfung (#2993): Lücken im Symbolindex des Laufs, also welche Units aus `uses`-Listen fehlen (nicht auf den Suchpfaden, nur als `.dcu`, ausgeschlossen, Parserfehler), wer sie einbindet und welche Regeln deshalb schweigen oder nur teilweise prüfen; Markdown, mit Endung `.json` JSON; ohne Datei auf stderr, Treffer und Exit-Code bleiben wie ohne die Option; nicht mit `--no-index`, `--metrics` oder `--todos`. Mit `--section resolution` (#3958) stattdessen die Auflösungsgüte je Projekt-Unit: wie viele Verwendungen eindeutig, unsicher oder gar nicht aufgelöst werden, mit Gründen (wie `get_index_coverage` mit `section: "resolution"`) |
| `--index-verify <Ordner>` | zusätzlich zur Prüfung (#2996): vergleicht den Symbolindex mit der XML-Ausgabe von dcc (`--doc`, `DCC_OutputXMLDocumentation`), je `.xml`-Datei im Ordner (mit Unterordnern) die Unit gleichen Namens: Symbole, die nur dcc oder nur der Index kennt, andere Art, Sichtbarkeit, Parameterzahl und -typen, andere Hinweise (`deprecated`, `platform`, `experimental`); Variablen und Typabkürzungen werden nicht verglichen. Exit-Code 1 bei Abweichungen, 3 ohne Index oder Ordner. Die XML-Dateien entstehen unter Windows mit Delphi (`Tools/Probe-CompilerXml.ps1` zeigt den Weg über die Bau-IDE); der Vergleich selbst läuft überall |
| `--index-verify-report <Datei>` | Bericht zu `--index-verify`: Markdown, mit Endung `.json` JSON (je Abweichung Unit, Symbol, Zeile, Art, dcc, Index); ohne Datei auf stderr |
| `--doc-serve <Pfad>` | statt der Prüfung: Doku-Server (#2429) für Package, Ordner oder Unit mit Symbolindex wie `--check`: Webseiten unter `http://127.0.0.1:<Port>/` mit Abdeckung, Units links, Seiten je Unit, Typ (Vorfahren, Interfaces, Nachfahren, Mitglieder) und Mitglied (Doku mit aufgelöstem `<inheritdoc/>`, Überladungen) und Suche über Namen und Kurzdoku (`/search?q=`); helles und dunkles Farbschema nach dem System. Lauscht nur an 127.0.0.1; nach dem Speichern einer Datei zeigt die nächste Seite den neuen Stand. Die Adresse steht auf stderr, Strg+C beendet; Exit-Code 3 bei Aufruffehlern oder belegtem Port |
| `--doc-port <Port>` | mit `--doc-serve`: fester Port (1 bis 65535); ohne oder mit `0` wählt Atlas einen freien |
| `--sbom <Projekt>` | statt der Prüfung: Stückliste (SBOM, #3613) eines Projekts (`.dproj`; auch `.dpr`/`.dpk` oder ein Ordner mit genau einer Projektdatei) bzw. je Projekt einer Projektgruppe (`.groupproj`), aus der uses-Hülle des Projekts ohne Build (läuft auch unter Linux und in der CI): die Delphi-Installation je Bibliotheksgruppe (Version, „Embarcadero EULA“; mitgelieferte Fremdbibliotheken wie DUnitX, auch nur als DCU, Indy, Skia4Delphi, Box2D und DUnit als eigene Komponenten mit eigenem Lieferanten und eigener SPDX-Lizenz, überschreibbar über `sbom.components` mit dem Namen als `match`, #3894; GetIt-Pakete unter `CatalogRepository` gelten als Bibliothek), Bibliotheken nach ihrem Wurzelordner (Lizenz aus `LICENSE`/`COPYING` durch Textvergleich, Version aus Git-Tag oder Commit; `sbom.components` in der `atlas.json` ergänzt oder korrigiert beides, #3614), Packages der Gruppe und Laufzeitdateien (DLLs, Laufzeit-Packages) mit Version und SHA-256; das Programm trägt den SHA-256 der exe. Standard ist CycloneDX 1.6 (JSON) nach `<Ausgabeordner>\<Projekt>.cdx.json`; `--output` nennt eine Datei (bei einer Projektgruppe einen Ordner). Auf stdout steht die Zusammenfassung (`--format text`, Standard) oder dieselben Angaben als JSON (`--format json`). Gleiche Eingaben ergeben gleiche Bytes (nur `metadata.timestamp` ändert sich). Exit-Code 0, 3 bei Aufruffehlern, unlesbarem Projekt oder nicht schreibbarem Ziel |
| `--sbom-format <Format>` | mit `--sbom`: `cyclonedx` (Standard) oder `spdx` (SPDX 3.0.1 JSON, `<Projekt>.spdx.json`) |
| `--config <Name>` / `--platform <Name>` | mit `--sbom`: Konfiguration (Standard `Release`) und Plattform (Standard `Win32`); gibt es sie im Projekt nicht, Exit-Code 3 mit den vorhandenen |
| `--map <Datei>` | mit `--sbom` und einem einzelnen Projekt: detaillierte Map-Datei des Linkers; die tatsächlich gelinkten Units werden mit der uses-Hülle abgeglichen (Standard: `<Projekt>.map` neben der exe, wenn sie jünger ist als die Quellen) |
| `--write-instructions` | statt der Prüfung: Abschnitt mit den Regeln aus `atlas.json` in die Anweisungsdateien für KI-Assistenten schreiben (`assistants.instructions.file`, Vorgabe `AGENTS.md`; #2615); je Datei eine Zeile auf stderr, Exit-Code 3 bei Schreibfehlern |
| `--check-instructions` | wie `--write-instructions`, schreibt aber nichts: Exit-Code 1, wenn ein Abschnitt fehlt oder veraltet ist |
| `--mutate <Datei.pas>` | statt der Prüfung: Mutanten der Unit für Mutationstests (#1460), ohne zu bauen, wie `get_mutants`; `--routine <Name>` nur diese Routine, `--operators boundary,not,…` nur diese Operatoren, `--check <Projekt.dproj>` Symbole des Projekts für die aktiven Zweige (sonst Win32, Delphi 13); `--format text` (Markdown, Standard), `json` (mit Offsets) oder `diff` (je Mutant ein Patch), `--output`; Exit-Code 0, 3 bei fehlender Datei, unbekanntem Format oder Operator |

Exit-Code: 1, wenn ein Treffer `--fail-on` erreicht (Standard: mindestens ein Fehler), sonst 0; 3 bei Aufruf- oder Lesefehlern. Treffer aus der Baseline zählen nie.

### Baseline (#97)

- Ein Eintrag in `atlas-baseline.json` merkt sich:
  - Datei, Regel
  - die umgebende Routine (voll qualifiziert wie `TFoo.Bar`, außerhalb einer Routine der Abschnitt wie `implementation`)
  - einen Fingerabdruck der Zeile ohne Leerraum
  - einen Fingerabdruck des Codes ±2 Zeilen darum
- Dieselbe Zeile in einer anderen Routine gilt deshalb als neu, ebenso ein Treffer, der in eine andere Routine wandert.
- Neu Einrücken, verschobene Zeilen und eine umbenannte Routine (Kontext gleich, alter Name nicht mehr in der Datei) überstehen die Baseline.
- Eine umbenannte oder verschobene Datei verliert ihre Einträge: Ihre Treffer erscheinen als neu, bis die Baseline aktualisiert ist.
- Ältere Dateien ohne Routine bleiben lesbar und werden beim nächsten Aktualisieren ergänzt.
- Unterdrückungskommentare für Treffer aus der Baseline melden kein `unused-suppression`.
- In Editoren aktualisiert der Befehl `atlas.updateBaseline` (`workspace/executeCommand`, Argument: URI des Projekts oder Ordners) die Baseline und antwortet mit den Zählern; er prüft dafür alle Dateien des Projekts und hält den Server so lange auf.
- In SARIF trägt jedes Ergebnis `partialFingerprints` (`atlasBaseline/v1` aus Regel, Routine und Zeile, `atlasContext/v1` aus dem Kontext, je mit laufender Nummer `:n` bei gleichen Werten in einer Datei).
  - Mit Baseline kommt `baselineState` hinzu: `new`, `unchanged` (als externe Unterdrückung) oder `absent` (Eintrag ohne Treffer).
- Text, JSON und Exit-Code enthalten nur die neuen Treffer.

### Regel-Vorschau (#2602)

- Der Regeleditor des Plugins fragt zwei Server-Befehle (`workspace/executeCommand`, ein Argument als JSON-Objekt) ab; sie ändern keine Einstellungsdatei.
- `atlas.server.rulePreview` prüft das Projekt mit einer Regel, deren Eintrag in `rules` ersetzt wird:
  - Argumente: `rule` (Regelname), `file` (`.dproj` oder Ordner des Projekts), `entry` (neuer Eintrag der Regel wie unter `rules` als JSON-Wert; fehlt er oder ist er `null`, gilt die Regel wie ohne Eintrag), `from` (Index der ersten Datei) und `budgetMs` (Zeitscheibe, Vorgabe 2500, höchstens 5000)
  - Antwort: `rule`, `total`, `from`, `next`, `done`, `checked`, `skipped`, `before` und `after` (je `findings` und `files`), `fixable`, `inTests`, `inBaseline` und bis zu drei `samples` (`file`, `line`, `character`, `endLine`, `endCharacter`, `message`; Zeilen und Spalten ab 0)
  - Eine Anfrage prüft mindestens eine Datei und danach so viele, wie in die Zeitscheibe passen; der Aufrufer fragt mit `from = next` weiter, bis `done` wahr ist, und kann dazwischen abbrechen. Der Server wird nie länger als eine Scheibe aufgehalten.
  - `before` zählt mit der gespeicherten, `after` mit der ersetzten Einstellung, beide ohne Abzug der Baseline; `inBaseline` ist der Teil von `after`, den die Baseline ausblendet. `after.findings − inBaseline` ist, was `--check` für diese Regel meldet.
- `atlas.baselineRule` schreibt die Baseline nur für diese Regel neu (Argumente `rule`, `file`, `entry` wie oben; Antwort wie `atlas.updateBaseline` plus `rule`). Deren bisherige Einträge werden durch die Treffer unter dem übergebenen Eintrag ersetzt, alle übrigen bleiben. Das Plugin ruft ihn für „Einschalten und Baseline anlegen“ auf.

### Regel aus Beispiel (#2609)

- `atlas.server.ruleExample` (`workspace/executeCommand`) sagt, was an einer Stelle im Code taugt, um daraus eine Regel zu machen; er ändert keine Datei. Das Plugin ruft ihn für „Regel daraus …“.
  - Argument: ein JSON-Objekt `file` (Pfad oder URI), `line` und `character` (ab 0)
  - Antwort: `kind` (`symbol`, `uses` oder `none`), `name` (voll qualifizierter Name, wie `forbidden-symbol` ihn vergleicht, bei `uses` der Name der Unit), `written` (Name wie im Code), `symbolKind` (`routine`, `type`, `constant`, `field`, `property`, `enumValue` oder leer), `firstArgument` (Literal oder `nil` als erstes Argument des Aufrufs, sonst leer), `overloads` (Zahl der Deklarationen gleichen Namens) und `unit` (Unit der Deklaration)
  - `symbol` ist ein Eintrag für `forbidden-symbol`, `uses` eine Schicht für `forbidden-uses` (die Stelle steht in der `uses`-Klausel), `none` heißt: kein Symbol an der Stelle, unbekannte Datei oder nicht auflösbar.
- Die Trefferzahl des Entwurfs liefert `atlas.server.rulePreview` (siehe oben) mit einem `entry`, das nur den Entwurf enthält.

### SARIF und Konfidenz

In SARIF steht als `message.text` der englische Name der Regel aus dem Katalog, ohne Konfidenz-Zusatz. Die Konfidenz steht in `properties.confidence`, die deutsche Meldung des Treffers in `properties.detail`.

Jeder Regeltreffer hat eine Konfidenz (hoch, mittel, niedrig). Sie begrenzt den Schweregrad, auch wenn `rules` ihn höher einstellt: mittlere Konfidenz höchstens Warnung, niedrige höchstens Hinweis. Treffer unter `minConfidence` (Standard `medium`) bleiben aus. Die Konfidenz steht nie im Meldungstext, sondern als eigene Spalte in der Textausgabe (`[Konfidenz mittel]`), in JSON als `confidence`, im LSP als `data.confidence` und im Tooltip des Plugins als eigene Zeile.

### SVN

- In einer SVN-Arbeitskopie vergleicht `--changed` ohne Basis die Arbeitskopie mit BASE (`svn status`), `--changed <Rev>` und `--diff <Rev>` mit der Revision (`svn diff -r`).
- `--include-uncommitted` nimmt unversionierte Dateien dazu.
- Es gilt die nächstliegende Arbeitskopie über dem Ordner der Konfiguration (`.git` oder `.svn`), bei Gleichstand Git.
- `vcs.provider` in `%APPDATA%\Atlas\settings.json` legt die Art fest (`auto`, `git`, `svn`) oder schaltet ab (`off`).
- svn muss als Kommandozeilenwerkzeug installiert sein (TortoiseSVN mit Kommandozeilenwerkzeugen genügt).
- `vcs.git.path` und `vcs.svn.path` legen das Programm fest (wie auf der Seite *Versionsverwaltung*), `vcs.timeoutSeconds` das Zeitlimit je Aufruf.
- Fehlt die Datei unter einem eigenen Pfad, bricht `--changed` mit dieser Ursache ab.

### Beispiele

Beispiele für einen Pre-Commit-Hook und eine GitHub Action, die nur Geändertes prüfen, und eine GitHub Action, die nur die betroffenen Tests ausführt (nachts alle), liegen in [docs/Beispiele](../../../docs/Beispiele).

### Formatieren ohne IDE

Derselbe Formatierer wie *Dokument formatieren* im Plugin (#1358) läuft ohne IDE, etwa im Pre-Commit-Hook, in der CI oder für Claude Code. Ziel und Auswahl wie bei `--check` (`.dproj`, Ordner oder Datei, `--units`, `--changed`/`--diff`, `--include-uncommitted`, Ausschlüsse aus `atlas.json`). Es gelten die Formatregeln des Projekts: `format.*` aus `atlas.json` über `.editorconfig` über `format.*` aus der globalen `settings.json` über den Vorgaben. Die Einrückung aus den Editor-Optionen der IDE kennt die Kommandozeile nicht; wer sie überall gleich haben will, setzt `format.indentSize` und `format.useTabs`.

| Parameter | Bedeutung |
|---|---|
| `--format-check` | formatiert im Speicher und vergleicht; je abweichende Datei die ersten fünf Abweichungen mit Zeile und Art (`Einrückung 3 statt 2` = ist 3, soll 2; `Leerzeichen vor := fehlt`; ``Schreibweise `Begin` ``; `Leerzeichen am Zeilenende`; `Zeilenumbruch`; `Zeilenenden LF statt CRLF`); mit `--format json` alle Abweichungen (Zeilen ab 1, Art als Kennung wie `indent`), mit `--format diff` der vereinigte Diff. Exit-Code 1 bei einer Abweichung, einem Syntaxfehler oder instabiler Formatierung, sonst 0 |
| `--format-write` | schreibt die formatierten Dateien atomar (Nachbardatei, dann ersetzen); Kodierung (UTF-8 mit oder ohne BOM, ANSI) und Zeilenenden bleiben, außer `format.endOfLine` verlangt andere. Exit-Code 1 nur bei Syntaxfehlern oder instabiler Formatierung, 3, wenn eine Datei nicht geschrieben werden konnte |
| `--changed-lines` | mit `--format-check`/`--format-write`: nur die geänderten Zeilen formatieren wie *Auswahl formatieren* (`textDocument/rangeFormatting`); alle anderen Zeilen bleiben Byte für Byte gleich |

Dateien mit Syntaxfehlern werden nicht formatiert und mit Zeile und Meldung genannt. Bereiche zwischen `// atlas-format: off` und `// atlas-format: on` (auch als `{ … }` oder `(* … *)`, ohne `on` bis zum Dateiende) bleiben samt dieser Zeilen unverändert, im Plugin wie auf der Kommandozeile. Jeder Lauf formatiert das Ergebnis ein zweites Mal und meldet Dateien, bei denen sich dabei noch etwas ändert.

Für Claude Code formatiert das MCP-Werkzeug `format_code` eine Unit nach denselben Regeln: mit `text` geplanten Code (liefert den formatierten Text, schreibt nichts), sonst die Datei, ganz oder `startLine`..`endLine`; `dryRun` (Vorgabe `true`) zeigt den Diff, `dryRun: false` schreibt wie `apply_code_action` (in der IDE offene Dateien als ein Rückgängig-Schritt). Abschalten über `mcp.disabledTools`.

Beispiele: [Pre-Commit-Hook](../../../docs/Beispiele/pre-commit-formatierung.ps1) mit `--format-check --changed HEAD --changed-lines --include-uncommitted` (mit `ATLAS_FORMAT_WRITE=1` formatiert er selbst) und [GitHub Action](../../../docs/Beispiele/github-action-formatierung.yml) mit dem Diff im Protokoll.

## Prüfregeln

Alle Regeln sind in [docs/Regeln.md](../../../docs/Regeln.md) beschrieben. Einzige Quelle ist der Regelkatalog `Packages/Atlas.Common/Katalog/regelkatalog.json` (englisch) mit der Übersetzung `regelkatalog.de.json`. Nach Änderungen `pwsh Tools/Update-RuleCatalog.ps1` ausführen; die CI prüft mit `-Check`, dass Katalog, Implementierung und Dokumentation übereinstimmen.
