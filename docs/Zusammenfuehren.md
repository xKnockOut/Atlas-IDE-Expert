# Pull Requests zusammenführen

Viele Pull Requests laufen gleichzeitig gegen den Integrationsbranch `main-merging`. Damit ein Merge die übrigen nicht jedes Mal konfliktbehaftet macht, ändert ein Pull Request die Stellen nicht mehr, die alle gemeinsam haben, und die übrigen Konflikte löst ein Skript.

## Was ein Pull Request nicht anfasst

| Stelle | Stattdessen |
|---|---|
| `CHANGELOG.md` | Eintrag als Fragment in `changelog.d/` (Aufbau in `changelog.d/README.md`). Der Release übernimmt die Fragmente. Die CI meldet neue Einträge direkt in `CHANGELOG.md` als Fehler. |
| Vertragsversion `cAtlasCoreContractVersion` | Nennt das Release, zu dem Base gehört: Major · 10000 + Minor · 100 + Patch (2.4.0 = 20400, 2.3.5 = 20305). Nennt sie noch das letzte Release und ändert sich ein Vertrag von Base, auf das kommende setzen, sonst stehen lassen. Nach einem Vorab-Tag (v2.4.0-rc.1) bleibt sie bis zum Release bei dessen Nummer. `Tools/Check-ContractVersion.ps1` prüft das in der CI. Keine neue Zeile in der Versionsliste im Kommentar. |
| Pakettabelle im README (Spalten Umfang und Units) | Neue Funktionen als Aufzählungspunkt unter „Features“ bzw. „Funktionen“ und auf der Funktionsseite in `docs/features`. Die Spalte Units erneuert `Tools/Set-Version.ps1` beim Release. |
| Erzeugte Dateien von Hand | Nur über ihr Werkzeug ändern: `Tools/Update-ConfigDoc.ps1` (Einstellungsdoku, `*SchemaData.pas`, `ProfileData.pas`, `ScopeData.pas`), `Tools/Update-RuleCatalog.ps1` (Regeldoku, `Rules.Catalog.Data*.pas`, Regelzahlen im README). |

Erzeugte Dateien tragen in `.gitattributes` die Markierung `linguist-generated`; GitHub klappt sie im Diff zu.

## Erzeugte Dateien auf Prepare/**

Auf `Prepare/**` (derzeit `Prepare/v2.5.0`) ändern Pull Requests erzeugte Dateien nicht, denn parallele Pull Requests kollidierten sonst bei fast jedem Merge (GitHub wendet keine Merge-Treiber aus `.gitattributes` an):

- `Tools/Check-GeneratedUntouched.ps1 -Base <Ziel>` lässt die CI scheitern, wenn ein Pull Request sie ändert (`Tools/Check-GeneratedUntouched.ps1 -ListFiles` nennt sie; in README.md, README_DE.md und den Seiten Code-Analyse zählen nur die Regelzahlen, Abschnitt `mixed` in `Tools/CI/generated-files.json`).
- Vor Bau und Prüfungen erzeugt die CI sie im Lauf neu (`Tools/Update-Generated.ps1`), die Schritte „aktuell“ gelten also für den Stand mit dem Pull Request.
- Der Workflow `erzeugte-dateien.yml` schreibt sie nach jedem Push auf `Prepare/**` zurück (Commit „Erzeugte Dateien aktualisiert (automatisch)“), damit der Branch mit Delphi baut.
- Lokal: nach Quelländerungen `pwsh Tools/Update-Generated.ps1`, bauen und testen, vor dem Commit zurücksetzen: `git checkout origin/Prepare/v2.5.0 -- $(pwsh Tools/Check-GeneratedUntouched.ps1 -ListFiles)`, in den vier gemischten Dateien nur die Regelzahlen.
- Abgleich von `main-merging` nach `Prepare/**`: Der Merge bringt erzeugte Dateien mit; Label `erzeugte-dateien-ok` am Pull Request setzen (gilt auch für die Changelog-Prüfung: Der Merge bringt Einträge in `CHANGELOG.md` mit).
- Nach `main-merging` (geschützt, kein Zurückschreiben) gilt weiter der Ablauf unten; der Abschluss-Pull-Request von `Prepare/**` erzeugt sie neu.

