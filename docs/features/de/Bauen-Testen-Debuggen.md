# Bauen, Testen, Debuggen

Zurück zum [README](../../../README_DE.md)

## Bauen

### Schranke für Hinweise und Warnungen

- Zusammenfassung nach jedem Build („erfolgreich, aber 2 Warnungen, 1 Hinweis“)
- wahlweise gilt ein Build mit Warnungen oder Hinweisen als gescheitert
- bekannte Altlasten kommen in die Basislinie

Einstellungen: `build.zeroHints`, `build.warningsAsErrors`

### Vergleich mit dem letzten Build

- unter der Meldung der Zusammenfassung stehen die neuen Warnungen und Hinweise seit dem letzten erfolgreichen Build („neu: W1001 Variable nie benutzt“; Doppelklick springt zur Fundstelle), bei mehr als zehn „… und 3 weitere neue Meldungen“, und die weggefallenen („weggefallen: 2 Hinweise“)
- Dauer („Dauer 41 s (vorher 38 s)“) und Größe der Ausgabe („Kasse.exe 32,8 MB (+2,9 MB)“) stehen daneben; ab einer Zunahme um 50 % (Dauer) bzw. 10 % (Größe) beginnt die Zeile mit „!“ und nennt den Zuwachs in Prozent
- verglichen wird mit dem letzten erfolgreichen Build derselben Konfiguration und Plattform: Meldungen nur build gegen build (make meldet nur die neu übersetzten Units), die Dauer gegen den letzten Build gleicher Art (make oder build), die Größe gegen die neueste Ausgabe gleichen Dateinamens
- eine Meldung zählt über Art, Code, Dateiname und Text, nicht über die Zeile: wandert eine Warnung nur durch eine Änderung darüber, ist sie nicht neu
- gemerkt wird der Stand in der Projekt-Zusammenfassung (Abschnitt `build`): bis zu 8 Stände je Konfiguration, Plattform und Art mit höchstens 200 Meldungen; ein Build, den `build.zeroHints` oder `build.warningsAsErrors` scheitern lassen, wird verglichen, aber nicht als neuer Stand gemerkt; beim ersten Build gibt es nichts zu vergleichen

Einstellungen: `build.summary.compare`, `build.summary.sizePercent`, `build.summary.durationPercent`

### Ablauf des Builds

- unter der Zusammenfassung eine Zeile je Schritt mit Zeichen (✓ bestanden, ! mit Befund weitergelaufen, ✗ abgebrochen, · nicht gelaufen), Name, Kurztext und Dauer: laufendes Programm beenden, Projektaufgaben vor dem Build, Prüfung vor dem Compile, Release-Wächter, Compile
- bei Erfolg eingeklappt unter „Ablauf: 5 Schritte, 47,8 s“, bei Befund oder Abbruch offen; mit `build.summary` aus nur dann
- bricht ein Schritt den Build ab, steht darunter die Meldung von Atlas mit dem Grund, danach die Schritte „nicht gelaufen“; Doppelklick auf eine Zeile mit Fundstelle springt dorthin
- Teilnehmer ohne Rückmeldung (Aufgaben ohne `tasks.beforeBuild`, kein laufendes Programm) erscheinen nicht
- für KI-Assistenten liefert `get_last_build` den Ablauf als `steps` samt `cancelled` und `reason`; so sehen sie, warum ein Build nicht lief

Einstellung: `build.summary`

### Auslieferung auf einer Seite