## Ablauf vor dem Push

1. Arbeit committen.
2. `python3 Tools/Merge-Integration.py` mergt `origin/main-merging` ein (flache Klone vertieft es selbst) und löst:
   - erzeugte Dateien: Stand von `main-merging`, danach neu erzeugt mit den beiden Werkzeugen oben (braucht `pwsh`; fehlt es, nennt das Skript die Befehle und endet mit Code 2),
   - reine Ergänzungen beider Seiten an derselben Stelle in `.dpr`, `.dpk`, `.dproj`, `Tools/Linux/FpcTests.txt` und Markdown (Unit-Listen, Tabellenzeilen, Aufzählungen): beide behalten,
   - Markdown-Zeilen, die sich nur in Zahlen unterscheiden: Stand von `main-merging`, die Regelzahlen erzeugt `Update-RuleCatalog.ps1` neu,
   - die Baseline wortgleicher Rümpfe `atlas-duplicates.json`: Stand von `main-merging`, danach neu geschrieben mit `AtlasServer --check . --check-duplicates --update-baseline` (gebauter Server unter `Output/` oder im PATH; fehlt er, nennt das Skript den Befehl und endet mit Code 2).
   - die Liste der Aufwärm-Routinen `Tools/TestWarmUps.baseline.json`: Stand von `main-merging`, danach neu geschrieben mit `pwsh Tools/Check-TestWarmUps.ps1 -Update`.

   Wer Kopien zusammenlegt, schreibt die Baseline mit demselben Befehl neu und checkt sie mit ein; sonst scheitert der Schritt „Wortgleiche Rümpfe“ der CI an den toten Einträgen. Neue Kopien gehören nicht in die Baseline: `Tools/Check-Baselines.ps1` vergleicht sie je Gruppe mit `main-merging` und meldet jede neue Gruppe und jede Gruppe mit mehr Fassungen, auch wenn die Summe sinkt. Das Merge-Skript nennt solche Gruppen schon beim Neuschreiben. Gibt es einen Grund, eine Kopie zu behalten, steht er in der Beschreibung des Pull Requests in einer Zeile `Neue Kopien: <Grund>`; danach den Lauf der Prüfung neu starten, die Befunde werden dann zu Warnungen.

   Dasselbe gilt für die Klassengröße (`metric-class-size`, Grenzwert 40). Muss eine Korrektur einer vollen Klasse ein Mitglied hinzufügen, etwa kurz vor einem Release, ist ein Umbau an Ort und Stelle der falsche Zeitpunkt. Dann darf der Pull Request die Klasse in die Baseline ihres Packages aufnehmen (`AtlasServer --check Packages/<Package>/<Package>.dproj --update-baseline`, im Diff nur diesen Eintrag behalten) und trägt je Klasse eine Zeile in der Beschreibung:

   ```
   Größere Klasse: TAtlasStructureFrame – Korrektur des Takts vor dem Release, Teilung im nächsten Meilenstein
   ```

   `Tools/Check-Baselines.ps1` lässt die Summe der Einträge zu `metric-class-size` dann je begründeter Klasse um einen steigen und nennt Name und Grund als Warnung; die Klasse muss in einer Datei mit einem solchen Eintrag deklariert sein, Zeilen ohne Grund und doppelte Namen zählen nicht. Die Ausnahme ist befristet: Für die Teilung gibt es ein Issue im nächsten Meilenstein, und sie entfernt den Eintrag wieder; die Baseline darf wie jede andere nur schrumpfen. Häufen sich solche Einträge bei einer Art von Klasse, ist der Grenzwert für diese Art falsch, nicht die Klasse. Einen Record nur zum Senken der Zahl einzuführen, ist kein Ausweg (`docs/Regeln.md`, `metric-class-size`).

   Was übrig bleibt, sind echte Konflikte (beide Seiten ändern dieselbe Zeile, Quelltext, JSON). Das Skript nennt sie und lässt den Merge offen; von Hand lösen, `git add`, `git commit --no-edit`.
3. Prüfungen wie gewohnt (`pwsh Tools/Check-*.ps1`, FPC-Bau und -Tests), dann pushen.
4. Pull Request nach `main-merging` öffnen und das automatische Zusammenführen einschalten (Merge-Methode „Merge commit“). GitHub führt ihn zusammen, sobald die Pflichtprüfung grün ist. Ein Pull Request muss dafür nicht auf dem neuesten Stand von `main-merging` sein; GitHub prüft in der CI ohnehin den Stand nach dem Merge.
5. Meldet GitHub danach doch einen Konflikt, Schritt 2 wiederholen und pushen. Ein neuer CI-Lauf ist dann nur für den eigenen Pull Request nötig.

Nach jedem Merge laufen die Prüfungen und der FPC-Bau auch auf `main-merging`. Bricht dort etwas, das in beiden Pull Requests einzeln grün war (zwei Änderungen passen inhaltlich nicht zusammen), behebt das der Pull Request, der zuletzt gemergt wurde.

## Automatischer Abgleich

Der Workflow „PRs abgleichen“ (`.github/workflows/pr-abgleich.yml`, Skript `Tools/CI/Abgleich-PRs.py`) läuft nach jedem Push auf `main-merging` und alle 30 Minuten. Er sieht sich jeden offenen Pull Request nach `main-merging` von einem Branch `claude/…` an (keine Entwürfe):

- Ohne Konflikt bleibt der Pull Request unangetastet. Auto-Merge braucht keinen aktuellen Stand, und ein Push würde nur die CI neu starten.
- Hat er einen Konflikt mit `main-merging`, oder ändern beide Seiten Quellen erzeugter Dateien (`schemas/`, `Setup/Profile/`, `Packages/Atlas.Common/Katalog/`), mergt der Workflow `main-merging` mit `Tools/Merge-Integration.py` ein und pusht das Ergebnis auf den Branch (nur mit dem Secret `ABGLEICH_TOKEN`, siehe unten). Danach laufen die Prüfungen des Pull Requests neu. Ohne das Secret bekommt der Pull Request stattdessen Label und Kommentar, und der Thread gleicht selbst ab.
- Bleibt ein echter Konflikt, bekommt der Pull Request das Label „Konflikt mit main-merging“ und einen Kommentar mit den offenen Dateien. Den Konflikt löst der Thread wie in Schritt 2 oben. Das Label verschwindet beim nächsten Lauf ohne Konflikt.

Der Workflow pusht nie mit `--force`. Hat der Thread inzwischen selbst gepusht, versucht es der nächste Lauf erneut. Umgekehrt holt `Tools/Merge-Integration.py` vom Abgleich gepushte Commits (`origin/<eigener Branch>`) vor dem Merge von `main-merging` selbst ein, damit der nächste Push des Threads nicht als „non-fast-forward“ scheitert. Wer ohne das Skript pusht, holt den Branch vorher mit `git pull --no-rebase` ein.

## Rotes main-merging

Scheitert „Package-Abhängigkeiten“ oder „AtlasServer für Linux“ nach einem Push auf `main-merging` oder `Prepare/**`, legt der Job `melden` (`Tools/CI/Melde-Integrationsstand.py`) je Branch ein Issue mit Label „<Branch> rot“ an (z. B. „main-merging rot“, „Prepare/v2.5.0 rot“) und kommentiert den Pull Request, dessen Merge den Stand erzeugt hat. Weitere rote Läufe kommentieren das Issue; der erste grüne Lauf danach schließt es. Dasselbe melden die Nachtläufe „Modulgrenzen (nachts)“ und „Testabdeckung (Linux)“ für den Stand der Entwicklung: den höchsten Branch `Prepare/v*`, ohne einen solchen `main-merging` (`Tools/CI/Get-DevelopmentBranch.py`).

## CI-Läufe auswerten

Zwei Skripte in `Tools/CI` lesen die Läufe über die REST-API (`gh api`, Anmeldung wie bei gh; kein Token im Repository) und ändern nichts:

- `python3 Tools/CI/Get-CiFailures.py --pr <Nummer>` (oder `--sha <Commit>`, `--run <Lauf-ID>`) fasst die roten Läufe zusammen: je gescheitertem Job Schritt und Exit-Code, die `::error`-Meldungen, gescheiterte Tests (`FAIL …`), die Meldungen der Duplikatprüfung („New copy: … versions“ mit den Fundstellen) und die letzte Ausgabe vor dem Abbruch. Sammeljobs wie `bauen` und `check`, die nur Ergebnisse anderer Jobs auswerten, stehen dort als „Folgefehler von …“ mit dem eigentlich gescheiterten Job. Exit-Code 1, wenn ein Lauf rot ist.
- `python3 Tools/CI/Get-CoverageRun.py [--branch main] [--runs 5]` zeigt die letzten Läufe des Nachtlaufs `coverage.yml` (sie stehen unter `main`, weil GitHub Zeitpläne dort startet; gemessen ist der Stand der Entwicklung) und für einen roten jüngsten Lauf die Bereiche unter ihrer Untergrenze als Tabelle (Bereich, Untergrenze, gemessen, Abstand). Die Zahlen stammen aus dem Job-Log (Zeilen „Abdeckung <Bereich>: sinkt, Untergrenze …, gemessen …“ des Schritts mit `Measure-Coverage.sh`), denn das Artefakt `coverage-units.tsv` ist nicht überall abrufbar; `--artifact <Ordner>` versucht es zusätzlich. Exit-Code 1, wenn ein Bereich darunter liegt, 2 bei einem anderen Fehler.

## Mergen, wenn grün

Pull Requests gegen `Prepare/**` führt zusammen, wer sie betreut (kein Auto-Merge). Ablauf je Pull Request:

1. Check-Runs des Head-Commits: Die Pflichtprüfungen `check`, `bauen` und `fpc-tests` sind vorhanden, und alle Check-Runs sind abgeschlossen mit `success` oder `skipped`. Fehlt eine Pflichtprüfung, ist der Head noch nicht geprüft: Kurz nach einem Push gibt es erst die Check-Runs von „Server und Tests“, und ohne Branch-Schutz auf `Prepare/**` hält GitHub den Merge nicht auf. Nur „Delphi-Bau und Tests“ darf `neutral` sein (ohne Delphi-Runner meldet der Job neutral). Bei wiederholten Läufen zählt der jüngste.
2. `mergeable_state` lesen. Nach einem Merge auf der Basis steht er eine Weile auf `unknown`: kurz warten und neu lesen, bis `clean`. Bei `dirty` die Basis einmergen (`git merge`, kein Rebase), pushen und von vorn beginnen.
3. Squash-Merge mit festem `sha` des geprüften Heads, damit kein inzwischen geänderter Head gemergt wird (REST: `PUT /repos/{owner}/{repo}/pulls/{Nummer}/merge` mit `merge_method=squash` und `sha`).
4. „Closes #N“ schließt das Issue nur bei einem Merge in den Standardbranch; gegen `Prepare/**` das Issue von Hand mit Kommentar schließen. Deutsche Wörter wie „Löst #N“ erkennt GitHub nie.
5. Ändert der Pull Request Delphi-Code, der nur unter FPC gebaut wurde, Label „Ungebaut in Delphi (nur FPC)“ setzen.

`python3 Tools/CI/Merge-WhenGreen.py --pr <Nummer>` prüft die Schritte 1 und 2 und meldet, ob der Pull Request mergebar ist (`--wait`, Vorgabe 300 s, und `--interval`, Vorgabe 15 s, für das Warten auf `clean`). Nur mit `--merge` mergt es (Schritt 3); zu den Schritten 4 und 5 gibt es Hinweise aus. Exit-Code 0 gemergt bzw. mergebar, 1 Prüfungen nicht grün oder API nicht erreichbar (nichts gemergt), 2 nicht mergebar (Konflikt, Zeit abgelaufen, Head geändert, geschlossen), 3 GitHub lehnt den Merge ab. Das Skript läuft nie von selbst, etwa aus einem Workflow.