- der Befehl „Auslieferung prüfen“ (`buildPipeline.delivery`, Vorgabe an) fasst für das aktive Projekt zusammen, was vor dem Release stimmen muss, mit einer Ampel je Punkt im Meldungsfenster, ohne zu bauen
- Punkte: Release-Optionen (Release-Wächter), Version (Optionen gegen Tag oder Konstante, #2642), Manifest (DPI-Unterstützung), Symbol (die .ico enthält 16, 32, 48 und 256 Pixel), Ressourcen (kein Name in einer .rc-Datei doppelt mit gleichem Typ), Bereitstellung (Bibliotheken und Pflichtdateien, #2659)
- Ampel: in Ordnung, Hinweis (unveränderte Version, fehlende Symbolgrößen, ohne DPI-Unterstützung), Verstoß, unbekannt (nicht lesbar) und aus
- `buildPipeline.delivery.checks` schaltet Punkte ein oder ab: `release, version, manifest, icon, resources, deployment`; nur die genannten gelten, `-icon` schaltet einen Punkt ab, leer = alle

### Build-Ereignisse im Blick

- der Befehl „Build-Ereignisse anzeigen“ (`buildPipeline.buildEvents`, Vorgabe an) zeigt Pre-Build-, Pre-Link- und Post-Build-Ereignis des aktiven Projekts in der aktiven Konfiguration und Plattform im Meldungsfenster, ohne zu bauen (#3950)
- die Befehle stehen so da, wie die IDE sie auswertet; bietet die IDE das nicht an, kommen sie aus den Projektoptionen, die letzte Zeile nennt die Quelle
- darunter die Befunde wie im Release-Wächter: absoluter Pfad außerhalb des Projektordners, Dateibefehl ohne Fehlerprüfung, Ereignis nur in einer der Konfigurationen; verglichen wird mit Debug, in Debug mit der Release-Konfiguration
- ein Hinweis steht am Ereignis, wenn ein Fehler den Build nicht abbricht

### Quelltextstand als Include-Datei

- mit `build.sourceInfo` schreibt Atlas vor `make` und `build` die Datei `<Projekt>.BuildInfo.inc` neben die `.dproj` (nicht für Hintergrundprüfungen, Syntaxprüfung und Aufträge von KI-Assistenten; Name in `build.sourceInfo.file`) (#2628)
- Konstanten: `cBuildVcs`, `cBuildCommit` (kurzer Git-Commit bzw. SVN-Revision), `cBuildBranch`, `cBuildDirty` (geänderte Dateien), `cBuildDate` (UTC, ISO 8601), `cBuildConfig`, `cBuildPlatform`; das Programm bindet die Datei mit `{$I Projekt.BuildInfo.inc}` ein, etwa im Info-Dialog oder Absturzbericht
- `make` schreibt nur bei geändertem Stand (allein wegen des Datums wird nichts neu übersetzt), `build` immer; ohne Versionsverwaltung sind die Texte leer und `cBuildDirty` ist False
- `build.sourceInfo.versionKey` (z. B. `Comments`) trägt für den Build „Branch Commit“ in den Versionsinformationen der EXE und wird danach zurückgesetzt; `build.sourceInfo.incrementBuild` erhöht die Build-Nummer bei jedem Build (#532)
- der Befehl *BuildInfo.inc anlegen* schreibt die Datei sofort und nennt die Zeile zum Einbinden
- das Objekt `build.sourceInfo` in der `atlas.json` des Projekts (`enabled`, `file`, `versionKey`, `incrementBuild`) überdeckt die persönlichen Einstellungen für dieses Projekt
- der Absturz- und Leckbericht des Debuggers (*Absturz- oder Leckbericht einfügen …*) nennt Commit, Branch, Datum, Konfiguration und Plattform aus der Datei des letzten Builds

Einstellungen: `build.sourceInfo`, `build.sourceInfo.file`, `build.sourceInfo.versionKey`, `build.sourceInfo.incrementBuild`

### Ohne Kommandozeilen-Compiler (Starter, Community)

- Beim Start sieht Atlas im Ordner der Installation nach, ob `dcc32.exe` oder `dcc64.exe` da sind (#1822); RAD Studio Starter und je nach Version Community haben keinen Kommandozeilen-Compiler
- das Ergebnis steht in der Startzeile von `atlas.log` („command-line compiler: …“)
- fehlt er, kommt einmal ein Hinweis mit Knopf *Einstellungen*; die Karte „Projekt für Atlas einrichten“ der Willkommensseite nennt es ebenfalls
- Builds für KI-Assistenten (`build_project`) laufen ohnehin über den Compiler der IDE und gehen weiter
- Projektaufgaben, die `dcc32`, `dcc64`, ein anderes `dcc…` oder `msbuild` aufrufen, starten dann nicht, sondern nennen den Grund; Aufgaben, die den Compiler über ein Skript aufrufen, erkennt Atlas nicht

Einstellung: `diagnostics.editionCheck` (aus = Verhalten wie vorher)

### Compilerwarnung gezielt abschalten

- Code-Aktion auf einer Warnung oder einem Hinweis des letzten Builds setzt `{$WARN SYMBOL_DEPRECATED OFF}` … `ON` (bzw. `{$HINTS OFF}`) um die Zeile, die Routine oder die Unit
- auf Wunsch mit Begründung als Kommentar
- oder schaltet die Warnung in den Projektoptionen ab

Einstellungen: `refactoring.disableWarning`

### Compilermeldungen an der Stelle erklären

- „Erklären“ im Hover einer Meldung (und in „Atlas-Prüfung“) liest die gemeldete Zeile und nennt unter „Wahrscheinlich hier“ die Falle, die dort wirklich zutrifft (etwa zwei gleich gebaute Methodenreferenztypen unter Delphi 12 oder `TMonitor`, das `Vcl.Forms` verdeckt); die übrigen Ursachen der Nummer stehen darunter.
- Kennt Atlas eine sichere Korrektur, zeigt der Dialog „Korrigieren …“ mit Vorschau als Diff; nichts wird ohne Bestätigung geändert, ein Rückgängig-Schritt macht es ungeschehen.
- Folgefehler (`E2250` nach `E2003`/`E2010`, `F2063`) sind markiert.
- Eigene Fallen des Teams: `compiler.trapCatalog` nennt eine JSON-Datei (relativ zur `atlas.json`) mit Einträgen `{id, codes, names, line, lineAlso, lineNot, rule, title, reason, fix}`; sie gelten vor den eingebauten Fallen, in der IDE wie im MCP-Werkzeug `explain_compiler_message`. Ein Fehler in der Datei fällt als Hinweis in der Antwort auf, nie als Ausnahme.

Einstellungen: `hover.explainMessages`, `hover.explainAtLocation`, `compiler.trapCatalog`

### Schnellkorrekturen für Compilermeldungen

| Meldung | Korrektur |
|---|---|
| H2443 | trägt die fehlende Unit ein |
| E2003 | bietet die Units mit dem Bezeichner an |
| H2077 | entfernt eine wirkungslose Zuweisung (ein Aufruf bleibt) |
| W1035 | fügt `Result := Default(T);` ein |
| W1057/W1058 | setzen eine explizite String-Umwandlung |
| E2003/E2018 `TMonitor` | schreibt `System.TMonitor`, wenn `Vcl.Forms` den Namen verdeckt |
| W1010 | ergänzt `override` bzw. `reintroduce` an der Methode |

„Alle in der Datei beheben“ in einem Rückgängig-Schritt.

Einstellungen: `refactoring.compilerFixes`

### Sichere Korrekturen für alle Compilermeldungen

- In „Atlas-Prüfung“ trägt eine Compilermeldung mit genau einer Korrektur ohne Wahl eine Glühbirne vor dem Meldungstext; Atlas fragt den Server nach dem letzten Build einmal für alle Meldungen (`atlas.server.fixCompilerMessages`), gelesen werden nur die Dateien der Meldungen.
- „Sichere Korrektur anwenden …“ im Kontextmenü korrigiert die Meldung, „Alle sicheren Treffer von H2443 korrigieren …“ alle Meldungen derselben Nummer in allen Dateien. Beides zeigt zuerst die Änderungen je Datei als Diff (Dateien abwählbar), ein Rückgängig-Schritt je Datei, ein Satz im Änderungsprotokoll.
- „Sicher“ heißt: genau eine Korrektur ohne Wahl. Meldungen mit mehreren Möglichkeiten (etwa E2003 mit mehreren Units) bleiben für „Erklären“ und die Auswahl im Editor. Gleiche Änderungen gelten einmal, zwei Einträge in dieselbe `uses`-Liste werden hintereinander gesetzt; eine Datei, die dadurch einen Syntaxfehler bekäme, wird verworfen.
- Die Zeile einer Meldung wird auch gefunden, wenn die Datei sich seit dem Build verschoben hat.

Einstellungen: `fix.compilerBulk`

### Unit nicht gefunden

- Bei F2613/F1026 sucht Atlas im Projektordner, in der Projektgruppe, in den anderen Konfigurationen, in den Bibliotheken anderer Plattformen und im Index.
- Es bietet an, den Ordner in den Suchpfad dieser oder aller Konfigurationen aufzunehmen (relativ zur `.dproj`) oder die Unit ins Projekt.
- Sonst „nur für Win32, Win64“ bzw. die durchsuchten Orte.

Einstellungen: `refactoring.missingUnit`

### Vor und beim Bauen

- **Prüfung vor dem Kompilieren:** prüft vor jedem Build die seit dem letzten erfolgreichen Compile geänderten Units auf Syntaxfehler und Regelfehler; melden oder Build abbrechen (`build.gate`)
- **Begleitänderungen vor dem Kompilieren:** dieselbe Prüfung meldet, was laut `coChange` in der `atlas.json` mitgeändert werden muss und in den nicht eingecheckten Änderungen und den ungespeicherten Dateien fehlt, etwa README ohne Übersetzung (`build.gateCoChange`, Vorgabe an)
  - gemeldet wird in der Atlas-Gruppe des Meldungsfensters, erneut erst, wenn sich etwas ändert; der Ablauf des Builds nennt die Zahl jedes Mal
  - eine Warnung (Vorgabe) hält keinen Build auf; mit `co-change-missing` als Fehler gilt `build.gate`
- **Strenge je Branch:** `build.gateByBranch` ordnet Branch-Mustern eine Stufe zu, etwa `main=block; release/*=block; claude/*=off`.
  - die erste passende Zeile gilt; ohne Treffer, ohne Versionsverwaltung oder bei abgehängtem HEAD gilt `build.gate`
  - Git: Name des Branchs; SVN: Ordner unter `branches/` bzw. `trunk`
  - Prüfung und Release-Wächter nutzen dieselbe Stufe; die Meldung nennt Branch und Stufe („build.gate = block für Branch main“)
  - im Team als Objekt `build.gateByBranch` in der `atlas.json` des Projekts; sie überdeckt die persönliche Zuordnung
  - das Atlas-Statusfeld zeigt „Gate: block (main)“, solange eine Zuordnung gilt; Klick öffnet die Einstellung
  - für den Branch wartet der Compile nie auf git oder svn: er kommt aus der Projekt-Zusammenfassung, die im Hintergrund frisch bleibt
- **Einmal trotzdem bauen:** Blockiert die Prüfung oder der Release-Wächter einen Build (`build.gate` = block), fragt Atlas nach dem Abbruch im Dialog „Build blockiert“ (`build.gateOverride`, Vorgabe an).
  - der Dialog nennt die Befundarten („metric-method-length (2), unused-uses (1)“) und verlangt einen Grund; „Einmal trotzdem bauen“ bleibt ohne Grund gesperrt
  - „Einmal trotzdem bauen“ startet denselben Build noch einmal ohne Abbruch; das Gate bleibt an, der nächste Build prüft wieder
  - „Befunde zeigen“ öffnet die Atlas-Gruppe des Meldungsfensters, der Build bleibt abgebrochen
  - der Vermerk (mit Grund) steht im Meldungsfenster und in der Projekt-Zusammenfassung (Abschnitt `gate`: Zeit, Branch, Commit, Befundarten, Grund; die letzten zehn), im Protokoll ohne Grund
  - Aufträge ohne Benutzer (Claude Code, Schnellaktionen) bekommen keinen Dialog, der Abbruch bleibt
  - der Dialog ersetzt das stille Übergehen binnen 10 s; ohne die Einstellung gilt es wie zuvor
- **Release-Build-Wächter:** prüft vor einem Release-Build die Projektoptionen (DEBUG-Symbol, Debug-Informationen, …)
  - Optimierung (Soll an), „Debug-DCUs verwenden“ (Soll aus) und „Mit Laufzeit-Packages linken“ (Soll wie in Debug, einstellbar auf aus oder an; Meldung z. B. „Laufzeit-Packages sind an, in Debug aus“)
  - Units nur zum Entwickeln in der `uses` der `.dpr` ohne `{$IFDEF DEBUG}` (auch `{$IFNDEF RELEASE}`): `TestInsight.*` vorgegeben, Masken mit `*` in `build.releaseDebugUnits`; `FastMM4` nur, wenn `FullDebugMode` in den bedingten Symbolen der Release-Konfiguration steht; die Meldung springt zur Zeile in der `.dpr`
  - jede Prüfung einzeln abschaltbar im Bereich „Release-Build“; mit `build.gate` = block brechen die neuen Befunde den Build ab wie die übrigen
  - `versionMatches`: die Version der Projektoptionen gegen die Version, die das Programm führt: eine Textkonstante (`build.releaseVersionSource = App.Version.cProduct`, Textliterale auch mit `+`) oder der Tag am HEAD (`tag`; Git: Stand der letzten Abfrage der Versionsverwaltung, SVN: Pfad `tags/2.2.1`); verglichen werden die Stellen, die beide haben (`2.4.0` passt zu `2.4.0.17`). Ohne Quelle oder wenn sie sich nicht bestimmen lässt, prüft Atlas nichts und meldet das einmal je Sitzung
  - `dpiAware`: das Programm trägt ein Manifest, das nicht PerMonitorV2 erklärt (Vorlage der IDE mit dem DPI-Modus aus den Projektoptionen oder ein eigenes Manifest); Packages und Programme ohne Manifest nicht
  - `sbom` (Regel `release-sbom`, wirkt nur mit `build.sbom = afterRelease`): Bibliotheken der Stückliste ohne Version oder Lizenz und Lizenzen nach `sbom.licenses.deny` (nicht erlaubt) bzw. `sbom.licenses.review` (vor dem Ausliefern prüfen); die Meldung steht am `uses`-Eintrag der `.dpr`, der die Bibliothek zuerst erreicht (Doppelklick springt hin), und nennt die Korrektur in `sbom.components`. Mit `sbom.vulnerabilities = osv` dazu Komponenten mit bekannten Schwachstellen oder ohne Updates und, wenn OSV.dev nicht antwortet, den Grund (#3616). Ohne laufenden Server entfällt die Prüfung mit einem Hinweis je Sitzung; gibt ein laufender Server binnen 5 Sekunden keine brauchbare Antwort, meldet der Wächter „Stückliste nicht geprüft“ und der Build läuft weiter
  - `mapFile`: die Map-Datei ist nicht detailliert (Sollwert `publics`: nicht mindestens Publics), Absturzberichte und `resolve_address` können Adressen sonst nicht auflösen
  - `buildEvents` (Regel `release-build-events`, #3950): Pre-Build-, Pre-Link- und Post-Build-Ereignis der Konfiguration mit absolutem Pfad außerhalb des Projektordners (Makros wie `$(OUTPUTPATH)` erlaubt), mit `copy`, `xcopy`, `del`, `erase`, `move` oder `robocopy` ohne Fehlerprüfung (kein errorlevel in derselben oder der nächsten Zeile, kein `||`; der letzte Befehl nur, wenn „Bei Fehler abbrechen“ aus ist) oder nur in Release bzw. nur in Debug gesetzt. Dieselbe Prüfung macht der Server mit der Prüfregel `release-build-events` für CI und Release-Bauten
- **Stückliste nach dem Release-Build** (`build.sbom = afterRelease`, #3617): nach jedem erfolgreichen Release-Build schreibt der Server die Stückliste im Hintergrund neben die exe (`<Programm>.cdx.json`, Format `build.sbomFormat`: `cyclonedx` = CycloneDX 1.6 oder `spdx` = SPDX 3.0.1); die Meldungsgruppe „Atlas“ nennt Datei und Zahl der Komponenten, die Projekt-Zusammenfassung (Abschnitt `release`) merkt Datei, Format und Zahl je Konfiguration und Plattform. Der Wächter braucht dafür `build.releaseGuard`; bricht der Build ab oder scheitert das Schreiben, steht das in der Meldungsgruppe. Standard `off`
- **Bekannte Schwachstellen der Komponenten** (`sbom.vulnerabilities = osv` in der `atlas.json` oder `settings.json`, #3616; Vorgabe `off`): gleicht die Bibliotheken mit Package-URL und die mitgelieferten DLLs (OpenSSL, SQLite, MySQL-Client, libpq) mit [OSV.dev](https://osv.dev) ab und nennt das Lebensende von Fassungen ohne Updates (OpenSSL 1.0.2, 1.1.1 …)
  - Wo es erscheint: `AtlasServer --sbom`, MCP-Werkzeug `get_sbom`, Prüfregel `component-known-vulnerability` in `AtlasServer --check` (Warnung, ab Schweregrad „hoch“ Fehler; am `uses`-Eintrag der `.dpr`, der die Komponente bzw. die ladende Unit einbindet; geprüft werden die DLLs aller aktivierten Windows-Plattformen des Projekts) und Release-Wächter (Prüfung `sbom`)
  - **Datenschutz:** An `api.osv.dev` gehen nur Paketkennung (Package-URL, Git-Repository und Tag bzw. Name des Pakets bei Bitnami) und Version, keine Pfade, Projektnamen oder Quelltexte. Atlas fragt nur, wenn die Einstellung an ist, und nie beim Tippen. Der Dienst sieht wie jeder Webserver die IP-Adresse und erfährt, welche Fassungen dieser Bibliotheken Sie einsetzen
  - Gefragt wird OSV.dev von `--sbom`, `get_sbom`, `--check` und dem Release-Wächter. Die Prüfwerkzeuge für KI-Assistenten (MCP) und der Editor fragen nie, sie melden nur, was eine gemerkte Antwort hergibt
  - Eine Antwort gilt 24 Stunden (`sbom.vulnerabilityCacheHours`, Datei `%LOCALAPPDATA%\Atlas\sbom-vulnerabilities.json`); ohne Netz gilt die letzte weiter: Der Bericht nennt ihr Datum, `--check` warnt auf stderr und der Release-Wächter meldet es
  - Antwortet OSV.dev nicht: Alle Anfragen eines Projekts teilen sich ein Zeitlimit (`--sbom` und `get_sbom` 20 Sekunden, `--check` 5, Release-Wächter 2), danach fragt derselbe Lauf bzw. der laufende Server eine Minute lang nicht mehr, auch nicht für das nächste Projekt. `--check` nennt die nicht geprüften Komponenten auf stderr, der Bericht zählt sie getrennt, und der Release-Wächter meldet es, bricht den Build deswegen aber nie ab
  - Package-URLs aus `sbom.components`: Paketregister (`pkg:nuget`, `pkg:npm` …) gehen so hinaus, ohne Qualifier und Unterpfad (sie können Adressen im eigenen Netz enthalten). `pkg:github`, `pkg:gitlab` und `pkg:bitbucket` fragt Atlas nach dem Git-Repository; als Fassung gehört der Tag hinein (`pkg:github/madler/zlib@1.3.1`), mit und ohne führendes `v`. Heißen die Tags anders, den ganzen Tag eintragen (`pkg:github/curl/curl@curl-8_4_0`). Die Adresse eines solchen Repositorys geht damit an OSV.dev, auch die eines privaten: Wer das nicht will, trägt keine Package-URL ein. `pkg:julia` braucht den Qualifier `uuid`, nur er geht mit hinaus. Andere Arten (`pkg:generic`, `pkg:conan` …), Alpine (`pkg:apk/alpine`, OSV.dev kennt dort nur die Quellpakete), Julia ohne `uuid` und ein Commit als Fassung stehen als „nicht geprüft“ im Bericht
  - OSV.dev führt zum Quelltext-Repository einer Bibliothek nicht jede Fassung auf. Atlas fragt deshalb zu den mitgelieferten DLLs zwei Quellen und führt die Treffer zusammen (dieselbe Schwachstelle zählt einmal, mit der CVE-Kennung und dem höheren Schweregrad): SQLite und PostgreSQL auch bei Bitnami, das Korrekturfassungen wie SQLite 3.45.1 kennt, OpenSSL auch im Repository `kzalewski/openssl-1.1.1`. Bleibt eine der beiden Abfragen ohne Antwort, gilt die Komponente nicht als geprüft; Treffer der anderen stehen trotzdem im Bericht, mit dem Hinweis „Abgleich unvollständig“
  - Zu OpenSSL vor 3.0 und zu MySQL gibt OSV.dev keine verlässliche Auskunft: Zu OpenSSL 1.0.2 und 1.1.x fehlen Schwachstellen, und behobene stehen als offen da; zu MySQL fehlen neuere Fassungen fast ganz. Bericht und Meldung sagen das, mit und ohne Treffer. Zu alten Fassungen zählt vor allem das Lebensende
  - Zu `libpq.dll` und `libmysql.dll` nennt OSV.dev die Schwachstellen des ganzen Produkts, meist die des Servers. Bericht und Meldung sagen das dazu (in JSON `wholeProduct`), und die Prüfregel meldet sie auch ab Schweregrad „hoch“ nur als Warnung
  - Weitere DLLs: `"sbom": { "knownLibraries": [{ "file": "zlib1.dll", "product": "zlib", "repository": "https://github.com/madler/zlib", "tag": "v{version}" }] }`
  - Ein Treffer, der nicht zutrifft (etwa ein zurückportierter Fix), wird mit Begründung unterdrückt: `// lsp-ignore: component-known-vulnerability -- Fix im eigenen Build`. Das gilt für die Prüfregel; im Release-Wächter lässt ihn „Einmal trotzdem bauen“ durch. Die Fassungen von OpenSSL ordnet OSV.dev ungenau zu: Atlas zählt nur Treffer, die den Tag ausdrücklich aufführen, und sagt das in der Meldung; wie viele Treffer die Fassung nicht aufführen, steht im Bericht. Keine Treffer sind kein Beleg für Sicherheit
- **SDK und Bereitstellung prüfen** (`buildPipeline.sdkCheck`, `buildPipeline.deploymentCheck`): zwei Schritte vor dem Compile für Plattformen außer Win32 und Win64
  - SDK: kein SDK für die Plattform eingerichtet, keines als Standard zugeordnet oder sein Ordner fehlt; weiß die IDE nichts (Starter-Edition), meldet Atlas nichts. Die Stufe ist die von `build.gate` (auch nach Branch, `build.gateByBranch`)
  - Bereitstellung: Bibliotheken, die der Quelltext zur Laufzeit lädt (`external`-Deklarationen, `LoadLibrary` mit Literal, Treiber-Units von FireDAC), und die Dateien aus `deployment.required` der `atlas.json` gegen die Dateien des Deployment Managers in der `.dproj` (`sqlite3` passt auf `sqlite3.dll`, `libfoo.so.1` auf `libfoo.so`); die Prüfung braucht den laufenden Server und liest nur Namen, die als Literal im Quelltext stehen. Eigene Stufe `buildPipeline.deploymentCheck` (off, warn, block; Vorgabe warn)
  - unter Windows nach dem Bauen: dieselben Dateien neben der EXE; es gibt nichts mehr abzubrechen, die Meldung genügt
  - Meldung je Befund mit Regel-ID (`delivery-sdk`, `delivery-files`), Fundstelle im Quelltext zum Anspringen und Hinweis, wo es zu ändern ist; mit Stufe block bricht der Build ab, einmal übersteuern wie bei den übrigen Prüfungen
  - die Dateien der Bereitstellung stammen aus der `.dproj` auf der Platte: Änderungen im Deployment Manager sieht die Prüfung erst nach dem Speichern
- **Beim Öffnen einmal bauen**, sobald die IDE ruhig ist:
  - auf Wunsch immer mit derselben Konfiguration und Zielplattform (etwa Debug/Win64), egal was im Projekt eingestellt ist
  - danach steht das Projekt wieder wie vorher
- **Laufendes Programm vor dem Build beenden:** Läuft die exe noch außerhalb des Debuggers, fragt Atlas vor dem Compile „AtlasDemo.exe läuft noch. Beenden und bauen?“ (Ja, Nein, Immer), statt den Build erst am Ende mit F2039 scheitern zu lassen. Beendet wird erst freundlich, nach 2 s hart; Programme im Debugger bleiben unberührt. Bei einem Package nennt ein Hinweis die Programme, die die BPL noch geladen haben (`build.stopRunningProgram`: ask, always, never)

<a id="window-atlascompilerswitches"></a>
### Compiler-Schalter an der Cursorposition

- Ein andockbares Fenster zeigt die wirksamen Schalter `R`, `Q`, `O`, `C`, `I`, `A`, `HINTS`, `WARNINGS`, abgeschaltete Warnungen und aktive Symbole an der Cursorposition.
  - jeweils mit Herkunft (Projektoption, Compiler-Vorgabe, Include-Datei oder Direktive mit Zeile, etwa `R−, gesetzt in Zeile 10`)
  - dazu Plattform und Konfiguration
- Werte, die von der .dproj abweichen, sind hervorgehoben.
- Doppelklick springt zur Direktive oder öffnet die Projektoptionen.
- Wahlweise stehen die Abweichungen in der Statusleiste (`R− Q− HINTS OFF`).
- Befehl `Atlas.CompilerSwitches`

Einstellungen: `build.compilerSwitches`, `build.showSwitchesInStatusBar`

<a id="window-atlasprojectoptions"></a>
### Projektoptionen vergleichen

„Im Debug-Build läuft es, im Release nicht“ liegt oft an unterschiedlichen Optionen. Der Dialog stellt die Optionen aller Konfigurationen und Plattformen nebeneinander.

- Eine Zeile je Option (Compiler, Linker, Suchpfade, Definitionen, Ausgabe, Versionsinformation, sonstige), eine Spalte je Konfiguration und Plattform; die Zelle zeigt den wirksamen Wert.
  - Die Werte kommen aus der `.dproj` mit Vererbung (Basis › Konfiguration › Plattform); Platzhalter wie `$(Platform)` sind aufgelöst.
  - Über einer Zelle stehen Wert und Herkunft (etwa „Gesetzt in: Konfiguration Release, Plattform Win64“), dazu bei Listen die Einträge, die nur diese Spalte hat.
- Abweichende Zellen stehen fett in der Warnfarbe; „Nur Abweichungen“ zeigt nur die Zeilen, in denen sich die Spalten unterscheiden. Eine nur in Release gesetzte Definition ist so sofort zu sehen.
- Das Suchfeld filtert nach Namen und Wert der Option.
- „Spalte ‚Basis‘ zeigen“ fügt je Projekt die Spalte der Basis (gilt für alle Konfigurationen) hinzu.
- „Vergleichen mit“ stellt ein zweites Projekt der Projektgruppe in dieselbe Tabelle; die Spalten tragen dann den Projektnamen.
- Bearbeitbar (#3875): Doppelklick oder `F2` ändert eine Zelle, typgerecht (Ja/Nein und Aufzählungen als Auswahl, Listen und Suchpfade mit einem Eintrag je Zeile, Pfade mit Ordnerwahl). Der Wert gilt genau in der Ebene der Spalte; ist er dort nur geerbt, wird er dort neu gesetzt. Leere Eingabe setzt einen leeren Wert.
  - Kontextmenü: „Auf Basis übernehmen“, „In alle Spalten übernehmen“, „Zurücksetzen auf geerbten Wert“ und mit zwei Projekten „Wert aus dem anderen Projekt übernehmen“.
  - Geschrieben wird über die Open Tools API; das Projekt gilt danach in der IDE als geändert. Geänderte, ungespeicherte Zellen sind markiert, der Hinweis nennt „geändert, nicht gespeichert“.
  - Die Open Tools API kennt für Projektoptionen kein Rückgängig: „Verwerfen“ stellt die ursprünglichen Werte je Ebene wieder her, „Speichern“ speichert das Projekt über die IDE. Ungespeicherte Änderungen bleiben nach dem Schließen im Projekt der IDE.
- Befehl `Atlas.ProjectOptions` (Atlas-Menü › Build › Projektoptionen vergleichen …); die Tabelle berechnet der Server (`atlas.server.projectOptions`)

<a id="window-atlasruntimefiles"></a>
### Laufzeitdateien ermitteln

„Läuft das Programm auch beim Kunden?“ Das Fenster zeigt, welche Dateien das gebaute Programm zur Laufzeit braucht und wo sie auf diesem Rechner liegen.

- Quellen: Runtime-Packages der Projektdatei (mit ihren eigenen Abhängigkeiten) und DLLs, die Units später nachladen (`midas.dll`, außer bei `MidasLib`, OpenSSL, FireDAC-Treiber, WebView2, Skia); eigene Einträge stehen in `atlas-runtimefiles.json` im Projektordner (`{"companions":[{"unit":"…","files":["…"],"unless":"…","platform":"Win32","reason":"…"}]}`).
- Je Datei der Ort: beim Programm, im System, im Suchpfad, nur in der Delphi-Installation oder nicht gefunden. „Nur in der Installation“ heißt: Auf einem Rechner ohne Delphi fehlt die Datei.
- „Liste kopieren“ legt die Zeilen in die Zwischenablage. „Neben die exe kopieren“ fragt vorher nach und kopiert, was beim Programm noch fehlt; vorhandene Dateien bleiben unberührt, Systemdateien werden nie kopiert.
- Mit `build.runtimeFilesAfterRelease` (aus) meldet ein erfolgreicher Release-Build des Benutzers in einer Zeile der Meldungsansicht, wie viele Dateien fehlen oder nur in der Installation liegen.
- Den Serverbefehl `atlas.server.runtimeFiles` rechnet der Server (Kern in `Atlas.Common.RuntimeFiles` und `Core.RuntimeFiles`).
- Befehl `Atlas.RuntimeFiles` (Atlas-Menü › Build › Laufzeitdateien ermitteln …)

<a id="window-atlasexesize"></a>
### Größe der exe nach Units

„Warum ist die exe so groß?“ Das Fenster zeigt, wie viel jede Unit zur Größe beiträgt, groß vor klein.

- Quelle ist die detaillierte Map-Datei des letzten Builds (*Projektoptionen › Linker › Map-Datei: detailliert*). Fehlt sie oder ist sie nicht detailliert, nennt das Fenster genau diesen Weg.
- Je Unit Code, Daten, BSS und TLS als Summe, dazu die Herkunft: Projekt, Bibliothek (nach der Stückliste) oder Installation. Oben stehen die Summen je Herkunft. Eingebundene Objektdateien (`.obj`) laufen unter einem eigenen Eintrag.
- Kleine Units (unter 64 Byte, einstellbar) sind markiert, mit dem Zusatz „wohl nur wegen initialization“, wenn die Unit einen initialization-Abschnitt hat: Dann hängt sie oft nur deshalb im Programm.
- Der Vergleich mit dem letzten Build der Sitzung steht in der Spalte „Änderung“; die größte Zunahme steht oben in der Meldungszeile. Der Stand liegt nur im Speicher der IDE-Sitzung.
- Mit `build.analyzeExeSize` (an) meldet ein erfolgreicher Build des Benutzers in einer Zeile der Meldungsansicht die Größe und die größte Zunahme; ohne detaillierte Map-Datei kommt der Hinweis je Projekt und Sitzung einmal.
- Den Serverbefehl `atlas.server.exeSize` rechnet der Server (Kern in `Atlas.Common.ExeSize` und `Core.ExeSize`, Herkunft aus der Stückliste von #3613).
- Befehl `Atlas.ExeSize` (Atlas-Menü › Build › Größe der exe nach Units …)

<a id="setting-buildreloadpackages"></a>
### Design-Packages beim Bauen neu laden

Wer ein installiertes Design-Package baut, muss die IDE sonst neu starten, damit die neuen Komponenten da sind. Mit `build.reloadPackages` (standardmäßig aus) übernimmt Atlas das Entladen und Laden.

- Vor dem Build entlädt Atlas das Package aus dem Speicher (es bleibt in der Liste der installierten Packages), danach lädt es dasselbe wieder, auch wenn der Build scheitert (dann die alte Fassung, mit einem Hinweis).
- Gemeint sind Builds, deren Ausgabe eine `.bpl` ist, die als Package installiert ist. Packages der IDE und Atlas selbst bleiben außen vor; nach einem erfolgreichen Build von Atlas sagt ein Hinweis einmal, dass der neue Stand nach dem Neustart der IDE gilt.
- Nutzen offene Formulare Komponenten aus dem Package, fragt Atlas, ob sie geschlossen werden sollen. Bei „Ohne Austausch bauen“, bei Builds im Auftrag des Assistenten (nie eine Frage) oder wenn ein Formular offen bleibt, läuft der Build wie bisher.
- Schlägt das Entladen oder Laden fehl, steht der Grund in der Meldungsansicht; die IDE lädt das Package beim nächsten Start.
- Beim Entladen der Palette ändern sich nur Packages, die Atlas selbst entladen hat; Atlas verändert keine Package-Liste.

<a id="window-atlasprojectchanges"></a>
### Projektänderungen anzeigen

„Wer hat die Bereichsprüfung ausgeschaltet?“ Das Fenster listet in Klartext, was sich an der Projektdatei (`.dproj`) geändert hat, statt eines Vergleichs des XML.

- Verglichen wird mit dem letzten Commit der Projektdatei (Git oder SVN); ohne Versionsverwaltung mit dem Stand beim Öffnen des Projekts.
  - Verglichen wird die Datei auf der Platte: Hat das Projekt in der IDE ungespeicherte Änderungen, steht das im Fenster, und sie erscheinen erst nach dem Speichern.
- Eine Zeile je Änderung, mit dem Geltungsbereich in Klammern: „Bedingtes Symbol `TRACE` entfernt (Release, alle Plattformen)“, „Suchpfad `..\Common` ergänzt (Debug, Win64)“, „Versionsinfo Build: `41` → `42` (alle Konfigurationen und Plattformen)“, „Unit `Orders.pas` ins Projekt aufgenommen“, „Plattform `Win64` ergänzt (Debug, Release)“.
  - Listen (bedingte Symbole, Suchpfade, Namespaces, Unit-Aliase, Laufzeit-Packages) zählen Eintrag für Eintrag; bei Werten (Ausgabeordner, Optimierung, Versionsinfo) stehen alter und neuer Wert.
  - Dieselbe Änderung in mehreren Konfigurationen und Plattformen ist eine Zeile mit ihrem Geltungsbereich („Release, alle Plattformen“, „alle Konfigurationen, Win64“).
- Was keinen wirksamen Wert ändert, bleibt weg und wird gezählt („3 Änderungen ohne Wirkung ausgeblendet“): umsortierte Unit-Verweise (die IDE sortiert beim Speichern um), Leerraum, Einstellungen, die dem Geerbten ohnehin entsprechen.
- „Rückgängig“ nimmt eine Änderung in den Projektoptionen der IDE zurück, auf der Ebene, auf der die Option gesetzt ist (Projekt, Konfiguration oder Plattform); das Projekt ist geändert, aber nicht gespeichert, die Änderung lässt sich also noch prüfen. Findet sich nicht jede Ebene oder jeder Eintrag, sagt die Meldung „nur teilweise zurückgenommen“.
  - Nicht angeboten bei Units, Packages, Konfigurationen und Plattformen: Sie bleiben beim Projektmanager.
- Nur lesend, bis „Rückgängig“ gedrückt wird; die Zeilen berechnet der Server (`atlas.server.projectChanges`, Kern in `Lsp.Internals.ProjectChanges`).
- Befehl `Atlas.ProjectChanges` (Atlas-Menü › Build › Projektänderungen anzeigen …)

<a id="window-atlascomponents"></a>
### Atlas Components (Stückliste)

„Was steckt in meinem Programm?“ Das Fenster zeigt die Stückliste (SBOM) des aktiven Projekts; dieselben Daten schreibt der Server als CycloneDX oder SPDX (`atlas.server.sbomComponents`, `atlas.server.sbom`).

- Gruppen: Embarcadero (Delphi-Installation), Bibliotheken, Projektgruppe, Laufzeitdateien; je Zeile Version, Lizenz, Lieferant und die Zahl der Units des Projekts, die die Komponente einbinden.
  - Was fehlt, steht als „fehlt“; „Nur fehlende Angaben“ zeigt nur Komponenten ohne Version oder Lizenz, die Suche findet Name, Version, Lizenz und Lieferant, die Herkunft grenzt auf eine Gruppe ein.
- Unter der Liste die gewählte Komponente (Lieferant, Nutzer, Ordner; scrollt bei wenig Platz, gibt vor der Liste nach), danach die Statuszeile („11 Komponenten · 3 Angaben fehlen · Kasse (Release, Win64) · abgeglichen mit Kasse.map 21:40“) und die Tasten.
- „Stückliste speichern …“ (Strg+S in der Liste, auch im Kontextmenü) lässt den Server die Datei neben die exe schreiben und meldet sie im Meldungsfenster; das Format steht in `build.sbomFormat`. Außerhalb der Liste speichert Strg+S wie gewohnt die Datei im Editor.
- „Angaben ergänzen …“ (F2) für Bibliotheken mit Ordner: Name, Version, Lizenz (SPDX-Kennung; bei einem Tippfehler schlägt der Dialog die Schreibweise der SPDX-Liste vor), Lieferant und Package-URL; „Speichern in“ Projekt (`atlas.json`) oder alle Projekte (globale Datei) schreibt den Eintrag unter `sbom.components` mit dem Ordner als Maske, danach liest das Fenster neu.
  - Den neuen Text der `atlas.json` liefert der Server (`atlas.server.sbomDetails`, prüft die Lizenz), die IDE schreibt die Datei; das Plugin bindet `Atlas.Common` nicht ein.
- „CSV exportieren …“ (Strg+E, auch im Kontextmenü der Liste; #3886) schreibt die gezeigten Zeilen – mit Filter und Suche, in der Reihenfolge der Liste – als CSV; vorgeschlagen wird `<Projekt>-komponenten.csv` neben dem Projekt.
  - Spalten: Herkunft, Name, Version, Lizenz, Lieferant, Genutzt von; Ordner bzw. Datei, PURL und fehlende Angaben nur, wenn eine Zeile sie hat.
  - Für Excel: UTF-8 mit BOM, Zeilenende CRLF, Felder mit Trennzeichen, Anführungszeichen oder Zeilenumbruch in `"`. Trennzeichen aus `build.componentsCsvSeparator` (ein Zeichen oder `\t`), leer = Listentrennzeichen des Systems (`;` im deutschen Windows).
  - Danach nennt die Statuszeile Datei und Zeilenzahl; lässt sich die Datei nicht schreiben, steht der Grund dort und im Meldungsfenster.
- Enter und Doppelklick öffnen den Ordner der Komponente im Explorer, F5 liest neu.
- Zustände: kein Projekt, „Stückliste wird gelesen …“, Server nicht erreichbar oder keine Antwort, „Keine Komponente passt zum Filter“.
- Einstellungen `build.componentsWindow` (Vorgabe an; aus = weder Fenster noch Befehl) und `build.componentsCsvSeparator` (Vorgabe leer); Befehl `Atlas.Components` (Atlas-Menü › Build › Atlas: Komponenten (Stückliste) …, Ansicht › Atlas).
- Grenzen: Einträge lassen sich hier nicht entfernen (dafür die `atlas.json` bearbeiten); die Version erkennt der Server aus Git (`git describe`), nie geraten, bei GetIt-Komponenten nur nach Annahme.

<a id="window-atlasdeprecatedusages"></a>
### Veraltete Aufrufe ersetzen (#568)

„Welche Aufrufe brechen beim nächsten Bibliotheks-Update?“ Das Fenster listet jede Verwendung eines als `deprecated` markierten Symbols im Projekt und ersetzt sie, wo der Ersatz klar ist, in einem Zug.

- Eine Zeile je Symbol mit Anzahl der Verwendungen, Ersatz und Zustand; die zweite Liste zeigt die Stellen (Datei, Zeile, Quelle „Index“ oder „Build“).
- Quellen: die Meldungen W1000/W1001/W1006 des letzten Builds des Projekts und die veralteten Verwendungen, die der Index auch ohne Build findet (Regel `deprecated-symbol`); dieselbe Stelle zählt einmal.
- Der Ersatz stammt aus dem `deprecated '…'`-Text der Deklaration; angeboten wird nur ein eindeutiger (ein einzelner Bezeichner oder qualifizierter Name). Sonst steht „kein eindeutiger Ersatz“ in der Zeile und es gibt kein „Alle ersetzen“.
- „Alle ersetzen …“ zeigt eine Vorschau (Datei, Zeile, vorher und nachher); nach der Bestätigung wird jede Datei in einem Schritt geändert, Strg+Z nimmt also nur diese Datei zurück. Im Editor geöffnete Dateien werden dort geändert, die übrigen nach der Einstellung für ungeöffnete Dateien.
- „Zur Stelle“ springt zur gewählten Stelle; nach dem Ersetzen prüft das Fenster erneut.
- Die Gruppen berechnet der Server (`atlas.server.deprecatedUsages`, Kern in `Lsp.Adapters.DeprecatedUsages`); das Plugin schickt die Dateien des aktiven Projekts und die veralteten Meldungen des letzten Builds.
- Befehl `Atlas.DeprecatedUsages` (Atlas-Menü › Build › Veraltete Aufrufe ersetzen …)
<a id="window-atlasversioninfo"></a>
### Versionsinfo aller Konfigurationen

„Hat Release Win32 noch die alte Versionsnummer oder einen leeren Firmennamen?“ Das Fenster zeigt die Versionsinfo des ganzen Projekts in einer Tabelle, statt für jede Konfiguration und Plattform durch die Projektoptionen zu klicken.

- Zeilen: Version (Haupt, Neben, Release, Build), „Versionsinfo einbinden“, „Build automatisch erhöhen (IDE)“, Sprache und jeder Eintrag von `VerInfo_Keys` (CompanyName, FileDescription, FileVersion, InternalName, LegalCopyright, LegalTrademarks, OriginalFilename, ProductName, ProductVersion, Comments und alle weiteren, die das Projekt kennt)
- Spalten: die Basis und jede Konfiguration mit ihren Plattformen (eine Konfiguration ohne Plattformen steht allein)
  - Geerbte Werte stehen grau, die Zelle einer Konfiguration, die von der Basis abweicht, fett in der Warnfarbe; über einer Zelle nennt der Text den Eintrag, die Spalte und woher der Wert kommt
- Bearbeiten in der Zelle: Doppelklick, `F2` oder `Enter` öffnet das Feld über der Zelle, `Enter` übernimmt, `Esc` verwirft; die Pfeiltasten wechseln die Zelle
  - Zahlen müssen ganze Zahlen sein, Schalter `true` oder `false`; die Meldung sagt, was fehlt, das Feld bleibt offen
  - Ein Wert, der dem Geerbten gleicht, wird nicht geschrieben (kein unnötiger eigener Wert); ein leerer Wert bei Zahl oder Schalter heißt „Abweichung entfernen“; bei Einträgen von `VerInfo_Keys` ist leer ein gültiger Wert
  - Ein Eintrag von `VerInfo_Keys` wird als ganze Liste der Ebene geschrieben (die IDE speichert die Liste als eine Option); eine Liste, die der geerbten gleicht, wird wieder entfernt
- „Für alle setzen“ schreibt den Wert der gewählten Zelle in die Basis und entfernt die Abweichungen der Zeile in allen Konfigurationen und Plattformen; „Abweichung entfernen“ macht die gewählte Zelle wieder geerbt (bei der Basis nicht möglich)
- Das Fenster ändert die Projektoptionen der IDE (erst mit dem Speichern des Projekts gesichert) und zeigt auch ungespeicherte Änderungen; die `.dproj`-Datei fasst es nie direkt an
- Buildnummer: `dialogs.versionInfo.autoIncrement` ist `off` (Vorgabe), `release` (nach einem gelungenen Build einer Konfiguration, deren Name „release“ enthält) oder `always` (nach jedem gelungenen Build); Atlas erhöht `VerInfo_Build` in den Projektoptionen auf der Ebene, die den Wert trägt (ohne Konfiguration mit Wert die Basis), und meldet „Buildnummer von App.dproj auf 42 erhöht“. Es zählen nur Builds, die Sie selbst oder ein KI-Assistent starten, nicht Matrix, Testläufe, Bauen beim Öffnen und andere Builds von Atlas
  - Nicht bei Atlas' eigenen Hintergrundprüfungen, bei Code Insight und beim „Bauen beim Öffnen“
  - Zählt die IDE selbst (`VerInfo_AutoGenVersion`), erhöht Atlas nicht zusätzlich und sagt das einmal je Projekt
- Befehl `Atlas.VersionInfo` (Atlas-Menü › Build › Versionsinfo (Atlas) …); ist `dialogs.versionInfo` aus, sind Fenster und Erhöhung abgeschaltet; die IDE-Seite in den Projektoptionen bleibt unverändert
- Kern ohne VCL und IDE: `Atlas.IDE.Build.VersionInfo.Providers.View` (Tabelle, Vererbung, Pläne für Bearbeiten, Für alle setzen, Entfernen, Erhöhen) und `Atlas.IDE.Build.VersionInfo.Internals.Keys` (`VerInfo_Keys` zerlegen und zusammensetzen)

<a id="window-atlascompilermessages"></a>
### Compilermeldungen gruppieren und vergleichen (#518)

Bei vielen Warnungen ist die Meldungsansicht der IDE unübersichtlich. Das Fenster zeigt die Meldungen des letzten Builds gruppiert, gefiltert und im Vergleich zum Build davor.

- Quelle sind die Meldungen jedes Builds, den du in der IDE auslöst (Projekt bauen, Make, Build); der Verlauf lebt bis zum Beenden der IDE und wird nicht gespeichert.
- Gruppiert wird nach Unit, Nummer (`W1036`, `H2164`) oder Schweregrad; Fehler, Warnungen und Hinweise lassen sich einzeln ausblenden, die Suche wirkt auf Datei, Nummer, Text und Plattform.
- Dieselbe Meldung aus mehreren Plattformen steht einmal, mit der Liste der Plattformen („Win32, Win64“); unterscheiden sich auch die Konfigurationen, steht sie dabei („Win32 Debug, Win32 Release“).
- „neu“ markiert, was der Build davor desselben Ziels (Plattform und Konfiguration) nicht hatte; was jetzt fehlt, steht als „behoben“ in einer eigenen Gruppe am Ende. „Nur Änderungen“ zeigt nur diese beiden.
  - Verglichen wird nach Datei, Nummer und Text, nicht nach der Zeile: Eine Warnung, die nur wandert, weil davor Zeilen dazukamen, ist weder neu noch behoben. Kommt dieselbe Meldung mehrfach in einer Datei vor, zählen die Vorkommen.
  - Beim ersten Build eines Ziels gibt es keinen Vergleich; die Zusammenfassung unter der Liste sagt es.
- „Zur Stelle“ (oder Doppelklick, Eingabetaste) schließt das Fenster und springt zur Meldung im Editor; Meldungen ohne Datei und behobene Meldungen haben keine Stelle.
- Der Hover über einer Meldung nennt die Erklärung der Nummer (#54: Name und Ursache) und ob sie neu oder behoben ist.
- Folgefehler (#560): Nach einem Syntaxfehler meldet der Compiler oft viele weitere Fehler, die nur Folgen des ersten sind. Solche wahrscheinlichen Folgefehler stehen grau und kursiv, die Spalte „Status“ sagt „Folgefehler“, der Hover nennt die Ursache (Zeile und Nummer, bei einer anderen Datei mit ihrem Namen), und die Zusammenfassung zählt sie getrennt. Die Ursache bleibt hervorgehoben.
  - Je Datei ist der erste Fehler eine Ursache. Ein späterer Fehler gilt als Folge, wenn er in derselben Routine steht wie die Ursache (die Routine erkennt Atlas an der Zeile, die unverändert mit `procedure`, `function`, `constructor`, `destructor` oder `operator` beginnt; verschachtelte, eingerückte Routinen gehören zur äußeren), oder wenn die Ursache den Aufbau der Unit stört (E2029, E2066, etwa ein fehlendes `end;`) und der Fehler eine typische Folge ist (E2029, E2066, E2033).
  - Zwei unabhängige Fehler in verschiedenen Routinen bleiben beide Ursachen. F2063 („Verwendete Unit kann nicht kompiliert werden“) folgt dem ersten Fehler der genannten Unit, auch über mehrere Stufen bis zur Wurzel.
  - Nur Fehler zählen; Warnungen und Hinweise bleiben, wie sie sind. Die Erkennung beurteilt alle Meldungen des Builds, auch die durch den Filter ausgeblendeten, damit eine ausgeblendete Ursache nicht fehlt.
  - Das Kontrollkästchen „Folgefehler abschwächen“ im Fenster schaltet die Kennzeichnung um; die Vorgabe steht in den Optionen unter *Atlas › Compiler* (`build.dimFollowUpErrors`, an). Die Abschwächung gilt nur in diesem Fenster, nicht im Fenster „Atlas Befunde“.
  - Die Erkennung ist ein Hinweis, kein Beweis: Atlas sieht den Quelltext nur über die Routinen-Köpfe. Ist eine Datei nicht lesbar, entscheidet allein die Fehlernummer.
- Verlauf: je Build Zeit, Ziel, Dauer, Ergebnis und die Zahl der Fehler, Warnungen und Hinweise, die letzten 20 Builds je Projekt (bis zu 8 Projekte). Die Meldungen selbst behält Atlas nur für die letzten beiden Builds je Ziel.
- Gruppierung und Vergleich rechnet das Plugin selbst; nur die Erklärung im Hover kommt aus dem Katalog des Servers.
- Befehl `Atlas.CompilerMessages` (Atlas-Menü › Build › Compilermeldungen gruppieren und vergleichen …); er wirkt auf Abruf und hat keine dauerhafte Oberfläche, daher keinen eigenen Schalter.

<a id="window-atlasrulegaps"></a>
### Regellücken nach einem Build (#3933)

Der Compiler warnt, Atlas aber nicht? Solche Meldungen sind Vorlagen für neue Prüfregeln. Atlas sammelt sie nach jedem Build von selbst.

- Wann: Nach jedem Build des Benutzers vergleicht der laufende Atlas-Server die Meldungen des Compilers mit den Befunden der Prüfregeln an derselben Stelle (gleiche Datei, Zeile ±2, Code → Regel wie bei `explain_compiler_message`). W1035 meldet der Compiler am Ende der Funktion; dort zählt auch ein Befund an ihrem Kopf. Bei W1033 (implizit importierte Unit) und W1201 bis W1208 (XML-Kommentare) genügt ein Befund der Regel in der Datei. Was keine Regel meldet, merkt er sich; deckt später eine Regel die Meldung, verschwindet der Eintrag mit dem nächsten Build. Läuft kein Server, startet Atlas dafür keinen; der Build bleibt dann unverglichen, und der Dialog sagt es. Die Prüfung im Hintergrund nach dem Speichern zählt nicht.
- Was nicht zählt: Folgefehler, Meldungen ohne Datei, fehlende Units, Dateien oder Packages und Meldungen in fremden Bibliotheken (RTL). Nicht verglichen werden auch Meldungen, deren Regeln in der Datei ausgeschaltet sind, und alle Meldungen mit Regel, solange der Index noch lädt; Codes ohne Regel sind immer Lücken. Ein mit `lsp-ignore` unterdrückter Befund deckt seine Meldung nicht.
- Gibt es Lücken, steht nach dem Build eine Zeile in der Meldungsansicht. *Atlas › Build › Regellücken …* öffnet den Dialog „Atlas-Regellücken“: oben je Compilercode Anzahl, letzter Zeitpunkt, Delphi-Version und Beispiel, darunter die Stellen des gewählten Codes und die Quellzeile mit markiertem Namen.
- Eingabetaste oder Doppelklick auf eine Stelle springt in den Editor, Entf entfernt die Stelle bzw. in der oberen Liste alle Stellen des Codes, „Leeren“ löscht alles nach einer Frage.
- „Als Issue-Entwurf kopieren“ legt einen fertigen Entwurf für eine neue Regel in die Zwischenablage. „Minimalfall erzeugen …“ verkleinert die Unit zur gewählten Stelle zu einem kleinen Beispiel (Typen anderer Units werden zu Stummeln, Namen, Zeichenketten und Kommentare des Projekts ersetzt, auch Bedingungssymbole und Dateinamen in Direktiven) und zeigt es zum Kürzen und Kopieren. Lässt sich etwas davon nicht ersetzen, ohne dass die Stelle verschwindet, warnt der Dialog und nennt es. „Issue-Entwurf mit Fall kopieren“ nimmt nur Compilercode, Anzahl, Delphi-Version und den Fall mit, nicht die ursprüngliche Meldung, Dateien und Quellzeilen; die stehen nur im Entwurf ohne Fall. Der Fall ist ungeprüft: Ob die Meldung bleibt, zeigt erst ein Build mit Delphi. Hat sich die Zeile seit dem Build verschoben, findet Atlas sie an ihrem Text wieder; steht sie nicht mehr da, gibt es keinen Fall.
- Speicher: `regelluecken.json` im Datenordner von Atlas (`%LOCALAPPDATA%\Atlas`), dasselbe Format wie bei `AtlasServer --rule-gaps-store`; Einträge bleiben 90 Tage. Atlas sendet nichts.
- Einstellung `build.ruleGaps` (Optionen › Compiler, Vorgabe an): Aus = kein Vergleich, keine Zeile, und der Befehl verschwindet. Der Dialog merkt sich seine Größe.
- Befehl `Atlas.RuleGaps` (Atlas-Menü › Build › Regellücken …); der Server rechnet (`atlas.server.ruleGaps`, Kern in `Atlas.Common.Compiler.RuleGapScan`).
- Grenze: Der Eintrag im Kontextmenü der Meldungsansicht der IDE fehlt noch (#3949).

### Falsche Error-Insight-Meldungen erkennen (#567)

Die eingebaute Error Insight der IDE meldet manchmal Fehler, die der Compiler nicht kennt (rote Wellen unter gültigem Code, besonders bei großen Projekten, Generics oder Include-Dateien). Atlas vergleicht sie nach dem Bauen mit dem Compiler und zeigt, welche Fehler der Error Insight sich nicht bestätigen.

- Wann: Endet ein Compilerlauf ohne Fehler (ein Build des Benutzers oder die Prüfung im Hintergrund nach dem Speichern, #548), liest Atlas die Fehler der Error Insight in den offenen Dateien des Projekts und vergleicht sie mit den Meldungen des Compilers. Ein Fehler der Error Insight gilt als bestätigt, wenn der Compiler in derselben Datei und Zeile einen Fehler meldet. Wo der Compiler keinen Fehler hat, steht der Fehler der Error Insight als unbestätigt.
- Wo: In der Statusleiste erscheint „Error Insight: n unbestätigt“; ein Klick (oder der Befehl `Atlas.ErrorInsightCheck`, Atlas-Menü › Build › Error Insight mit dem Compiler vergleichen …) öffnet die Liste mit Datei, Zeile und Meldung; Doppelklick, Eingabetaste oder „Zur Stelle“ springt in den Editor. Ohne unbestätigte Fehler bleibt das Feld weg.
- Endet der Lauf mit Fehlern, urteilt Atlas nicht: Der Compiler hat dann nicht alle Dateien gesehen, ein Fehler der Error Insight in einer unberührten Datei wäre kein Beleg.
- Das einmalige Angebot: Beim ersten Fund zeigt Atlas den Dialog einmal von selbst und bietet an, die eingebaute Error Insight abzuschalten, mit der Begründung, dass die Fehlermeldung des Compilers verlässlich ist und Atlas die eigene Prüfung der Quelltexte liefert. Der Schalter ändert nur den Wert der IDE (Wert „Error Insight“ der IDE in der Registry), wirkt ab dem nächsten Start der IDE und lässt sich im selben Dialog (oder über den Befehl) jederzeit zurücknehmen. Danach fragt Atlas nicht mehr von selbst (Merker `build.errorInsightOffered`, in den Optionen nicht sichtbar).
- Lesbarkeit der Error Insight: Atlas liest sie wie das Fenster „Atlas-Prüfung“ (Quelle „IDE“, Open Tools API `IOTAModuleErrors`). Ist die Quelle abgeschaltet (`problems.ideErrors`) oder antwortet die IDE zu langsam, zeigt Atlas keine Zahl; der Befehl erklärt dann, dass Atlas die Meldungen nicht lesen kann, und bietet trotzdem den Schalter an.
- Einstellung `build.errorInsightCheck` (Optionen › Compiler, Vorgabe an): Aus = kein Vergleich, kein Statusfeld, kein Angebot, und der Befehl verschwindet.

### Marken an den Editor-Reitern (#563)

Ob eine Unit Fehler oder Warnungen hat, sieht man heute erst im Editor oder in der Meldungsansicht. Atlas legt deshalb einen schmalen Streifen an den unteren Rand des Reiters: rot bei Fehlern, gelb bei Warnungen ohne Fehler.

- Was zählt: Meldungen des Compilers (aus dem letzten Build oder der Prüfung im Hintergrund, #548) und Befunde von Atlas (Syntax, Prüfregeln mit Schweregrad Fehler oder Warnung). Nicht gezählt werden Fehler der Error Insight der IDE, fehlgeschlagene Tests, Befunde von Projektaufgaben und inaktive Bereiche. Ein Befund, den der Compiler bestätigt, zählt einmal.
- Hinweis: Zeigt die IDE einen Hinweis zum Reiter (Pfad der Datei), hängt Atlas die Zahlen an: „Fehler: 2, Warnungen: 3“.
- Wann sich die Marken ändern: mit dem Stand der Befunde. Befunde von Atlas folgen dem Tippen und Prüfen; Meldungen des Compilers bleiben, bis der nächste Build oder die Prüfung im Hintergrund sie ersetzt. Gleich benannte Dateien in verschiedenen Ordnern ordnet Atlas den Reitern der Reihe nach zu, wie das „Fortsetzen“ der Willkommensseite.
- Wie es zeichnet: Die IDE zeichnet ihre Reiter unverändert; Atlas legt den Streifen nach jedem Zeichnen darüber (die Open Tools API bietet keinen Weg, Reiter zu schmücken). Das Steuerelement der Reiter ist nicht dokumentiert. Atlas prüft deshalb vor dem ersten Zeichnen, ob es die Eigenschaft `Tabs` und die Methode `ItemRect` hat; fehlt eines, zeichnet Atlas nichts, die Reiter bleiben wie sie sind, und eine Zeile im Diagnoseprotokoll nennt den Grund.
- Einstellung `build.tabMarkers` (Optionen › Compiler, Vorgabe „Compiler und Atlas“): `compiler` zählt nur Meldungen des Compilers, `off` zeichnet nichts, hängt den Haken aus und lässt den Zeitgeber ruhen.

### Hilfe bei internen Compilerfehlern (#566)

Bricht der Compiler mit „F2084 Internal error“ (auch „interner Fehler“ in Delphi mit deutscher Oberfläche) oder mit „Out of memory“ ab, liegt die Ursache fast nie im Quelltext, sondern in veralteten Zwischendateien (DCUs), im Compiler oder im vollen Adressraum der 32-Bit-IDE. Atlas erkennt das und bietet nach dem Build die Schritte an, die meist helfen.

- Erkennung: Eine Meldung der Stufe Fehler oder Schwerer Fehler mit „Internal error“, „interner Fehler“ oder „Out of memory“ im Text. Andere Fehler, Warnungen und Hinweise lösen nichts aus; eine Unit, die nur „Internal“ im Namen trägt, auch nicht.
- Der Dialog nennt die betroffene Unit (aus dem Dateinamen der Meldung) und drei Schritte; bei „Out of memory“ erklärt er, dass die 32-Bit-IDE bei großen Projekten ihren Adressraum füllt und der Neustart den Speicher freigibt:
  1. DCUs der Unit und aller Units löschen, die von ihr abhängen (aus den Unit-Beziehungen des Servers, alle Ebenen), danach schnell neu bauen (Make). Gelöscht werden nur `.dcu`-Dateien mit genau diesen Unit-Namen im Ausgabeordner des Projekts (Projektoption „Unit output directory“ mit eingesetzter Plattform und Konfiguration, sonst neben den Quelltexten und im Projektordner, zuletzt `Plattform\Konfiguration` unter dem Projektordner); Meldung „N .dcu-Dateien gelöscht“. Läuft der Server nicht, löscht Atlas nur die DCU der Unit selbst und sagt das.
  2. Projekt bereinigen (Befehl „Bereinigen“ der IDE) und vollständig neu bauen (Build).
  3. IDE neu starten: Atlas fragt bei ungespeicherten Dateien, speichert sie, schließt die IDE und startet sie mit demselben Projekt über ein kleines Skript im Ordner für temporäre Dateien, das sich danach löscht.
- Atlas merkt sich je Projekt (`%LOCALAPPDATA%\Atlas\internal-fixes.txt`), welcher Schritt geholfen hat, und zeigt ihn beim nächsten Mal zuerst mit dem Zusatz „hat zuletzt geholfen“. Als geholfen gilt ein Schritt, wenn der nächste Build des Benutzers ohne internen Fehler gelingt (der Neustart der IDE überlebt, weil Atlas den Schritt vorher als „offen“ notiert); kommt der Fehler wieder, vergisst Atlas den Schritt.
- Nach einem Schritt von Atlas öffnet sich nicht gleich wieder der Dialog, sondern eine Meldung („Der interne Compilerfehler besteht weiter“); der Befehl „Hilfe bei internem Compilerfehler …“ (Menü Atlas, nur sichtbar, solange ein interner Fehler vorliegt) öffnet ihn jederzeit. Es zählen nur Builds des Benutzers und die eigenen Neubauten von Atlas; Hintergrundprüfungen (#548), „Bereinigen“, „Linken“ und Aufträge anderer (Bauen beim Öffnen, Claude Code) zählen nicht.
- Fehlerbericht: „Fehlerbericht vorbereiten …“ legt unter `%LOCALAPPDATA%\Atlas\reports\InternalError-<Unit>-<Zeitpunkt>` eine Datei `report.txt` (Meldung, Code, Unit, Delphi-Version, Projekt, Konfiguration, Plattform; ohne Quelltext und ohne Ordnerpfade, auf Englisch) und eine Kopie der Projektdatei (`.dproj`) an, die man dem Hersteller geben kann, und öffnet den Ordner.
- Einstellung `build.internalErrorHelp` (Optionen › Compiler, Vorgabe an): Aus = keine Erkennung, kein Dialog und kein Befehl.
<a id="window-atlasprojectoptionsearch"></a>
### Projektoptionen suchen

„Wo schalte ich die Bereichsprüfung ein?“ Das Fenster findet eine Option nach Name, Compiler-Schalter oder Wert, zeigt ihre Seite in den Projektoptionen und den wirksamen Wert je Konfiguration und öffnet die Seite.

- Gesucht wird nach Anzeigename (deutsch oder englisch), Compiler-Schalter (`$R`, `-$Q`, `{$R+}` oder der lange Name `$RANGECHECKS`) oder Wert; jedes Wort der Eingabe muss treffen
  - Beim Tippen startet die Suche nach einer kurzen Pause; ein leeres Feld listet die Optionen, die das Projekt setzt
  - Ein Compiler-Schalter findet genau diese Option; sonst stehen Treffer nach der Güte des Namens vorn (genau, Anfang, Wortanfang, mittendrin), danach Treffer im Namen der Seite, danach Treffer im Wert
- Ein Treffer zeigt die Option, ihre Seite in den Projektoptionen („Erstellen › Delphi-Compiler › Kompilieren“) und den wirksamen Wert; die untere Liste hat eine Zeile je Konfiguration und Plattform mit dem Wert und der Stelle, an der er gesetzt wird (Projekt, Konfiguration)
  - Die Werte kommen aus der `.dproj` mit Vererbung (Basis › Konfiguration › Plattform) wie bei „Projektoptionen vergleichen“; abweichende Werte stehen fett in der Warnfarbe
  - Eine Option, die keine Konfiguration setzt, steht als „nicht gesetzt (Vorgabe des Compilers)“
- `Enter` schließt das Fenster und öffnet die Projektoptionen auf der Seite des Treffers; `Strg+C` kopiert Name, Seite, Schalter und den Wert je Spalte; die Pfeiltasten wechseln den Treffer
- Die Seitenwahl ist inoffiziell: Die Open Tools API öffnet die Projektoptionen ohne Seitenwahl, deshalb sucht Atlas im offenen Dialog den Seitenbaum und wählt den Knoten. Greift das in einer IDE-Version nicht, öffnet der Dialog auf der zuletzt benutzten Seite, und eine Meldung nennt die Seite
- Der Katalog der Optionen liegt in Atlas (`Lsp.Internals.ProjectOptions.Catalog`): Name in der `.dproj`, Anzeigename in beiden Sprachen, Seite, Art, Compiler-Schalter und die Delphi-Versionen, die die Option anbieten (etwa DPI-Modus ab 10.4); Optionen, die die installierte IDE nicht kennt, bleiben weg, außer das Projekt setzt sie. Optionen, die Atlas nicht kennt, findet die Suche nach Name und Wert, ohne Seite
- In der Befehlspalette: `option: range` listet die Treffer als Zeilen (Seite, Wert, Schalter); `Enter` öffnet die Seite, `Strg+C` kopiert
- Befehl `Atlas.ProjectOptionSearch` (Atlas-Menü › Build › Optionen suchen …); die Treffer berechnet der Server (`atlas.server.projectOptionSearch`)

Einstellung: `dialogs.projectOptionsSearch`

### Kosten einer Änderung im interface (#2636)

Speichert man eine Unit, zeigt Atlas im Statusfeld, was die Änderung kostet: „Neu übersetzen: 41 Units (~38 s)“. Eine Änderung im interface-Teil einer Unit lässt alle Units neu übersetzen, die sie (auch über Umwege) verwenden; eine Änderung im implementation-Teil nicht.

- Vergleich: Atlas bildet vom interface-Teil einen Fingerabdruck aus den Wörtern der Unit, ohne Kommentare und Leerraum, und vergleicht ihn mit dem Stand „zuletzt übersetzt“. Näher als beim ersten Sehen der Datei und nach jedem erfolgreichen Build kommt Atlas ohne Zugriff auf die `.dcu` nicht heran (Näherung). Bei `inline`-Routinen und generischen Typen zählt jede Änderung der Rümpfe als Änderung im interface, weil der Compiler sie in die Aufrufer einsetzt
- Menge: die Units des Uses-Graphen, die neu übersetzt werden; Änderungen mehrerer Dateien seit dem letzten Build werden vereinigt (jede Unit einmal). Der Tooltip nennt die ersten Namen. Baut der Server den Graphen noch auf, steht „wird berechnet …“
- Zeit: Nach jedem erfolgreichen Build merkt sich Atlas Dauer und neu übersetzte Units (die `.dcu`-Dateien, die während des Laufs entstanden; die letzten 20 Builds in `%LOCALAPPDATA%\Atlas\change-cost.json`). Daraus schätzt Atlas die Zeit je Zeile oder je Unit; streuen die Messwerte zu stark, nennt es statt der Sekunden nur die Stufe niedrig, mittel oder hoch. Vor dem ersten gemessenen Build gibt es keine Zeit
- Das Feld verschwindet nach dem nächsten Build. Nicht umgesetzt: eine Spalte „geschätzte Zeit je Änderung“ in der Rangliste der Units und die Änderungshäufigkeit aus der Versionsverwaltung
- Einstellung `build.interfaceChangeCost` (Optionen › Compiler, Standard an): aus = keine Anfrage an den Server, kein Feld
- Serverbefehl `atlas.interfaceChange` (Dateien mit Fingerabdruck beim letzten Build, Messungen; Antwort: Art der Änderung je Datei, Menge, Schätzung)

<a id="window-atlaspatheditor"></a>
### Such- und Bibliothekspfad bearbeiten

„Warum findet der Compiler die Unit nicht?“ Das Fenster zeigt jeden Eintrag der Pfadliste mit aufgelöstem Pfad und Zustand und bearbeitet die Liste, ohne die lange Zeile der Projektoptionen von Hand anzufassen.

- Zwei Befehle: *Atlas › Build › Suchpfad bearbeiten …* (Suchpfad des aktiven Projekts, Option `DCC_UnitSearchPath`) und *Bibliothekspfad bearbeiten …* (Bibliothekspfad der IDE je Plattform)
- Ein Reiter je Ebene: beim Suchpfad die Basis, jede Konfiguration (Debug, Release …) und je Plattform; beim Bibliothekspfad die Plattformen der IDE. Zuerst ist die aktive Konfiguration und Plattform offen
  - Jede Ebene zeigt ihre eigene Liste, wie sie in der `.dproj` steht; der Eintrag `$(DCC_UnitSearchPath)` steht für die Liste der Ebene darüber, er bleibt erhalten und gilt als „geerbt“
- Die Tabelle zeigt je Eintrag: Nummer, Text wie gespeichert, aufgelösten Pfad (Makros wie `$(Platform)` und `$(BDS)` eingesetzt, relativ zum Projektordner), Zahl der `.pas` und der `.dcu`/`.dcp` im Ordner, Zustand und „Steht in“
  - Zustände: vorhanden, fehlt (Fehlerfarbe), nur `.dcu`/`.dcp`, leer (keine Units), Makro unbekannt, geerbt und doppelt (gleicher Pfad wie Nr. n, auch bei anderer Schreibweise wie `..\Common` und `..\common\`; Warnfarbe)
  - „Steht in“ nennt, ob der Eintrag in allen Gegenstücken der Ebene steht (Debug und Release, die Plattformen des Bibliothekspfads), nur hier (fett) oder in x von y
- Bearbeiten: `Hinzufügen …` (Ordnerauswahl; der Eintrag kommt vor den Verweis auf die Ebene darüber), `Bearbeiten` (`F2`, Doppelklick), `Entfernen` (`Entf`), `Alt+↑/↓` oder Ziehen zum Umordnen, `Relativ machen` (relativ zum Projektordner, auch mit `..`; nicht bei Makros, schon relativen Pfaden und anderem Laufwerk)
  - `Strg+V` fügt eine Liste aus der Zwischenablage als einzelne Einträge ein (`a;b;c` oder eine Zeile je Pfad), `Strg+C` kopiert die gewählten Einträge, ohne Auswahl alle, mit `;` getrennt
  - „In alle Konfigurationen übernehmen“ (beim Bibliothekspfad „In alle Plattformen übernehmen“) bringt einen Eintrag, der nur in Debug steht, mit einem Klick auch in Release; „Aus allen … entfernen“ nimmt ihn überall heraus
- Die Fußzeile fasst vorher und nachher zusammen („2 hinzugefügt, 1 entfernt“). `Übernehmen` schreibt alle geänderten Ebenen in einem Schritt, `Abbrechen` und `Esc` verwerfen alles
  - Suchpfad: Der eigene Wert jeder geänderten Ebene geht in die Projektoptionen der IDE; das Projekt gilt danach als geändert (`Strg+S` speichert die `.dproj`)
  - Bibliothekspfad: Er steht je Plattform in der Registry der IDE; Atlas schreibt dorthin und setzt den Wert in den Optionen der IDE mit, wenn sie ihn noch im Speicher hält
  - Eine Meldung nennt, was sich geändert hat
- Jeder Ordner wird beim Öffnen und nach jeder Änderung einmal geprüft; bei langsamen Netzordnern kann das Öffnen etwas dauern

Einstellung: `dialogs.pathEditor`

<a id="window-atlasunitsources"></a>
### Suchpfad-Doktor

„Welche Fassung der Unit übersetzt der Compiler eigentlich?“ Liegt eine Unit oder ihre `.dcu` zweimal auf den Pfaden, nimmt Delphi die Fassung, die es zuerst findet. Das ist nicht immer die, die man bearbeitet: eine alte Kopie unter `$(BDS)\source`, eine `.dcu` aus einem früheren Ausgabeordner, eine zweite Fassung in einem anderen Projektordner. Der Suchpfad-Doktor legt offen, wer gewinnt.

- Befehl *Atlas › Build › Suchpfad-Doktor …* (und in der Befehlspalette) für das aktive Projekt; der Server sucht wie der Compiler: Ordner der verwendenden Datei, Projektordner, Suchpfade des Projekts, DCU-Ausgabe, Bibliothekspfade, dazu Namespaces und Unit-Aliase; `in 'Pfad'` und Units des Projekts sind eindeutig und gelten nie als Mehrfachfund
- Geprüft werden nur Units, die das Projekt tatsächlich verwendet (aus dem Index); „Auch Units ohne Auffälligkeit“ zeigt alle
- Je Unit eine Zeile pro Fundort in der Reihenfolge des Compilers (der erste, fett, gewinnt): Rolle, Ordner, `.pas` und `.dcu` mit Änderungszeit (UTC) und Größe
  - Auffälligkeiten (Spalte „Hinweis“): mehrfach auf den Pfaden gefunden; `.dcu` ohne `.pas` im Pfad, obwohl die Unit zum Projekt oder zur Projektgruppe gehört (Reste nach Umbenennen oder Verschieben); `.dcu` älter als eine später gefundene `.pas` (Änderungen kommen nicht an)
  - Units der Installation ohne Quelltext (nur `.dcu` im Bibliothekspfad) zählen nicht als Auffälligkeit
  - Ordner mit offenem Makro (`$(Unbekannt)\Src`) werden nicht gelesen; der Bericht sagt dann „unsicher“ statt falscher Funde
- Aktionen für die gewählte Zeile: *Ordner öffnen*; *Aus dem Suchpfad nehmen* (mit Rückfrage), *Nach vorn* und *Nach hinten* schieben den Eintrag in jeder Ebene des Projekts (Basis, Konfigurationen), in der er steht; geschrieben wird in die Projektoptionen der IDE (rückgängig machbar, das Projekt ist danach nicht gespeichert); *.dcu löschen …* nach Rückfrage; *Aktualisieren* liest den Bericht neu
  - Fundorte im Bibliothekspfad der IDE lassen sich hier nicht ändern; dafür gibt es *Bibliothekspfad bearbeiten …*
- Dieselben Daten liefert das MCP-Werkzeug `get_unit_sources` (eine Unit oder das ganze Projekt), damit ein KI-Assistent bei rätselhaften Build-Fehlern nachsehen kann
- Offen: Gewollte Verdeckung (eine eigene, gepatchte Fassung einer RTL-Unit vor der Installation) lässt sich noch nicht als „gewollt“ markieren; der Ort dafür (`atlas.json` des Projekts) ist noch zu klären

Einstellung: `build.searchPathDoctor`

<a id="window-atlasconditionalsymbols"></a>
### Bedingte Symbole

„Warum ist dieser Zweig nie aktiv?“ `{$IFDEF DEBGU}` ist für den Compiler kein Fehler: Das Symbol ist nirgends gesetzt, der Zweig läuft einfach nie. Das Fenster zeigt alle Symbole eines Projekts mit ihren Abfragen und Definitionen und findet solche Tippfehler, bevor sie auffallen.

- Befehl *Atlas › Build › Bedingte Symbole …* (und in der Befehlspalette) für das aktive Projekt; gelesen werden die Projektdatei, die Quelldateien des Projekts und ihre Include-Dateien
- Je Symbol eine Zeile: *Symbol*, *Befund*, *Abfragen* (Zahl der `{$IFDEF}`, `{$IFNDEF}` und `Defined(…)` in `{$IF}`/`{$ELSEIF}`) und *Gesetzt durch*
  - Befund *unbekannt*: Das Symbol wird abgefragt, aber nirgends gesetzt (in der eigenen Datei und ihren Include-Dateien weder per `{$DEFINE}` noch in den Projektoptionen noch von außen); das Fenster zeigt dazu die Stelle der ersten Abfrage
  - Befund *nie abgefragt*: Das Symbol ist gesetzt (Projektoption oder `{$DEFINE}`), aber keine Abfrage im Projekt fragt es ab (Rest nach einem Umbau; ein Symbol aus `conditionals.external` zählt nicht)
  - *Gesetzt durch*: Compiler (Vorgaben wie `MSWINDOWS` oder `VER370`), Projektoptionen (alle Konfigurationen oder „n von m“, zum Beispiel nur Release), `{$DEFINE}` mit Zahl der Stellen oder `conditionals.external`
  - „Auch Symbole ohne Befund“ zeigt alle; Compiler-Symbole stehen nur, wenn sie abgefragt werden
- Doppelklick bzw. *Zur ersten Abfrage* öffnet die Stelle im Editor, *Zur Definition* die erste `{$DEFINE}`; ein Symbol nur aus den Projektoptionen hat keine Stelle im Quelltext und sagt das
- Kann eine Include-Datei nicht gelesen werden, steht eine Warnung („Unsicher“) im Fenster: Symbole darin sind unbekannt und werden dort nicht gemeldet
- Die Regel `undefined-conditional` (Fehler finden, Warnung) meldet dieselben unbekannten Abfragen schon im Editor und schlägt das ähnlichste bekannte Symbol vor („meinten Sie DEBUG?“); die Quick-Fix-Aktion ersetzt das Symbol. Ein Symbol, das nur in Release gesetzt ist, gilt beim Prüfen von Debug auch als bekannt; ein `{$DEFINE}` in einer anderen Unit zählt nicht, denn Delphi reicht Definitionen nicht von Unit zu Unit weiter
- Symbole, die der Build von außen setzt (etwa auf der Kommandozeile oder einem Build-Server), trägt man unter Einstellungen › Prüfregeln als `conditionals.external` ein (ohne Groß-/Kleinschreibung, in `atlas.json` des Projekts); sie gelten als bekannt und erscheinen als „gesetzt durch conditionals.external“
- Das MCP-Werkzeug `get_conditional_symbols` liefert einem KI-Assistenten dieselben Daten, der Serverbefehl heißt `atlas.server.conditionalSymbols`
- Grenzen: Die Projektoptionen liest der Server aus der gespeicherten `.dproj`; was in der IDE noch ungespeichert geändert ist, sieht er erst nach dem Speichern. Definitionen gelten je Datei (Include-Dateien eingeschlossen), nicht von Unit zu Unit

Einstellung: `build.conditionalSymbols`

<a id="window-atlasobsoletebranches"></a>
### Veraltete Versionszweige

„Läuft das überhaupt noch auf Delphi 7?“ Steht in der Datei `{$IF CompilerVersion < 20}` und unterstützt das Projekt nur Delphi 12 und neuer, ist der Zweig toter Ballast. Atlas findet solche Zweige und löst sie auf.

- Die Regel `obsolete-version-branch` (Hinweis) meldet jeden Zweig (`{$IF}`, `{$IFDEF}`, `{$IFNDEF}` bis `{$IFEND}` oder `{$ENDIF}`, mit `{$ELSEIF}` und `{$ELSE}`), dessen Bedingung für alle unterstützten Delphi-Versionen denselben Wert hat: `{$IF CompilerVersion < 20}` ist nie wahr, `{$IFDEF UNICODE}` immer, `{$IFDEF VER150}` nie
- Unterstützt ist alles ab `versions.minimum` in `atlas.json` (`"12"`, `"10.4"`, `"XE7"`, `"2009"` oder wie in der Registry `"23.0"` für Delphi 12), sonst ab `minDelphiVersion`, sonst ab Delphi 12. Dazu kommt eine ferne künftige Version: `{$IF CompilerVersion < 40}` gilt nicht als immer wahr, nur weil Atlas keine neuere Version kennt
- Symbole, die vom Compiler abhängen (`VER…`, `UNICODE`, `CONDITIONALEXPRESSIONS`), wertet die Regel je Version aus. Jedes andere Symbol (`MSWINDOWS`, `DEBUG`, eigene) kann jedes Projekt anders setzen und wird mit beiden Werten durchgespielt: `{$IF (CompilerVersion < 20) or Defined(MYLIB)}` bleibt stehen, `{$IF (CompilerVersion < 20) and Defined(MYLIB)}` ist nie wahr. Was die Regel nicht kennt (Konstanten des Codes, `Declared`, `{$IFOPT}`), lässt den Zweig in Ruhe
- Schnellkorrektur *Veralteten Versionszweig auflösen*: Die Direktiven und der nie gewählte Teil verschwinden, der gewählte Teil bleibt ohne Direktive stehen (steht eine Direktive allein in ihrer Zeile, geht die Zeile mit); verschachtelte veraltete Zweige werden mit aufgelöst
- Befehl *Atlas › Build › Veraltete Versionszweige auflösen …* (und in der Befehlspalette) für das aktive Projekt: Der Server sucht in allen Quelldateien des Projekts und zeigt die Änderungen in derselben Vorschau wie beim Umbenennen (je Datei Zeile, vorher und nachher); mit *Auflösen* übernimmt die IDE sie, jede Datei mit einem eigenen Rückgängig-Schritt (Strg+Z in einer Datei macht nur deren Änderungen rückgängig)
- Der Serverbefehl heißt `atlas.server.obsoleteBranches`; offene Dateien rechnet er mit dem Stand im Editor
- Grenzen: Include-Dateien durchsucht der Befehl nicht; die Projektoptionen der IDE, die noch nicht gespeichert sind, kennt er nicht

Einstellungen: `build.obsoleteBranches` (Befehl), `versions.minimum` (älteste unterstützte Version, Einstellungen › Prüfregeln)
### Alle Konfigurationen und Plattformen bauen (#553)

Der Befehl „Alle Kombinationen bauen …“ (Menü Atlas › Build, auch in der Befehlspalette) baut das aktive Projekt nacheinander in jeder Kombination aus Konfiguration und Plattform, die das Projekt kennt (z. B. Debug|Win32, Release|Win64). Ein Fehler in einer Kombination hält den Lauf nicht an.

- Ablauf: Atlas baut mit „Erzeugen (Make)“ und wartet jeweils, bis der Build fertig ist. Konfiguration und Plattform der IDE stellt Atlas nach jedem Build wieder her. Läuft schon ein Build, startet der Befehl nicht und sagt es
- Auswahl: Einstellung `build.matrix` (Optionen › Compiler), z. B. `Debug|Win32, Release|Win64`; leer = alle. Was das Projekt nicht kennt, wird als „nicht gebaut“ mit Grund gezeigt
- Fortschritt: Statusfeld „Alle bauen: 2/6 Release|Win64“; ein Klick (oder der Befehl noch einmal) bricht nach dem laufenden Build ab, die übrigen Kombinationen stehen dann als „abgebrochen“ da. Ein laufender Build der IDE lässt sich nicht mittendrin anhalten
- Ergebnis: ein Dialog mit einer Zeile je Kombination (Ergebnis, Dauer, Zahl der Fehler, Warnungen und Hinweise) und darunter den Meldungen der gewählten Kombination; Doppelklick springt zur Stelle
- „nur hier“: Meldungen, die in genau einer der gebauten Kombinationen vorkommen (gleicher Code, gleiche Datei und Zeile, gleicher Text), sind markiert. Das zeigt `{$IFDEF}`-Zweige, die nur in einer Konfiguration oder Plattform übersetzt werden. Hinweise zählen dabei nicht; bei nur einer gebauten Kombination gibt es keine Markierung
- Projektgruppe: der Befehl „Alle Kombinationen der Projektgruppe bauen …“ baut jedes Projekt der Gruppe (in Gruppenreihenfolge) in allen Kombinationen aus `build.matrix`, die das jeweilige Projekt kennt. Die Tabelle nennt das Projekt vor der Kombination („App: Debug|Win32“); „nur hier“ gilt innerhalb eines Projekts und erst, wenn dieses Projekt in mindestens zwei Kombinationen gebaut wurde
- Nicht umgesetzt: eine Einstellung je Projekt statt global, Abbruch mitten im Build

<a id="window-atlasbuildtwin"></a>
### Bau-Zwilling (#2303)

Der Befehl „Bau-Zwilling starten …“ (Menü Atlas › Build) baut die Projektgruppe im Hintergrund, während man in der eigenen IDE weiterarbeitet: mit dem Kommandozeilen-Compiler oder, bei Community und Starter, in einer zweiten IDE.

- Weg (`build.twin.way`): `auto` (Vorgabe) nimmt den Kommandozeilen-Compiler, wo die Delphi-Installation ihn erlaubt, sonst die zweite IDE; `compiler` und `ide` legen den Weg fest. Atlas startet dafür je Ziel seinen Server (`AtlasServer --build`, auch ohne IDE nutzbar) mit niedriger Priorität. Welcher Weg läuft, steht in der Kopfzeile des Fensters („MSBuild“ bzw. „Profil AtlasBuild“). Geht keiner, nennt der Lauf den Grund
- Kommandozeilen-Compiler: je Projekt ein Lauf von MSBuild mit `rsvars.bat` der Installation, die auch der Symbolindex nimmt (`delphiVersion`, sonst die Version des Projekts, sonst die neueste). Zuerst kommt, was andere Projekte der Gruppe brauchen: laut `.groupproj` oder weil ein Package es einbindet (requires, Laufzeit-Packages). Scheitert eines, entfallen nur die Projekte, die es brauchen. C++-Projekte (`.cbproj`) baut MSBuild mit. Eine eigene Einrichtung ist nicht nötig. Aufruf und Protokoll des letzten Laufs liegen je Ziel und Projekt im Temp-Ordner unter `Atlas\build-…`
- Zweite IDE: das Skript `Tools/Build-Ide.ps1` (#1904), eine eigene IDE im Registry-Profil `AtlasBuild` mit fester Kopie des Plugins, die die Gruppe Projekt für Projekt baut; die eigene IDE wird nie angesprochen. Der Server startet es mit pwsh (sonst Windows PowerShell). Das Skript sucht Atlas in `build.twin.script` oder in `Tools\Build-Ide.ps1` im Projektordner und darüber. Einmal einrichten: `pwsh Tools/Build-Ide.ps1 -Setup <Bpl-Ordner>`. Je Registry-Profil baut nur eine Bau-IDE: Startet eine zweite eigene IDE auch einen Zwilling, endet der mit dem Grund
- Ziele: `build.twin.targets`, z. B. `Win64/Debug, Win32/Debug`; leer = im Projekt eingestellte Plattform und Konfiguration
- Arbeitsstand (`build.twin.snapshot`, Standard an): Vor dem ersten Ziel gleicht Atlas im Hintergrund eine Kopie unter `%LOCALAPPDATA%\Atlas\twin` ab und baut dort. Kopiert wird die ganze Arbeitskopie (Git oder SVN, ohne Verwaltungsordner und ignorierte Ordner; einzeln ignorierte Dateien, die der Compiler liest, etwa `*.res`, kommen mit; ohne Versionsverwaltung der Ordner des Projekts ohne Ausgaben), ab dem zweiten Lauf nur, was sich geändert hat; die `.dcu` der Kopie bleiben für den nächsten Make liegen. Ungespeicherte Texte aus Editor und Designer gehen der Datei vor. Eine Zeile im Meldungsfenster nennt, wie viele Dateien kopiert und wie viele ungespeichert waren und was in der Kopie fehlt (gesperrte Dateien, Verknüpfungen auf Ordner, ungespeicherte Dateien außerhalb des kopierten Ordners); Meldungen und Sprünge zeigen auf die Dateien im Arbeitsordner. Nennt das Projekt einen Pfad, der in der Kopie nicht gilt (relativ aus der Arbeitskopie hinaus oder fest in sie hinein, etwa ein Ausgabeordner mit Laufwerk), baut der Zwilling im Arbeitsordner und nennt den Pfad; ebenso, wenn ein Projekt ohne Versionsverwaltung direkt im Hauptordner eines Laufwerks liegt. Eine noch nicht gespeicherte Projektgruppe zählt nicht, dann baut er das aktive Projekt. Kopien, die 30 Tage nicht gebraucht wurden, löscht Atlas
- Grenzen der Kopie: Ungespeicherte Projektoptionen (`.dproj`, `.groupproj`) und ungespeicherte Formulare mit Vorfahren (geerbt, eingebetteter Frame) gelten im gespeicherten Stand; Verknüpfungen auf Ordner folgt sie nicht; Build-Ereignisse, die `git` oder `svn` aufrufen, finden dort keine Arbeitskopie; Packages ohne eigenen Ausgabeordner schreiben ihre `.bpl` und `.dcp` weiter in den gemeinsamen Ordner der IDE; nennt ein Projekt einen festen Ausgabeordner außerhalb der Arbeitskopie (etwa `D:\Bin` in `DCC_ExeOutput` oder `DCC_DcuOutput`), schreiben Zwilling und eigene IDE dort dieselben Dateien, und eine Zeile im Meldungsfenster nennt den Ordner (ein Ordner mit einer Variablen vorn wie `$(BIN)\…` bleibt ungenannt); Ausgaben in Submodulen kommen mit; ein Pfad der Kopie kann länger sein als das Original und damit an die Grenze von 260 Zeichen stoßen
- Ablauf: Läuft in der eigenen IDE ein Build, wartet der Zwilling vor jedem Ziel auf sein Ende (nie zwei Bauten gleichzeitig beginnen); ein eigener Build, der während eines Ziels beginnt, läuft daneben. Fenster und Statusfeld („Zwilling: 3/7 Atlas.Search“) zeigen, was gerade läuft: Kopie, Warten, Ziel, Projekt oder Tests, mit Dauer und Fortschritt. In der zweiten IDE nennt erst das neue Skript samt Plugin der Bau-IDE das Projekt, ein älteres zählt nur die Ziele. „Abbrechen“ im Fenster (oder der Befehl noch einmal) beendet nur den Bauprozess samt allem, was er gestartet hat (MSBuild bzw. die Bau-IDE); lässt er sich nicht beenden, nennt eine Zeile im Meldungsfenster den Grund, und „Abbrechen“ versucht es noch einmal. Wird die eigene IDE geschlossen oder stürzt sie ab, endet der Bau mit ihr. Fertige Projekte bleiben nach einem Abbruch mit ihrem Ergebnis stehen
- Zwei eigene IDEs mit derselben Arbeitskopie: Eine Kopie gehört vom Abgleich bis zum Ende des Laufs einem Zwilling. Startet man in der anderen IDE von Hand einen zweiten, endet er mit dem Grund; ein selbsttätig ausgelöster wartet und versucht es alle 30 s wieder. Stürzt eine IDE ab, ist die Kopie sofort wieder frei. Die Sperre ist eine leere Datei `….atlas-lock` neben dem Ordner der Kopie
- Fenster „Atlas-Bau-Zwilling“: andockbar, öffnet mit dem Start, über das Statusfeld, *Ansicht › Atlas* oder den Befehl „Bau-Zwilling“ (Menü Atlas › Build), der nicht baut. Oben steht je Projekt und Plattform eine Zeile (Ergebnis als Fehler/Warnungen/Hinweise, Dauer), darunter die Meldungen der gewählten Zeile; die Kopfzeile nennt Projekt, Revision, geänderte Dateien und den Weg, die Statuszeile Zeit, Dauer und Summe des letzten Laufs. „Nur Auffälliges“ und die Suche (Projekt oder Meldung) grenzen die Liste ein. Tasten: F5 baut, Enter oder Doppelklick springt in der eigenen IDE zur Stelle, Strg+C kopiert die Meldungen der Zeile. Ist das Fenster schmal, brechen die Knöpfe um; wird es sehr niedrig, geben zuerst die Meldungen nach
- Ergebnis im Statusfeld: „Zwilling ✓ · vor 5 min“ bzw. „Zwilling ✗ 2 · vor 5 min“; ein Klick öffnet das Fenster
- Tests nach dem Bau (`build.twin.tests`, Vorgabe leer = keine): Testprojekte nach Namen, auch mit `*`, z. B. `Atlas.Tests` oder `*.Tests`. Hat ein Ziel ein genanntes Projekt ohne Fehler gebaut, startet Atlas dessen DUnitX-Programm im Hintergrund und liest den XML-Bericht; jeder Lauf wird eine eigene Zeile („8.913 von 8.914 bestanden“), jeder rote Test eine Meldung mit Sprung zu seiner Methode. Ein Lauf darf 30 Minuten dauern; ohne Bericht oder mit leerem Bericht nennt die Zeile den Grund. Beim Bau in der zweiten IDE liefert deren Plugin den Pfad des Programms: nach diesem Update einmal `pwsh Tools/Build-Ide.ps1 -Setup <Bpl-Ordner>` ausführen
- Scheitert ein Projekt der Gruppe, baut der Zwilling die übrigen weiter; was laut Projektgruppe vom gescheiterten abhängt, überspringt er („Übersprungen“ mit dem fehlenden Projekt)
- Auslöser (`build.twin.trigger`): `manual` (Vorgabe) nur über den Befehl; `commit` baut, sobald sich Branch oder Revision der Arbeitskopie ändern (Commit, Pull, Wechsel des Branchs; Git und SVN, ohne Arbeitskopie nie). Verwaltungsarbeit wie `git gc` oder `svn cleanup` zählt nicht: Atlas fragt nach jeder Änderung der Verwaltungsdaten im Hintergrund nach der Revision; antwortet `git` bzw. `svn` dreimal nicht, gilt schon die Änderung selbst als neuer Stand; `idle` baut nach dem Speichern, sobald eine Minute lang keine Eingabe kam. Atlas prüft alle 5 s; der Start der IDE und das Öffnen, Wechseln oder Schließen eines Projekts lösen nichts aus, einen von Hand gebauten Stand baut der Auslöser nicht noch einmal, und solange in der eigenen IDE ein Build, eine Compilerprüfung oder der Debugger läuft, wartet er. In der Bau-IDE selbst ruht er. Kommt ein neuer Stand, während der Zwilling baut, bricht Atlas den Lauf ab und beginnt vom ersten Ziel an neu. Ein automatischer Lauf öffnet das Fenster nicht; Fortschritt und Ergebnis stehen im Statusfeld, ein Klick darauf öffnet es
- Grenzen mit dem Kommandozeilen-Compiler: Gebaut wird mit den Ausgabeordnern des Projekts; ohne die Kopie des Arbeitsstands (`build.twin.snapshot`) schreibt der Zwilling also in dieselben Ordner wie die eigene IDE. Liegt das Projekt in keiner Versionsverwaltung, reicht die Kopie nur ab seinem Ordner: Eine `atlas.json` darüber gilt darin nicht (`delphiVersion`, Wahl des Compilers).
- Einstellungen `build.twin.enabled` (Standard an), `build.twin.way`, `build.twin.script`, `build.twin.targets`, `build.twin.trigger`, `build.twin.snapshot`, `build.twin.tests` (Optionen › Compiler)

### Bauen-Werkzeug für Claude Code

`build_project` baut offene Projekte über den Compiler der IDE, auch in der Starter-Edition.

## Testen

- **DUnitX-Tests** aus dem Editor ausführen und einen einzelnen Test im Debugger starten (Code Lens an `[Test]` und `[TestFixture]`)

### Veraltete Testergebnisse (#1770)

- Wurde ein Test seit seinem Lauf geändert, zeigt seine Marke der Code Lens den alten Stand grau und kursiv mit „(veraltet)“, z. B. „Test ausführen · bestanden (veraltet)“.
- Nur Leerraum oder Kommentare geändert: nicht veraltet. Wird die Änderung zurückgenommen, gilt das Ergebnis wieder.
- Die Klassenmarke ist veraltet, sobald einer ihrer Tests es ist; die Zählung „3/4 bestanden“ nimmt veraltete Ergebnisse nicht als bestanden.
- Auf Wunsch machen auch Änderungen in den Units, die die Testunit verwendet (und die zum Testprojekt gehören), das Ergebnis veraltet.
- „Veraltete Tests ausführen“ (*Atlas*-Menü, Befehlspalette) führt genau diese Tests aus.

Einstellungen: `tests.stale`, `tests.stale.units`

### Getestet von (#1778)

- Hinter dem Kopf jeder öffentlichen Methode einer normalen Unit steht, welche DUnitX-Tests sie prüfen, z. B. „3 Tests · bestanden“.
- Farben wie bei der Code Lens der Tests: grün erst, wenn jeder dieser Tests bestand, gelb bei Teilstand („3 Tests · 1/3 bestanden“), rot bei einem Fehlschlag. Wurde ein Test seit seinem Lauf geändert, steht der alte Stand grau und kursiv mit „(veraltet)“. Ohne Test steht grau „kein Test · Test anlegen“.
- Atlas sucht die Tests im Hintergrund rückwärts wie „Betroffene Tests ausführen“: mit Tiefe 1 nur Tests, die die Methode direkt aufrufen, mit größerer Tiefe auch über Zwischenstufen. Stößt die Suche an eine Grenze, steht „(unvollständig)“ dabei.
- Klick führt genau diese Tests aus; Strg+Klick listet sie, ein Eintrag springt zum Test. Ohne Test öffnet bzw. legt der Klick die Testunit an.
- Testunits selbst bekommen keine Marken; private und geschützte Methoden nur auf Wunsch. Ausblenden je Methode oder Datei über das Menü „Ausblenden“.

Einstellungen: `codeLens.coveredBy`, `tests.coveredBy.depth`, `tests.coveredBy.private`

### Ungetestete Methoden (#1783)

- An der unit-Zeile einer normalen Unit mit Testunit steht „7 von 12 Methoden getestet“: wie viele ihrer Methoden mindestens ein Test aufruft (Tiefe und private Methoden wie bei „getestet von“). Unter `tests.untested.warnPercent` Prozent (Vorgabe 50) ist die Marke gelb, sonst grau. Units ohne Testunit bekommen keine Marke.
- Klick zeigt ein Menü mit den ungetesteten Methoden; ein Eintrag springt zum Kopf der Methode, „Test anlegen“ öffnet bzw. legt die Testunit an.
- Gezählt werden Aufrufe aus Tests, das ersetzt keine Abdeckungsmessung; das Menü sagt es dazu.
- Befehl „Ungetestete Methoden des Projekts“ (Atlas-Menü und Befehlspalette, `Atlas.ListUntestedMethods`): für das Projekt der Unit im Editor je Unit eine Zeile in der Meldungsansicht, die mit den meisten ungetesteten Methoden zuerst, darunter je Methode eine Zeile, die per Doppelklick hinspringt. Units ohne Testunit stehen mit allen Methoden darin. Der Server begrenzt sich auf 60 s; was er nicht mehr erreicht, nennt eine Zeile am Ende.
- Ausblenden je Datei über das Menü „Ausblenden“.

Einstellungen: `codeLens.untested`, `tests.untested.warnPercent`

### Was läuft durch diesen Test? (#2627)

- Befehl „Was läuft durch diesen Test?“ (Befehlspalette, `Atlas.ShowTestProfile`): Steht die Schreibmarke in einer Testmethode, zeigt Atlas in der Meldungsansicht, welche Units und Methoden sie bis zur Tiefe `tests.coveredBy.depth` erreicht. Das ist die umgekehrte Frage zu „Getestet von“: Der Server folgt den Aufrufen vom Rumpf des Tests vorwärts, Ebene für Ebene.
- Je Unit eine Zeile mit der Zahl der berührten Methoden, darunter je Methode eine anklickbare Zeile, die zu ihrem Kopf springt. Methoden, die der Test nicht selbst aufruft, tragen ihre Ebene („Ebene 3“). Höchstens 25 Methoden je Unit stehen einzeln da, der Rest als „… und 12 weitere“.
- Marke „breit“: Berührt der Test mindestens `tests.profile.wideUnits` Units (Vorgabe 8), meldet Atlas das: eher ein Integrationstest als ein schmaler Unit-Test, oft der Grund für einen langsamen oder wackelnden Test. Testunits, RTL und VCL (alles ohne Quelltext im Index) zählen nicht; Hilfsroutinen der Testunits werden durchlaufen, damit ein Test, der über einen Helfer in die Anwendung ruft, sie berührt.
- Die Analyse ist statisch und braucht keinen Lauf: Über virtuelle Methoden und Interfaces zählt sie auch, was nicht läuft; die Ausgabe sagt es. Stößt der Server an die Höchstzahl der Methoden (2000) oder das Zeitlimit (10 s), steht ein Hinweis dabei.
- Noch nicht dabei: die gemessene Fassung (DelphiCodeCoverage nur für diesen Test, Zeilen in der Rinne) und die Anzeige in den Details des Fensters „Atlas-Tests“.

Einstellungen: `tests.run` (Befehl sichtbar), `tests.coveredBy.depth`, `tests.profile.wideUnits`

### Betroffene Tests beim Speichern (#1775)

- Nach dem Speichern einer Unit (auch Formular oder Include-Datei) ermittelt Atlas die Tests, die die Änderungen dieser Datei seit dem letzten Commit erreichen, und führt nur sie im Hintergrund aus. Gebaut wird wie mit „Vor den Tests bauen“.
- Kein Fenster springt auf: Das Atlas-Statusfeld zeigt „Tests: 3 betroffen · laufen …“, danach „Tests: 3/3 bestanden“ oder rot „Tests: 1 von 3 fehlgeschlagen“. Ein Klick auf die Zeile im Statusfenster zeigt die Ausgabe des Laufs in der Meldungsansicht.
- Code Lens und Atlas-Probleme folgen dem Lauf wie nach „Tests ausführen“.
- Speichern während eines Laufs bricht ihn nicht ab; danach folgt höchstens ein weiterer Lauf mit allen bis dahin gespeicherten Dateien.
- Kein Lauf während einer Debug-Sitzung, eines Builds oder eines anderen Testlaufs. Mehr betroffene Tests als `tests.onSave.max` oder alle Tests nötig: kein Lauf, nur ein Hinweis im Statusfeld.
- Gehört eine Testunit zu mehreren Testprojekten, nimmt der Lauf im Hintergrund die einmal bei „Tests ausführen“ getroffene Wahl.

Einstellungen: `tests.onSave` (Vorgabe aus, Schnellschalter), `tests.onSave.max`

### Fehlschlag an der Assert-Zeile (#1771)

- Ein fehlgeschlagener Test steht nicht mehr am Methodenkopf, sondern an der Anweisung, die fehlschlug: Wellenlinie über der Anweisung, dahinter grau „erwartet 4, erhalten 3“.
- Die Zeile kommt aus dem Stacktrace des Berichts (DUnitX mit JclDebug oder madExcept). Bricht der Test mit einer Ausnahme ab, ist es die auslösende Anweisung.
- Ohne Zeilen im Stacktrace sucht Atlas im Rumpf den einen Assert, dessen erwarteter Wert zum Bericht passt (`Assert.AreEqual(4, …)` bei „Expected 4 but got 3“); hat der Rumpf nur einen Assert, gilt dieser. Passen mehrere, bleibt es beim Methodenkopf.
- Eingefügte Zeilen nimmt der Eintrag mit wie jeder Befund; die Zeile in der Meldungsansicht springt zur Anweisung.
- Der kurze Text erscheint wie der Fehlertext am Zeilenende (`editor.inlineDiagnostics`).

Einstellungen: `tests.failureAtAssert`, `tests.failureInline`

### Erwartet und erhalten vergleichen (#1779)

Aufruf: *Atlas*-Menü, Befehlspalette, Kontextmenü einer Testunit (*Atlas › Tests*), außerdem der Knopf „Vergleichen“:

- im Hover über dem Fehlschlag (vor „Erklären“),
- an der Testmarke eines fehlgeschlagenen Tests (hinter „Debuggen“),
- auf der Kachel „Testergebnisse“ der Willkommensseite für den gewählten Fehlschlag des lokalen Laufs.

Den Knopf gibt es nur, wenn der Fehlschlag erwarteten und erhaltenen Wert hat.

- Zeigt den Fehlschlag des Tests am Cursor (bei einem `[TestCase]` den ersten fehlgeschlagenen Fall), sonst den zuletzt gemeldeten, in zwei Spalten: links erwartet, rechts erhalten.
- Abweichende Zeichen sind rot bzw. grün hinterlegt; Zeilen, die es nur auf einer Seite gibt, ganz, gegenüber eine graue Lücke.
- Zeilenenden (`↵`, `␍↵`, `␍`), Tabs (`→`) und Leerzeichen am Zeilenende (`·`) sind sichtbar; ein Unterschied nur darin fällt so auf.
- Sind beide Werte JSON bzw. XML, rückt Atlas sie vorher gleich ein; der Unterschied steht dann in seiner eigenen Zeile.
- Werte, die mit „...“ enden, tragen „(gekürzt)“ im Spaltenkopf.
- „Erhalten kopieren“ legt den erhaltenen Wert in die Zwischenablage, etwa um den erwarteten Wert im Test zu aktualisieren; Esc schließt.
- Nur für Fehlschläge, deren Bericht erwarteten und erhaltenen Wert nennt.

Einstellungen: `tests.compare`, `tests.compare.format`

### Testabdeckung im Editor (#275)

- „Testabdeckung laden …“ (*Atlas*-Menü, Befehlspalette) liest einen Bericht von [DelphiCodeCoverage](https://github.com/DelphiCodeCoverage/DelphiCodeCoverage) ein, ohne neu zu bauen: `CodeCoverage_Summary.xml` (mit `-xml -xmllines`) oder `jacoco.xml` neuerer Fassungen.
- In der Rinne steht dann an jeder Zeile mit Code ein schmaler Balken: grün durchlaufen, rot nicht durchlaufen. Der Tooltip nennt die Treffer, die Abdeckung der Datei und den Bericht.
- Wurde die Datei nach dem Bericht gespeichert, sagt der Tooltip, dass die Zeilen verschoben sein können.
- **Zweigabdeckung (#2617, `tests.coverage.branches`)**: Neben dem Balken zeigt die Rinne, welche Seite einer Bedingung nie lief. Atlas bestimmt je `if`, `case`, `while` und `repeat` aus dem Syntaxbaum die Ziele (erste Anweisung des `then`- und `else`-Zweigs bzw. der Anweisung dahinter, je `case`-Zweig und `else`, Rumpf der Schleife) und leitet aus dem Zeilenbericht ab, ob die Zeile des Ziels lief. Eine **halb gefüllte** Marke an der Zeile der Bedingung sagt „dann-Zweig“, „sonst-Zweig“ oder „Rumpf der Schleife in Tests nie erreicht“; eine **hohle** Marke an einem `case`-Zweig sagt, dass dieser nie lief. Der Tooltip nennt die Seite und warnt wie bei der Zeilenabdeckung, wenn die Quelle nach dem Bericht gespeichert wurde.
- Die Ableitung meldet nur, was sich sicher sagen lässt: Stehen die Ziele in derselben Zeile wie die Bedingung (`if … then Exit;`), bleibt die Marke aus, statt falsch zu melden. Lief die Bedingung selbst nie, zeigt das schon die rote Zeile. Kurzschlussausdrücke (`A and B`) je Teilbedingung und Zweigzähler aus einem eigenen Messlauf kommen später.
- Ein neuer Lauf überschreibt den Bericht: Atlas liest ihn beim nächsten Wechsel bzw. nach einer Tipp-Pause neu. „Testabdeckung ausblenden“ vergisst ihn.
- **Geänderter Code ohne Test (#2405)**: Der Befehl „Geänderter Code ohne Test“ (Befehlspalette, `Atlas.ShowPatchCoverage`, sichtbar mit `tests.coverage`) beantwortet vor dem Commit die Frage, ob ein Test die Zeilen ausgeführt hat, die man gerade geändert hat (Vorbild: „patch coverage“ von Codecov). Der Server (neue Anfrage `atlas/changedLines`, Git und SVN wie `--changed`) meldet je Quelltext die geänderten Zeilen der neuen Fassung; Atlas schneidet sie mit dem geladenen Bericht. Gezählt werden nur Zeilen mit Code (Kommentare, Leerzeilen und `end;` ohne Code stehen nicht im Bericht); gelöschte Zeilen zählen nicht, ein verschobener Block zählt an seiner neuen Stelle. Die Meldungsansicht zeigt die Zusammenfassung („Geänderter Code gegenüber main: 41 Zeilen in 3 Units, 33 abgedeckt (80 %)“) und je Unit eine Zeile mit den nicht abgedeckten Zeilenbereichen; ein Klick springt zur ersten Lücke. Dateien, die der Bericht nicht kennt, werden genannt und zählen nicht in die Prozent.
- Was als „geändert“ gilt, wählt `problems.newCode.base`: `branch` (Vorgabe) alles seit dem Abzweig vom Hauptzweig (`mainBranch` aus `vcs.projects` oder der Team-Datei `.atlas`, sonst `main` oder `master`; der von `origin` zuerst), `uncommitted` nur das noch nicht Übertragene, `days` alles der letzten `problems.newCode.days` Tage (Vorgabe 30); Nicht-Übertragenes zählt bei `branch` und `days` mit. SVN kennt keinen Abzweig: dort gilt bei `branch` das noch nicht Übertragene, und die Ausgabe sagt es. Verglichen wird die Arbeitskopie der Datei im oberen Editor. Dieselbe Wahl nutzt „Nur neuer Code“ in der Atlas-Prüfung (#2374).
- Ist eine geänderte Datei nach dem Bericht gespeichert worden, steht „Abdeckung veraltet“ dabei: Die Zeilen des Berichts passen womöglich nicht mehr. Atlas führt keinen Abdeckungslauf selbst aus; die Meldung sagt, dass die Tests mit Abdeckung neu laufen und der Bericht mit „Testabdeckung laden …“ neu geladen wird.
- Beispiel (Testprogramm mit Map-Datei, „Detailliert“; volle Pfade bei `-e` und `-m`, `-ife` vor `-u` bei Unitnamen mit Punkten):

  ```
  CodeCoverage.exe -ife -e C:\Projekt\Bin\Tests.exe -m C:\Projekt\Bin\Tests.map -u Rechner.Kern Rechner.Hilfen -sp C:\Projekt\Source -od C:\Projekt\Coverage -xml -xmllines -a ^-^-exit:Continue
  ```

Einstellung: `tests.coverage`

### Mutationslauf (#1460, experimentell)
Ein Mutationslauf prüft, ob die Tests Fehler im Code überhaupt bemerken: Atlas verändert den Code an kleinen Stellen (aus `>=` wird `>`, aus `+` wird `-`, eine Konstante wird um eins größer, eine Anweisung fällt weg …) und führt je Veränderung („Mutant“) die Tests aus.
- Befehle (Befehlspalette, *Atlas*-Menü, Kontextmenü einer Unit unter *Atlas › Tests*): „Mutationen der Methode prüfen“ (Methode am Cursor bzw. an der zuletzt rechts geklickten Zeile der Rinne), „Mutationen der Unit prüfen“, „Mutationen geänderter Methoden prüfen“ (nur Methoden ohne gültiges Ergebnis) und „Mutationslauf abbrechen“.
- Das Testprojekt wählt Atlas wie bei „Tests ausführen“. Für den Lauf legt Atlas unter `.atlas-local\mutation\<Projekt>` neben dem Testprojekt ein Schattenprojekt mit eigener dpr/dproj und eigenen Ausgabeordnern an und holt es kurz in die Projektgruppe; Original, DCUs und das aktive Projekt bleiben unberührt. Der Text der Unit kommt aus dem Editor, auch ungespeichert.
- Zuerst laufen die Tests gegen die unveränderte Kopie; sind sie schon dann nicht grün, endet der Lauf. Danach je Mutant: bauen, Tests mit Zeitlimit ausführen. Ein fehlgeschlagener Test (oder ein Absturz, oder das Zeitlimit) **erkennt** den Mutanten, alle grün heißt **überlebt**; nicht übersetzbare oder nicht anwendbare Mutanten zählen nicht mit.
- Endet der Lauf nach den Tests ohne Mutation durch die Umgebung (Build abgelehnt, weil der Debugger oder ein anderer Build läuft; keine Test-EXE; Kopie nicht schreibbar), zählt alles bis dahin Geprüfte wie nach „Mutationslauf abbrechen“. Eine Test-EXE, die sich nicht starten lässt, erkennt keinen Mutanten, sondern beendet den Lauf.
- Die Meldungsansicht nennt je Mutant den Ausgang, am Ende Zahlen und Mutation-Score und je überlebendem Mutanten eine anklickbare Zeile.
- **Je Mutant nur die erreichenden Tests** (#2399): Atlas fragt vor dem Lauf, welche Tests die mutierten Methoden erreichen („getestet von“, Tiefe mindestens 3, auch private Methoden), und startet die Test-EXE je Mutant nur mit diesen Tests (`--run`). Die Zeile je Mutant nennt die Zahl der gelaufenen Tests und ihrer Fixtures („14 Tests (2 Fixtures)“). Erreicht kein Test die Methode, wird der Mutant weder gebaut noch ausgeführt und gilt als **ohne Abdeckung**: Er zählt im Mutation-Score als nicht erkannt, die Rinne zeigt ihn rot, und „Mutationen geänderter Methoden prüfen“ nimmt solche Methoden später wieder vor, weil ein neuer Test sie erreichen kann. Ist kein Mutant einer Methode erreichbar, entfallen auch der Lauf ohne Mutation und das Schattenprojekt. Am Ende nennt eine Zeile die Dauer und die geschätzte gesparte Zeit.
- Im Zweifel laufen alle Tests (lieber zu viele als zu wenige): Eine Routine, die die Antwort nicht kennt (lokale Routinen zählen zur äußeren Methode, Destruktoren fehlen), eine Antwort mit Grenze (Zeit, Zahl der Stellen), ein geladener Abdeckungsbericht, der Durchläufe in der Methode zeigt, obwohl die Zuordnung keinen Test fand, und zu viele Namen für eine Befehlszeile. Der Lauf ohne Mutation nimmt immer alle Tests. Mit `tests.mutation.tests` = `all` laufen immer alle Tests wie zuvor.
- Die Rinne zeigt je Zeile mit Mutanten einen Punkt: grün alle erkannt, rot einer überlebt, grau nicht bewertbar; der Tooltip nennt Original, Ersatz und den erkennenden Test. Ergebnisse liegen in `.atlas-local\mutation\results.json` des Testprojekts und gelten, solange die Methode unverändert ist (Einrückung und Kommentare zählen nicht). Ausblenden je Datei oder überall über das Kontextmenü der Rinne.
- **Test zu einer überlebenden Mutante vorschlagen** (#2406): „Test für überlebende Mutante vorschlagen …“ (Kontextmenü der Zeile, Befehlspalette) nimmt die überlebende Mutante der Zeile – gibt es keine, die ohne Abdeckung – und fragt den Server nach Werten, bei denen Original und Mutante verschieden entscheiden (`>=` durch `>`: Wert genau auf der Grenze; `=` durch `<>`: ein Treffer, ein Fehlschlag; `and` durch `or`: je eine Seite wahr und falsch; `not` entfernt: beide Seiten; `+` durch `-`: Operand ungleich 0; `Inc` durch `Dec`: Schritt ungleich 0). Das Fenster ist das der Grenzfälle (Vorschau, Name, Erwartet); angelegt wird ein `[TestCase]` in der Testunit. Lässt sich kein Wert bestimmen (Feld oder Konstante als Operand, Anweisung entfernt, Zahlenwert geändert), liefert Atlas ein Gerüst mit neutralen Werten und sagt im Fenster, warum. Nach dem Anlegen speichert Atlas die Testunit und prüft die Routine erneut; der Punkt in der Rinne wechselt, wenn ein Test den Mutanten jetzt erkennt. Der erwartete Wert bleibt offen oder kommt aus „Heutiges Ergebnis“.

Einstellungen: `tests.mutation` (aus), `tests.mutation.timeoutSec` (60), `tests.mutation.operators` (leer = alle), `tests.mutation.tests` (`reaching` = nur die erreichenden Tests, `all` = alle), `tests.mutation.suggest` (an; der Befehl „Test für überlebende Mutante vorschlagen“)

### Vergleichsdateien für Tests (#1881)
Für Exporte, Berichte, erzeugten Code oder JSON prüft ein Test das Ergebnis gegen eine gespeicherte Datei statt mit einem Assert je Zeile („Approval“). Die Hilfs-Unit `Atlas.Testing.Approval` liegt unter `Setup\Vorlagen` (MIT-Lizenz, nur RTL und DUnitX); ins Testprojekt kopieren oder ihren Ordner in den Suchpfad aufnehmen. Beispiel: [approval-tests.pas](../../Beispiele/approval-tests.pas).
- `TApproval.Verify(Ergebnis, 'TFixture.Methode')` vergleicht mit `TFixture.Methode.approved.txt`; eine eigene Endung (`'.json'`) und ein Normalisierer für Datum oder GUID sind möglich.
- Zeilenenden (CRLF, LF, CR) zählen nicht als Abweichung; Dateien sind UTF-8.

Statt eines festen `Sleep(300)` vor dem Assert wartet die Hilfs-Unit `Atlas.Testing.Wait` (ebenfalls unter `Setup\Vorlagen`) auf eine Bedingung: `TWait.ForCondition(Bedingung, 5000, 'Prüfung kommt zur Ruhe')` prüft in kurzen Abständen, lässt Aufrufe im Hauptthread laufen und meldet nach der Zeitgrenze, worauf gewartet wurde. Die Prüfregel `dunitx-fixed-sleep` meldet feste Wartezeiten in Testmethoden; Sleep in Schleifen und anonymen Methoden bleibt still, bewusstes Warten (Zeitgeber, Fristen) bekommt `// lsp-ignore: dunitx-fixed-sleep -- Begründung`.
- Weicht das Ergebnis ab, liegt daneben `….received.txt` und der Test schlägt fehl mit „Approval: Abweichung ab Zeile 3, siehe …“; ohne approved-Datei mit „neu, bitte prüfen“.
- Übernehmen heißt: received in approved umbenennen und die approved-Datei einchecken; `.received.*` gehört in die Ignorierliste.
- Ordner: `tests.approvalFolder` der nächsten `atlas.json` über dem Testprogramm (Vorgabe `Tests\Erwartet`, relativ zu ihrem Ordner); ohne `atlas.json` neben der nächsten `.dproj`. `TApproval.Folder` setzt ihn im Code.
- Meldungen deutsch, mit `TApproval.English := True` englisch.
In der IDE (Modul Tests, `tests.approvalFiles`):
- Schlägt ein Test mit dieser Meldung fehl, zeigt seine Testmarke „Abweichung · Vergleich“, ohne approved-Datei „Neu · Vergleich“. Derselbe Knopf „Vergleichen“ steht im Hover des Fehlschlags und auf der Kachel *Testergebnisse*.
- Der Vergleich zeigt links die approved-, rechts die received-Datei (Zeilen einander zugeordnet wie bei erwartet und erhalten, #1779). *Als neue Erwartung übernehmen* ersetzt die approved-Datei durch die received-Datei und löscht diese; der nächste Lauf ist grün. *Zum Test* springt zum Methodenkopf.
- *Liegengebliebene .received-Dateien löschen* (Atlas-Menü, Befehlspalette) sucht im Ordner der Vergleichsdateien des zuletzt gelaufenen Testprojekts (ohne Lauf des aktiven Projekts), löscht nach Rückfrage alle `*.received.*` darin und bietet an, `*.received.*` in die nächste `.gitignore` einzutragen, wenn dort noch keine Zeile dafür steht.
- `tests.approvalFiles` aus: keine eigene Marke, kein Befehl; die Hilfs-Unit arbeitet weiter, ihre Fehlschläge erscheinen als gewöhnliche Fehlschläge.
Einstellungen: `tests.approvalFolder` (atlas.json), `tests.approvalFiles` (Plugin)
### Dauer der Tests und langsame Tests (#1772)

- Nach einem Lauf zeigt jede Marke der Testlinse die Dauer: „Test ausführen · bestanden · 12 ms“, ab einer Sekunde in Sekunden mit einer Nachkommastelle („1,2 s“). Die Klassenmarke zeigt die Summe ihrer Tests, eine `[TestCase]`-Methode die Summe ihrer Fälle.
- Liegt der langsamste Test einer Marke über `tests.slowMs` (Vorgabe 500 ms), folgt „· langsam“ und die Marke wird gelb, auch wenn er bestanden hat. Fehlgeschlagen bleibt rot, veraltet grau.
- Die Karte *Testergebnisse* der Willkommensseite listet unter den Fehlschlägen die fünf langsamsten Tests des letzten Laufs; Doppelklick öffnet den Test.
- *Langsamste Tests zeigen* (Atlas-Menü, Befehlspalette): alle Tests dieser Sitzung mit Dauer, der langsamste zuerst (höchstens 50); Doppelklick oder Eingabetaste springt zum Test.
- `tests.showDuration` aus: keine Dauer, keine Färbung, keine Liste auf der Willkommensseite, kein Befehl.

Einstellungen: `tests.showDuration`, `tests.slowMs`

<a id="window-atlastestsexplorer"></a>
### Fenster „Atlas-Tests“ (#1776)

Aufruf: *Ansicht › Atlas › Atlas-Tests*, Atlas-Menü oder Befehlspalette. Das Fenster lässt sich andocken und kommt mit dem Desktop wieder.

- Oben das Testprojekt (bei mehreren in der Projektgruppe zur Wahl, vorgewählt das aktive), darunter der Baum aller Tests: Testunit › Fixture › Test › Fall. Gelesen werden die Testunits des Testprojekts wie von der Testlinse, ohne Server; neu nach jedem Lauf, nach dem Speichern einer Testunit und mit *Neu einlesen*.
- Je Zeile ein Punkt mit dem Stand: grün bestanden, rot fehlgeschlagen, gelb nur zum Teil gelaufen, grau nicht gelaufen, grauer Ring bestanden, aber veraltet (#1770). Dahinter der Zähler „bestanden/alle“ (veraltete zählen nicht als bestanden) und die Dauer. Tests mit `[Ignore]` stehen mit „(ignoriert)“ da und zählen nicht.
- *Alle ausführen* baut das Testprojekt und startet alle Tests. *Ausgewählte ausführen* (Strg+R) startet genau die gewählten Zeilen (Mehrfachauswahl mit Strg und Umschalt, auch ganze Fixtures oder Testunits) mit `--run` und ihren Namen. *Ausgewählte debuggen* (Strg+D) startet sie im Debugger wie „Test debuggen“; der einmalige Haltepunkt am Anfang gilt nur bei einem einzelnen Test.
- Filter *Fehlgeschlagen*, *Nicht gelaufen*, *Veraltet* und *Langsam* (über `tests.slowMs`) wirken sofort, mehrere zusammen mit „oder“; das Suchfeld sucht im vollen Namen (Unit.Fixture.Methode.Fall). Der Weg zu jedem Treffer bleibt sichtbar.
- Doppelklick oder Enter springt zum Test, bei einem Fall zu seinem `[TestCase]`. Unten stehen zum gewählten Test Meldung, erwarteter und erhaltener Wert und der Stacktrace; Zeilen, die eine Unit des Testprojekts nennen, öffnen sich per Doppelklick.
- Die Ergebnisse gelten für diese Sitzung, je Testprojekt; Änderungen an einer Testunit zeigt das Fenster nach dem Speichern.
- Bei Fehlschlägen öffnet es sich von selbst (#2467): Schlägt nach einem Lauf mindestens ein Test fehl oder bricht der Lauf mit Fehler ab (kein Bericht, Zeitgrenze), öffnet sich das Fenster, kommt nach vorn und zeigt das Testprojekt des Laufs. Das gilt für jeden Weg: Tests ausführen, fehlgeschlagene erneut ausführen, Tests nach dem Build, betroffene Tests beim Speichern, Serien, Testlisten, Testlinse und Test debuggen. Der Fokus bleibt, wo er war, ein Lauf beim Speichern unterbricht also nicht das Tippen. Nach einem grünen oder abgebrochenen Lauf passiert nichts. Abschalten mit `tests.window.openOnFailure`.
- `tests.window` aus: kein Menüeintrag, das Fenster wird nicht wiederhergestellt.

Einstellungen: `tests.window`, `tests.window.openOnFailure`

### Testlisten im Fenster „Atlas-Tests“ (#2167)

Aufruf: Reiter oben im Fenster „Atlas-Tests“; „+“ legt eine Liste an.

- Neben „Alle“ steht je Liste ein Reiter. Im Reiter einer Liste zeigt der Baum nur ihre Tests; Filter und Suche gelten weiter. Die Kopfzeile nennt die Regeln, „12 von 340 Tests“ und die Ablage, daneben *Liste ausführen*.
- **Feste Listen** nennen Tests, Fixtures oder ganze Testunits: im Baum auswählen, Kontextmenü *Zu Liste hinzufügen ▸* (eine feste Liste oder *Neue Liste …*); im Reiter einer festen Liste entfernt *Aus „…“ entfernen* die Auswahl wieder.
- **Dynamische Listen** bestehen aus Regeln, die alle gelten müssen: *Kategorie ist / ist nicht* (an der Fixture oder am Test), *Unit/Fixture passt / passt nicht* auf ein Muster mit `*` und `?` (z. B. `*.Slow.*`), *Stand ist / ist nicht* fehlgeschlagen, nicht gelaufen oder veraltet. Neue Tests, die passen, gehören ohne Zutun dazu.
- Rechtsklick auf einen Reiter: *Umbenennen …*, *Regeln bearbeiten …* (dynamische Listen), *Duplizieren*, *Löschen*.
- Ablage je Liste: **im Projekt** steht sie in `atlas.json` neben der .dproj unter `testLists` und gilt für das Team (Reiter mit ◆); **nur für mich** steht sie in `%LOCALAPPDATA%\Atlas\test-lists.json`. Atlas ändert in `atlas.json` nur diesen Schlüssel; Kommentare und Reihenfolge bleiben.
- Ausführen: *Liste ausführen* im Reiter, in der Befehlspalette „Testliste ausführen: <Name>“, mit Strg+Alt+R (`tests.lists.runKey`) die zuletzt benutzte Liste. Kategorie-Regeln gehen als `--include`/`--exclude` an DUnitX, alle übrigen wertet Atlas aus und nennt die Tests über `--run`, zusammengefasst zu Fixtures und Namensräumen, wo es geht. Passt die Liste nicht in eine Befehlszeile, sagt es die Meldungsansicht.
- `tests.lists` aus: keine Reiter, kein Kontextmenü, kein Befehl; `testLists` in `atlas.json` wird nicht gelesen.

```json
"testLists": [
  {"name": "Vor dem Commit", "rules": [{"category": "Benchmark", "exclude": true}, {"unit": "*.Slow.*", "exclude": true}]},
  {"name": "Parser", "tests": ["Atlas.Common.Pascal.Tests"]}
]
```

Einstellungen: `tests.lists`, `tests.lists.runKey`

### Tests mehrfach oder in zufälliger Reihenfolge ausführen (#1782)

Aufruf: Kontextmenü einer Testunit (*Atlas › Tests*), Befehlspalette, im Fenster „Atlas-Tests“ Rechtsklick auf die Auswahl.

- *Test am Cursor N-mal ausführen …* fragt nach der Anzahl (vorbelegt mit `tests.repeat.count`, 2 bis 1000) und startet das Testprogramm so oft nacheinander mit denselben Tests. Der erste Start baut wie „Vor den Tests bauen“, die übrigen nehmen dieselbe EXE. An der Marke steht danach „20× ausgeführt · 18 bestanden, 2 rot“, gelb bei gemischtem Ergebnis; während der Serie „Tests laufen … 7/20“.
- *Tests der Klasse in zufälliger Reihenfolge ausführen* mischt die Tests der Fixture am Cursor mit einem Startwert und startet je Test bzw. Fall das Programm einmal in dieser Reihenfolge. So fällt ein Test auf, der nur nach einem anderen besteht oder an Dateien, Datenbank oder Registry hängt, die ein anderer hinterlässt. Die Meldungsansicht nennt Startwert und Reihenfolge („Reihenfolge 48213“); *Mit dieser Reihenfolge erneut ausführen* wiederholt genau diese Reihenfolge.
- Warum mehrere Starts: DUnitX führt bei `--run` einen wiederholten Namen nur einmal aus und hält sich nicht an die Reihenfolge der Namen (Fixtures sortiert, Tests in der Reihenfolge der Deklaration).
- *Testserie abbrechen* beendet den laufenden Prozess sofort; die Meldungsansicht nennt, wie viele Starts gelaufen sind.
- Am Ende: eine Zeile mit den Zahlen, je Test mit Fehlschlag „2 von 20 rot“ und die letzte Meldung. Jeder Start meldet sich wie ein normaler Lauf (Probleme, Testlinse, Fenster). Das Ergebnis der Serie steht an der Marke bis zum nächsten Lauf.

Einstellung: `tests.repeat.count`

### Benchmarks mit Wiederholungen, Median und Streuung (#2622)

Aufruf: Knopf *Benchmark messen* der Testlinse, Kontextmenü einer Testunit (*Atlas › Tests*), Befehlspalette, im Fenster „Atlas-Tests“ Rechtsklick auf die Auswahl (*Benchmark messen*).

- Ein Benchmark ist ein Test, an dem oder an dessen Fixture die Kategorie aus `tests.benchmark.category` steht (Vorgabe `Benchmark`, je Projekt). Der Knopf erscheint nur dort; an einer Fixture misst er alle ihre Benchmarks, im Fenster „Atlas-Tests“ die Benchmarks der Auswahl.
- Ein Lauf ist eine Testserie: Der erste Start baut wie „Vor den Tests bauen“, die übrigen nehmen dieselbe EXE; *Testserie abbrechen* bricht auch die Messung ab. Atlas startet einmal zum Aufwärmen (zählt nicht) und danach `tests.benchmark.runs`-mal (Vorgabe 7, 3 bis 50). Die Dauern stammen aus dem Bericht von DUnitX, nicht aus der Prozesszeit.
- **Median** ist die Mitte der sortierten Dauern, **Streuung** die mittlere Abweichung der behaltenen Werte vom Median („Median 2,12 s ±0,05“, so steht es an der Marke). **Ausreißer** (ab vier Läufen: außerhalb von Q1 − B bis Q3 + B, B = 1,5-facher Quartilsabstand, mindestens 5 % des Medians) werden verworfen und im Fenster genannt; Median, Streuung und Bereich zählen ohne sie.
- Das Fenster „Benchmark“ zeigt je Test Median, Streuung, kleinsten und größten Wert, Läufe („6 von 7“) und die Veränderung gegenüber dem Vergleichsstand („12 % schneller“). Darunter stehen die Hinweise: Ausreißer, fehlgeschlagene Läufe, Grundlage des Vergleichs.
- **Vergleichsstand** ist die letzte Messung eines *anderen* Commits (Git/SVN der Arbeitskopie; ein „*“ am Commit heißt ungespeicherte Änderungen). Ohne Versionsverwaltung gilt die letzte Messung, und das Fenster sagt es. „belastbar“ steht nur dort, wo sich die Bereiche (kleinster bis größter Wert) beider Messungen nicht überlappen oder der Rangtest von Mann und Whitney (ab vier Werten je Messung) unter 5 % liegt; sonst „nicht belastbar“, auch bei großem Unterschied der Mediane.
- Gespeichert wird je Test und Commit, nur auf diesem Rechner (`%LOCALAPPDATA%\Atlas\projects\tests-benchmarks\<Schlüssel>.json`, die letzten 20 Messungen je Test), und nur, wenn alle Läufe bestanden haben. Ein Vergleich über Rechner hinweg sagt nichts; die Dateien gehören deshalb nicht ins Projekt.

Einstellungen: `tests.benchmark.runs`, `tests.benchmark.category`

### Spuren der Tests außerhalb des Testordners (#2625)

Aufruf: Befehlspalette und Kontextmenü einer Testunit (*Atlas › Tests › Tests mit Spurensuche ausführen*), im Fenster „Atlas-Tests“ Rechtsklick auf die Auswahl (*Mit Spurensuche ausführen (je Fixture)* bzw. *(ein Lauf)*).

- Gesucht wird, was Tests außerhalb ihres Testordners hinterlassen: Dateien und Registry-Schlüssel, die ein Test anlegt, ändert oder löscht und nicht aufräumt. Die Suche liest nur.
- Ein Lauf ist eine Testserie (*Testserie abbrechen* gilt auch hier): Vor dem ersten Start, nach jedem Start und am Ende hält Atlas im Hintergrund den Stand der überwachten Orte fest. *je Fixture* startet jede Fixture für sich und ordnet die Unterschiede der Fixture zu, die sie ausgelöst hat; *ein Lauf* vergleicht nur Anfang und Ende des ganzen Laufs.
- Überwacht werden Ordner (Vorgabe: `%APPDATA%`, `%LOCALAPPDATA%`, `%USERPROFILE%` und der Projektordner, `{project}`) und Registry-Pfade (Vorgabe `HKCU\Software`); `tests.traces.folders` und `tests.traces.registry` ersetzen die Vorgabe, Umgebungsvariablen und `{project}` werden aufgelöst. Gesucht wird die nächste `atlas.json` über der Testunit.
- Immer erlaubt, also nie eine Spur: Temp, die Ordner von Atlas und der IDE (`Embarcadero`), der Ordner der Vergleichsdateien (`tests.approvalFolder`), die Ausgabeordner des Projekts (`Win32`, `Win64`, `Win64x`, `Linux64`, `__history`, `__recovery`) und `HKCU\Software\Embarcadero`. `tests.traces.allow` ergänzt eigene Orte (Muster mit `*` und `?`, ein Muster gilt für den Ort und alles darunter).
- Dateien gelten als geändert, wenn sich Größe oder Zeitstempel ändern; ein Registry-Schlüssel, wenn sich einer seiner Werte ändert. Die Suche bricht nach 200.000 Einträgen oder 30 Sekunden ab; das Fenster nennt es, denn dann können Spuren fehlen.
- Das Fenster „Spuren der Tests“ listet je Fixture: `+` neu angelegt, `~` geändert, `-` gelöscht. Doppelklick, Eingabetaste und *Zur Fixture* springen zur Fixture. *Spuren entfernen …* fragt mit der Liste nach und löscht danach nur, was die Tests **neu angelegt** haben (Dateien und Registry-Schlüssel, Schlüssel von innen nach außen; Ordner bleiben stehen). Geänderte und gelöschte Einträge bleiben, ebenso `HKCU\Software` selbst und alles, was nicht neu ist.
- Die Registry-Suche gibt es nur unter Windows; sie liest in der Sicht des IDE-Prozesses.

Einstellungen (Projekt, `atlas.json`): `tests.traces.folders`, `tests.traces.registry`, `tests.traces.allow`

### Eigenschaftstests mit Zufallseingaben (#2629)

Feste Beispiele finden nur, woran man gedacht hat. Ein Eigenschaftstest beschreibt, was für **alle** Eingaben gelten soll („zweimal formatieren ergibt dasselbe wie einmal“), erzeugt viele Zufallseingaben und verkleinert eine Verletzung auf den kleinsten Fall, der noch fehlschlägt.

Die Hilfs-Unit `Atlas.Testing.Properties` liegt unter `Setup\Vorlagen` (MIT-Lizenz, nur RTL und DUnitX, Delphi 12 und neuer, keine Abhängigkeit von Atlas); sie wird ins Testprojekt kopiert oder ihr Ordner in den Suchpfad aufgenommen:

```pascal
procedure TTestFormatter.FormatIsIdempotent;
begin
  TProperty.Check<string>(Gen.UnitText, 200,
    function(const ASource: string): Boolean
    begin
      Result := Format(Format(ASource)) = Format(ASource);
    end);
end;
```

- **Erzeuger** (`Gen`): `Int`, `Bool`, `OneOf` (Auswahl aus einer Liste), `Text` (druckbares ASCII), `Unicode` (auch Zeichen außerhalb der BMP), `Controls` (mit Steuerzeichen), `ArrayOf<T>`, `Custom<T>` für eigene Typen und für Pascal-Quelltext `PascalIdent`, `Expression` und `UnitText` (aus einer kleinen Grammatik, mit Kommentaren, Direktiven und langen Zeilen an ungewöhnlichen Stellen). Jeder Erzeuger kennt seinen Verkleinerer.
- **Lauf:** `TProperty.Check<T>(Erzeuger, Läufe, Eigenschaft[, Startwert])`. Die Eigenschaft gilt, wenn sie `True` liefert und keine Ausnahme auslöst. Die Eingaben wachsen mit der Nummer des Laufs (kleine zuerst). Bei einem Fehlschlag verkleinert `Check` den Fall (höchstens `MaxShrinkTries` Versuche und `ShrinkLimitMs` Millisekunden) und ruft `Assert.Fail` mit dem kleinsten Fall und dem Startwert auf. Derselbe Startwert erzeugt mit denselben Läufen und demselben Erzeuger dieselben Fälle.
- **Startwert:** der Parameter, sonst `TProperty.Seed`, sonst die Umgebungsvariable `ATLAS_PROPERTY_SEED`, sonst zufällig. In der CI immer einen festen Startwert und eine feste Zahl von Läufen angeben, sonst wird die CI selbst wackelig; freie Läufe nur lokal. `TimeLimitMs` begrenzt die Läufe je Eigenschaft.
- **Meldung:** Sie endet mit der Zeile `##atlas-property seed=… runs=… shrinks=… pinned=… type=… case=…` (Startwert, Läufe, Schritte beim Verkleinern, ob der Fall schon festgehalten war, Typ des Erzeugers und der kleinste Fall als Pascal-Ausdruck). Mit `TProperty.English := True` ist der übrige Text englisch.

**Fall übernehmen:** Wählt man im Fenster „Atlas-Tests“ einen fehlgeschlagenen Test, dessen Meldung einen **neuen** verkleinerten Fall nennt, steht auf dem Reiter „Einzelheiten“ der Knopf *Als [TestCase] übernehmen*. Atlas legt neben der Testmethode der Eigenschaft eine Methode `<Name>Pinned` an, die den Fall mit `TProperty.Pin<T>(<Fall>)` festhält und die Eigenschaft danach noch einmal nur mit ihm aufruft:

```pascal
procedure TTestFormatter.FormatIsIdempotentPinned;
begin
  TProperty.Pin<string>('unit A; var B: (*{*) Integer; end.');
  FormatIsIdempotent;
end;
```

Die Änderung ist ein Rückgängig-Schritt in der Testunit. Ein Fall, den `TProperty.Pin` schon festhält, bietet den Knopf nicht noch einmal an; ein Fall über 900 Zeichen oder mit Zeilenumbruch lehnt Atlas ab, und die Meldung sagt, warum. Der Weg läuft über den Server-Befehl `atlas.server.propertyCase` (nur lesend, nebenläufig, wie die TestCase-Tabelle).

**In Atlas selbst:** `Editing.Properties.Tests` prüft mit festem Startwert und 150 Läufen den Formatierer (zweimal formatieren ergibt dasselbe wie einmal, die Tokenfolge bleibt), den Tokenizer (die Tokens setzen den Text lückenlos zusammen) und den Parser (kein Absturz bei beliebigem Text, Fehlerpositionen liegen im Text, erzeugte Units liest er zu mindestens 90 % ohne Syntaxfehler). Die Prüfregel `dunitx-test-without-assert` zählt `TProperty.Check` als Prüfung.

### Wackelnde Tests (#1773)
Ein Test wackelt, wenn er ohne Änderung an seinem Rumpf mal grün und mal rot ist (Zeit, Threads, Reihenfolge, Dateien).
- Atlas merkt sich nach jedem Lauf aus der IDE je Test die letzten Ergebnisse (`tests.flaky.runs`, Vorgabe 10) mit der Prüfsumme des Methodenrumpfs wie bei „veraltet“ (#1770). Ein Test mit `[TestCase]` gilt in einem Lauf als rot, wenn einer seiner Fälle rot war; nur übersprungen zählt nicht.
- „Wackelt“: Unter den Ergebnissen mit dem Rumpf von jetzt gibt es grün, danach rot, danach wieder grün. Rot, dann am Rumpf repariert und grün, wackelt nicht.
- Die Marke der Testlinse wird gelb: „Test ausführen · bestanden · wackelt (3 von 10 rot)“; die Klassenmarke nennt die Zahl ihrer wackelnden Tests („· 2 wackeln“).
- Im Fenster *Atlas-Tests* steht hinter dem Test „· wackelt“, der Filter *wackelt* zeigt nur diese Tests. Die Einzelheiten zeigen den Verlauf als Reihe (✓ grün, ✗ rot, ältester zuerst) mit „2 von 10 rot“, seit wann der Rumpf unverändert ist und die letzte Fehlermeldung.
- *Wackelnde Tests zeigen* (Atlas-Menü, Befehlspalette) öffnet das Fenster mit genau diesem Filter.
- Ist ein Test, der beim Lauf davor rot war, jetzt grün, wackelt aber (etwa nach *Fehlgeschlagene Tests erneut ausführen*), meldet die Meldungsansicht „Test TRechnerTests.Summe bestanden, wackelt aber (3 von 10 Läufen rot).“
- Der Verlauf liegt je Testprojekt in `%LOCALAPPDATA%\Atlas\projects\tests-history\<Schlüssel>.json` (Schlüssel wie die Projekt-Zusammenfassung) und übersteht einen Neustart der IDE.
- `tests.flaky` aus: Atlas schreibt keinen Verlauf, keine Marke, kein Befehl.
Einstellungen: `tests.flaky`, `tests.flaky.runs`
### Teststand in der Statusleiste (#1777)
- In der Atlas-Statusleiste steht hinter dem Status „Tests 41/42“ (bestanden/gelaufen, übersprungene zählen nicht) mit Ampelpunkt für das Testprojekt der aktuellen Datei: in einer Testunit ihr Testprojekt, sonst das aktive Testprojekt bzw. das erste der Projektgruppe. Während eines Laufs „Tests laufen …“, vor dem ersten Lauf der Sitzung „Tests –“. Ohne Testprojekt kein Feld.
- Ampel: rot bei Fehlschlägen, gelb während eines Laufs und bei veralteten Ergebnissen (wenn das Fenster „Atlas-Tests“ dieses Testprojekt zeigt), grün, wenn alles bestand.
- Klick: fehlgeschlagene Tests erneut ausführen; sind alle grün, alle. Rechtsklick: *Alle ausführen*, *Fehlgeschlagene erneut ausführen*, *Betroffene ausführen*, *Fenster „Atlas-Tests“*, *Ergebnisse auf der Willkommensseite*.
- Tooltip: Testprojekt, Uhrzeit und Dauer des letzten Laufs, bestanden, fehlgeschlagen, übersprungen und veraltet.
- Ohne das Element *Status* in der Leiste steht das Feld als Text in der Statuszeile der IDE (ohne Punkt und Rechtsklick).
Einstellung: `editor.statusBar.tests`
### Testergebnisse vom Build-Server (#763, #1435)

Die Kachel *Testergebnisse* der Willkommensseite zeigt unter dem letzten lokalen Lauf auch den letzten abgeschlossenen Build auf dem Server: „Jenkins #482 · 2 fehlgeschlagen · vor 40 Min. · main“. „lokal grün, Server rot“ ist hervorgehoben, Fehlschläge vom Server stehen mit der Marke „Server“ in derselben Liste, *Im Browser* öffnet die Seite des Laufs.

| `provider` | Was in der `.atlas` steht | Testbericht | Zugang |
|---|---|---|---|
| `jenkins` | `url`, `job` (Ordner mit `/`) | JUnit-Plugin | Benutzer und API-Token |
| `github` | nichts, oder `job`: Workflow (`ci.yml`) bzw. `owner/repo/ci.yml`; `url` nur für GitHub Enterprise | JUnit- oder NUnit-Dateien im Artefakt des Laufs | Token; ohne eigenen Eintrag das des Issue-Trackers |
| `gitlab` | nichts, oder `job`: `gruppe/projekt`; `url` nur für einen eigenen Server | `artifacts:reports:junit` der Pipeline | Token mit `read_api` |
| `teamcity` | `url`, `job`: Kennung der Build-Konfiguration | Tests des Builds | Benutzer und Passwort oder nur ein Zugriffstoken |

- Beispiel für GitHub Actions, der Branch der Arbeitskopie zählt: `"ci": {"provider": "github", "job": "ci.yml", "multibranch": true}`. Fehlen `url` und Repository, nimmt Atlas sie von `origin`, aber nur, wenn `origin` auf github.com bzw. gitlab.com oder den Rechner aus `url` zeigt. Ganz ohne Abschnitt `ci` genügt `welcomePage.tests.ci.provider` in den Einstellungen; dann gilt der aktuelle Branch. Mit Abschnitt `ci`, aber ohne `multibranch`, zählt der letzte Lauf irgendeines Branches. Läufe aus Forks zählen nie. Hat der Branch noch keinen abgeschlossenen Lauf, steht „noch kein fertiger Lauf“ statt eines Ergebnisses.
- Nennt `job` bei GitHub keinen Workflow, schaut Atlas auf den neuesten Commit, nimmt je Workflow den letzten fertigen Lauf und zeigt den schlechtesten davon, mit dem Namen des Workflows: „GitHub Actions #57 (Tests) · fehlgeschlagen“. Übersprungene und neutrale Läufe zählen nicht. Ein Workflow, der noch läuft, zählt erst danach, und angesehen werden die letzten 20 Läufe. Die Testzahlen kommen nur aus dem gezeigten Lauf; soll immer derselbe Workflow zählen, `job` auf ihn setzen.
- GitHub kennt keinen Testbericht. Atlas lädt deshalb die Artefakte des Laufs, deren Name `junit`, `nunit` oder `dunitx` enthält, sonst die mit `test-results` oder `test-report`, sonst die mit `test` (`latest` und `attestation` zählen nicht), und zählt alle XML-Berichte darin zusammen, z. B. je Plattform einen. Nach einer Wiederholung des Laufs zählt je Name nur das neueste. Lässt sich eines davon nicht laden (abgelaufen, über 8 MB, mehr als zehn), zeigt die Kachel keine Testzahlen statt einer Teilsumme. Artefakte gibt GitHub nur mit Token heraus; ohne Token bleibt bei öffentlichen Repositorys das Ergebnis des Laufs ohne Testzahlen. Bei privaten Repositorys meldet GitHub ohne Token „nicht gefunden“. Ohne Token nimmt GitHub nur 60 Anfragen je Stunde und Internetadresse an; danach steht „Abfragelimit erreicht“, und ein Token hebt die Grenze an.
- *Zugang zum Build-Server hinterlegen …* fragt nur, was der Anbieter braucht. Der Zugang liegt im Anmeldespeicher von Windows, nie in einer Datei. Er geht nur über https an den eingetragenen Server (bei github.com an api.github.com); das Archiv eines Artefakts lädt Atlas von dem Speicher, auf den GitHub verweist, ohne Anmeldung.
- Abgefragt wird nur mit `welcomePage.tests.ci`, im Hintergrund mit 5 s Zeitgrenze und höchstens alle `welcomePage.tests.ci.intervalMinutes` Minuten je Job.

Einstellungen: `welcomePage.tests.ci`, `welcomePage.tests.ci.provider`, `welcomePage.tests.ci.intervalMinutes`, `welcomePage.tests.ci.notify`

### Protokoll je Test (#2168)
Was ein Test unterwegs ausgibt (`Log`/`Status` von DUnitX, `WriteLn` in der Testklasse, `WriteLn` der getesteten Klassen), zeigt das Fenster „Atlas-Tests“ im Reiter *Protokoll (n)* neben *Einzelheiten*, genau für den gewählten Test.
- Der XML-Bericht von DUnitX enthält keine Log-Zeilen. Deshalb gibt es die Hilfs-Unit `Atlas.Testing.Log` unter `Setup\Vorlagen` (MIT-Lizenz, nur RTL und DUnitX): ins Testprojekt aufnehmen und nach `TDUnitX.CreateRunner` die Zeile `runner.AddLogger(TAtlasTestLogger.Create);` einfügen. Der Logger arbeitet nur in Läufen aus Atlas: Atlas legt vor dem Start eine leere Seitendatei neben den Bericht, nur dann schreibt er hinein und setzt Marken um jeden Test in die Konsolenausgabe.
- Je Zeile die Zeit ab Teststart (`01,190`), dann der Text; Warnungen und Fehler mit „Warnung:“ bzw. „Fehler:“, Konsolenzeilen mit „Konsole:“ (ohne Zeit, an der Stelle zwischen den Log-Meldungen, an der sie kamen). Start und Ende des Tests stehen dabei.
- Setup und TearDown der Fixture gehören zu keinem Test: Ihre Zeilen stehen an der Fixture. Zeilen zwischen zwei Tests (etwa aus einem Thread, der den Test überdauert) stehen beim vorigen Test mit „(nach Testende)“. Ein Test mit `[TestCase]` zeigt die Zeilen aller Fälle mit dem Namen des Falls davor.
- Verweise wie `Kunden.pas:42`, `Kunden.pas(42)`, Zeilen eines Stacktraces und `Unit.Klasse.Methode` öffnen per Doppelklick bzw. Enter die Stelle, wenn die Unit zum Testprojekt gehört.
- Auch bei grünen Tests abrufbar; *Kopieren* bzw. Strg+C legt das ganze Protokoll in die Zwischenablage.
- Ohne eingetragenen Logger zeigt der Reiter, wie man ihn einschaltet, und darunter die Ausgabe des ganzen Laufs.
- Je Test höchstens `tests.log.maxLines` Zeilen (Vorgabe 2000), der Rest wird mit Hinweis abgeschnitten. `tests.log` aus: kein Reiter, keine Seitendatei.
Einstellungen: `tests.log`, `tests.log.maxLines`
### Zeitgrenze je Test (#2397)
DUnitX kennt keine Zeitgrenze je Test, und die Test-EXE schreibt ihren Bericht erst am Ende: Ein Test, der hängt (Endlosschleife, Warten auf ein Ereignis, Deadlock), hielt bisher den ganzen Lauf bis zur Grenze von zehn Minuten fest und nahm alle Ergebnisse mit. Atlas liest dafür die Seitendatei des Atlas-Loggers (`tests.log`, siehe „Protokoll je Test“), während der Lauf geht.
- Voraussetzung ist der Atlas-Logger im Testprojekt in der aktuellen Fassung (`Setup\Vorlagen\Atlas.Testing.Log.pas` erneuern, Protokollformat 2 oder neuer): Er schreibt Marken um jeden Test, um Setup und TearDown der Fixture und die Ergebnisse jedes beendeten Tests sofort in die Seitendatei. Ohne Logger oder mit altem Format bleibt es bei der Grenze des ganzen Laufs; Atlas weist darauf hin, wenn Ergebnisse dadurch verloren gehen.
- Ist derselbe Test länger offen als `tests.testTimeoutSec` (Vorgabe 60 Sekunden, 0 = aus), beendet Atlas die Testanwendung. Die Ergebnisse aller Tests, die vorher fertig waren, bleiben erhalten (Teilbericht aus der Seitendatei); die Meldungsansicht nennt den Test und die Sekunden („Tests: Rechnung.Tests.TRechnungTests.Summe hängt seit 61 s (Zeitgrenze je Test), Testanwendung beendet.“). Hängt das Setup bzw. TearDown einer Fixture, steht die Fixture da, und hängt es, bevor ein Test begann, ebenfalls.
- Das Fenster *Atlas-Tests* zeigt den Test (bzw. die Fixture) mit violettem Punkt und „· hängt seit 61 s“, kein rotes „fehlgeschlagen“: Er hat kein Ergebnis, die Anwendung wurde beendet. In der Statuszeile steht der erste Hänger („… · TRechnungTests.Summe hängt seit 61 s, abgebrochen“); der Filter *Fehlgeschlagen* zeigt ihn mit. Ein Lauf mit Hänger gilt als schiefgegangen: Serien halten an, das Fenster öffnet sich bei `tests.window.openOnFailure`, „Tests beim Speichern“ meldet ihn wie jeden Fehler.
- Im Kontextmenü des Baums: *Rest ohne den hängenden Test ausführen* führt alle anderen Tests aus, ohne den hängenden (auch bei mehreren Hängern und bei Tausenden Fixtures, die Namensliste passt immer in die Befehlszeile; steht ein Hänger in keiner Testunit des Projekts, startet Atlas nicht, weil er sonst mitliefe). Hängt dabei ein weiterer Test, kommt er zur Liste dazu. *Hängenden Test mit Debugger erneut ausführen und anhalten* startet den gewählten Hänger (sonst den ersten) im Debugger und hält die Anwendung nach der Zeitgrenze an: Der Stapel zeigt, worauf er wartet. Atlas hält nur einmal an und nur, solange der Test läuft; ein Halt (Haltepunkt, Benutzer) beginnt die Zeit neu.
- Der Hänger gilt, bis der Test wieder ein Ergebnis hat (grün oder rot in einem späteren Lauf). Bis dahin ist er auch an den verknüpften Punkten einer Issue-Checkliste rot: Der letzte Lauf ist an ihm gescheitert, auch wenn er davor grün war.
- Gilt für jeden Lauf aus Atlas: Tests ausführen, Fehlgeschlagene erneut, Serien, Testlisten, Tests beim Speichern, Testlinse. Nicht für Läufe im Debugger (dort hält der Benutzer an) und nicht für den Mutationslauf (eigene Grenze `tests.mutation.timeoutSec`).
Einstellungen: `tests.testTimeoutSec`

### Zuletzt rote Tests zuerst (#2401)
Bei einer Testsuite, die Minuten läuft, will man nach einer Reparatur nur wissen: Sind die Tests, die eben rot waren, jetzt grün? Mit `tests.failedFirst` (Vorgabe aus) führt „Alle Tests ausführen“ zuerst nur die Tests aus, die beim letzten Lauf rot waren, und danach den Rest.
- Das Ergebnis des kurzen ersten Laufs steht sofort im Fenster *Atlas-Tests* und in der Meldungsansicht („Tests: Zuletzt rote Tests: 3 jetzt grün, 1 weiter rot.“), danach läuft der Rest ohne neuen Bau („Der Rest läuft …“). Beide Läufe ergeben einen gemeinsamen Stand: Marken, Statusleiste, Zusammenfassung und Probleme zeigen das Ganze, der Verlauf für wackelnde Tests zählt jeden Test einmal.
- Der Umweg lohnt erst, wenn der letzte Lauf aller Tests mindestens 20 Sekunden gedauert hat (gemessen in dieser IDE-Sitzung); darunter läuft alles in einem Lauf, ebenso wenn kein Test rot war oder ein roter Test nicht mehr existiert (umbenannt, gelöscht).
- *Testserie oder Rest abbrechen* (Kontextmenü des Baums und Befehlspalette) beendet den zweiten Lauf; die Ergebnisse des ersten Teils bleiben, die Meldungsansicht sagt „Rest abgebrochen“.
- Im Kontextmenü des Baums schaltet der Eintrag *Zuletzt rote zuerst* (mit Häkchen) dieselbe Einstellung um. Läufe einzelner Tests, Serien, Testlisten und „Tests beim Speichern“ bleiben ein Lauf.
Einstellungen: `tests.failedFirst`

### Vergleich zum letzten Lauf (#2404)
Nach einem Lauf zählt zuerst, was sich geändert hat: Welche Tests sind neu rot, welche wieder grün? Mit `tests.runChanges` (Vorgabe an) teilt Atlas jeden Test nach einem Lauf gegen den Lauf davor ein, in dem der Test lief (auch ein Teillauf, etwa „Fehlgeschlagene erneut“ oder „Zuletzt rote zuerst“).
- *Neu rot*: war grün, ist jetzt rot. *Wieder grün*: war rot, ist jetzt grün. *Weiter rot* und *unverändert grün* ändern nichts am Ergebnis.
- Ändert sich der Rumpf des Tests (Prüfsumme wie bei „veraltet“, #1770), heißt er *geändert*, statt „neu rot“ zu behaupten, ein Test ohne früheren Lauf *neu*, ein wackelnder Test (#1773) *wackelt* – er meldet nicht ständig „neu rot“.
- Im Fenster *Atlas-Tests* steht unter den Filtern eine Kopfzeile mit Zahlen: „2 neu rot“, „5 wieder grün“, „1 weiter rot“, „40 unverändert grün“, „3 geändert“. Jede Zahl ist ein Filter wie *gescheitert*; die Filter lassen sich über „Leiste anpassen“ ausblenden. Ohne Vergleich (erster Lauf, `tests.runChanges` aus, nach einem Neustart der IDE bis zum nächsten Lauf) gibt es die Kopfzeile nicht.
- Hinter dem Test im Baum steht „· neu rot“, „· wieder grün“, „· geändert“ bzw. „· neu“; die Einzelheiten nennen die Einteilung mit dem Zeitpunkt: „Seit dem Lauf davor: neu rot, war grün um 11:02“ (am anderen Tag mit Datum). Die Testmarke im Editor hängt dasselbe an ihre Beschriftung („… · neu rot, war grün um 11:02“).
- In der Statusleiste steht hinter dem Teststand „· 2 neu rot“, wenn Tests neu rot sind; der Tooltip nennt die Zahl.
- Die Einteilung gilt je Testprojekt für die laufende IDE-Sitzung; Läufe, die nur einen Teil der Tests enthalten, ergänzen sie je Test. Grundlage ist der Verlauf der Läufe je Test (`tests.flaky.runs`, #1773), den Atlas auch mit `tests.flaky` aus führt, solange `tests.runChanges` an ist.
- `tests.runChanges` aus: keine Kopfzeile, keine Marken, kein Zusatz in Einzelheiten, Testmarke und Statusleiste.
Einstellung: `tests.runChanges`

### Fehlschläge nach Ursache gruppieren (#2402)
Bricht eine gemeinsame Hilfsroutine, werden 40 Tests in zwölf Fixtures rot, und im Baum nach Unit stehen 40 einzelne rote Zeilen. Mit `tests.groupByCause` (Vorgabe aus) zeigt das Fenster *Atlas-Tests* die Fehlschläge stattdessen je Ursache: eine Kopfzeile „38 Tests · EAccessViolation in TSymbolIndex.Lookup (Atlas.Common.Index.pas:413)“, darunter die Tests dieser Ursache als „Fixture.Methode“.
- Ursache: Ausnahmeklasse (aus dem Anfang der Meldung) und oberste eigene Stapelzeile, also die erste Zeile des Stacktraces in einer Unit des Testprojekts. Was erwartet und erhalten wurde, fließt nicht ein: Assert-Fehlschläge an verschiedenen Zeilen bleiben getrennt, an derselben Zeile (gemeinsame Hilfsroutine) gehören sie zusammen.
- Ohne eigene Stapelzeile (kein Stack-Anbieter im Testprojekt) gilt die Meldung, bereinigt um Zahlen, Adressen, Pfade und Namen in Anführungszeichen: „Erwartet 3, erhalten 4“ und „Erwartet 5, erhalten 6“ sind eine Ursache. Die Kopfzeile nennt dann nur die Meldung ohne Stelle.
- Die Ursachen stehen mit den meisten Tests zuerst. Filter und Suche gelten für die Tests; eine Ursache ohne sichtbaren Test hat keine Kopfzeile. Auswahl, Einzelheiten und Ausführen wirken wie sonst: Eine Kopfzeile gewählt führt alle Tests der Ursache aus, die Einzelheiten zeigen den ersten, Doppelklick springt an die Stelle der Kopfzeile (ohne Stapelzeile an den ersten Test).
- Ohne Lauf, ohne Fehlschlag oder mit `tests.groupByCause` aus zeigt das Fenster wie bisher den Baum nach Unit. Im Kontextmenü des Baums schaltet der Eintrag *Nach Ursache gruppieren* (mit Häkchen) dieselbe Einstellung um; sie bleibt erhalten.
Einstellung: `tests.groupByCause`

### Langsamer gewordene Tests (#2398)
Die Laufzeitanzeige (#1772) kennt nur die feste Schwelle `tests.slowMs`. Ein Test, der von 40 ms auf 400 ms springt, bleibt darunter und fällt niemandem auf, obwohl das oft der erste Hinweis auf eine versehentlich quadratische Schleife oder einen fehlenden Cache ist. Mit `tests.slowdown` (Vorgabe an) vergleicht Atlas die Dauer jedes Tests mit seiner eigenen Vorgeschichte.
- Der Verlauf der Läufe je Test (`tests.flaky.runs`, #1773) hält jetzt auch die Dauer in Millisekunden (bei einem Test mit `[TestCase]` alle Fälle zusammen) und die Konfiguration des Laufs („Debug|Win32“). Die Verlaufsdatei hat damit das Format 2; ältere Dateien (Format 1) werden weiter gelesen, ihre Dauer ist unbekannt.
- Verglichen wird der letzte Lauf mit dem **Median** der Läufe davor, die dieselbe Prüfsumme des Rumpfs (wie „veraltet“, #1770) und dieselbe Konfiguration haben, bestanden und mit bekannter Dauer sind. Ein geänderter Rumpf oder ein Wechsel zwischen Debug und Release beginnt von vorn; rote Läufe zählen nicht, ebenso wenig ein roter letzter Lauf.
- „Langsamer geworden“ gilt erst ab drei Läufen mit gleicher Prüfsumme und Konfiguration (der letzte eingeschlossen), wenn die Dauer den Median um mindestens `tests.slowdown.factor` (Vorgabe 3) übersteigt **und** um mindestens `tests.slowdown.minMs` (Vorgabe 50 ms) länger ist. Der Mindestabstand verhindert Meldungen bei sehr kurzen Tests.
- Die Marke „3,1× langsamer“ steht an der Testmarke im Editor („Test ausführen · bestanden · 412 ms · 3,1× langsamer“), im Testbaum hinter dem Test („Teilt · 412 ms · 3,1× langsamer“) und in der Liste *Langsamste Tests zeigen*.
- Die Liste *Langsamste Tests* hat dafür die Spalten *vorher (Median)* und *Verlauf* (kleine Balkenreihe der letzten Läufe, der letzte rechts, dahinter die Marke) und das Kontrollkästchen *Nur langsamer gewordene (n)*. Die Spalten gelten je Test; die Fälle eines `[TestCase]` stehen ohne Vergleich, weil der Verlauf je Methode geführt wird.
- „Langsamer“ ist kein Fehlschlag: Stand, Zähler, Farbe und Filter bleiben, wie sie sind.
- Der Verlauf wird mit `tests.slowdown` auch dann geschrieben, wenn `tests.flaky` und `tests.runChanges` aus sind. Mit `tests.slowdown` aus gibt es keine Marke und keine Spalten.
Einstellungen: `tests.slowdown`, `tests.slowdown.factor`, `tests.slowdown.minMs`

### Zeit für Setup, Test und TearDown getrennt (#2619)
Die Dauer, die DUnitX je Test meldet, verbirgt, wo die Zeit bleibt: Oft ist nicht der Test langsam, sondern `[Setup]`, das vor jedem Test der Fixture wieder läuft (Index aufbauen, Dateien anlegen), oder `[SetupFixture]`, das einmal läuft und in keiner Testdauer auftaucht. Atlas weist die Zeit deshalb getrennt aus.
- Voraussetzung ist der Atlas-Logger im Testprojekt mit **Protokollformat 3** (`Setup\Vorlagen\Atlas.Testing.Log.pas` erneuern, siehe „Protokoll je Test“, `tests.log` an): Er schreibt eigene Marken für das Setup und das TearDown jedes Tests (mit dem Namen des Tests, auch bei einem Test in einem eigenen Thread) und trennt SetupFixture und TearDownFixture, die sich im Format 2 eine Marke teilten. Die Seitendatei wird dadurch um zwei Zeilenpaare je Test länger.
- **Fenster „Atlas-Tests“, Einzelheiten:** Bei einer Fixture stehen SetupFixture, Setup, Test, TearDown und TearDownFixture (Setup, Test und TearDown als Summe aller Tests, dazu die Zahl der Tests); bei einem Test (bei `[TestCase]` die Summe seiner Fälle) „Zeiten: Setup 12 ms · Test 3 ms · TearDown 1 ms“. „Test“ ist die Zeit des Tests ohne sein Setup und TearDown, soweit DUnitX sie innerhalb des Tests aufruft; liegen sie davor oder dahinter, zieht Atlas nichts ab.
- **Hinweis:** Macht Setup oder TearDown mehr als die Hälfte der Zeit einer Fixture mit mehreren Tests aus, steht dahinter „Hinweis: Setup ist 92 % der Zeit dieser Fixture. Läuft dasselbe für jeden Test, gehört es nach [SetupFixture].“ (bzw. TearDown und `[TearDownFixture]`). Ab 100 ms Fixture-Zeit; darunter ist „Setup ist der größte Teil“ bei null Millisekunden je Test kein Befund. Genau die Hälfte reicht nicht.
- **Liste *Langsamste Tests zeigen*:** Mit Format 3 hat sie zusätzlich die Spalten *Setup*, *Ausführung* und *TearDown* je Test (aus den Läufen dieser Sitzung). „Langsam“ (`tests.slowMs`) bleibt an der gemeldeten Dauer des Tests.
- Ohne Seitendatei (`tests.log` aus) bleibt es bei der Gesamtzeit wie bisher. Mit einer älteren Vorlage (Format 1 oder 2) steht in den Einzelheiten der Hinweis, die Vorlage zu erneuern; Atlas rechnet dann nichts auseinander.

### Verursacher eines reihenfolgeabhängigen Fehlschlags suchen (#2400)

Ein Test ist allein grün und im Gesamtlauf rot, weil ein Test davor Zustand hinterlässt (eine Unit-Variable, ein Singleton, eine Datei). Von Hand heißt das: Tests ausschließen, neu starten, wieder ausschließen. Atlas halbiert die Vorgänger selbst.

- **Aufruf:** *Verursacher des Fehlschlags suchen …* in der Befehlspalette (für den Test bzw. die Fixture am Cursor), im Atlas-Untermenü des Editors und im Kontextmenü des Baums im Fenster *Atlas-Tests* (für die gewählten Tests). Zieltest ist der erste der Tests, der in einem der letzten fünf Läufe dieser Sitzung rot war; seine Vorgänger sind die Tests vor ihm in dem Lauf, in dem die meisten vor ihm liefen (bei Gleichstand der jüngste). Mit `tests.failedFirst` (#2401) zählen die zwei Teile eines Gesamtlaufs als zwei Läufe; für die Suche taugt der mit den meisten Vorgängern, am besten ein Lauf aller Tests in der Reihenfolge der IDE. Ohne gemerkten roten Lauf sagt Atlas, dass erst die Tests laufen müssen.
- **Die Reihenfolge muss nicht erzwungen werden:** DUnitX führt jede Teilmenge in derselben festen Reihenfolge aus (Fixtures nach Namen, Tests in der Reihenfolge der Deklaration). Jeder Lauf nennt darum nur eine Menge von Vorgängern und den Zieltest; nur dessen Ergebnis zählt.
- **Vorprüfung:** Der Zieltest allein muss grün sein (sonst hängt der Fehlschlag nicht von der Reihenfolge ab: „auch allein rot“) und mit allen Vorgängern rot („bleibt grün“ heißt: Der Fehlschlag hängt von Dateien, der Uhrzeit oder dem Zufall ab). Ist die Reihenfolge im Bericht nicht die des Laufs (DUnitX schreibt ihn fixtureweise), nimmt Atlas einmal die Tests nach dem Zieltest dazu und sagt es.
- **Halbieren:** Ist die erste Hälfte der Kandidaten mit dem Zieltest rot, bleibt sie, sonst gilt die zweite als Hälfte des einen Verursachers, ohne sie zu laufen. Das sind etwa log₂ N Läufe (bei 2 000 Vorgängern 11) und eine Gegenprobe, die den einen übrigen Test bestätigt. Fällt sie grün aus, wirken mehrere Tests zusammen: Atlas sucht dann die **kleinste Gruppe** (Teilmengen und ihre Ergänzungen, immer feiner, mit allen bisherigen Ergebnissen; das braucht mehr Läufe) und bestätigt sie mit einem weiteren Lauf. Besteht die Gruppe die Gegenprobe nicht, gilt die Suche als nicht stabil.
- **Wiederholung:** `tests.bisect.repeats` (1 bis 3, Vorgabe 1) führt jeden Schritt bis zu so oft aus; ein Schritt ist rot, sobald ein Lauf rot war. So findet die Suche auch einen Verursacher, der nur manchmal wirkt.
- **Im Hintergrund und ohne Spuren:** Die Läufe gehen über den Prozessläufer, nur der erste baut. Sie ändern weder Ergebnisse, Verlauf, Vergleich, Probleme noch Meldungen; ein Lauf mit Teilmenge der Tests soll diese Stände nicht verfälschen. Je Lauf steht eine Zeile in der Meldungsansicht („Lauf 4 von etwa 13: 128 Tests davor und der Zieltest …“). *Testserie oder Rest abbrechen* (Palette, Kontextmenü des Fensters) beendet die Suche sofort; sie hinterlässt nichts außer einer Zeile. Endet ein Lauf ohne Bericht (Build abgelehnt, Zeitgrenze, hängender Test), endet auch die Suche mit dem Grund.
- **Ergebnis:** Eine Zeile („Verursacher gefunden: … wird rot, wenn … vorher läuft (11 Läufe, 3:40 min)“) und ein Fenster mit den Verursachern: *Zum Verursacher* springt zum Methodenkopf des gewählten, *Beide Tests im Debugger* startet den Zieltest und die Verursacher in einem Lauf (Haltepunkt am Anfang des Zieltests, wie bei *Test im Debugger*; Testnamen mit Komma gehen dort nicht).
- **Lange Listen:** Namen mit Komma und Listen über 24 000 Zeichen gibt Atlas der Test-EXE über `--runlist:<Datei>` (ein Name je Zeile, eine Datei neben dem Bericht, die nach dem Lauf verschwindet); sonst liefe die EXE mit allen Tests.

Einstellungen: `tests.bisect`, `tests.bisect.repeats`

### Verursachenden Commit eines roten Tests suchen (#3932)

Ein Test war beim letzten Release grün und ist jetzt rot. Atlas halbiert die Commits dazwischen wie `git bisect`, ohne die geöffneten Dateien anzufassen.

- **Aufruf:** *Verursachenden Commit suchen* in der Befehlspalette und im Atlas-Untermenü des Editors (für den Test bzw. die Fixture am Cursor) und im Kontextmenü des Baums im Fenster *Atlas-Tests* (für die gewählten Tests). Gesucht wird zum ersten der Tests, der in dieser Sitzung rot war; ohne roten Lauf in dieser Sitzung zum gewählten, wenn es nur einer ist. Ein Dialog davor kommt nicht: Guter Stand ist das letzte Tag vor `HEAD`.
- **Ablauf:** Die Suche läuft in einem eigenen Serverprozess und in einer eigenen Arbeitskopie im temporären Verzeichnis. Sie baut je Stand das Testprojekt, immer nur einen auf einmal, und führt nur diesen Test aus. Ohne Kommandozeilen-Compiler (Community, Starter) baut die laufende IDE; sie öffnet das Projekt der Arbeitskopie dafür kurz.
- **Fortschritt:** „Schritt 3 von etwa 5 · 4 min“ steht in der Statusleiste und unten im Fenster *Atlas-Tests*, je Schritt eine Zeile in der Meldungsansicht.
- **Abbrechen:** Rechtsklick auf das Statusfeld oder *Testserie oder Rest abbrechen* im Kontextmenü des Fensters bzw. in der Palette. Bau und Testlauf enden, die Arbeitskopie verschwindet. Baut gerade die IDE, endet die Suche nach diesem Bau. Wer darauf nicht warten will, wählt am Statusfeld *Nicht auf das Aufräumen warten*; der Server räumt dann im Hintergrund auf.
- **Ergebnis:** Ein Fenster nennt Commit, Titel und PR, die im Aufrufpfad des Tests geänderten Symbole (oder den Grund, warum sie fehlen) und je Schritt Commit und Ergebnis. *Zum Commit* zeigt die geänderten Dateien des Commits im Fenster *Atlas-Ergebnisse* (Doppelklick öffnet die Stelle), *Vergleich* die Unterschiede zum Commit davor (die ersten 100 Dateien).
- **Ohne Fund:** War der Test auf dem guten Stand schon rot oder lässt sich dieser nicht bauen, bietet das Fenster *Guten Stand wählen …* an (Tag, Branch oder Commit). Ist der Test auf `HEAD` grün, liegt es an nicht eingecheckten Änderungen; dafür gibt es die Suche darunter. Bleiben nur nicht baubare Stände übrig, nennt das Fenster den Bereich.

Einstellung: `tests.breakingCommit`

### Ursache unter den eigenen Änderungen suchen (#4003)

Nach einem Umbau an vielen Stellen ist ein Test rot. Atlas nimmt in einer Kopie Änderungsblöcke zurück, bis nur noch die Ursache übrig ist.

- **Aufruf:** *Ursache unter meinen Änderungen suchen* an denselben Stellen wie die Suche nach dem Commit. Verglichen wird mit `HEAD`; es zählt der gespeicherte Stand der Dateien.
- **Ablauf:** Blöcke, die nur zusammen übersetzen (Deklaration und Aufruf), nimmt die Suche nur zusammen zurück. Zuerst kommen die Blöcke, die der Test erreicht. Eine Auswahl, die nicht übersetzt, zählt als unbestimmt. Die eigenen Dateien bleiben unberührt.
- **Fortschritt und Abbrechen** wie bei der Suche nach dem Commit.
- **Ergebnis:** Das Fenster zeigt je Block Datei, Zeile und Änderung, bei Formularen und Projektdateien je geänderter Stelle. Haben sich in einer Datei auch Kodierung, BOM oder Zeilenenden geändert, prüft Atlas sie wie einen eigenen Block und nennt sie mit altem und neuem Format, wenn sie die Ursache sind. Geht das nicht für sich allein, etwa weil der neue Text nicht in die alte Kodierung passt, sagt Atlas, dass auch sie die Ursache sein können. Bleibt der Test nach dem Beheben rot, gibt es eine weitere, unabhängige Ursache; dann noch einmal suchen. *Vergleichen* zeigt vorher und nachher. *Block zurücknehmen* zeigt zuerst eine Vorschau, setzt den Block im Editor zurück und lässt sich mit *Letzte Atlas-Änderung zurücknehmen* wiederherstellen. Hat sich die Datei seit der Suche geändert, bleibt sie stehen und Atlas sagt es. Neue, gelöschte und als Ganzes geänderte Dateien (etwa Ressourcen) sowie Kodierung, BOM und Zeilenenden nimmt Atlas nicht zurück; sie lassen sich nur vergleichen. Kodierung und Zeilenenden stellt die Zeile *Datei* im Atlas-Statusfeld um.
- **Ohne eindeutige Ursache:** Ist der Test schon auf `HEAD` rot, bietet das Fenster *Guten Stand wählen …* an. Endet die Suche an der Grenze von 30 Läufen, nennt sie die Blöcke, auf die sie die Ursache bis dahin eingegrenzt hat; nach dem Abbrechen stehen sie in der Meldungsansicht.

Beide Suchen brauchen Git und liefern dasselbe Ergebnis wie die MCP-Werkzeuge `find_breaking_commit` und `find_breaking_change`.

Einstellung: `tests.breakingChange`

### Debuggen bis zum Fehlschlag (#2403)

*Test debuggen* hält an der ersten Anweisung der Methode. Bei einem `[TestCase]` mit zwölf Fällen oder einem Test mit 30 Asserts steppt man sich bis zu einer Stelle, die Atlas aus dem Bericht schon kennt. *Debuggen bis zum Fehlschlag* hält gleich dort.

- **Wo:** An der Testmarke eines roten Tests steht neben *Debuggen* der Knopf *Debuggen bis zum Fehlschlag (Zeile 20)*, im Kontextmenü des Baums im Fenster *Atlas-Tests* der gleiche Eintrag für den gewählten roten Test bzw. Fall (nur ein Knoten). Bei einer Methode mit `[TestCase]` gilt der erste rote Fall. Beides folgt *Test debuggen* (`tests.debug`).
- **Zielzeile:** Bei einem Fehlschlag die Assert-Zeile (wie die Wellenlinie, #1771: Stacktrace des Berichts, sonst der Assert, der zu „erwartet/erhalten“ passt). Bricht der Test mit einer Ausnahme ab, ist es die **oberste eigene Stapelzeile**, auch in einer anderen Unit des Testprojekts (der Haltepunkt liegt dann in deren Datei; Zeilen in DUnitX und RTL zählen nicht).
- **Nur dieser Test:** Atlas startet nur den roten Test bzw. Fall (`--run` mit seinem Namen) im Debugger und setzt einen einmaligen Haltepunkt auf die Zielzeile. Dieser Haltepunkt gilt unabhängig von `debug.testBreakAtStart`, steht dort schon einer des Benutzers, bleibt der unberührt. Atlas entfernt seinen Haltepunkt nach dem ersten Halt, am Ende des Laufs und beim Abbruch (Programm beenden, IDE entladen).
- **Läuft die Zeile mehrmals** (Schleife), hält der Haltepunkt beim ersten Mal; einen Durchlaufzähler setzt Atlas nicht.
- **Veraltet:** Wurde der Test seit dem Lauf geändert (#1770), stimmt die Zeile nicht mehr. Der Knopf heißt dann ohne Zeile *Debuggen bis zum Fehlschlag*, Atlas hält an der ersten Anweisung und sagt es in der Meldungsansicht. Dasselbe gilt, wenn der Bericht keine Zeile nennt und der Rumpf mehrere Asserts hat. Steht der Test nicht mehr in der Unit oder ist nicht mehr rot, sagt Atlas es und startet nichts.

Einstellungen: `tests.debug` (Knopf und Eintrag), `debug.testBreakAtStart` (gilt hierfür nicht)

### Lecks je Test (#1774)

- Mit Leckmonitor im Testprojekt (`DUnitX.MemoryLeakMonitor.FastMM4` bzw. `FastMM5`) meldet DUnitX einen Test, der Speicher nicht freigibt, als Fehlschlag („40 bytes were leaked in the test method“). Atlas zeigt ihn als bestanden mit Leck: Die Marke wird gelb, „Test ausführen · bestanden · Leck: 40 Bytes“.
- In *Atlas-Probleme* steht am Methodenkopf eine Warnung „Test TKontoTests.Bucht gibt Speicher nicht frei: 40 Bytes (Leck)“, Quelle DUnitX.
- Die Meldungsansicht nennt nach dem Lauf, wie viele Tests mit Leck bestanden und wie viele Bytes zusammen nicht freigegeben wurden.
- Ein Leck in Setup oder TearDown zählt beim Test, in dem es auftrat.
- Lecks am Programmende, die keinem Test gehören (Objekte, die das Testprogramm erst beim Beenden als nicht freigegeben meldet), nennt die Meldungsansicht in einer Zeile: „Tests: Lecks am Programmende, keinem Test zuzuordnen: 3 Blöcke (TStringList x 2, TKonto x 1).“ Gelesen wird der Bericht von FastMM (`<Programm>_MemoryManager_EventLog.txt` neben der EXE, wenn der Lauf ihn geschrieben hat), sonst die Ausgabe des Programms.
- Fehlt dem Testprogramm der Leckmonitor, meldet die Regel `dunitx-leak-monitor` einen Hinweis am Eintrag `DUnitX.TestFramework` der .dpr. Die Korrektur trägt `DUnitX.MemoryLeakMonitor.FastMM4` ein (er arbeitet auch mit dem Speichermanager der RTL, ohne `FastMM4.pas`), bei FastMM5 `DUnitX.MemoryLeakMonitor.FastMM5`. Den Speichermanager selbst richtet „Leckprüfung einrichten …“ ein.
- `tests.leaks` aus: Das Ergebnis bleibt, wie DUnitX es meldet (Fehlschlag, rot), die Zeile zu Lecks am Programmende entfällt.

Einstellung: `tests.leaks`

### Ordner neuer Testunits (#274, #2800)

- Neue Testunits (*DUnitX-Testunit anlegen*, Testfall aus der Unit) legt Atlas in `testUnits.folder` an; leer: im Ordner des Testprojekts.
- `{path}` im Ordner spiegelt den Aufbau des Hauptprojekts: Mit `testUnits.folder` = `Tests/{path}` und `testUnits.sourceRoot` = `Source` wird aus `Source/Core/Foo.pas` die Testunit `Tests/Core/Foo.Tests.pas`. Fehlende Ordner legt Atlas an, `.dpr` und `.dproj` bekommen den Pfad.
- `{namespace}` setzt den Namensraum der Unit als Ordner ein (`Atlas.Core.Net.Http` → `Atlas/Core/Net`).
- Mehrere Quellordner mit `;` trennen, der längste passende gilt; Units außerhalb landen direkt im Basisordner. Ohne Platzhalter bleibt alles wie bisher.

Einstellungen: `testUnits.folder`, `testUnits.sourceRoot`

### Testfall aus der Unit anlegen (#1226)

Aufruf: Code-Aktion (Alt+Enter) an einer Methode oder Routine, im Rumpf oder an der Deklaration; im Rumpf auch `/test`.

- Atlas findet die Testunit (Muster `testUnits.pattern`) und trägt einen Entwurf der Testmethode in die Testklasse ein, die getestete Unit kommt ins uses.
- Der Entwurf bereitet je Parameter eine Variable mit Platzhalter vor (`0`, `''`, `False`, `nil`, `Default(T)`), ruft die Methode über das Objekt der Testklasse (ein Feld vom Typ der Klasse), über die Klasse (Klassenmethoden) oder über ein lokales Objekt mit `try … finally` auf und prüft Ergebnis und `var`/`out`-Parameter mit Platzhaltern passend zum Typ (`Assert.AreEqual`, mit Toleranz bei Gleitkomma, `Assert.IsTrue`, `Assert.IsNotNull`).
- Ein `Assert.Fail` am Ende hält den Entwurf rot, bis die erwarteten Werte stimmen.
- Fehlt die Testunit, legt Atlas sie wie *DUnitX-Testunit anlegen* an (Fixture, Setup/TearDown, Eintrag in `.dpr` und `.dproj`) und setzt den Entwurf an die Stelle des leeren Tests.
- Private, geschützte und nur im implementation-Teil deklarierte Routinen sind von der Testunit aus nicht aufrufbar; für sie entsteht nur der Test mit `Assert.Fail`.

### Test aus dem Debug-Halt anlegen (#1873)

Aufruf: Knopf *Test daraus anlegen …* in der Exception-Leiste, Kontextmenü des Editors › Atlas › Tests beim Debuggen oder Befehlspalette (*Test aus dem Debug-Halt anlegen …*). Einstellungen unter Debuggen: `tests.fromDebugStop` (Vorgabe an), `tests.fromDebugStop.fields` (an), `tests.fromDebugStop.properties` (aus), `tests.fromDebugStop.maxArray` (20).

- Atlas nimmt den Rahmen des Halts: bei einer Exception in RTL oder VCL den ersten Rahmen in eigenem Code, sonst den obersten mit Quelltext.
- Steht der Rahmen oben, wertet der Debugger die Parameter und die Felder der Klasse aus (`Self.FEinheit`), ohne Nebenwirkungen; Getter nur mit `tests.fromDebugStop.properties`. In einem tieferen Rahmen kommen die Parameter aus der Kopfzeile des Aufrufstacks.
- Aus den Texten des Debuggers werden Delphi-Literale: Zahlen (Dezimalkomma wird Punkt), Strings mit `''` und `#nn`, Boolean, Aufzählungswerte, Mengen und dynamische Arrays bis `tests.fromDebugStop.maxArray` Elemente. Objekte, Zeiger, Interfaces, Records und alles Unklare rät Atlas nicht: Der Test bekommt dort ein TODO.
- Der Dialog zeigt die Werte zum Abwählen (abgewählte bleiben Platzhalter; private Felder und Objekte sind abgewählt), die Art (*Soll funktionieren* bzw. *Soll EConvertError werfen*, wenn das Programm an einer Exception steht), bei Funktionen das erwartete Ergebnis und den Namen (`ParseMit12_5Kg`, `ParseMit12_5KgWirftConvertError`).
- *Test anlegen* trägt den Test wie *Testfall aus der Unit anlegen* in die Testunit ein (legt sie bei Bedarf samt `.dpr`/`.dproj` an), mit einer Kommentarzeile „Aus Debug-Halt 2026-11-13 10:42, EConvertError“; eine Exception prüft `Assert.WillRaise`. Ohne erwartetes Ergebnis bleibt der Test mit `Assert.Fail` rot. Alles ist ein Rückgängig-Schritt, danach springt Atlas zum Test.
- Ohne das Modul Debugger fehlen Knopf und Befehl.

### Schnellbefehle für Tests und Fehlersuche (#305)

Aufruf: Befehl in eine leere Zeile schreiben und Enter drücken.

- `/mock IKundenRepo` auf Unit-Ebene legt `TKundenRepoMock = class(TInterfacedObject, IKundenRepo)` mit allen Methoden des Interfaces an (auch geerbten): Jede Methode zählt ihre Aufrufe (`LadenCalls`), Funktionen liefern ein einstellbares Feld (`LadenResult`). In einer Routine einer Unit, die `Delphi.Mocks` verwendet, entsteht stattdessen eine lokale Variable `TMock<IKundenRepo>` samt `Create`.
- `/testcase 'a', 2, True` über einer Testmethode schreibt `[TestCase('Fall1', 'a,2,True')]`, fortlaufend nummeriert; enthält ein Wert ein Komma, trennt `;`. Die Zahl der Werte muss zu den Parametern der Methode darunter passen.
- `/dump` in einer Routine gibt alle Parameter und lokalen Variablen einfacher Typen in einer Zeile aus (`OutputDebugString` bzw. die Routine aus `slashCommands.logCall`).
- `/assert` unter einer Zuweisung prüft die zugewiesene Variable passend zum Typ (`Assigned`, nicht leer, nicht negativ, `True`); in Testunits mit `Assert.IsNotNull`, `Assert.AreNotEqual` und `Assert.IsTrue` aus DUnitX.

### Betroffene Tests ausführen (#1353)

Aufruf: *Atlas*-Menü, Befehlspalette.

- Atlas vergleicht die Arbeitskopie mit der Basis (Git: Merge-Base mit `main`, SVN: `BASE`, nicht eingecheckte Änderungen zählen mit).
- Es bestimmt die geänderten Routinen, Typen und Konstanten:
  - Änderungen im interface zählen für das Symbol
  - uses und initialization für die ganze Unit
  - `.dfm` für die Formularklasse
  - `.inc` für die einbindenden Units
  - Kommentare nicht
- Es verfolgt ihre Auswirkungen bis zur Tiefe und führt nur die DUnitX-Tests aus, die sie erreichen; jeder mit Grund in der Meldungsansicht.
- Sind mehr als 80 % einer Fixture betroffen, läuft die ganze.
- Auf Wunsch bietet ein Git-Hook die Tests vor jedem Commit an.
- Dieselbe Auswahl gibt es auf der Kommandozeile (`--affected-tests`) und für Claude Code (`get_affected_tests`).

Einstellungen: `tests.affected`, `tests.affectedDepth`, `tests.affectedBeforeCommit`

<a id="window-atlasselftest"></a>
### Fenster „Atlas-Selbsttest“ (#3638)

Aufruf: *Atlas › Selbsttest* oder Befehlspalette. Das Fenster lässt sich andocken und kommt mit dem Desktop wieder. Es spielt Szenarien ab, die beschreiben, was ein Mensch in der IDE tun und sehen würde: Datei öffnen, Cursor setzen, Taste drücken, Befehl ausführen, prüfen, was Atlas zeigt. Gedacht für Atlas-Entwicklung und für Teams, die ihr Plugin gegen die echte IDE prüfen. Das Modul gehört zum Testprofil und ist im Standardumfang nicht enthalten.

- Die Szenarien liegen als `*.json` unter `Tests\Ide\Scenarios` neben der Projektgruppe (bis drei Ebenen darüber; der Ordner lässt sich mit der Umgebungsvariable `ATLAS_SELFTEST_FOLDER` vorgeben). Die Auswahlliste *Szenariensatz* wählt einen Satz; der Baum zeigt Bereich › Szenario mit der Dauer in Millisekunden.
- Je Zeile ein Punkt mit dem Stand: grün bestanden, rot fehlgeschlagen, gelb ungültig, grau nicht gelaufen, Hand für Szenarien, die von Hand zu prüfen sind. Unten steht zum gewählten Szenario der Schritt, der gescheitert ist, mit Prüfpunkt, erwartetem und erhaltenem Wert und, wenn eine Ausnahme im Protokoll stand, dem Auszug aus `atlas.log`.
- *Alle ausführen*, *Fehlgeschlagene ausführen* und *Ausgewählte ausführen* (Strg+R) starten den Ablauf, *Anhalten* bricht ihn nach dem laufenden Schritt ab. *Nur fehlgeschlagene* und das Suchfeld filtern sofort. Ist Atlas noch nicht bereit (Server startet, Index wird aufgebaut), wartet der Lauf und die Statuszeile nennt den Grund.
- Ein Szenario scheitert, wenn ein Schritt scheitert, ein Prüfpunkt einen anderen Wert liefert oder nicht rechtzeitig bereit ist, das Zeitbudget überschritten wird oder im `atlas.log` während des Szenarios eine Ausnahme steht. Eine Ausnahme in einem Szenario bricht nur dieses ab.
- *Bericht speichern …* schreibt das Ergebnis als JSON; ohne Handarbeit entsteht dieselbe Datei unter `%LOCALAPPDATA%\Atlas\selftest\<Zeitstempel>.json`.
- Tastendrücke gehen als echte Tastatureingabe an das Editorfenster der IDE; dazu muss die IDE im Vordergrund sein, sonst scheitert der Schritt mit einer Meldung.

Mehr zu Szenarien, Prüfpunkten und dem Bericht: [docs/Selbsttest.md](../../Selbsttest.md).

## Debuggen

### Starten und Schritte

- **Startprofile** für Parameter, Arbeitsordner, Umgebung, Host-Anwendung und [Logdateien](#ereignisprotokoll) (`logFiles`)

#### Gezielt hineinspringen (Strg+Alt+F7)

- Bei `Speichere(Kunde.Name, Format(…))` zeigt Atlas im angehaltenen Programm die Aufrufe der Zeile in Ausführungsreihenfolge (`1 TKunde.GetName (Getter)`, `2 Format`, `3 Speichere`).
- Es springt mit Ziffer oder Enter direkt in den gewählten, ohne durch die anderen zu gehen.
- virtuelle Aufrufe nach dem Laufzeittyp
- ohne Quelltext oder Debug-DCUs ausgegraut
- ein einziger Aufruf wie F7

Einstellungen: `debug.stepIntoTarget`

#### Beim nächsten Ereignis anhalten

Aufruf: Menü Start und Befehlspalette. „Welcher Code läuft, wenn ich hier klicke?“

- Ereignisarten wählen (Maus, Tastatur, Timer, Fenster, Datenbank, Aktionen, Sonstige), auf Wunsch ein Formular oder nur die sichtbaren.
- Atlas setzt vorübergehende Haltepunkte auf alle passenden Handler aus den Formularen und aus Zuweisungen im Code (`Btn.OnClick := …`).
- Es hält im nächsten, der läuft, entfernt alle wieder und zeigt `Angehalten: btnOk.OnClick → TfrmKunde.btnSpeichernClick` (geteilte Handler über `Sender.Name`).
- „Weiter beobachten“ setzt sie erneut.
- Häufige Ereignisse (`OnPaint`, `OnMouseMove`, `OnUpdate`, Timer unter 100 ms) nur auf ausdrückliche Wahl (`debug.breakOnNextEvent.excluded`).

Einstellungen: `debug.breakOnNextEvent`

#### Anhalten bei Datenzugriff

Aufruf: Menü Start und Befehlspalette, vor dem Start oder während des Laufs. „Wo schreibt das Programm in die Tabelle Kunden?“

- Atlas sucht im Projekt die Aufrufe von `Open`, `ExecSQL`, `Execute` (FireDAC, dbExpress, ADO, Zeos) und `Get`, `Post`, `Put`, `Delete` (`THTTPClient`, `TNetHTTPClient`, `TIdHTTP`, `TRESTRequest.Execute`), auch auf Nachfahren, und setzt dort vorübergehende Haltepunkte (Gruppe `Atlas.Datenzugriff`).
- Im Dialog: SQL und/oder HTTP, je ein Muster mit `*` (`*FROM Kunden WHERE*`, `POST */api/auftrag*`, leer = jeder Zugriff), Groß-/Kleinschreibung, anhalten oder nur protokollieren.
- Beim Halt wertet Atlas SQL-Text und Parameter bzw. Methode und URL aus; passt das Muster nicht, läuft das Programm still weiter.
- Die Leiste zeigt Stelle und Text: „Weiter beobachten“, „Nur protokollieren“ (Zeilen `[SQL] Kunde.pas:43 · …` in den Meldungen), „Beenden“ (Haltepunkte entfernen).
- Eigene Klassen in `debug.dataBreaks.classes` mit `=sql` oder `=http` (`TMeineAbfrage=sql`).

Einstellungen: `debug.dataBreaks`, `debug.dataBreaks.classes`

<a id="window-atlasstepfilter"></a>
#### Schrittfilter

- F7 hält nicht mehr:
  - in Gettern und Settern mit einer Anweisung
  - in trivialen Routinen (eine Zuweisung an Result oder ein Feld)
  - in Klassen-Operatoren und Konstruktoren, die nur `inherited` aufrufen
- F7 überspringt jede Routine, auf die ein Muster wie `*.Log*` oder `TBasisForm.*` passt.
- Rechtsklick auf eine Methode, „Beim Hineinspringen überspringen“ nimmt sie auf.
- Ein Haltepunkt in einer übersprungenen Routine hält trotzdem.
- Umschalt+F7 springt einmal ohne Filter hinein.
- Das andockbare Fenster „Schrittfilter“ zeigt, auf wie viele Routinen des Projekts jede Art und jedes Muster passt.

Einstellungen: `debug.stepFilters`

<a id="window-atlasmemorytimeline"></a>
#### Speicherverlauf

Aufruf: Atlas-Menü › Speicherverlauf bzw. Befehl `Atlas.DebugMemory`.

- Das Fenster „Atlas: Speicher“ zeigt während einer Debug-Sitzung privaten Speicher, Arbeitssatz, Handles, GDI- und USER-Objekte des Programms als Linie über die Zeit.
- Gemessen wird von außen im Takt (Vorgabe 1 s), das Programm hält dafür nicht an.
- Jeder Halt setzt eine Marke, eine Exception eine rote; „Marke setzen“ setzt eine eigene.
- Mit der Maus einen Bereich ziehen: Darunter steht der Zuwachs aller Werte, etwa `Privater Speicher +38,0 MB · Handles +12`. Doppelklick hebt die Wahl auf.
- „CSV kopieren“ legt den Verlauf samt Marken in die Zwischenablage, „Leeren“ beginnt neu.
- Grenze: In der 32-Bit-IDE kappt Windows Speicherwerte eines 64-Bit-Programms über 4 GB.
- Experimentell (`debug.memoryTimeline.objectCount`, Vorgabe aus): Unter der Linie steht der Bereich „Objekte zählen“. Im angehaltenen Programm durchsucht Atlas dessen Speicher nach Verweisen auf Klassen und zeigt Anzahl und Größe lebender Objekte je Klasse. Jede weitere Zählung wird mit der vorigen verglichen; Zuwächse stehen oben (`+10` bei einer Klasse, die zehnmal angelegt und nicht freigegeben wurde). Das Feld „Klasse filtern“ schränkt die Tabelle ein.
- Die Zählung hängt nicht vom Speichermanager ab und ist eine Näherung: Klassenverweise in Feldern (`TClass`) zählen mit, freigegebene Objekte fallen weg, sobald der Speichermanager ihren Anfang überschreibt (FastMM tut das).

Einstellungen: `debug.memoryTimeline`, `debug.memoryTimeline.intervalMs`, `debug.memoryTimeline.objectCount`

<a id="window-atlasconsoleoutput"></a>
#### Konsolenausgabe andocken

Experimentell, Vorgabe aus. Aufruf: Start mit F9 wie immer, Menü Start › „Ohne Debugger mit Konsolenausgabe starten“ bzw. Befehle `Atlas.ConsoleRunNoDebug` und `Atlas.ConsoleOutput`.

- Bei einem Konsolenprogramm für Win32 oder Win64 ohne Host-Anwendung erscheint statt eines eigenen Konsolenfensters die Ausgabe im andockbaren Fenster „Atlas: Konsolenausgabe“. Andere Projekte startet die IDE wie gewohnt.
- Mit Debugger startet Atlas das Programm angehalten und hängt den Debugger der IDE an. Erst wenn die IDE das Programm übernommen hat, läuft es los; Haltepunkte ab der ersten Zeile greifen. Übernimmt die IDE nicht binnen 10 s, läuft das Programm trotzdem weiter, mit Meldung.
- Fehlerausgabe (stderr) steht rot, Eingaben blau, Hinweise von Atlas grau. Eingaben gehen über das Feld unten an das Programm (Enter sendet, „Eingabe beenden“ schickt das Dateiende für `Readln`).
- Fundstellen wie `Haupt.pas(12)` oder `Src/Haupt.pas:12:5` sind unterstrichen; ein Klick öffnet die Datei an der Zeile (gesucht im Arbeitsordner, dann im Projektordner).
- Parameter, Arbeitsordner und Umgebung kommen aus den Startoptionen des Projekts, also auch aus einem aktiven Startprofil.
- Nach dem Ende bleibt die Ausgabe mit dem Exit-Code stehen. Das Fenster hält höchstens 20 000 Zeilen; ältere fallen mit Hinweis weg.
- „Beenden“ beendet das Programm, im Debugger über die IDE.

Einstellung: `debug.captureConsole`

<a id="window-atlasprofiler"></a>
#### Profiler

Experimentell. Aufruf: Atlas-Menü › Mit Profil ausführen, Profil starten/beenden bzw. Profil (Befehle `Atlas.DebugProfileRun`, `Atlas.DebugProfileToggle`, `Atlas.DebugProfile`).

- „Mit Profil ausführen“ übersetzt das aktive Projekt bei Bedarf, startet es ohne Debugger mit seinen Startoptionen und misst es.
- „Profil starten/beenden“ misst das gerade debuggte Programm bzw. beendet einen laufenden Lauf.
- Gemessen wird im Atlas-Server: In festem Abstand (Vorgabe 10 ms) nimmt er die Aufrufstapel aller Threads, ohne das Programm anzuhalten, und löst sie über die Map-Datei auf. Dafür in den Projektoptionen › Linker „Map-Datei = Detailliert“ einstellen, sonst zeigt das Profil nur Module.
- Endet das Programm, endet auch die Messung. Atlas behält die letzten fünf Läufe.
- Endet der Atlas-Server während eines Laufs geordnet (Server neu starten, Einstellungen, IDE schließen), hält er die Messung als Erstes an und schreibt den Lauf.
- Für jede Probe hält der Server einen Thread des Programms für Bruchteile einer Millisekunde an. Wird der Server genau dann hart beendet (AtlasMonitor „Server beenden“, Task-Manager, Absturz der IDE), setzt Windows diesen Thread nicht mehr fort, und das Programm wirkt eingefroren. AtlasMonitor warnt deshalb vor dem Beenden eines Servers, der gerade misst. Abhilfe: das Programm beenden und neu starten, oder ohne Neustart im Ressourcenmonitor (`resmon`) › CPU › Rechtsklick auf den Prozess › „Prozess fortsetzen“. Besser vorher „Profil starten/beenden“ wählen.
- Das Fenster „Atlas: Profil“ zeigt die Methoden nach Eigenanteil (Programm stand genau dort) mit Gesamtanteil (irgendwo im Aufrufstapel) und der heißesten Zeile. „Nur eigener Code“ fasst Bibliotheksrahmen zur aufgerufenen RTL- oder VCL-Routine zusammen, „Mit vorigem Lauf vergleichen“ zeigt die Änderung je Methode. Doppelklick oder Enter öffnet die Zeile.

Einstellungen: `debug.profiler`, `debug.profiler.intervalMs`

<a id="window-atlasbreakpoints"></a>
#### Haltepunktfenster

Das andockbare Fenster „Haltepunkte“ (Atlas-Menü, „Haltepunkte (Atlas)“) zeigt dieselben Haltepunkte wie die Liste der IDE, dazu:

- Suche über Dateiname, Methode, Bedingung und Etikett; mehrere Wörter müssen alle passen
- Filterchips „aktiv“, „mit Bedingung“, „nie getroffen“ (in dieser Sitzung) und „greift nicht“
- Trefferzahl dieser Debug-Sitzung; „Zähler zurücksetzen“ setzt sie auf 0
- Etiketten wie `Import` oder `Bug 4711`, mehrere je Haltepunkt, mit Vervollständigung der schon benutzten; sie sind persönlich und bleiben nach einem Neustart erhalten
- Gruppieren nach Etikett, Datei oder Gruppe, Gruppen auf- und zuklappbar
- mehrere Haltepunkte gemeinsam ein- und ausschalten, mit Etikett versehen oder löschen (Rückgängig mit Strg+Z)
- Spalten „Satz“ (Haltepunkt-Sätze) und „Regeln“ (Trefferbedingung, Thread-Filter, abhängig von einem anderen Haltepunkt), etwa „ab 3. Treffer · Hauptthread“
- Doppelklick springt zur Stelle, Enter öffnet die Eigenschaften der IDE
- Spalten über das Kontextmenü ein- und ausblenden, Breite und Reihenfolge merkt sich das Fenster

Einstellungen: `debug.breakpointsWindow`

#### Haltepunkte, die nicht greifen werden

Vor jedem Start einer Debug-Sitzung prüft Atlas alle aktiven Quelltext-Haltepunkte, offene Dateien mit dem Stand im Editor:

- Zeile ohne Code (Kommentar, Leerzeile, Deklaration) mit der nächsten Codezeile derselben Routine
- inaktiver Zweig der bedingten Kompilierung mit seiner Bedingung (`{$IFDEF RELEASE}`)
- Code ohne Debug-Informationen (`{$D-}` in der Unit oder in den Projektoptionen)
- Unit eines anderen Projekts der Gruppe, nicht des gestarteten

Gibt es Funde, zeigt der Dialog „Haltepunkte, die nicht greifen werden“ sie vor dem Start; Doppelklick springt zur Stelle. „Auf nächste Codezeile verschieben“ verschiebt die Haltepunkte samt Bedingung, Durchlaufzahl und Gruppe und startet, „Trotzdem starten“ startet unverändert, „Abbrechen“ startet nicht. Der Befehl „Haltepunkte prüfen“ (Menü Atlas, Befehlspalette) prüft jederzeit. Ohne Server oder ohne Antwort in 3 Sekunden startet die IDE ohne Meldung.

Einstellungen: `debug.checkBreakpoints`

#### Haltepunkte auf Methoden nach Muster

Der Befehl „Haltepunkt auf Methoden …“ (Menü Atlas, Befehlspalette, Kontextmenü des Editors unter „Debuggen“ und Kontextmenü der Haltepunktliste) setzt Haltepunkte auf alle Methoden, die zu einem Namen oder Muster passen, ohne jede einzeln zu öffnen. Das Startmuster kommt aus dem Wort am Cursor: im Kopf einer Methode `TKunde.Speichere`, auf einem Typ `TKunde.*`, auf einem Aufruf `FKunde.Speichere` der Name `Speichere`; eine einzeilige Markierung wird übernommen. Ohne Wort steht das zuletzt benutzte Muster da.

- `TKunde.Speichere`, `TKunde.*` (alle Methoden der Klasse), `*.Validiere*` (alle passenden Methoden und Routinen), `Kunde.Import.*` (ganze Unit), `IAuftrag.Pruefe` (alle Klassen, die den Interface-Member umsetzen, auch über Methodenzuordnungen)
- mit Parametertypen nur eine Überladung: `TKunde.Speichere(Integer)`
- „Überschreibungen“ nimmt die override-Methoden der Nachfahren dazu, „Überladungen“ alle Überladungen eines Namens (beide Vorgabe an)

Die Vorschau zeigt die Treffer mit Datei und Zeile zum Abwählen, Methoden ohne Quelltext grau. „Setzen“ legt die Haltepunkte am ersten ausführbaren Befehl jeder Methode an, in der Haltepunktgruppe mit dem Muster als Namen, auf Wunsch mit Bedingung oder „Nicht anhalten, nur protokollieren“. Mit „Mitwachsen“ ergänzt Atlas beim nächsten Debug-Start Haltepunkte für neue passende Methoden und nennt sie in den Meldungen. „Haltepunktgruppen der Methoden …“ schaltet die Gruppen des Projekts ein und aus oder entfernt sie samt Haltepunkten. Die Gruppen merkt sich Atlas persönlich je Projekt.

Einstellungen: `debug.methodBreakpoints`

#### Bis hier ausführen per Klick

Aufruf: Rand des Editors im angehaltenen Zustand, Kontextmenü Atlas › Debuggen, Befehlspalette. Statt den Cursor zu setzen und F4 zu drücken, genügt ein Klick neben die Zeile.

- Hält das Programm an, erscheint rechts der Zeilennummern eine schmale Spalte; an ausführbaren Zeilen zeigt sie unter dem Mauszeiger ▶ mit einem Tooltip.
- Klick auf ▶ führt bis zu dieser Zeile aus (wie F4); Strg+Klick dabei ohne Halt an anderen Haltepunkten.
- Übersprungene Haltepunkte sind nach dem nächsten Halt wieder im alten Zustand, auch wenn das Programm vorher endet. Stürzt die IDE dazwischen ab, setzt Atlas sie beim nächsten Start einer Debug-Sitzung zurück.
- Rechtsklick in den Rand: „Bis hier ausführen“, „Bis hier, Haltepunkte überspringen“ (auch Strg+F4, nur im angehaltenen Zustand) und „Einmaliger Haltepunkt“. Der einmalige Haltepunkt steht in der Gruppe `Atlas.Einmalig` und verschwindet nach dem ersten Halt; setzen lässt er sich auch ohne laufendes Programm.
- Ausführbar sind Zeilen zwischen `begin` und `end` eines Rumpfs, ohne Leer- und Kommentarzeilen und ohne Zeilen, die nur `begin`, `end`, `try`, `finally`, `except` oder `else` enthalten.

Einstellungen: `debug.runToClick`

#### Ausführungspfeil ziehen *(experimentell)*

Aufruf: Rand des Editors im angehaltenen Zustand, Kontextmenü Atlas › Debuggen › „Nächste Anweisung hier“, Befehlspalette. Eine Zeile noch einmal ausführen oder einen Block überspringen, ohne ins CPU-Fenster zu wechseln.

- Hält das Programm an, steht in einer schmalen Spalte rechts der Zeilennummern ein Pfeil an der Zeile des Ausführungspunkts.
- Den Pfeil mit der Maus auf eine andere Zeile derselben Routine ziehen: Ein Tooltip nennt die Folge, etwa „Zeilen 117–119 laufen erneut“ oder „Zeilen 121–124 werden übersprungen“. Loslassen setzt die nächste Anweisung dorthin, ohne etwas auszuführen; F7 oder F8 geht dort weiter.
- Gesperrt (der Mauszeiger zeigt ein Verbot, der Tooltip den Grund): Zeilen außerhalb der Routine, Zeilen ohne ausführbaren Code, der Kopf einer `for`-Schleife mit Zähler und Ziele in einem anderen Teil eines `try`-Blocks (`try`, `finally`, `except`) oder einer anonymen Methode.
- „Nächste Anweisung hier“ wirkt wie das Ziehen, für die Zeile der Schreibmarke bzw. des letzten Rechtsklicks in den Rand.
- Atlas setzt nur den Befehlszähler; Stack, Register und Variablen bleiben, wie sie sind. Beim ersten Mal fragt ein Hinweis nach. Unter Win32 und Win64, andere Plattformen lehnt Atlas ab.

Einstellung: `debug.dragNextStatement` (Vorgabe aus)

#### Haltepunkt nur für ein Objekt

Ein Haltepunkt in `TKunde.Speichere` hält bei 500 Kunden 500 Mal. Im angehaltenen Programm, mit der Schreibmarke auf der Zeile des Haltepunkts, bietet das Kontextmenü des Editors unter Debuggen:

- „Haltepunkt nur für dieses Objekt“: Atlas wertet `Pointer(Self)` aus und schreibt `Pointer(Self) = Pointer($0A3F1C20)` in die Bedingung. Die Adresse gilt nur in dieser Sitzung.
- „Haltepunkt nur wenn …“: Auswahl aus den Feldern von `Self` mit einfachem Wert, etwa `FNr = 4711`; die Bedingung gilt auch in späteren Sitzungen.

Eine vorhandene Bedingung bleibt erhalten und wird mit `and` verknüpft. Beides gibt es nur in Methoden, nicht in freien Routinen und Klassenmethoden. Vor dem nächsten Start fragt Atlas nach Adressbedingungen der letzten Sitzung: entfernen, durch eine Feldbedingung ersetzen oder behalten.

Einstellungen: `debug.instanceBreakpoints`
#### Haltepunkt-Sätze

Aufruf: Menü Atlas und Befehlspalette. Wer an mehreren Fehlern arbeitet, wechselt zwischen benannten Sätzen von Haltepunkten, statt sie zu löschen und neu zu setzen.

- „Haltepunkte als Satz speichern …“ nimmt alle Quelltext-Haltepunkte mit Bedingung, Durchlaufzahl, Gruppe, Aktionen und an/aus auf; auf Wunsch an den aktuellen Branch gekoppelt.
- „Haltepunkt-Satz wechseln …“ legt fehlende Haltepunkte des Satzes an und schaltet die Haltepunkte anderer Sätze aus (gelöscht wird nichts). Haltepunkte, die zu keinem Satz gehören, bleiben, wie sie sind.
- „Haltepunkt-Satz hinzufügen …“ ergänzt die Haltepunkte eines Satzes, ohne andere auszuschalten; „Haltepunkt-Satz löschen …“ entfernt nur den Satz.
- Atlas findet die Zeile beim Laden über Methode und Zeilentext wieder, auch wenn darüber Zeilen eingefügt wurden; nicht mehr auffindbare Haltepunkte nennt eine Zeile in den Meldungen.
- Sätze liegen je Projekt in `.atlas/breakpoints/<Name>.json` und lassen sich im Repository teilen.
- Mit `debug.breakpointSetPerBranch` wird ein gekoppelter Satz aktiv, sobald die Arbeitskopie auf seinen Branch wechselt (Git und SVN).
- Die Haltepunktgruppen der IDE bleiben unberührt: Sie schalten Haltepunkte über Aktionen, hängen aber an Zeilennummern in der `.dsk`; ein Satz merkt sich die Gruppe jedes Haltepunkts mit.

Einstellungen: `debug.breakpointSetPerBranch`

#### Haltepunkte wandern mit dem Code

Läuft von selbst; Befehle im Menü Atlas und in der Befehlspalette. Nach `git pull`, Branchwechsel oder Formatierer stehen Haltepunkte der IDE sonst auf falschen Zeilen, weil sie an Zeilennummern hängen.

- Atlas merkt sich zu jedem Quelltext-Haltepunkt einen Anker: Routine, Abstand zum Routinenanfang, Zeilentext und Nachbarzeilen (dieselbe Suche wie bei den Haltepunkt-Sätzen).
- Ändert sich eine Datei von außen (neu geladen, Branchwechsel, beim letzten Schließen der IDE anders, oder fünf und mehr Zeilen auf einmal wie bei Formatierer und Code-Aktionen), setzt Atlas jeden Haltepunkt auf die passende Zeile, mit Bedingung, Durchlaufzähler, Gruppe, Aktionen und an/aus. Beim normalen Tippen nimmt die IDE ihre Haltepunkte selbst mit; Atlas merkt sich nur den neuen Anker.
- Eine Zeile in den Meldungen nennt jede Verschiebung und „3 verschoben, 1 verwaist“.
- Nicht eindeutig zuzuordnende Haltepunkte bleiben stehen und kommen in die Liste „Verwaiste Haltepunkte …“ mit Vorschlag (gleicher Abstand in der Routine) und den Knöpfen „Vorschlag übernehmen“ und „Löschen“. Gelöscht wird nichts von selbst.
- „Haltepunkte zurück an alte Zeilen“ nimmt das letzte Nachziehen zurück.
- Die Anker liegen in `%LOCALAPPDATA%\Atlas\breakpoint-anchors.json`.

Einstellungen: `debug.breakpointAnchors`

#### Haltepunkt-Regeln: abhängig, Treffer, Thread, Aufrufer

Aufruf: Kontextmenü des Editors (Atlas › Debuggen › „Haltepunkt-Regeln …“, auch im Rand), Menü Atlas, Befehlspalette; auf der Zeile eines Haltepunkts. Ein Haltepunkt in einer viel benutzten Routine hält sonst hundertmal, bevor man an der Stelle ist, um die es geht.

- „Erst aktiv nach“: Der Haltepunkt ist zu Beginn jeder Debug-Sitzung aus und wird eingeschaltet, sobald der gewählte andere Haltepunkt gehalten hat. „bis zum Ende der Sitzung“ lässt ihn danach an, „nur einmal“ schaltet ihn nach seinem Halt wieder aus, bis der auslösende erneut hält. Nach der Sitzung ist er wieder an.
- „Anhalten“: bei jedem, genau beim n-ten, ab dem n-ten oder bei jedem n-ten Treffer; gezählt wird je Sitzung.
- „Thread“: alle, Name enthält (aus `TThread.NameThreadForDebugging`), eine Thread-ID oder nur der Hauptthread. Ein Halt in einem anderen Thread zählt nicht als Treffer.
- „Nur wenn im Stapel“: Der Haltepunkt hält nur, wenn eine bestimmte Routine im Aufrufstapel steht, etwa `TKundenImport.LeseZeile`. Erlaubt sind `Unit.Klasse.Methode`, `Klasse.Methode`, eine ganze Unit oder Klasse und `*` als Platzhalter (`Kunden.*`, `*.LeseZeile`); Groß- und Kleinschreibung zählt nicht. „nur direkter Aufrufer“ prüft nur den Rahmen direkt unter dem Haltepunkt. Hält das Programm gerade, schlägt die Liste die Routinen des aktuellen Stapels vor. Halte ohne passenden Aufrufer zählen nicht als Treffer, „genau beim 2. Treffer“ meint also den zweiten Aufruf aus dieser Routine. Ist der Stapel nicht lesbar, hält Atlas lieber an. Rahmen ohne Debug-Informationen haben teils keinen Namen, und Inline-Routinen oder optimierter Code erscheinen nicht als eigener Rahmen. Haltepunkte mit Aufrufer tragen einen Haken (↳) in der Atlas-Spalte der Rinne; der Hinweis nennt den Aufrufer.
- Bedingung der IDE, Trefferbedingung, Thread-Filter und Aufrufer gelten zusammen. Für Treffer, Thread und Aufrufer hält der Debugger kurz an, Atlas prüft und setzt sofort fort; in heißen Schleifen kostet das Zeit. Nach 1000 übergangenen Halten in einer Sitzung sagt es eine Zeile in den Meldungen.
- Fehlt der auslösende Haltepunkt beim Start, bleibt der abhängige normal an, und eine Zeile in den Meldungen sagt es.
- Regeln liegen in `%LOCALAPPDATA%\Atlas\breakpoint-rules.json` und ziehen mit, wenn „Haltepunkte wandern mit dem Code“ einen Haltepunkt verschiebt.

Einstellungen: `debug.breakpointRules`

### Werte ansehen

- **Werte im Hover beim Debuggen** (siehe [Verstehen](Verstehen.md))

#### Visualisierer für häufige Typen

- einzeilige Zusammenfassung statt roher Objektdarstellung im Hover, in Überwachten Ausdrücken und Lokalen Variablen, etwa:
  - `TObjectList<TKunde> · Count = 3 · [Meier, Schulz, Öztürk]`
  - `TFDQuery · dsEdit · 3/10 · Name = Meier, Ort = Berlin`
  - `clWebDodgerBlue · $1E90FF`
- Die Lupe öffnet ein Ansichtsfenster mit Tabelle, Hex-Ansicht, JSON-Baum, Bild oder Farbfeld.
- Listen, Dictionaries, Datenmengen, Bytes und Streams, JSON, Farben, TGUID, TPoint/TRect/TSize und Bitmaps, je Art abschaltbar
- Auswertung mit Zeitlimit und ohne Nebenwirkungen, soweit nicht erlaubt (`debug.visualizers.evaluation`)
- Andere Objekte zeigen Klassenname und Name statt des ersten Felds (`TKundenForm · KundenForm`, Felder aus `debug.visualizers.nameFields`), auch in den Werten im Editor, im Aufrufstapel und hinter dem Wert im Fenster „Auswerten“ (dort ohne bekannten Typ nur mit „Nebenwirkungen erlauben“)

Einstellungen: `debug.visualizers`

#### Eigene Wertdarstellung je Typ

- `// atlas-debug: '{Name}, {Ort} (Nr {Nr})'` oder `[AtlasDebugDisplay('…')]` (mitgelieferte Unit `Atlas.Debug.Attributes`) über der Klasse, und `TKunde` erscheint im Hover, in Überwachten Ausdrücken und Lokalen Variablen als `Meier, Berlin (Nr 4711)`.
- Nachfahren erben die Regel.
- Fremde Klassen wie `TFDConnection` bekommen sie über `debugDisplayRules` in der Projektdatei `.atlas`.
- Platzhalter:
  - mit Format (`{Betrag:0.00}`)
  - `{?Feld}` statt des ganzen Werts, wenn etwas nicht auswertbar ist
  - Getter und Aufrufe nur mit `debug.displayRules.allowCalls`
- `// atlas-debug-children: Name, Ort` beschränkt die Unterelemente im Ansichtsfenster („Alle Felder“ bleibt).
- Im Editor vervollständigt Atlas die Platzhalter, die Regel `debug-display-placeholder` markiert unbekannte.

Einstellungen: `debug.displayRules`

#### Werte im Editor beim Debuggen

- Solange der Prozess steht, stehen die Werte der lokalen Variablen, Parameter, Schleifenvariablen und Felder von `Self` gedimmt am Ende der Zeilen der aktuellen Routine (`Count = 3, Name = 'Meier'`).
- Seit dem letzten Schritt geänderte Werte sind hervorgehoben, `TDateTime` erscheint als Datum.
- Ausgewertet werden nur schlichte Namen, nie Aufrufe oder Eigenschaften, in kleinen Zeitscheiben, damit F8 schnell bleibt.

Einstellungen: `debug.inlineValues`, `debug.inlineValuesPerLine`

#### „Warum bin ich hier?“

- Beim Halt stehen am Ende der Kopfzeilen der umgebenden `if`, `while`, `repeat … until`, `for` und `case` die Werte ihrer Bedingungen, gedimmt wie die Werte im Editor: `(1200 > 1000) and True → True`, `I = 3 von 7`, `Art = paRabatt → paRabatt`, im `else`-Zweig `(4 = 0) → False, else-Zweig`.
- Kurzschluss wie im Programm: Entscheidet bei `A and B` schon `A = False`, steht bei B „nicht nötig“.
- Aufrufe und Getter wertet Atlas nicht von selbst aus (`‹Aufruf›`); ein Klick auf den Text der Zeile fragt nach und führt sie dann aus.
- Nur in Dateien mit Quelltext, bis zur Routine, höchstens `debug.whyHere.depth` Blöcke (Vorgabe 3); die Werte verschwinden beim nächsten Schritt.

Einstellungen: `debug.whyHere`, `debug.whyHere.depth`

#### Bedingung beim Halt zerlegen

Welcher Teil der Bedingung ist falsch?

- Hält das Programm auf `if`, `while`, `until`, `case` oder `Assert`, steht unter der Bedingung ein kleines Fenster mit dem Ergebnis und einer Zeile je Teil: der Teil, sein Ergebnis und bei Vergleichen die Werte der Seiten (`mItem.Count > 0`, `False`, `mItem.Count = 0`). Bei `case` und bei einem einzelnen Vergleich genügt die Kopfzeile, bei einem einfachen Wert (`if mDone then`) erscheint kein Fenster.
- Teile, die das Programm durch den Kurzschluss überspringt, sind grau und heißen „nicht nötig“; mit `{$B+}` läuft jeder Teil.
- Von selbst wertet Atlas nur aus, was sicher keine Nebenwirkung hat. Aufrufe und Getter stehen als „Aufruf, nicht ausgewertet“ da; ein Klick auf „auswerten“ führt genau diesen Teil aus, ohne Rückfrage. Auf einen Aufruf, der länger als 2 Sekunden läuft, wartet Atlas nicht: Das Fenster verschwindet, und das Ende des Aufrufs zählt als neuer Halt. Auch wenn der Aufruf selbst anhält (Exception, Haltepunkt darin), ist das ein neuer Halt.
- Ein Klick auf den Text einer Zeile öffnet den Ausdruck in „Atlas: Auswerten“, wenn das Fenster an ist. Ab 13 Zeilen zeigt „… weitere Teile zeigen“ den Rest.
- Die Kopfzeile klappt den Baum ein und aus (bleibt bis zum Ende der IDE so), ✕ schließt ihn bis zum nächsten Halt. Das Fenster nimmt nie den Fokus, rollt mit dem Quelltext und verschwindet beim nächsten Schritt.
- Solange der Baum da ist, zeigt „Bedingungen vorausschauen“ an dieser Zeile keinen Hinweis.
- Kein Fenster gibt es ohne Quelltext und in Dateien, die seit dem Start des Programms geändert wurden.

Einstellung: `debug.conditionBreakdown`

#### Laufzeit zwischen Haltepunkten

- Beim Halt steht am Ende der Zeile des Ausführungspunkts gedimmt, wie lange das Programm seit dem letzten Halt lief: `+124 ms`, ab 10 s `+12 s`.
- Gezählt wird nur, solange das Programm läuft: Zeit im angehaltenen Zustand, Halte, die Atlas selbst gleich fortsetzt, und Auswertungen zählen nicht.
- An einem Haltepunkt immer, bei Einzelschritten und Pausen erst ab 1 ms.
- Ein Klick auf die Zeit zeigt die letzten 20 Messungen mit Start- und Zielzeile. Die Zeit enthält den Aufwand des Debuggers (Debug-Build, Ereignisse) und ist nur ein Richtwert.

Einstellung: `debug.showElapsed`

#### Rückgabewerte *(experimentell)*

Was hat die Funktion eben zurückgegeben, ohne vorher `Result` zu beobachten?

- Nach „Gesamte Routine“ (F8) über eine Zeile, die eigene Funktionen aufruft, steht am Ende dieser Zeile gedimmt `→ BerechneNetto = 109,16`; ruft die Zeile mehrere Funktionen auf, stehen alle da, in der Reihenfolge ihrer Rückkehr.
- Nach „Bis zur Rückkehr ausführen“ (Umschalt+F8) in einer eigenen Funktion steht ihr Ergebnis an der Aufrufzeile, an der das Programm danach hält.
- Ein Klick auf den Text zeigt „Zuletzt zurückgegeben“: die letzten 20 Ergebnisse mit Funktion, Wert, `end`-Zeile und Uhrzeit.
- Dafür setzt Atlas vor dem Schritt vorübergehende Haltepunkte auf die `end`-Zeilen der Funktionen, wertet dort `Result` aus und setzt den Schritt fort; die übrigen Anzeigen merken von diesen Halten nichts. Nach dem Schritt sind die Haltepunkte wieder weg. Ein eigener Haltepunkt in der Funktion hält wie gewohnt, rekursive Aufrufe halten nicht in tieferen Rahmen.
- Nur eigener Code mit Quelltext und nur Funktionen (auch lokale und Operatoren); Prozeduren und Bibliothekscode bleiben außen vor. Mit Optimierung (`$O+`) ist `Result` an der `end`-Zeile oft nicht auswertbar, dann steht dort ‹kein Zugriff›.
- Wirkt auf die Befehle der IDE (Taste, Menü und Symbolleiste), sobald Atlas die Aufrufe der Zeile kennt; wer sehr schnell nach dem Halt drückt, bekommt für diesen Schritt keine Werte.

Einstellung: `debug.returnValues` (Vorgabe aus)

#### Bedingungen vorausschauen

- Beim Halt stehen an den kommenden `if`, `while` und `case` derselben Routine (bis `debug.predictConditions.lines` Zeilen voraus, Vorgabe 20) die vorhergesagten Ergebnisse, als Vorhersage gekennzeichnet: `‹= False · FOnline›` (der entscheidende Teil), bei `case` `‹→ smManual›`.
- Der Zweig, der übersprungen wird, ist blass gezeichnet, bei `case` alle anderen Zweige; der Text bleibt lesbar (`debug.predictConditions.dimSkipped`).
- Vorhergesagt wird nur, was sich aus dem jetzigen Zustand ergibt: keine Zuweisung an eine beteiligte Variable dazwischen (auch `var`/`out`-Argumente, `Inc`/`Dec`), kein Aufruf dazwischen bei Feldern und globalen Variablen, kein `Exit`, `raise`, `goto`, `Break` oder `Continue`.
- Aufrufe und Getter in der Bedingung wertet die Vorhersage nie aus; sie zählt nur, wenn der Kurzschluss ohne den Aufruf entscheidet.
- Ein Klick auf einen Hinweis öffnet das Menü „Vorhersage für diese Sitzung aus“. Hinweise und Blässe verschwinden beim nächsten Schritt.

Einstellungen: `debug.predictConditions`, `debug.predictConditions.dimSkipped`, `debug.predictConditions.lines`

#### Werte ändern

- Im Debug-Hover steht unter dem Wert „Ändern …“, bei `True`/`False` zusätzlich „Auf False setzen“ bzw. „Auf True setzen“. Im Editor ändert F2 (oder „Atlas: Wert ändern“ im Kontextmenü unter Debuggen) den Bezeichner an der Schreibmarke; ohne angehaltenes Programm geht F2 an die IDE.
- Die Eingabe passt zum Typ: Zahlen mit Bereichsprüfung (`Byte` 0..255, auch `$FF`), Gleitkomma mit Komma oder Punkt, Zeichen und Strings ohne Hochkommas, Aufzählungen als Auswahlliste (bei `{$SCOPEDENUMS ON}` mit Typpräfix), Mengen mit einem Häkchen je Wert, `TColor` mit „Farbe wählen …“ (auch `#RRGGBB`). Ungültiges steht rot unter dem Feld, „Ändern“ ist dann aus; Enter übernimmt, Esc bricht ab.
- Eine Eigenschaft mit Setter ändert Atlas erst nach Rückfrage („Setter SetBetrag wird aufgerufen“), über den Aufruf des Setters. Nur lesbare Eigenschaften lehnt der Dialog ab.
- Geänderte Werte stehen bis zum nächsten Schritt am Zeilenende in der Warnfarbe mit dem alten Wert: `Betrag = 150 (vorher 125)`. „Rückgängig (vorher 125)“ im Hover oder „Atlas: Geänderten Wert zurücksetzen“ setzt den alten Wert, solange nicht weitergelaufen wurde.

Einstellungen: `debug.editValues`

#### Debug-Hover aufklappen

- Objekte, Records und Arrays tragen im Debug-Hover ▸ vor dem Ausdruck; ein Klick klappt sie auf. Die Zeilen stehen eingerückt als `Name = Wert` (Felder, Elemente mit Index `[0]`), zusammengesetzte Kinder und Objekte klappen weiter auf. Jede Ebene wird erst beim Aufklappen ausgewertet; antwortet der Debugger verzögert (Win64), steht dort „wird ausgewertet …“, bis der Wert kommt, die IDE bleibt bedienbar.
- Eigenschaften aus dem Atlas-Index stehen als „auswerten“: Getter können Nebenwirkungen haben und laufen erst nach dem Klick.
- Ausdrücke mit Aufruf (`FKunden.FieldByName('Name').AsString`) wertet der Hover aus, wenn im Fenster „Auswerten“ „Nebenwirkungen erlauben“ angekreuzt ist. Sonst steht dort „‹braucht Aufrufe›“; „Mit Aufrufen auswerten“ darunter wertet für dieses Wort einmal aus.
- Höchstens 100 Kinder je Ebene (`debug.hoverMaxChildren`), dann „weitere 100 …“. Ist ein Array zu lang für eine Antwort des Debuggers, wertet Atlas die sichtbaren Elemente einzeln aus.
- Seit dem vorigen Halt (gleicher Thread, gleiche Methode) geänderte Werte sind hinterlegt, der alte Wert steht gedimmt dahinter: `Umsatz = 1250,00 ← 980,00`. Das gilt auch für aufgeklappte Kinder; das Ende der Debug-Sitzung leert den Speicher.
- Mit der Maus über dem Tooltip wählen ↑ und ↓ eine Zeile, → klappt auf, ← zu. Die Aktionen unter dem Wert (Kopieren, mit Umschalt `Ausdruck = Wert`; Anheften; Ändern …; Beobachten öffnet „Auswerten“ mit dem Ausdruck) wirken auf die gewählte Zeile; ein Rechtsklick auf eine Zeile bietet sie als Menü an.
- Mehr als 12 Zeilen scrollen im Tooltip.

Einstellungen: `debug.hoverExpand`, `debug.hoverMaxChildren`, `debug.hoverChanges`

#### Werte anheften

- Im Debug-Hover steht unter dem Wert „Anheften“. Der Ausdruck steht danach bei jedem Halt als gerahmtes Feld `Summe = 125 ✕` am Ende seiner Zeile, hinter den Werten im Editor.
- Seit dem vorigen Halt geänderte Werte stehen in der Warnfarbe.
- Angeheftete Ausdrücke gelten je Projekt und bleiben über Debug-Sitzungen erhalten; ein Klick auf ✕ löst sie dauerhaft.
- Ausgewertet wird ohne Nebenwirkungen: Ausdrücke mit Aufrufen bleiben `?`. Höchstens 100 je Projekt.

Einstellung: `debug.pinnedValues`

#### „kein Zugriff auf Wert“ erklärt

- Liefert der Debugger für eine Variable nur „Inaccessible value“ oder „… wegen der Optimierung nicht …“, steht im Hover und in den Werten im Editor `‹kein Zugriff›`.
- Der Hover nennt die Ursache (Start in Release, `$D-`/`$L-`, `$O+` mit Register, Lebensdauer der Variablen, `inline`, RTL/VCL ohne Debug-DCUs) und woher der Schalter kommt.
- Er bietet Korrekturen mit Vorschau:
  - mit Debug neu starten
  - `{$OPTIMIZATION OFF}`/`ON` um die Routine
  - `{$O-}` am Unit-Anfang
  - Debug-DCUs verwenden
- Ohne Treffer zeigt er die geprüften Punkte.

Einstellungen: `debug.explainUnavailable`

#### Vervollständigung in Debugger-Dialogen

- In „Auswerten/Ändern“ (Strg+F7), im Ausdruck einer Überwachung und in Bedingung und Log-Ausdruck eines Haltepunkts bietet das Atlas-Popup Namen aus dem passenden Gültigkeitsbereich an:
  - lokale Variablen, Parameter, Felder von `Self`, Units und globale Namen
  - nach `.` die Elemente
- Gültigkeitsbereich ist bei angehaltenem Programm der Ausführungspunkt, im Haltepunktdialog dessen Zeile, sonst die Cursorzeile im Editor.
- Pfeil nach unten im leeren Feld zeigt die letzten 20 Ausdrücke des Projekts.

Einstellungen: `debug.completionInDialogs`

<a id="window-atlasevaluate"></a>
#### Fenster „Auswerten“

- Andockbares Fenster „Atlas: Auswerten“ mit mehreren Ausdrücken, die bei jedem Halt neu ausgewertet werden.
- Seit dem letzten Halt geänderte Werte sind hervorgehoben.
- Objekte, Records und Arrays klappen zu ihren Feldern auf (aus dem Atlas-Index, jedes einzeln ausgewertet).
- Der gewählte Wert steht als Text mit sichtbaren Steuerzeichen, als Zeilen einer `TStrings`, als eingerücktes JSON oder als Hex da.
- Während die Werte nach und nach eintreffen, bleibt das Fenster bedienbar: Der Baum wird nur dort geändert, wo sich etwas geändert hat, statt jedes Mal neu aufgebaut zu werden; aufgeklappte Zeilen, Auswahl und Bildlaufposition bleiben stehen. Baum und Ansicht füllen das Fenster in jeder Größe, die Tastenhilfe umbricht nach Breite.
- „Nebenwirkungen erlauben“ (aus) lässt Funktionsaufrufe und Getter zu.

| Bedienung | Wirkung |
|---|---|
| „Ändern …“ | setzt einen neuen Wert |
| Strg+Enter | heftet einen Ausdruck fürs Projekt fest |
| Pfeil nach unten im leeren Feld | zeigt die letzten 50 Ausdrücke |
| Strg+F7 | öffnet das Fenster und wertet den Ausdruck unter dem Cursor bzw. die Markierung gleich aus; im Rumpf einer with-Anweisung mit vorangestellter with-Variable, wenn der Name zu ihr gehört (`Form1.Caption`) |
| Umschalttaste oder Befehl „Auswerten/Ändern (IDE-Dialog)“ | der Dialog der IDE kommt |

Einstellungen: `debug.evaluateWindow`, `debug.evaluateWindow.replaceCtrlF7`

<a id="dataset-table"></a>
##### Datenmenge als Tabelle

Ist der gewählte Ausdruck ein `TDataSet` (Query, Tabelle, ClientDataSet …), öffnet der Knopf „Table …“ die Datensätze in einem eigenen, größeren Fenster (#3024).

- Kopfzeile mit Ausdruck, Zustand und „Datensatz x von y“; der aktuelle Datensatz ist mit ▶ markiert, NULL steht als „(NULL)“.
- Gelesen wird seitenweise („Weitere n laden“), in kleinen Schritten, damit die IDE bedienbar bleibt; „Abbrechen“ hält an.
- Ohne Zusatz liest Atlas nur den aktuellen Datensatz. Für mehr muss es den Cursor bewegen (dabei laufen `BeforeScroll`, `AfterScroll` und `OnCalcFields`) und fragt deshalb vorher; danach steht der Cursor wieder auf dem Ausgangsdatensatz.
- Schneller und ohne sichtbare Cursorbewegung mit der freiwilligen Unit `Atlas.Debug.DataSets` aus `Setup/Vorlagen`, am besten nur in Debug-Builds: `{$IFDEF DEBUG} Atlas.Debug.DataSets, {$ENDIF}`. Sie hängt Scroll-Ereignisse und gebundene Steuerelemente während des Lesens ab und stellt den Datensatz wieder her.
- „Zum Datensatz springen“ setzt den Cursor des Programms, „Wert ändern …“ setzt ein Feld (Edit, Post); beides nur nach Rückfrage.
- „Als CSV kopieren“, „Als JSON kopieren“ und Strg+C für markierte Zeilen.
- Datenmengen im Bearbeiten und unidirektionale werden nicht bewegt.

Einstellungen: `debug.evaluateWindow.dataSetTable`, `debug.evaluateWindow.dataSetTable.pageSize`, `debug.evaluateWindow.dataSetTable.moveCursor` (`never`, `ask`, `always`)

<a id="window-atlasvariables"></a>
#### Fenster „Variablen“

- Andockbares Fenster „Atlas: Variablen“ (Atlas-Menü) mit drei Reitern, bei jedem Halt neu ausgewertet:
  - **Autos:** Variablen, Felder und einfache Ausdrücke der aktuellen Anweisung und nach einem Schritt auch der vorigen, aus dem Syntaxbaum. Aufrufe (auch Funktionen und Getter ohne Klammern) stehen nicht darin, nur ihre Argumente und das Objekt davor: Bei `Betrag := LeseBetrag(S);` sind es `Betrag` und `S`.
  - **Lokal:** `Self`, Parameter, `Result`, lokale Variablen und Inline-Variablen, die an der Zeile schon gelten.
  - **Überwachung:** eigene Ausdrücke, je Projekt gespeichert; sie kommen mit dem Projekt wieder.
- Ausgewertet wird ohne Nebenwirkungen; Werte klappen zu ihren Feldern auf wie im Fenster „Auswerten“, seit dem letzten Schritt geänderte Werte sind hervorgehoben.
- Suche im gezeigten Reiter nach Name oder (mit „In Werten“) nach Wert. Mit „Unterelemente“ klappt Atlas Knoten bis `debug.variablesWindow.searchDepth` Ebenen selbst auf und hört nach `debug.variablesWindow.searchLimit` Auswertungen auf. Gezeigt werden Treffer (fett), ihr Pfad und ihre Unterelemente; unten steht die Zahl der Treffer. Ein Wert zählt nur bei einfachen Werten: Bei einer Suche nach „Berlin“ ist `Kunde.Adressen[1].Ort` der Treffer, nicht `Kunde`.
- Autos und Lokal brauchen den Atlas-Server; die Überwachung geht ohne.
- Überwachte Ausdrücke je Klasse oder Unit (#2550): Im Kontextmenü einer Zeile im Reiter Überwachung bindet „Nur in dieser Klasse zeigen“ bzw. „Nur in dieser Unit zeigen“ den Ausdruck an die Klasse bzw. Unit, in der das Programm gerade hält; „Überall zeigen“ hebt die Bindung auf. Beim nächsten Halt in der Klasse (auch in Nachfahren, soweit der Atlas-Index die Vererbung kennt) erscheint der Ausdruck von selbst, passende gebundene zuerst; anderswo wird er nicht ausgewertet und nicht gezeigt. Hinter der Zeile steht, wofür sie gilt („· gilt für TAuftragsLauf“), über der Liste „3 weitere ausgeblendet – zeigen“. Klasse, Unit und Vorfahren liefert der Atlas-Server; ohne ihn liest Atlas Klasse und Unit aus dem obersten Rahmen, ohne Vererbung. Gewertet wird immer im obersten Rahmen mit Quelltext, weil die ToolsAPI keinen anderen Rahmen wählt.

| Bedienung | Wirkung |
|---|---|
| Strg+F | ins Suchfeld |
| Strg+W | Ausdruck der Zeile als Überwachung hinzufügen |
| Strg+C | Wert kopieren |
| Strg+Umschalt+C | Ausdruck kopieren |
| F2 | Wert ändern (mit `debug.editValues`, wie „Ändern …“ im Debug-Hover) |
| Entf (Reiter Überwachung) | Überwachung entfernen |
| Enter im Eingabefeld des Reiters Überwachung | Ausdruck überwachen |

Einstellungen: `debug.variablesWindow`, `debug.variablesWindow.searchDepth`, `debug.variablesWindow.searchLimit`, `debug.variablesWindow.scopedWatches`

### Markierte Objekte (#839)

Wer einem Objekt durch den Code folgt, muss keine Adressen mehr vergleichen. Im Halt markiert „Objekt markieren …“ (Kontextmenü des Editors, Untermenü Debuggen) das Objekt unter der Schreibmarke mit einem Etikett; vorgeschlagen werden Klasse und Name („Kunde Meier“). Wo dieselbe Adresse wieder auftaucht, steht das Etikett daneben: vor dem Wert im Editor („‹Kunde A› (FNr: 4; …)“), hinter dem Wert im Debug-Hover und im Fenster „Auswerten“. Jede Markierung bekommt eine von acht Farben.

- Das Fenster „Markierte Objekte“ (Atlas › Debuggen bzw. Ansicht › Atlas › Debuggen) zeigt Etikett, Klasse, Adresse, wo das Objekt zuletzt zu sehen war (Ausdruck und Datei:Zeile) und den Zustand. Entf entfernt, F2 ändert das Etikett, die Leertaste wechselt die Farbe.
- Die Adresse liest Atlas über `Pointer(Ausdruck)` ohne Nebenwirkungen, die Klasse aus der VMT im Speicher des Programms; im Programm wird dafür nichts aufgerufen.
- Steht an einer markierten Adresse beim Halt eine andere Klasse, gilt das Objekt als „vermutlich freigegeben“: Das Fenster zeigt es grau, das Etikett erscheint nirgends mehr.
- Markierungen gelten für die laufende Debug-Sitzung; mit dem Ende des Prozesses ist die Liste leer.
- Nicht abgedeckt: Fenster der IDE (Überwachte Ausdrücke, Lokale Variablen), Ersatztexte der Visualisierer und Parameter im Aufrufstapel zeigen keine Etiketten.

Einstellung: `debug.objectMarks`

### Ereignisprotokoll

<a id="window-atlasdebugeventlog"></a>
- andockbares Fenster „Atlas: Ereignisprotokoll“ mit Ausgaben (`OutputDebugString`), Haltepunkt-Meldungen, Modulen, Threads, Logpunkten, Zeilen aus Logdateien sowie Start und Ende der Sitzung
- Spalten Zeit (relativ zum Start), Art, Thread, Text, Stelle
- Filter nach Art und Text: Wörter (jedes muss vorkommen) oder `/regulärer Ausdruck/`; „Filter merken“ hält ihn je Projekt in der Auswahl
- Farben nach Muster, etwa `[FEHLER]` rot, `[WARN]` gelb
- Doppelklick oder Enter springt zu `Datei.pas(123)`, `Datei.pas:123` oder `Unit.Routine`
- Kontextmenü: Zeile kopieren, als Textdatei speichern, leeren

**Spalte „Stelle“** (#4002): Nennt eine Ausgabe oder eine Zeile aus einer Logdatei keine Stelle selbst, sucht der Atlas-Server im Projekt den Aufruf, der den Text schreibt, auch wenn er mit `Format` oder `+` zusammengesetzt ist.

- Doppelklick springt zur Stelle, auch wenn der Text eine Routine nennt; gibt es mehrere gleich gute, steht „2 Stellen ▾“ da und der Doppelklick zeigt sie mit ihrer Quelltextzeile zur Auswahl, höchstens fünf; gibt es mehr, sagen Spalte und Auswahl das
- gleicher Text geht vor Mustern mit Platzhaltern
- Gesucht wird nur zu sichtbaren Zeilen, höchstens eine Anfrage gleichzeitig; gleiche Texte fragt Atlas einmal je Sitzung
- Liest der Server das Projekt noch ein oder läuft er nicht, fragt Atlas alle fünf Sekunden noch einmal; bis dahin ist eine Stelle vorläufig
- `OutputDebugString` gilt immer; eigene Logger nennt `debug.eventLog.outputRoutines`, etwa `TLogger.Info; TLogger.Warn; Log`

**Logdateien mitlesen** (#4002): Der Knopf „Logdatei mitlesen …“ der Leiste öffnet die Liste der Logdateien zum aktiven Startprofil, ohne Profil zum Projekt.

- ein Pfad je Zeile, relativ zum Ordner des Projekts (bei Profilen aus `.atlas` zu deren Ordner) oder voll; Makros wie in den Projektoptionen, dazu `$(OUTPUTDIR)`, `$(OUTPUTPATH)`, `$(OUTPUTFILENAME)`, `$(OUTPUTNAME)` und `$(OUTPUTEXT)`; ein unbekanntes Makro nennt der Dialog sofort
- Profile der `.atlas` nennen die Dateien im Schlüssel `logFiles`, etwa `"logFiles": ["Logs\\app.log"]`; dort sind nur relative Pfade und Makros erlaubt
- wird die Liste während einer Sitzung geändert, liest Atlas unveränderte Dateien ohne Unterbrechung weiter
- gelesen wird ab dem Start der Sitzung und nur, was seitdem dazukommt; jede Zeile steht mit der Art „Log“ im Protokoll und hat Filter, Farben und die Spalte „Stelle“ wie die Ausgaben
- eine Datei, die es noch nicht gibt, liest Atlas ab ihrem Entstehen; nach Rotation oder Neuanlage geht es am Anfang der neuen Datei weiter
- die Datei wird nur geöffnet, wenn sich Größe oder Schreibzeit geändert haben, dann kurz und geteilt: Das Programm kann weiter schreiben, umbenennen und löschen. Ein Programm, das sein Log exklusiv öffnet, kann dabei trotzdem scheitern und eignet sich nicht zum Mitlesen; jede Datei liest ein eigener Thread, eine hängende Netzwerkdatei hält die anderen nicht auf
- Grenzen: UTF-8 oder ANSI, kein UTF-16; Zeilen, die im letzten halben Takt (500 ms) vor einer Rotation in die alte Datei gingen, können fehlen; schreibt das Programm dieselbe Datei beim Start mit demselben Anfang neu und ist sie beim nächsten Lesen schon länger als vorher, fehlt der gleiche Anfang (Startzeilen mit Uhrzeit vermeiden das)

Einstellungen: `debug.eventLog`, `debug.eventLogColors`, `debug.eventLog.findOutputSite`, `debug.eventLog.outputRoutines`

### Logpunkte

- Umschalt+F5 oder „Atlas: Logpunkt setzen“ (Atlas-Menü, Kontextmenü des Editors) an der Cursorzeile bzw. nach Rechtsklick in die Rinne an deren Zeile
- Text mit Platzhaltern: `x={x}`, `Summe {Summe:0.00}`; Formatangaben `d` (ganze Zahl), `x` (hexadezimal), Muster mit `0` oder `#` (`FormatFloat`), sonst wie in `Format` (`.2f`); `{{` und `}}` sind Klammern im Text
- Bedingung (`{Summe} > 1000`) und „nur die ersten N Treffer“; Fehler im Text zeigt der Dialog mit Stelle
- ein gewöhnlicher Haltepunkt an der Zeile wird zum Logpunkt; „Entfernen“ löscht ihn
- im Ereignisprotokoll eine Zeile der Art Logpunkt mit Präfix und Ort, etwa `[LOG] x=42 · Unit1.pas:12`; Doppelklick springt zur Zeile
- Raute in der Rinne mit Text und Bedingung im Tooltip
- „Alle Logpunkte aus“, „… an“, „… löschen“ betreffen nur die Haltepunktgruppe `Atlas.Logpunkte`

Einstellungen: `debug.logpoints`, `debug.logpointPrefix`

<a id="window-atlaslogpointvalues"></a>
#### Logpunkt-Verlauf

Aufruf: Atlas-Menü › Debuggen › Logpunkt-Verlauf bzw. Befehl `Atlas.DebugLogpointValues`.

- Im Dialog des Logpunkts „Zahl aufzeichnen“ ankreuzen, optional mit Namen der Reihe; das geht nur bei genau einem Platzhalter (`Offen: {FOffen.Count}`).
- Das Fenster „Atlas: Logpunkt-Verlauf“ zeigt die Werte jedes aufzeichnenden Logpunkts als Linie über die Zeit seit dem Start der Sitzung, auf derselben Zeichenfläche wie der Speicherverlauf.
- Zahlen werden in deutscher und englischer Schreibweise erkannt (`48`, `-3,5`, `1.234,5`, `1,234.5`); Text-Werte wie `nil` sind eine Lücke in der Linie, keine 0.
- Oben die Reihe (Name und Ort) und der Thread („alle“ oder einer); darunter Treffer, Minimum, Maximum und letzter Wert.
- Klick auf die Linie zeigt den Treffer und springt zu seiner Zeile im Ereignisprotokoll; Ziehen wählt einen Bereich.
- „CSV kopieren“ legt `time_s,thread,value` je Treffer der gewählten Reihe und des gewählten Threads in die Zwischenablage.
- Je Reihe höchstens `debug.logpoints.recordLimit` Treffer (Vorgabe 10000); die ältesten fallen heraus. Der Start einer Sitzung leert alle Reihen.
- „Zahl aufzeichnen“ merkt Atlas wie den Text mit Platzhaltern, solange die IDE läuft.

Einstellungen: `debug.logpoints.recordValues`, `debug.logpoints.recordLimit`

### Kein Quelltext

- Hält der Debugger in einer Routine ohne Quelltext (die IDE zeigt das CPU-Fenster), erscheint oben rechts ein kleines Fenster ohne Fokus: Routine, Modul, Adresse, Unit und Grund
- Gründe: Debug-DCUs aus (Bibliothek von Delphi), Unit mit `{$D-}` übersetzt, nur DCU/BPL vorhanden, Quelltext nicht im Suchpfad, Systemcode (Windows)
- Auswege je nach Grund: „Debug-DCUs einschalten und neu bauen“ (nur in der Konfiguration Debug, mit Rückfrage; die Sitzung endet, danach baut und startet Atlas), „Zurück zum eigenen Code“ (bis zur Rückkehr in eigenen Code), „Quelltext suchen …“ (Ordner wird für das Projekt gemerkt, die Unit öffnet sich), „CPU-Fenster behalten“
- „Für diese Unit nicht mehr zeigen“ ergänzt `debug.noSourcePage.ignoredUnits`
- Mit „Nur eigener Code“ (`debug.justMyCode`) erscheint das Fenster nur bei Exceptions

Einstellungen: `debug.noSourcePage`, `debug.noSourcePage.ignoredUnits`

### Neu starten

- „Atlas: Neu starten“ mit Strg+Umschalt+F2, im Atlas-Menü oder in der Befehlspalette
- Schritte: Beenden (nur bei laufendem Programm), Bauen (nur bei Änderungen seit dem letzten Bau), Starten, zurück an die Stelle im Editor
- Oben rechts eine kleine Leiste ohne Fokus mit den Schritten und ihrer Dauer, etwa „Beenden 0,3 s ✓ · Bauen 2,1 s ✓ · Starten …“
- Scheitert ein Schritt, bricht der Ablauf ab und die Leiste nennt den Grund
- Mit `debug.restart.reenableBreakpoints` schaltet Atlas vor dem Start Haltepunkte wieder ein, die beim Start der noch laufenden Sitzung an waren

Einstellungen: `debug.restart`, `debug.restart.reenableBreakpoints`

### Debug-Notiz (#582)

- „Debug-Zustand festhalten“ im Atlas-Menü und in der Befehlspalette, nur im angehaltenen Debugger
- Die Notiz in Markdown enthält Zeitpunkt, Projekt, Stelle mit Quelltextzeile, Aufrufstapel, lokale Variablen, Überwachte Ausdrücke des Projekts, die Exception und die letzten Zeilen des Ereignisprotokolls
- Werte sind auf eine Zeile und 200 Zeichen gekürzt; Werte, die noch fehlen oder nicht lesbar sind, stehen als solche da; nach 5 Sekunden wird die Notiz ohne die fehlenden Werte fertig
- Kennwörter und Schlüssel im Ereignisprotokoll und in Variablen mit solchen Namen erscheinen maskiert
- Die Notiz liegt in der Zwischenablage und, mit `debug.note.saveFile`, als Datei unter `debug-notizen` (englische IDE: `debug-notes`) neben dem Projekt

Einstellungen: `debug.note`, `debug.note.saveFile`

### Vom Debugger geöffnete Dateien schließen (#842)

- Atlas merkt sich, welche Dateien der Debugger während einer Sitzung geöffnet hat: die Stelle eines Halts (F7 in `System.pas`, `Vcl.Controls.pas` …), nicht aber Dateien, die man im Halt selbst öffnet
- Nach der Sitzung (`debug.closeOpenedFiles`):
  - `ask` (Vorgabe): Hinweis „N Dateien hat der Debugger geöffnet“ mit „Schließen“, „Offen lassen“ und „Immer automatisch“
  - `auto`: Atlas schließt sie und meldet „N vom Debugger geöffnete Dateien geschlossen“ mit „Wieder öffnen“
  - `off`: nichts geschieht
- Offen bleiben Dateien, die vor der Sitzung offen waren, geänderte Dateien, Dateien mit Haltepunkt oder Lesezeichen und solche, die „Vom Debugger geöffnete Datei offen halten“ (Atlas-Menü, Befehlspalette) festhält
- Vorschau-Reiter (`debug.previewTab`): Hält der Debugger in einer weiteren solchen Datei, schließt Atlas die vorige, wenn sie unberührt ist; die Statuszeile nennt den Vorschau-Reiter (kursive Reitertitel sieht die IDE nicht vor)

Einstellungen: `debug.closeOpenedFiles`, `debug.previewTab`

### Leck- und Absturzberichte (#74)

- Bericht kopieren, dann Atlas > „Absturz- oder Leckbericht einfügen …“ (auch in der Befehlspalette): Atlas liest FastMM-Logs (FullDebugMode), die Meldung von `ReportMemoryLeaksOnShutdown`, Berichte von madExcept, EurekaLog 6/7 und JclDebug und die Meldung einer Exception allein („Zugriffsverletzung bei Adresse … in Modul …“)
- Das Register „Atlas-Laufzeitbericht“ der Meldungsansicht zeigt den Aufrufstapel des Absturz-Threads und der übrigen Threads bzw. je Leckgruppe (gleiche Klasse, gleicher Stapel) den Stapel; Zeilen im Projekt springen per Doppelklick in den Quelltext
- Im Editor stehen Diagnosen an den Stellen: je Leckgruppe eine Warnung an der Erzeugungsstelle („Leck: TStringList × 2 (40 Bytes) wird hier erzeugt“), beim Absturz eine Warnung an der Absturzstelle und Hinweise an den übrigen eigenen Zeilen des Stapels; Quelle ist das Werkzeug (FastMM, madExcept, …)
- Stapelzeilen ohne Debug-Informationen löst Atlas über die Map-Datei neben der EXE der Konfiguration Debug auf (Linker-Option „Map-Datei: Detailliert“); passt die Map nicht zur EXE (anderer Einsprungpunkt oder andere Codelänge), sagt Atlas es
- „Markierungen des Laufzeitberichts entfernen“ nimmt die Diagnosen wieder weg; ein neuer Bericht ersetzt den alten
- Für KI-Assistenten gibt es dieselbe Auswertung als MCP-Werkzeuge `analyze_report` und `resolve_address`
- „Issue anlegen …“ (#2643, `issues.create.fromCrash`): Unter dem Stapel des abgestürzten Threads und unter jeder Leckgruppe mit einer Stelle im Projekt öffnet ein Doppelklick den Dialog „Issue anlegen“ mit vorbelegtem Fehler-Issue (siehe [IDE-Komfort](IDE-Komfort.md#issue-anlegen)). Die Zeile gibt es nur, solange das Modul Issue-Tracker läuft; kommt oder geht es, folgt das Register sofort.
- Issue-Entwurf (#2643): `analyze_report` mit `issueDraft: true` liefert zusätzlich Titel und Markdown eines Fehler-Issues – Exception-Klasse, oberste eigene Routine und Meldung ohne Adressen und Pfade im Titel, die eigenen Rahmen als `Datei.pas:Zeile`, der volle Stapel eingeklappt, Atlas-Version und eine Vorlage für Schritte, Erwartet und Tatsächlich; Pfade, Benutzer- und Rechnernamen stehen nicht darin

### Erneut an Prozess anhängen

- Hängt sich die IDE an einen laufenden Prozess (Start › An Prozess anhängen …), merkt Atlas Pfad und Name der EXE für die Projektgruppe
- „Erneut an <Name> anhängen“ im Menü Start, in der Befehlspalette und mit Umschalt+Alt+P:
  - genau ein laufender Prozess mit gleichem Pfad: sofort angehängt, ohne Dialog
  - mehrere, oder nur gleicher Name an anderem Ort (andere Version): Auswahl mit PID, Startzeit und Befehlszeile
  - keiner: Angebot, auf den Start zu warten
- „Anhängen, sobald gestartet …“ im Menü Start und in der Befehlspalette: EXE wählen (Vorgabe: zuletzt gemerkte, sonst Ausgabedatei des aktiven Projekts); Atlas fragt die Prozessliste im Hintergrund ab und hängt sich beim Start sofort an
- Während des Wartens zeigt das Statusfeld „Warte auf … (Abbrechen)“; ein Klick bricht ab, ebenso das Schließen oder Wechseln der Projektgruppe
- Endet ein angehängter Prozess, bietet das Statusfeld an, sich beim nächsten Start wieder anzuhängen
- Die ersten Millisekunden des Programms (Initialisierung) verpasst das Warten; wer sie braucht, startet über die Startparameter des Projekts oder eine Host-Anwendung
- Nur lokale Prozesse; Prozesse anderer Benutzer und Dienste brauchen eine IDE mit Administratorrechten

Einstellungen: `debug.reattach`, `debug.reattach.key`, `debug.reattach.waitIntervalMs`

### Mehrere Programme gemeinsam debuggen

- Startverbünde stehen in der Projektdatei `.atlas` unter `launchGroups`, Pfade ab ihrem Ordner:

```json
"launchGroups": [{"name": "Server + Client", "items": [
  {"project": "Server\\Server.dproj", "profile": "Lokal", "wait": "port", "value": 8080, "timeout": 20},
  {"project": "Client\\Client.dproj", "debug": false}]}]
```

- je Projekt: Startprofil (`profile`, sonst die Startoptionen des Projekts), mit Debugger (`debug`, Vorgabe ja) und die Wartebedingung vor dem nächsten (`wait`: `seconds` mit `value` Sekunden, `port` bis `localhost:value` Verbindungen annimmt, `window` bis das Programm ein sichtbares Hauptfenster hat; höchstens `timeout` Sekunden, Vorgabe 30)
- „Atlas: Startverbünde …“ im Atlas-Menü und in der Befehlspalette zeigt die Verbünde mit ihren Projekten, setzt den aktiven Verbund (je Projektgruppe, persönlich) und startet ihn; „In .atlas bearbeiten“ öffnet die Projektdatei
- F9 ohne laufende Sitzung startet den aktiven Verbund, sonst startet die IDE wie gewohnt
- Atlas baut zuerst die geänderten Projekte und startet dann eins nach dem anderen; eine Leiste oben rechts zeigt den Lauf, etwa „Server ✓ · Client startet …“
- Scheitert ein Bau oder Start oder läuft eine Wartezeit ab, hält der Lauf an und fragt „Trotzdem weiter“ oder „Alle beenden“
- Strg+F2 bzw. „Atlas: Startverbund beenden“ beendet alle Programme des Verbunds
- Das Statusfeld zeigt je Programm „läuft“, „angehalten“ oder „beendet“; ein Klick macht den nächsten Prozess des Verbunds zum aktuellen der IDE; hält der Debugger, nennt die Meldung den Prozess
- Das [Ereignisprotokoll](#ereignisprotokoll) liest die Logdateien jedes mit Debugger gestarteten Programms mit, und zwar die des Profils aus dem Verbund; „Logdatei mitlesen …“ zeigt während der Sitzung die Liste des ersten Programms
- Grenzen: Logdateien von Programmen ohne Debugger liest Atlas nicht mit; mit Debugger gestartete Programme nutzen die Parameter des Startprofils, Arbeitsordner und Umgebung aber aus den Startoptionen der IDE; nur Projekte der offenen Projektgruppe

Einstellungen: `debug.launchGroups`

### Exceptions

<a id="window-atlasdebugexceptions"></a>
#### Exception-Verlauf

- andockbares Fenster „Atlas: Exceptions“ mit jeder Exception der Debug-Sitzung (Uhrzeit, Klasse, Meldung aus dem Dialog der IDE, Anzahl gleicher Exceptions am gleichen Ort, Ort, Thread)
- Filter nach Klasse und Text
- Enter springt zur Zeile
- Strg+C kopiert Klasse, Meldung und Aufrufstapel
- „Klasse künftig ignorieren“ setzt bei dieser Klasse still fort

Einstellungen: `debug.exceptionHistory`

#### Nur eigener Code

- Nach einer Exception in Bibliothekscode springt Atlas zur ersten eigenen Zeile im Aufrufstapel und markiert sie.
- F7 in Code ohne Quelltext läuft bis zur Rückkehr weiter.
- Der Exception-Verlauf zeigt Bibliotheksrahmen abgeschwächt und fasst sie zu „… 7 Bibliotheksrahmen“ zusammen.

Einstellungen: `debug.justMyCode`, eigener Code = Projektordner und `debug.ownCodeFolders`

#### Exception-Leiste statt Dialog

- Hält der Debugger wegen einer Exception, zeigt eine Leiste oben im Editor Klasse, Meldung, Thread, wie oft sie an dieser Stelle kam, und die erste eigene Zeile („3 Ebenen ausgeblendet“).
- Knöpfe:
  - Anhalten (F8/Esc)
  - Fortsetzen (F9)
  - Klasse ignorieren
  - Nur an dieser Stelle ignorieren (Klasse + Unit + Zeile je Projekt, beim nächsten Mal still fortgesetzt)
  - Meldung … (Regel nach Meldungstext, siehe unten)
  - Meldung kopieren
- In Delphi 12 und 13 schließt Atlas dafür den Dialog der IDE, sonst bleibt er und die Leiste kommt danach.

Einstellungen: `debug.exceptionBanner`, aus, bis die Studie zu #783 positiv ist

#### Exceptions nach Meldungstext

- Eine Klasse wie `EKonfigFehler` steht oft für ganz verschiedene Fehler; die Meldung unterscheidet sie.
- „Meldung …“ in der Exception-Leiste und im Kontextmenü des Exception-Verlaufs öffnet einen kleinen Dialog:
  - Art: „Nur bei Meldungen wie dieser anhalten“ (andere Meldungen dieser Klasse laufen weiter) oder „Meldungen wie diese ignorieren“
  - Muster, vorbelegt aus der Meldung; Zahlen, Adressen und Texte in Hochkommas werden zu `*`: `Schlüssel unbekannt: * in Zeile *`
  - ohne regulären Ausdruck genügt es, dass die Meldung das Muster enthält; `*` steht für beliebigen Text; Groß-/Kleinschreibung zählt nicht
  - wahlweise regulärer Ausdruck (ein ungültiger wird gleich gemeldet)
  - Unit: beliebig oder nur die Unit der ersten eigenen Zeile
- Fortgesetzte Exceptions stehen grau im Verlauf.
- Regeln gehen der Ignorier-Liste vor, also auch „anhalten trotz ignorierter Klasse“.
- Ohne gelesene Meldung entscheidet keine Regel mit Meldung: Atlas hält dann lieber an.
- „Regeln mit Meldung für X entfernen“ im Kontextmenü des Verlaufs nimmt sie wieder weg.
- Die Regeln stehen mit der Ignorier-Liste in `debug-ignore.json` (Feld `rules`).

Einstellungen: `debug.exceptionMessageRules` (Vorgabe an)

#### Exception-Regeln nach Klasse und Ort

- Eine Regel nennt die Klasse (wahlweise mit Nachfahren), wahlweise den Ort (Methode oder Unit als Muster, z. B. `Bericht.Druck.*` oder `TKunde.*`), wahlweise ein Muster für die Meldung und die Aktion:
  - Anhalten
  - Nur protokollieren (grau im Verlauf)
  - Weiterlaufen (nicht im Verlauf)
- Der Ort ist die erste eigene Methode im Aufrufstapel; `*` steht für beliebigen Text, Groß-/Kleinschreibung zählt nicht.
- „Nur an dieser Stelle ignorieren“ in der Exception-Leiste legt dafür eine Regel für die erste eigene Methode an (ohne eigene Methode wie bisher Klasse + Unit + Zeile).
- Fenster „Exception-Regeln“ (Kontextmenü des Exception-Verlaufs oder Befehlspalette, `Atlas.DebugExceptionRules`):
  - je Zeile: an/aus, Klasse, Ort, Meldung, Aktion, Herkunft und Treffer der laufenden Debug-Sitzung
  - Neu, Bearbeiten, Ein/Aus, Löschen, Nach oben/unten oder Ziehen mit der Maus; die erste passende Regel gewinnt
  - persönliche Regeln stehen vor denen des Projekts; beide lassen sich hier ändern, Sortieren geht innerhalb der eigenen Gruppe
  - im Dialog „Exception-Regel“ wählt „Gilt für“ zwischen „nur für mich“ und „alle im Projekt (.atlas)“; „Übernehmen“ schreibt geänderte Projektregeln in `.atlas` (Kommentare und übrige Einträge bleiben, eine Regel je Zeile), „Projektdatei öffnen“ zeigt die Datei
- Persönliche Regeln stehen in `debug-ignore.json` (Feld `rules`), die des Projekts in `.atlas` unter `exceptionRules` und werden eingecheckt:

```json
"exceptionRules": [{"class": "EConvertError", "location": "Bericht.Druck.*", "action": "continue"}]
```

  Felder: `class`, `location`, `message`, `regex`, `messageMatch` (`matches`/`notMatches`), `action` (`stop`/`log`/`continue`), `enabled`, `descendants`.
- Mit „mit Nachfahren“ passt die Regel auch zu abgeleiteten Klassen (`EDatabaseError` fängt `EFDDBEngineException`). Die Vorfahren fragt Atlas beim Halt einmal je Klasse und Sitzung über die Typhierarchie des Servers ab; ist die Klasse dort unbekannt, zählt nur der genaue Name.

Einstellungen: `debug.exceptionRules` (Vorgabe an); Regeln mit Meldung zusätzlich `debug.exceptionMessageRules`

#### Bekannte Fehler aus dem Issue-Tracker (#2460)

- Hält der Debugger an einer Exception, sucht das Modul Issue-Tracker im Hintergrund nach passenden Issues: Klasse und oberste eigene Methode, Klasse und Wörter der Meldung, nur die Methode (Zahlen, Adressen, Pfade und Text in Anführungszeichen zählen nicht).
- Die Exception-Leiste zeigt bis zu vier Treffer mit Zustand und Bearbeiter, erledigte als „wieder aufgetreten?“, dazu „Issue öffnen“, „Als Kommentar anhängen“ (Exception, eigener Aufrufstapel, Ort, Branch) bzw. „Wieder öffnen …“ und „Neues Issue …“ (vorbelegtes Fehler-Issue mit dem ganzen Stapel, `issues.create.fromCrash`).
- Das Ergebnis bleibt je Signatur für die Sitzung gespeichert; der Debugger wartet nie auf den Tracker. Ohne Modul Issue-Tracker bleibt die Leiste wie bisher.

Einstellung: `issues.debugKnownErrors` (Vorgabe an)

#### Zugriffsverletzung erklärt

- Hält der Debugger wegen einer Zugriffsverletzung in eigenem Code, zerlegt Atlas die Anweisungen der Zeile in Zugriffsketten (`Auftrag.Kunde.Adresse.Ort`, `Liste[I].Name`, `Self.FDaten^`) und wertet sie von links aus.
- Die Exception-Leiste:
  - sagt „`Auftrag.Kunde` ist nil“ mit dem Feld an der Leseadresse („Zugriff auf Feld `FAdresse` (Versatz $1C)“, vom Debugger bestätigt oder geschätzt)
  - listet die geprüften Glieder mit ✓/✗
  - bietet „Wo wird `Kunde` zugewiesen?“, „Ausdruck auswerten“ und „Erklärung kopieren“
- Erkannt werden auch freigegebene Objekte (Füllmuster des Speichermanagers wie `$80808080` und `$FEEEFEEE`) und ein Index außerhalb eines dynamischen Arrays.
- Ohne eindeutige Ursache steht „Ursache nicht eindeutig“.
- Das schuldige Glied ist im Editor unterstrichen, bis weitergelaufen wird.
- Getter und Funktionsaufrufe wertet Atlas nur mit `debug.explainAccessViolation.allowCalls` aus.
- Dahinter steht, in welchem Modul die Fehleradresse liegt: „in deinem Programm“, „in vcl290.bpl (RTL/VCL)“, „in ntdll.dll (Windows)“ oder „in Fremd.dll (keine Debug-Infos)“. Hält der Debugger nicht in eigenem Code, nennt Atlas nur das Modul und die letzte eigene Stelle aus dem Aufrufstapel (`debug.moduleOfAddress`).
- Ohne Exception-Leiste steht das Ergebnis in den Meldungen.

Schalter: `debug.explainAccessViolation`, `debug.moduleOfAddress`.

### Threads

#### Was wartet worauf?

- Hängt ein Programm, hält man es an (Start > Programm Pause) und wählt Atlas > „Was wartet worauf?“.
- Atlas liest die Aufrufstapel aller Threads und zeigt im Ergebnisfenster je Thread Kennung, Namen (`TThread.NameThreadForDebugging`), Wartepunkt und die erste eigene Codezeile, etwa „Thread 7 „Worker“: wartet in TThread.Synchronize, bei TWorker.Execute (Unit2.pas:30)“.
- Als Wartepunkt gilt die Warte-Routine über der ersten eigenen Zeile: `TThread.WaitFor`, `TThread.Synchronize`, `TMonitor.Enter`/`Wait`, Critical Section, Ereignis (`TEvent.WaitFor`), `Sleep` oder ein Handle (`WaitForSingleObject`, `WaitForMultipleObjects`); die Nachrichtenschleife zählt als „wartet auf Nachrichten“.
- Darüber stehen erkannte Muster:
  - Der Hauptthread wartet in `TThread.WaitFor` (etwa im Destruktor eines Threads), ein Thread wartet in `Synchronize` auf ihn: Verklemmung, siehe Regel `synchronize-in-destructor`.
  - Ein Thread wartet in `Synchronize`, der Hauptthread hängt an einer Sperre.
  - Mehrere Threads warten an derselben Stelle auf eine Sperre.
  - Alle Threads warten, keiner läuft.
- Doppelklick wechselt zum Thread und springt auf seine erste eigene Codezeile.
- Wer eine Sperre (`TMonitor`, Critical Section) hält, liefert der Debugger nicht; Atlas nennt nur die Wartenden.

Schalter: `debug.deadlocks`.

<a id="window-atlasdebugcallstack"></a>
#### Atlas-Aufrufstapel

- Atlas > „Atlas-Aufrufstapel“ öffnet ein andockbares Fenster, das bei jedem Halt den Aufrufstapel des aktuellen Threads zeigt: je Rahmen Routine mit Parametern und `Unit.pas:Zeile`.
- Aufeinanderfolgende Rahmen aus RTL, VCL und Bibliotheken stehen zugeklappt als „▸ 7 Aufrufe in VCL“, daneben erste und letzte Routine; Klick, Enter oder Doppelklick klappt auf.
- Parameter heißen wie in der Deklaration (der Server liest die Routine an der Zeile des Rahmens). Atlas wertet sie aus und zeigt Ersatztexte der Visualisierer, Strings in Anführungszeichen und Objekte mit Klasse und `Name`-Feld, etwa `AKunde = TKunde 'Meier'`.
- Die Suche (Strg+F) findet Routine, Unit oder Wert, auch in zugeklappten Gruppen („▸ 7 Aufrufe in VCL · 1 Treffer“); Treffer stehen fett.
- Klick bzw. Enter auf einem Rahmen springt zur Zeile.
- „Kopieren“ (Strg+C) gibt den Stapel als Text oder als Markdown-Liste (`` `Unit.pas:Zeile` ``) in die Zwischenablage, wahlweise nur eigener Code.
- „Mit letztem Halt vergleichen“ stellt den Stapel des letzten Halts an derselben Stelle daneben und markiert geänderte Rahmen und Werte mit „≠“. Atlas merkt sich je Debug-Sitzung höchstens 20 Stellen, solange das Fenster offen ist.
- Grenzen: Die Werte tieferer Rahmen wertet Atlas über die Adresse aus (Objekte und Zeiger); einfache Werte zeigt der Rahmentext der IDE schon. Rahmen anonymer Methoden und Routinen ohne Parameterliste im Implementierungsteil bekommen keine Namen.

Schalter: `debug.callStackWindow` (aus: der Aufrufstack der IDE bleibt, wie er ist), `debug.callStackWindow.evaluateParams`.

<a id="window-atlasdebugparallelstacks"></a>
#### Parallele Aufrufstapel

- Atlas > „Parallele Aufrufstapel“ öffnet ein andockbares Fenster, das bei jedem Halt die Aufrufstapel aller Threads als Baum zeigt, vom Thread-Start (Wurzel) bis zum obersten Rahmen.
- Gleiche Rahmen (gleiche Routine an gleicher Stelle) stehen einmal da mit der Zahl der Threads, etwa „TWorker.Execute (Unit2.pas:30) · 10 Threads“; der Baum verzweigt dort, wo sich die Stapel trennen.
- Knoten des aktuellen Threads stehen fett. Stehen alle Threads eines Knotens in einer Warte-Routine (`TMonitor.Enter`, `WaitForSingleObject`, `Sleep` …), steht „wartend“ dahinter, in der Warnfarbe; die Liste der Routinen ist einstellbar (`debug.parallelStacks.waitRoutines`).
- Filter „Nur eigener Code“ blendet Rahmen aus RTL, VCL und Bibliotheken aus, „Wartend“ zeigt nur wartende Threads.
- Unten stehen die Threads des gewählten Knotens. Enter oder Doppelklick wechselt zum Thread (bei mehreren über eine Auswahlliste) und springt zur Zeile.
- Ab `debug.parallelStacks.maxThreads` Threads (Vorgabe 64) liest Atlas die Stapel abschnittsweise und zeigt den Baum dazwischen, damit die IDE bedienbar bleibt.

Schalter: `debug.parallelStacks`, `debug.parallelStacks.waitRoutines`, `debug.parallelStacks.maxThreads`.

#### Parallel auswerten (#866)

- Atlas > „Parallel auswerten“ öffnet ein andockbares Fenster, das einen oder mehrere Ausdrücke in allen Threads auswertet: eine Zeile je Thread (Kennung, Name, Ort des obersten eigenen Rahmens), eine Spalte je Ausdruck. Bei acht Arbeitern sieht man so auf einen Blick, welcher gerade welchen Auftrag bearbeitet (`FAuftrag.Nr`).
- Ausdrücke kommen über das Eingabefeld und „Hinzufügen“ (oder Enter) dazu; das Kontextmenü einer Spalte ändert oder entfernt den Ausdruck. Sie werden je Projekt gespeichert.
- Ausgewertet wird bei jedem Halt, solange das Fenster sichtbar ist, im Thread selbst mit dem obersten eigenen Rahmen als Ort; der aktuelle Thread bleibt derselbe. Gilt ein Ausdruck in einem Thread nicht (unbekannter Bezeichner), steht dort „–“. Ab 32 Threads wertet Atlas erst auf „Auswerten“ aus.
- Threads ohne eigenen Rahmen (Pool im Leerlauf, Systemthreads) sind ausgeblendet; „Threads ohne eigenen Code zeigen“ blendet sie ein.
- Klick auf einen Spaltenkopf sortiert (Zahlen nach Wert), ein zweiter Klick absteigend. „Nur Zeilen mit …“ im Kontextmenü einer Spalte filtert, etwa die Spalte `Abbrechen` auf `True`. Markierte Threads (⚑, „Threads im Quelltext“) stehen oben.
- Enter oder Doppelklick wechselt zum Thread und springt zur Zeile seines Rahmens.
- Grenze der ToolsAPI: Einen anderen Rahmen als den, den der Debugger für den Thread wählt, kann Atlas nicht vorgeben; Datei und Zeile des eigenen Rahmens bekommt der Debugger als Ort mit.

Schalter: `debug.parallelWatch`.

<a id="window-atlasdebugleaks"></a>
#### Atlas-Lecks

- Endet ein im Debugger gestartetes Programm mit Speicherlecks, liest Atlas den Bericht ein: das Meldungsfenster von `ReportMemoryLeaksOnShutdown` (Text des Fensters, kein Klick) oder die Logdatei von FastMM4/FastMM5 neben der EXE, wenn sie nach dem Start geschrieben wurde. Eine Logdatei mit Aufrufstapeln (FullDebugMode) geht vor.
- Das andockbare Fenster „Atlas-Lecks“ (Atlas > „Atlas-Lecks“) zeigt je Klasse die Zahl der Lecks. Neue Klassen und gestiegene Zahlen gegenüber dem letzten Lauf derselben Konfiguration stehen fett („neu“, „+2 seit dem letzten Lauf“); der Stand liegt in `.atlas-local` neben der .dproj.
- Ohne Aufrufstapel stehen unter jeder Klasse die Stellen im Projekt, die sie erzeugen (`TKlasse.Create…`), mit Bewertung: nie freigegeben, Rückgabe an den Aufrufer, als Argument weitergereicht, Feld frei im Destruktor, Owner, lokal freigegeben, nicht im Programm (Testunits). Die dringlichsten stehen oben.
- Mit Aufrufstapeln stehen dort die Erzeugungsstellen aus dem Bericht, gleiche Stapel zusammengefasst.
- String- und unbekannte Lecks folgen meist aus geleakten Objekten mit solchen Feldern; das Fenster sagt es dazu.
- „Als bekannt markieren“ merkt eine Klasse, „Bekannte ausblenden“ blendet sie aus. Enter oder Doppelklick springt zur Stelle.

Schalter: `debug.leakReport`, `debug.leakReport.compare`, `debug.leakReport.window`.

#### Wer gibt das frei?

- Am Ende jeder Zeile mit `T.Create(…)` steht eine Marke mit der Antwort: grün „frei in Destroy, Z. 48“, „frei in finally, Z. 30“, „Owner Self“, „gehört FListe“ (Liste mit OwnsObjects) oder „Referenzzählung“; gelb „frei in Clear, Z. 70“ (andere Methode), „an Aufrufer zurückgegeben“, „weitergegeben an Registry.Add“ oder „unklar“; rot „nie freigegeben“.
- Rot steht nur, wo eine der Leck-Regeln (`field-not-freed`, `create-without-assignment`, `local-object-not-freed`, `created-result-not-freed`) mit den Einstellungen der Datei meldet: Marke und Problem laufen nie auseinander. Ist die Regel aus, heißt dieselbe Stelle „unklar“.
- Geht das Objekt an eine Routine einer anderen Unit, liest Atlas aus dem Symbolindex, was sie damit macht, auch über mehrere Aufrufe hinweg: „frei in Weg“ (gibt frei, bei Umwegen „frei in Weiter › Weg“), „übernommen von THalter.Create“ (merkt es sich in einem Feld) oder „nur geliehen an StrBreakApart“ (füllt oder liest es nur; die Freigabe bleibt beim Aufrufer). Virtuelle Methoden, Methodenzeiger und Routinen ohne Quelltext bleiben „weitergegeben“.
- Listen tragen zusätzlich „besitzt Elemente“ (`TObjectList` mit OwnsObjects) bzw. „Elemente gehören FListe“, wenn eine zweite Liste derselben Klasse die Elemente besitzt.
- Klick auf die Marke springt zur freigebenden Zeile; der Tooltip erklärt, wie Atlas zur Einstufung kam, bei Rot mit der Meldung der Regel.
- Die Marken kommen vom Server (`atlas.server.ownership`) und werden zusammen mit der normalen Prüfung der Datei neu geholt; gezeichnet werden nur die sichtbaren Zeilen. Ausblenden je Zeile oder Datei über Rechtsklick auf die Marke.

Schalter: `editor.ownershipHints` (Vorgabe aus, Modul Prüfregeln), `editor.ownershipHints.onlyProblems` (nur gelbe und rote Marken).

#### Threads im Quelltext

- Beim Halt steht im Rand an jeder Zeile, an der ein anderer Thread mit seinem obersten eigenen Rahmen steht, ein Zeichen mit der Anzahl; bei acht wartenden Workern an derselben Zeile also „8“. Den aktuellen Thread zeigt die IDE wie bisher.
- Der Tooltip nennt je Thread Kennung, Name und Wartepunkt („⚑ 4120 „Worker“ · wartet in TEvent.WaitFor“); die Links darunter wechseln zum Thread und springen auf seine Zeile.
- Rechtsklick in den Rand, dann Atlas > Debuggen > „Thread markieren“: Markierte Threads tragen ⚑ und stehen im Tooltip, in Auswahllisten und in den parallelen Aufrufstapeln (Kontextmenü „Thread markieren“) oben. Die Markierung gilt für die Sitzung und folgt der Thread-ID. Stehen an der Zeile mehrere Threads, wählt man aus einer Liste; ohne Thread an der Zeile gilt der aktuelle.
- Experimentell (`debug.threadFreeze`, Vorgabe aus): „Thread einfrieren“, „Thread auftauen“ und „Alle Threads auftauen“. Ein eingefrorener Thread läuft beim Fortsetzen nicht weiter; sein Zeichen ist grau, die Statusleiste von Atlas zeigt „2 Threads eingefroren“ (Klick taut alle auf). Atlas hält den Thread mit `SuspendThread` an; das geht nur bei Programmen auf diesem Rechner. Am Ende der Sitzung und beim Abschalten taut Atlas alle auf.

Schalter: `debug.threadsInSource`, `debug.threadFreeze`.

#### Herkunft eingereihter Methoden *(experimentell)*

- Hält das Programm in einer anonymen Methode, die mit `TThread.Queue`, `TThread.Synchronize`, `TThread.ForceQueue`, `TTask.Run`, `TTask.Create` oder `TParallel.For` gestartet wurde, zeigt der Aufrufstapel der IDE nur `CheckSynchronize` bzw. den Thread-Pool. Atlas zeigt dann im Fenster [Atlas-Aufrufstapel](#atlas-aufrufstapel) direkt unter dem Rahmen der anonymen Methode „Eingereiht mit TThread.Queue von Thread 4120“ und darunter kursiv den Stapel der Einreihung, mit Suche, Kopieren und Sprung zur Zeile per Doppelklick; Rahmen der Bibliothek sind wie dort gruppiert. Rahmen unter dem letzten eigenen (Nachrichtenschleife, Thread-Start) entfallen, Parameter der Herkunft wertet Atlas nicht aus, und beim Vergleich mit dem letzten Halt zählt die Herkunft nicht mit. Ist das Fenster nicht offen, zeigt Atlas die Herkunft im Ergebnisfenster (Bibliothek zusammengefasst zu „5 Rahmen der Bibliothek“).
- Gemerkt wird über einen Haltepunkt mit sofortigem Fortsetzen, nicht über einen [Logpunkt](#logpunkte): Logpunkte schreiben nur Text ins Ereignisprotokoll und liefern keinen Aufrufstapel.
- Dafür setzt Atlas beim Start der Sitzung auf jede Aufrufstelle im Projekt einen Haltepunkt der Gruppe Atlas.Herkunft. Hält das Programm dort, merkt Atlas Thread und Stapel und setzt sofort fort. Ein Haltepunkt des Benutzers an derselben Zeile bleibt und hält wie gewohnt.
- Zugeordnet wird der Reihe nach: Der Halt in der Methode einer Aufrufstelle bekommt die älteste noch offene Einreihung dieser Stelle. Je Aufrufstelle merkt Atlas die letzten `debug.asyncOrigin.maxPerSite` (Vorgabe 20).
- Erfasst werden nur Aufrufe mit Klassennamen (`TThread.Queue(…)`), ein `Synchronize(…)` in einer Methode eines Threads nicht.
- Das Anhalten an jeder Aufrufstelle bremst das Programm; die Statusleiste von Atlas zeigt „Herkunft: 12 Aufrufstellen“ in Gelb, solange die Haltepunkte stehen.

Schalter: `debug.asyncOrigin`, `debug.asyncOrigin.maxPerSite`.

## Langen Build melden (#535)

Dauert ein Build des Benutzers länger als `build.notifyAfterSeconds` Sekunden (Vorgabe 20, 0 schaltet ab) und steht die IDE beim Ende nicht im Vordergrund, blinkt ihr Taskleistenknopf bis zur Rückkehr, und Windows zeigt eine Benachrichtigung mit Ergebnis, Dauer und Zahl der Fehler, Warnungen und Hinweise. Ein Klick holt die IDE nach vorn und springt zur ersten Fehlermeldung. Atlas-Prüfungen im Hintergrund melden nie. Der Eintrag „Build fertig“ in der Benachrichtigungszentrale (`notifications.enabled`) bleibt unverändert; die Meldung außerhalb der IDE setzt die Zentrale voraus.

Schalter: `build.notifyAfterSeconds`.

## Kompilierreihenfolge der Projektgruppe prüfen (#557)

Atlas prüft vor jedem Gruppen-Build (Make und Build) und auf Befehl (Befehl „Atlas: Projektgruppe prüfen …“), ob jedes Package, das ein Projekt der Gruppe benötigt, vor ihm gebaut wird oder in der `.groupproj` als Abhängigkeit eingetragen ist. Den Befund (falsche Reihenfolge, Zyklus mit Weg) liefert der Server (`atlas.server.groupOrder`) aus der gespeicherten Gruppe; er steht als Zeile in der Gruppe Atlas des Meldungsfensters. Der Befehl bietet je falscher Reihenfolge an, die Abhängigkeit in die `.groupproj` einzutragen; geschrieben wird erst nach „Ja“. Ohne Befund schweigt die Prüfung vor dem Build.

Schalter: `build.checkGroupOrder`.

## Ausgabeordner der Projektgruppe prüfen (#562)

Schreiben zwei Projekte der Gruppe ihre `.dcu` in denselben Ordner, aber mit anderen bedingten Symbolen, einer anderen Plattform oder anderen codewirksamen Schaltern (`DCC_Optimize`, `DCC_RangeChecking`, `DCC_IntegerOverflowCheck`, `DCC_GenerateStackFrames`, `DCC_AssertionsAtRuntime`, `DCC_DebugInformation`), überschreiben sie sich gegenseitig die Units, und Fehler treten scheinbar zufällig auf. Die Prüfung der Kompilierreihenfolge (vor jedem Gruppen-Build und mit dem Befehl „Atlas: Projektgruppe prüfen …“) vergleicht dafür alle Projekte, Konfigurationen und Plattformen der Gruppe: `DCC_DcuOutput` nach dem Einsetzen von `$(Platform)` und `$(Config)`, außerdem die Ausgabedateien (`DCC_ExeOutput`, `DCC_BplOutput`, `DCC_DcpOutput`). Die Meldung in der Gruppe Atlas des Meldungsfensters nennt beide Projekte mit Konfiguration und Plattform, den gemeinsamen Ordner und den Unterschied, z. B. „Tests definiert zusätzlich TESTING“, und schlägt getrennte Ordner mit `$(MSBuildProjectName)` im Pfad vor. Je Projektpaar und Ordner gibt es eine Meldung. Der Server liefert die Befunde (`atlas.server.groupOrder` mit `"outputDirs": true`); nicht lesbare Projekte bleiben außen vor.

Schalter: `build.checkOutputDirs`.

## Sauber neu bauen, wenn der Make der IDE nicht reicht (#569)

Der Make der IDE übersetzt nur Units, deren Quelltext neuer ist als die `.dcu`. In mehreren Lagen reicht das nicht: nach einem Branch-Wechsel, Merge, Pull, `svn update`/`svn switch`, Stash, Zurücksetzen oder dem Kopieren aus einer Sicherung (viele Dateien auf einmal, auch mit älterem Zeitstempel als die `.dcu`), nach geänderten bedingten Symbolen oder Schaltern in den Projektoptionen, geänderten Include-Dateien, Suchpfaden oder Ausgabeordnern und nach einem Delphi-Update (andere Compilerversion). Der Build liefert dann irreführende Fehler (F2051, F2063, interne Fehler) oder ein Programm mit altem Code.

Atlas speichert bei jedem erfolgreichen Build je Projekt, Konfiguration und Plattform einen Fingerabdruck im Cache (`%LOCALAPPDATA%\Atlas\Fingerprint`): den Inhalt (SHA-256) aller Units und Include-Dateien, die das Projekt erreicht, die bedingten Symbole, die codewirksamen Schalter (`DCC_Optimize`, `DCC_RangeChecking`, `DCC_IntegerOverflowCheck`, `DCC_GenerateStackFrames`, `DCC_AssertionsAtRuntime`, `DCC_DebugInformation`, `DCC_Alignment`, `DCC_MinimumEnumSize`, `DCC_WriteableConstants`, `DCC_ImportedDataReferences`), die Namensräume, die Suchpfade, den DCU-Ausgabeordner und die Compilerversion. Der Vergleich beruht auf dem Inhalt, nicht auf Zeitstempeln; er geht mit Git, SVN und ohne Versionsverwaltung. Der Server (`atlas.server.buildFingerprint`) hält die Hashes je Zeitstempel und Größe fest, ein Vergleich liest also nur die Dateien, die sich verändert haben, und wartet nie auf den Aufbau des Uses-Graphen.

Daraus folgt, was neu zu übersetzen ist: Änderte sich ein Symbol, ein Schalter, ein Suchpfad, der Ausgabeordner oder der Compiler, das ganze Projekt (die `.dcu` in den Ausgabeordnern des Projekts, zu denen es Quelltext gibt: Der Server nennt dafür alle Units mit Quelltext auf den Suchpfaden im Feld `sourceUnits`; `.dcu` ohne Quelltext, etwa nur als DCU gelieferte Komponenten, bleiben. Schickt ein älterer Server die Liste nicht, löscht Atlas nichts und meldet das); sonst die geänderten Units, die Units, die eine geänderte Include-Datei einbinden, und alle Units, die von ihnen abhängen (Uses-Graph). Atlas löscht dafür nur `.dcu`-Dateien; den Neubau macht der Make der IDE.

Einstellung `build.autoRebuild`: `ask` (Vorgabe) bricht den Build ab, nennt den Grund im Meldungsfenster und fragt einmal („Seit dem letzten erfolgreichen Build hat sich einiges geändert: … Das ganze Projekt jetzt neu bauen? Dazu löscht Atlas N .dcu in <Ordner>.“); nach „Ja“ löscht Atlas die `.dcu` und startet einen Build, nach „Nein“ läuft der nächste Build wie sonst und Atlas fragt für denselben Befund nicht noch einmal. `always` löscht ohne Rückfrage vor dem Compile und meldet es im Meldungsfenster. `never` greift nicht ein. Nur Builds des Benutzers zählen, nicht die Hintergrundprüfung und nicht Aufträge anderer (MCP).

Der Befund entsteht im Hintergrund: Atlas fragt den Server alle 5 s für das aktive Projekt und vor jedem Build; liegt er beim Build noch nicht vor (der erste Build nach einer externen Änderung innerhalb weniger Sekunden), greift Atlas erst beim nächsten Build ein. Ohne gespeicherten Fingerabdruck (erster Build nach der Einführung, anderer Rechner) greift Atlas nie ein; der erste erfolgreiche Build legt ihn an. Bibliotheks-Units außerhalb des Projekts (Suchpfade) zählen nicht, ihre Änderung fängt nur die geänderte Compilerversion ab.

Schalter: `build.autoRebuild`.

## Nur betroffene Projekte der Gruppe bauen (#565)

„Alle aktualisieren“ läuft durch alle Projekte der Gruppe, auch wenn sich nur eine Unit eines Projekts geändert hat. Der Befehl „Atlas: Betroffene Projekte der Gruppe bauen …“ (Menü Atlas) baut nur, was neu zu bauen ist: die Projekte mit einer seit ihrem letzten erfolgreichen Build geänderten Unit oder Include-Datei (Fingerabdruck aus #569), mit geänderten Optionen oder ohne gespeicherten Stand („noch nie gebaut“), und jedes Projekt, das ein betroffenes Package nutzt (`requires`, `DCCReference` auf die `.dcp`, Laufzeit-Package in `DCC_UsePackage` oder eine Abhängigkeit in der `.groupproj`), über mehrere Stufen.

Der Server (`atlas.server.groupAffected`) liest die `.groupproj` samt Packages, fragt den Fingerabdruck je Projekt (Konfiguration und Plattform, wie die IDE sie eingestellt hat) und liefert die betroffenen Projekte in Bau-Reihenfolge: Ein Package steht vor den Projekten, die es nutzen, sonst gilt die Reihenfolge der Gruppe. Atlas zeigt die Liste mit dem Grund je Projekt („`Core.Utils` geändert“, „hängt von `Core` ab“); einzelne Projekte lassen sich abwählen. Dann baut Atlas die gewählten in dieser Reihenfolge (Make) über die Compile-Dienste der IDE; das Ergebnis erscheint wie bei jedem Gruppen-Build. Ist nichts betroffen, steht „Nichts zu tun“ im Meldungsfenster, es startet kein Build.

Grenzen: Der Fingerabdruck entsteht nur, solange `build.autoRebuild` nicht `never` ist (der Teil, der ihn nach jedem erfolgreichen Build speichert, läuft dann nicht); ohne Stand gilt ein Projekt als „noch nie gebaut“. Ist der Index eines Projekts noch nicht fertig, wird es nicht bewertet und im Meldungsfenster genannt; der Befehl wartet nie. Bibliotheks-Units außerhalb der Projekte sind nicht erfasst. Es gibt keinen eigenen Schalter; der Befehl ist ein Befehl auf Abruf.
## Was hat den Build kaputt gemacht? (#555)

Nach einem fehlgeschlagenen Build ist oft unklar, welche Änderung schuld ist. Atlas merkt sich nach jedem erfolgreichen Build, den Sie selbst angestoßen haben (Make oder Build, keine Hintergrundprüfung und kein Build auf Anfrage eines Assistenten), den Stand der Quelltexte des Projekts: nur die Units, die zum Projekt gehören, und nur Inhalte, die sich geändert haben (ein Inhalt liegt nur einmal im Cache, unter `Snapshots` im Atlas-Cache, ein Ordner je Projekt, Konfiguration und Plattform). Behalten werden die letzten `build.snapshots` Stände (Vorgabe 5, 0 = aus); die Stände bleiben beim Schließen des Projekts erhalten.

Scheitert ein Build, steht in der Gruppe Atlas des Meldungsfensters eine Zeile „Seit dem letzten erfolgreichen Build geändert (n): …“; Dateien mit Fehlern stehen vorn und tragen den Zusatz „Fehler“. Der Befehl „Atlas: Was hat den Build kaputt gemacht? …“ (Atlas-Menü) zeigt dieselben Dateien als Liste (geändert, neu, entfernt; die mit Fehlern oben). Doppelklick oder „Vergleichen“ öffnet den Unterschied der Datei zu ihrem Stand beim letzten erfolgreichen Build; die Datei wird mit dem Editorpuffer verglichen, nicht mit der Platte.

Der Server (`atlas.server.buildSnapshots`, Betriebsarten `store`, `changes`, `file`) nutzt den Fingerabdruck aus #569 (gleiche Dateimenge, gleiche Prüfsummen) und wartet nie auf den Index: Ist er noch nicht fertig, wird nichts gespeichert und nichts gemeldet; der Befehl sagt es dann.

Grenzen: Die Inhalte liegen unkomprimiert im Cache. Der Vergleich nutzt die eigene Diff-Ansicht von Atlas, nicht die der IDE. Hinweise auf bereits eingecheckte Änderungen aus der Versionsverwaltung (#571) gibt es noch nicht.

Schalter: `build.snapshots` (Zahl, 0 bis 50).

## Build-Dauer im Blick behalten (#570)

Dauert ein Build auffällig lange, sagt Atlas es: Jeder Build merkt sich seine Dauer im Verlauf der Builds (#518, die letzten 20 je Projekt, nur im Speicher). Braucht ein erfolgreicher Build mehr als `build.slowBuildPercent` Prozent (Vorgabe 200, also das Doppelte) des Medians der letzten 20 vergleichbaren Builds, steht eine Zeile in der Gruppe Atlas des Meldungsfensters: „Der Build von … dauerte …, der Median der letzten n vergleichbaren Builds liegt bei … (250 %). Seit dem letzten Build: 12 Unit(s) geändert (…)“. Vergleichbar sind erfolgreiche Builds desselben Projekts, derselben Konfiguration und Plattform und derselben Art (Make gegen Make, Build gegen Build): Ein Neubau nach mehreren Make-Läufen löst deshalb keinen Hinweis aus. Mit weniger als fünf Vergleichswerten gibt es kein Urteil.

Die Ursache stammt aus dem Vergleich mit dem letzten gespeicherten Stand (#555): geänderte, neue und entfernte Units, ein Neubau durch Atlas (#569) oder „keine Quelltextänderung; Optionen, Packages, Suchpfade oder die Umgebung prüfen“. Änderungen an Optionen und Packages erkennt Atlas nicht selbst.

Das Fenster „Compilermeldungen“ zeigt rechts neben dem Verlauf ein Balkendiagramm der Dauern (ältester Build links, Linie beim Median; der Hinweis nennt den Wert).

Schalter: `build.slowBuildPercent` (Prozent, 0 = aus, bis 1000).

## Veraltete und fremde DCUs erkennen (#552)

F2051 („Unit wurde mit einer anderen Version kompiliert“) und rätselhafte F2063 entstehen oft durch alte oder doppelte `.dcu`-Dateien im Suchpfad. Nach einem Compile mit F2051, F2063 oder F2084 und auf Befehl („Atlas: DCUs prüfen …“) sieht der Server (`atlas.server.dcuCheck`) den Ausgabeordner des Projekts, seinen Suchpfad und die Bibliothekspfade der IDE durch:

- **Doppelt:** dieselbe Unit als `.dcu` in mehreren Ordnern. Die Kopie im Ausgabeordner bleibt, sonst die unter dem RAD-Studio-Ordner, sonst die neueste; die übrigen werden angeboten.
- **Veraltet:** Eine `.dcu` außerhalb des Ausgabeordners ist älter als die `.pas` derselben Unit (zwei Sekunden Toleranz für FAT).
- **Fremde Version:** Die ersten vier Bytes der `.dcu` weichen von denen der `.dcu` unter dem RAD-Studio-Ordner ab, also von der installierten Delphi-Version. Die Prüfung läuft nur, wenn mindestens drei `.dcu` dort denselben Kopf haben; sonst sagt das Meldungsfenster, dass die Herkunft nicht geprüft wurde.

Jeder Befund ist eine Zeile in der Gruppe Atlas des Meldungsfensters mit den Dateien und ihren Daten. Nach einem Compilerfehler tut Atlas nur das. Der Befehl fragt, ob die angebotenen `.dcu` in den Papierkorb verschoben werden sollen, und baut das Projekt neu (Make). Dateien unter dem Installationsordner von RAD Studio werden nie angeboten; der Papierkorb-Schritt lehnt außerdem alles ab, was keine `.dcu` ist.

Schalter: `build.checkDcus` (der Befehl geht auch ohne).