Die Tests der drei Skripte (`Tools/Linux/Tests/test_get_ci_failures.py`, `test_get_coverage_run.py`, `test_merge_when_green.py`) arbeiten mit aufgezeichneten, gekürzten API-Antworten in `Tools/Linux/Tests/fixtures/ci` und laufen ohne Netz mit den übrigen Tests der Linux-Skripte (`python3 -I -m unittest discover Tools/Linux/Tests`, Job `fpc-tests`).

## Units umbenennen

Units umbenennen oder verschieben nur mit `python3 Tools/Rename-Units.py <Tabelle.tsv>` (je Zeile `alt<TAB>neu[<TAB>Zielordner]`, `--dry-run` zeigt nur). Das Skript verschiebt Unit, Formular und Testunits (`alt.Tests` → `neu.Tests`) mit `git mv` und zieht Namen und Pfade in allen versionierten Textdateien nach: uses-Klauseln, qualifizierte Bezeichner, `.dpk`, `.dpr`, `.dproj`, `atlas.json`, Baselines, Skripte und Doku. `CHANGELOG.md`, Release-Notizen und ADRs bleiben, wie sie sind. Ein Pfad wird nur ersetzt, wenn er auf die verschobene Datei zeigt; was sich nicht zuordnen lässt, meldet es als Warnung. Danach `pwsh Tools/Check-PackageDependencies.ps1`, bei geänderten Fingerabdrücken die Baselines neu schreiben (`--update-baseline`), und mit Delphi bauen: FPC übersetzt die IDE-Packages nicht.

## Konstante Arrays

`Tools/Check-ConstArrays.py` (in `check`) vergleicht die Elemente jeder Konstante `array[<Aufzählung oder Bereich>] of …` mit der Aufzählung. Delphi bricht bei einer Abweichung ab (E2072); FPC übersetzt Plugin-Units mit VCL nicht und merkt es dort nicht. Wer einer Aufzählung einen Wert hinzufügt, ergänzt alle Namenslisten dazu.

## Prüfzeit

Die drei Pflichtprüfungen `check`, `bauen` und `fpc-tests` sammeln nur Ergebnisse oder laufen selbst kurz; die eigentliche Arbeit verteilt sich auf gleichzeitige Jobs. So bestimmt der längste Teil die Dauer, nicht die Summe, und die Namen im Branch-Schutz bleiben gleich.

- „Package-Abhängigkeiten“: `pruefungen` (alle Check-Skripte nacheinander, etwa zehn Minuten) und `modulgrenzen` (Selbsttest der Modulgrenzen `Tools/Test-PackageDependencies.ps1`, fünf Teile über `-Shard`/`-Shards`). `check` ist grün, wenn beide grün sind. Der Selbsttest ruft je Fall die ganze Prüfung auf (etwa drei Minuten je Fall, nacheinander über eine Stunde). Er prüft nur das Prüfskript, nicht den Quelltext, und läuft deshalb nur bei einer Änderung, die ihn betrifft: an der Prüfung und ihren Fällen, den Verträgen in Base, dem Workflow, `atlas.json` (ohne Ausnahmen, die kein Fall nennt) oder an einer gelöschten bzw. verschobenen Unit, die ein Fall beim Namen nennt. Das entscheidet `Tools/CI/Get-BoundaryScope.py` (Job `umfang`): im Pull Request gegen das Ziel, nach einem Push gegen den letzten grünen Lauf auf dem Branch, damit auch die Änderungen ersetzter wartender Läufe zählen. Von Hand (`workflow_dispatch`) läuft er immer. Dazu prüft „Modulgrenzen (nachts)“ (`module-boundaries-nightly.yml`) jede Nacht den höchsten Branch `Prepare/v*`, ohne einen solchen `main-merging`, und meldet Rot als Issue; GitHub startet den Zeitplan erst, wenn die Datei auf `main` liegt.
- „AtlasServer für Linux“: `server` übersetzt den Server (etwa sechs Minuten) und reicht ihn als Artefakt weiter. `pruefen` prüft damit in vier Jobs: drei Teile der Plugin-Packages (`ATLAS_SHARD` in `Tools/Linux/Check-PluginPackages.sh`, verteilt nach Zahl der Units; Base ist allein ein Teil) und ein Teil mit Metriken, Kopien und Regex-Probe. `bauen` ist grün, wenn Bau und alle Teile grün sind, und ersetzt auf `main` danach das Release `cloud-linux`. Parallel laufen die DUnitX-Tests unter FPC in `fpc-tests`.
- Index-Cache (#2995): Der Symbolindex ist der größte Teil eines Prüflaufs (etwa 90 s je Plugin-Package, warm etwa 6 s). Jeder Push auf `main`, `main-merging` oder `Release/**` speichert den Cache-Ordner der drei Teile mit `actions/cache/save` unter `atlas-index-f<Formatversion>-t<Teil>-<sha>` (die Formatversion liest `Tools/Linux/Fetch-IndexCache.sh --format-version` aus `Atlas.Common.Index.Cache`); Pull Requests stellen den jüngsten Stand ihres Teils mit `actions/cache/restore` wieder her (GitHub gibt ihnen die Caches ihres Zielbranches und des Standardbranches, ein Pull Request nach `Prepare/**` bekommt also die von `main`) und geben ihn mit `--index-cache` an `Check-PluginPackages.sh` weiter. Fehlt der Cache, hat er eine andere Formatversion oder ist er beschädigt, baut der Server den Index neu auf; der Job bricht deshalb nie ab. Geänderte Units erkennt der Server an Zeitstempel oder Inhaltshash (nach `actions/checkout` sind alle Zeitstempel neu, es entscheidet der Hash), die Befunde bleiben gleich. Der Index nennt Dateien mit absolutem Pfad, auch im Schlüssel des Projekt-Caches: Die Prüfläufe gehen deshalb über einen Verweis unter `ATLAS_CLOUD_ROOT` (`/home/user/<Repository>`, der Ordner der Cloud-Umgebungen) auf den Checkout. Auf `main` legt `bauen` aus den drei Teilen ein Paket `AtlasIndex-f<Format>-x86_64-linux.tar.xz` in das Release `cloud-linux`; `Tools/Linux/Fetch-IndexCache.sh` lädt es in frischen Cloud-Umgebungen (README, „Bauen unter Linux“).
- Im Pull Request prüft `pruefen` nur Packages mit geänderten Dateien (`--seit` in `Check-PluginPackages.sh`, auch Base) und darin nur die geänderten Dateien; die Regeln laufen nur über diese Dateien (`--units`), der Symbolindex umfasst weiter das ganze Package samt allem, was es einbindet. Eine geänderte Unit, die der Prüflauf nicht erreicht, macht ihn rot. Treffer, die schon auf dem Ziel stehen, machen den Pull Request nicht rot; wer sie behebt, räumt sie ab. Ändert er `atlas.json` oder `atlas-baseline.json` eines Packages, zählen in diesem alle Treffer. Gemeinsame Quellen (Atlas.Common, Atlas.Text, Atlas.Windows, Atlas.Linux, Application, Tests) und Doku, Changelog-Fragmente, Workflows und Prüfskripte unter `Tools/` (außer `Tools/Linux`) lösen keinen Package-Lauf aus; die Metriken dort prüft der Teil `repo`. Ein unbekannter Pfad, `atlas.json` im Wurzelordner und `Tools/Linux` prüfen wie bisher alle Packages mit allen Treffern. Application und Atlas.Common (Teil `kern`, `Tools/Linux/Check-IndexRules.sh`) prüft der Lauf im Pull Request ebenso nur in den geänderten Dateien, dazu die Units, die durch geänderte Testunits einen Test gewinnen oder verlieren (`Tools/Linux/Units-WithChangedTests.py`, #4258). In diesen zählt nur `unit-without-test`; andere Treffer dort nennt das Protokoll als „nicht gewertet“. Ändern sich `atlas.json` im Wurzelordner oder eine `atlas-baseline-ci.json`, prüft er alle. Auch diese beiden Baselines dürfen nur schrumpfen, und jeder Eintrag braucht eine Begründung in `reason` (`Tools/Check-Baselines.ps1`). Nach dem Merge auf `main-merging` prüft der Lauf alle Packages vollständig, auch Treffer, die erst im Zusammenspiel mit anderen Packages entstehen.
- Neue Pushes in einen Pull Request brechen die noch laufenden Läufe von „AtlasServer für Linux“, „Package-Abhängigkeiten“ und „Server und Tests“ ab (`concurrency` mit `cancel-in-progress` für alles außer `push`); auf `main`, `main-merging`, `Release/**` und `Prepare/**` läuft nach jedem Push der volle Lauf (alle Packages, alle Treffer) und jeder Merge-Commit zu Ende; auf `Prepare/**` erzeugt die CI vorher die erzeugten Dateien. Der Selbsttest der Modulgrenzen belegt ohne betroffene Änderung keine Runner (Job `umfang` entscheidet, `modulgrenzen` wird übersprungen).
- Ist `bauen` in einem Pull Request rot, bricht der Job `abbrechen` den Rest von „AtlasServer für Linux“ ab, also das noch laufende `fpc-tests`. Das geschieht erst nach allen Teilen von `pruefen`, damit deren Treffer vollständig dastehen; `fpc-tests` läuft mit dem nächsten Push neu. Pull Requests aus einem Fork laufen zu Ende, weil ihr Token nichts abbrechen darf.
- Beide Workflows halten je Branch einen laufenden und höchstens einen wartenden Lauf. Folgen mehrere Merges auf `main-merging` kurz hintereinander, prüft der Lauf danach den letzten Stand; ein rotes Ergebnis meldet `Tools/CI/Melde-Integrationsstand.py` am zuletzt gemergten Pull Request.
- FPC trunk kommt aus dem Zwischenspeicher; die Paketquellen werden bei einem Aussetzer bis zu viermal angefragt.

## Einstellungen des Repositorys

- Branch-Schutz für `main-merging`: Pflichtprüfungen `check` (Workflow „Package-Abhängigkeiten“) sowie `bauen` und `fpc-tests` (Workflow „AtlasServer für Linux“), „Require branches to be up to date before merging“ aus. Nur `bauen` und `fpc-tests` übersetzen den Quelltext; ohne sie als Pflicht führt Auto-Merge auch Pull Requests zusammen, die unter FPC nicht übersetzen, und `main-merging` wird rot. Mit dieser Einstellung an verlangte GitHub nach jedem Merge von allen anderen Pull Requests einen neuen Merge und einen neuen CI-Lauf.
- „Allow auto-merge“ an (Settings › General › Pull Requests), damit Schritt 4 möglich ist.
- Eine Merge Queue gibt es auf GitHub nur für Repositorys von Organisationen; für dieses Repository übernimmt das automatische Zusammenführen ihre Rolle. Beide Pflicht-Workflows hören schon auf `merge_group` und prüfen dort wie nach einem Merge alles. Liegt das Repository einmal in einer Organisation, genügt die Einstellung „Require merge queue“ im Branch-Schutz von `main-merging` (Merge-Methode „Merge commit“, Pflichtprüfungen wie oben); `Tools/Merge-Integration.py` bleibt für Konflikte nötig, denn die Queue löst keine.
- Secret `ABGLEICH_TOKEN` (Settings › Secrets and variables › Actions): fein granuliertes Personal Access Token nur für dieses Repository mit den Rechten Contents, Pull requests und Workflows, jeweils „Read and write“. Nur damit pusht der Abgleich. Pushes mit `GITHUB_TOKEN` taugen nicht: Die Pull-Request-Läufe danach warten auf Freigabe, per `workflow_dispatch` nachgestartete Prüfungen zählen für Auto-Merge nicht (der Pull Request bleibt „blocked“, obwohl alle Pflichtprüfungen grün sind), und Änderungen an `.github/workflows` darf `GITHUB_TOKEN` nicht pushen.
