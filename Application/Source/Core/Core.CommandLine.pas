/// <summary>Kommandozeilenparameter des Servers.</summary>
/// <remarks>
/// Host-Rolle Core: Kommandozeilenparameter des Servers.
///
///   --log &lt;Datei&gt;         Logdatei (wird fortgeschrieben)
///   --log-level &lt;Stufe&gt;   debug, info, warning, error (Standard: info)
///   --locale &lt;Sprache&gt;    de oder en (#1458): Sprache der Befunde und Meldungen ohne Client
///                         (--check und die übrigen Befehle, --mcp); sonst language aus
///                         settings.json, sonst Englisch. Der LSP-Server nimmt die Sprache aus initialize.
///   --trace &lt;Datei&gt;       Mitschnitt aller JSON-Nachrichten
///
/// Linter-Modus ohne Editor (#95):
///   --check &lt;Ziel&gt;        .dproj, Ordner oder einzelne Datei prüfen
///   --format &lt;Art&gt;        text (Standard), json, sarif, github (Workflow-Anmerkungen, #1432), gitlab
///                         (Code Quality), checkstyle, junit (#1433)
///   --output &lt;Datei&gt;      Ergebnis in Datei statt auf stdout
///   --rules &lt;a,b&gt;         nur diese Regeln
///   --units &lt;a,b&gt;         nur diese Units (Name oder Glob-Muster für Pfade)
///   --min-severity &lt;S&gt;    hint, info, warning, error
///   --fail-on &lt;S&gt;         error (Standard), warning, never: ab welchem Treffer Exit-Code 1;
///                         mit --compare die Abweichungen (#1121, siehe unten)
///   --source-root &lt;Ordner&gt; Wurzel der SARIF-Pfade (Standard: Git-Wurzel, sonst Ordner des Ziels)
///   --profile &lt;Name&gt;      Regelprofil (#146), vor "profile" aus atlas.json
///   --changed [&lt;Basis&gt;]   nur Dateien, die sich gegenüber der Merge-Base mit &lt;Basis&gt;
///                         (Standard main) geändert haben (Git, #157)
///   --diff &lt;Ref&gt;          nur Dateien, die sich gegenüber &lt;Ref&gt; geändert haben
///   --include-uncommitted mit --changed/--diff auch Index und Arbeitsverzeichnis
///   --changed-lines       nur Treffer in geänderten Zeilen
///   --baseline-report    statt der Treffer die Baseline (#2606): Einträge je Regel und Datei, davon automatisch
///                         behebbar (wie --fix) und ohne Treffer; --format text oder json
///   --prune-baseline      entfernt die Einträge der Baseline ohne Treffer, alles andere bleibt (#2606)
///   --metrics             statt der Treffer die Code-Metriken (#66): Markdown-Bericht
///                         (--format text) oder Metrikdaten (--format json)
///   --todos               statt der Treffer die offenen TODO-Einträge (#68): Markdown-Übersicht
///                         (--format text) oder TODO-Daten (--format json)
///   --no-index            ohne Symbolindex prüfen (#1112); Regeln, die Typen anderer Units
///                         oder der RTL brauchen, schweigen dann
///   --index-cache &lt;Ordner&gt; Ordner der Index-Caches (Standard wie der Server, %LOCALAPPDATA%\Atlas)
///   --no-findings-cache   ohne Befund-Cache prüfen (#3957); sonst übernimmt der Lauf die Befunde aus dem letzten
///                         Lauf, solange Server, Einstellungen und Projekt gleich sind (Einstellung check.cache)
///   --verify-findings-cache[=&lt;N&gt;] prüft N Dateien (Vorgabe 20), deren Befunde aus dem Cache kommen, trotzdem
///                         und meldet jede Abweichung mit Datei und Regel auf stderr; Exit-Code dann mindestens 1
///   --threads &lt;N&gt;         Arbeitsthreads der Prüfung (#2952): 1 = ein Thread, 0 = automatisch (Kerne minus 1),
///                         höchstens 64; übersteuert die Einstellung checkThreads. Das Ergebnis ist von der Zahl
///                         unabhängig (Reihenfolge, SARIF, Baseline, --metrics, --todos, --suppression-stats)
///   --fix &lt;a,b|all&gt;       Sammelkorrektur (#1352): sichere Korrekturen dieser Regeln anwenden
///   (fix.minConfidence)
///   --fix-dry-run         mit --fix nur den vereinigten Diff ausgeben (stdout bzw. --output), nichts schreiben
///   --timings [&lt;Datei&gt;]   nach dem Lauf das Zeitprofil (#1356): langsamste Units und Regeln,
///                         Indexzeit, Speicher (Heap bei bereitem Zielprojekt, wenn alle Projekte
///                         fertig sind, Gipfel und am Ende, #1480); als Markdown, mit Endung .json als JSON; ohne
///                         Datei auf stderr. Die Treffer bleiben unverändert auf stdout bzw. --output.
///                         (Nicht --profile: Das wählt seit #146 das Regelprofil.) Unit-Namen anonym
///                         (name#N, #1478); mit --log-names im Klartext.
///   --index-coverage [&lt;Datei&gt;] nach dem Lauf die Lücken im Symbolindex (#2993): welche Units aus uses
///                         fehlen, aus welchem Grund, wer sie einbindet und welche Regeln deshalb schweigen;
///                         als Markdown, mit Endung .json als JSON; ohne Datei auf stderr. Treffer und
///                         Exit-Code bleiben unverändert.
///   --section &lt;s&gt;         Abschnitt von --index-coverage: gaps (Standard) oder resolution (#3958, Auflösungsgüte
///                         je Unit: eindeutig, unsicher und unaufgelöst aufgelöste Verwendungen mit Gründen).
///   --index-verify &lt;Ordner&gt; nach der Prüfung den Symbolindex gegen die XML-Ausgabe von dcc vergleichen (#2996):
///                         je .xml-Datei im Ordner (Delphi mit --doc bzw. DCC_OutputXMLDocumentation, siehe
///                         Tools/Probe-CompilerXml.ps1) die Unit gleichen Namens im Index: fehlende, überzählige
///                         Symbole, andere Art, Sichtbarkeit, Parameter, Hinweise (deprecated, platform,
///                         experimental). Exit-Code 1 bei Abweichungen
///   --index-verify-report &lt;Datei&gt; Bericht dazu; Endung .json = JSON, sonst Markdown, ohne Datei auf stderr
///
/// Formatieren ohne IDE (#1358), Ziel wie bei --check:
///   --format-check        prüft, ob die Dateien den Formatregeln (format.*, .editorconfig) entsprechen;
///                         mit --format json alle Abweichungen, mit --format diff der vereinigte Diff;
///                         Exit-Code 1 bei einer Abweichung
///   --format-write        schreibt die formatierten Dateien (atomar, Kodierung bleibt)
///                         Beide mit --changed/--diff, --changed-lines (nur geänderte Zeilen) und --units.
///
/// Wortgleiche Rümpfe (Kopien-Prüfung), Ziel wie bei --check:
///   --check-duplicates    Routinen mit wortgleichem Rumpf in verschiedenen Units (Regel duplicate-routine-body,
///                         Optionen minLines und exclude aus atlas.json); bekannte Gruppen aus --baseline,
///                         sonst atlas-duplicates.json neben atlas.json. Exit-Code 1 bei einer neuen Kopie oder
///                         einem toten Eintrag der Baseline; --update-baseline schreibt sie neu.
///                         --format text oder json, --output
///   --check-duplicates=structure
///                         zusätzlich strukturgleiche Rümpfe (#3922): Kopien mit umbenannten lokalen Namen und
///                         Parametern oder anderen Literalen, ab minTokens Token (Vorgabe 60); Ausgabe mit der
///                         Zuordnung der Namen, dieselbe Baseline. --check-duplicates=identical ist die Vorgabe.
///
/// Dateiformat (#4055), Ziel ein Ordner oder eine Datei:
///   --check-file-format   .pas/.dpr/.dpk/.dproj ohne UTF-8-BOM, .inc/.dfm und diese mit anderen als CRLF oder
///                         gemischten Zeilenenden, ungültiges UTF-8; .editorconfig (charset, end_of_line) geht vor,
///                         Ausschlüsse aus atlas.json. --format text oder json, --output; Exit-Code 1 bei Befunden
///   --check-file-format=fix
///                         ergänzt den BOM und setzt die Zeilenenden, sonst bleibt jedes Byte; ungültiges UTF-8
///                         wird nur gemeldet (Exit-Code 1, solange es bleibt)
///
/// CI-Prüfungen lokal (#3854), im Git-Repository des aktuellen Ordners:
///   --check-ci            was die CI-Jobs "pruefen (k/3)" melden würden: je betroffenem Plugin-Package nur die
///                         Treffer außerhalb der Package-Baseline (wie Tools/Linux/Check-PluginPackages.sh --seit),
///                         nach Regel gruppiert, dazu die noch auszuführenden Prüfskripte aus Tools/CI/check-ci.json.
///                         --format text oder json, --output; Exit-Code 0, 1 mit neuen Treffern, 3 bei Fehlern
///   --since &lt;Stand&gt;       mit --check-ci: Branch, Tag oder Commit, dessen Abzweig zählt (Standard: Prepare/v*,
///                         main-merging oder main)
///   --packages &lt;a,b&gt;      mit --check-ci: nur diese Plugin-Packages (Standard: alle geänderten)
///
/// Betroffene Tests (#1353):
///   --affected-tests [&lt;Basis&gt;] statt der Prüfung die DUnitX-Tests, die eine Änderung gegenüber
///                         der Basis betrifft (Git: Merge-Base mit &lt;Basis&gt;, Standard main;
///                         SVN: Revision, Standard BASE); Ziel aus --check ist das Testprojekt
///                         oder die Projektgruppe. --format text, json oder dunitx (fertiges
///                         --run:… für die Test-exe), --output, --include-uncommitted.
///                         Mit --units &lt;A,B&gt; (Unit-Namen oder Pfade) statt der Änderung die
///                         Testunits, die diese Units direkt oder über uses einbinden (#4053);
///                         --format fpclist gibt sie als Zeilen für Tools/Linux/FpcTests.txt aus.
///                         Exit-Code 0; 2, wenn alle Tests nötig sind; 3 bei Fehlern oder mit
///                         tests.affected = false
///
/// Fehler erst nach dem Zusammenführen (#3637):
///   --merge-risks [&lt;Ziel&gt;] statt der Prüfung die Fehler, die erst beim Zusammenführen zweier
///                         Branches entstehen, wie das MCP-Werkzeug get_merge_risks (Git ab 2.38);
///                         ohne &lt;Ziel&gt; der Hauptbranch des Projekts aus .atlas bzw. vcs.projects,
///                         sonst origin/HEAD, origin/main, origin/master, main oder master. Der Index
///                         kommt aus dem Projekt aus --check.
///                         --format text oder json, --output; Exit-Code 0, 1 bei neuen Fehlern oder
///                         Textkonflikten, 3, wenn die Prüfung nicht möglich ist
///   --branch &lt;Branch&gt;     mit --merge-risks: eigener Branch (Standard: aktueller Stand)
///   --depth &lt;0 bis 3&gt;     mit --merge-risks: Ebenen der Nutzer geänderter Units (Standard 1)
///
/// Architekturbericht (#1118):
///   --architecture &lt;Datei&gt; Architekturübersicht des Ziels aus --check (Standard: aktueller Ordner)
///                         als Markdown (.md) oder interaktive HTML-Seite (.html) schreiben,
///                         als .json den Stand für einen späteren Vergleich (#1121)
///   --compare &lt;alt.json&gt;  mit einem gespeicherten Stand vergleichen (#1121): Text des Vergleichs
///                         auf stdout (bzw. --output), Exit-Code 1 bei einer Abweichung aus
///                         --fail-on newCycle,newCrossLink,subsystemChange,centralGrowth
///                         (Standard architecture.failOn, sonst newCycle)
///
/// Absturzfall nachstellen (#1355):
///   --replay &lt;anfrage.json&gt; Fall aus %LOCALAPPDATA%\Atlas\crash nachspielen: Exit-Code 1 =
///                         reproduziert, 0 = nicht reproduziert, 2 = Fall nicht lesbar
/// Code-Abfragen (#1351):
///   --query "&lt;Abfrage&gt;"   statt der Treffer das Ergebnis einer Abfrage über das Ziel aus --check,
///                         z. B. "classes where methods &gt; 40"; "@name" führt eine gespeicherte Abfrage
///                         aus atlas.json (queries) aus. --format text (Standard), json oder csv;
///                         Exit-Code 0, Fehler in der Abfrage 3, query.enabled aus 3
///   --fail-on-match       mit --query Exit-Code 1, sobald die Abfrage etwas findet
/// Doku-Abdeckung (#2428):
///   --doc-coverage &lt;Pfad&gt; Doku-Abdeckung des Ziels (Package, Ordner oder Unit wie bei --check) mit Symbolindex:
///                         gesamt, je Ordner bzw. Unit und die wichtigsten Lücken nach Verwendungen;
///                         --format text (Markdown, Standard) oder json, --output
///   --fail-on &lt;Prozent&gt;   mit --doc-coverage Untergrenze (z. B. 80): darunter Exit-Code 1
///   --doc-visibility &lt;S&gt;  mit --doc-coverage gezählte Sichtbarkeit: published, public (Standard), protected
///                         (jeweils mit den sichtbareren) oder all (jede Sichtbarkeit, #4023)
///   --doc-limit &lt;Zahl&gt;    mit --doc-coverage Höchstzahl der Lücken im Bericht (Standard 20); 0 = alle (#4023)
/// Leck-Rückspiel (#3840):
///   --leak-gaps &lt;Bericht&gt; Leckbericht eines Testlaufs (ATLAS_LEAK_TRACE=1): ordnet die Stapel den Create-Stellen
///   im
///                         Quelltext des Ziels aus --check zu und nennt die Stellen, an denen keine Prüfregel meldet;
///                         --map &lt;Datei&gt; löst Rahmen ohne aufgelöste Stelle über die Map-Datei auf; --format text
///                         (Standard) oder json, --output; Exit-Code 0, 1 bei Stellen ohne Befund mit --fail-on-match
/// Regellücken (#3933):
///   --rule-gaps &lt;Ausgabe&gt; Compilerausgabe eines Delphi-Baus: nennt die Meldungen, zu denen das Ziel aus --check
///   keinen
///                         passenden Befund hat (Code → Regel wie explain_compiler_message); --rule-gaps-store
///                         &lt;Datei&gt;
///                         führt sie in den lokalen Speicher zusammen (90 Tage); Meldungen in Dateien, die der Lauf
///                         nicht prüft, zählt ein Hinweis auf stderr; --format text (Standard), json oder
///                         markdown (Issue-Entwurf je Code), --output; Exit-Code 0, 1 bei Lücken mit --fail-on-match
/// Korpuslauf (#3857):
///   --run-corpus &lt;korpus.json&gt; prüft die Projekte der Korpusliste (Ordner oder Repository auf github.com) parallel
///                         in eigenen Prozessen, zählt je Regel und vergleicht mit dem letzten Lauf bzw. --compare
///                         &lt;vorlauf.run.json&gt;; Ablage &lt;liste&gt;.run.json und bewertungen.csv neben der Liste;
///                         --output; Exit-Code 0, 1 wenn ein Projekt scheiterte, 3 bei Aufruffehlern
/// Absturzadresse (#3856):
///   --resolve-address "&lt;Meldung oder Adresse&gt;" ordnet die Adresse einer Delphi-Meldung („Exception ERangeError
///   in
///                         Modul X.bpl bei 0089CDC2“) über --map &lt;Datei&gt; Segment, Offset, Routine und Zeile zu
///                         und
///                         nennt bei ERangeError/EIntOverflow die Laufzeitprüfung; --base &lt;Ladeadresse&gt; (hex) für
///                         BPLs und Win64, sonst Vorzugsbasis der Map bzw. $400000; --output; Exit-Code 0, 3 bei
///                         Fehlern
/// Testabdeckung (#4054):
///   --coverage &lt;Ordner&gt;   Testabdeckung aus einem Bericht von Tools/Linux/Measure-Coverage.sh
///   (coverage-lines.json im
///                         Ordner): je Bereich gemessen, Untergrenze aus Tools/Linux/CoverageBaseline.json und Abstand;
///                         Repository ist --root, sonst der aktuelle Ordner. --format text (Standard) oder json,
///                         --output; Exit-Code 0, 3 ohne Bericht oder bei unbekanntem Namen (wie get_test_coverage)
///   --area &lt;Bereich&gt;      mit --coverage: die Units des Bereichs, schwächste zuerst
///   --unit &lt;Unit&gt;         mit --coverage: fehlende Zeilen der Unit (Name oder Datei) je Routine
/// Teilmessung der Testabdeckung (#4052, Linux mit FPC und Valgrind):
///   --measure-coverage    mit --area &lt;Bereich&gt;: misst nur die Testunits des Bereichs mit
///                         Tools/Linux/Measure-Coverage.sh im Vordergrund (Ausgabeordner Output/Linux64/Coverage-Teil)
///                         und gibt danach seine Units aus wie --coverage; Repository ist --root, sonst der aktuelle
///                         Ordner. Exit-Code 0, 1 unter der Untergrenze, 3 ohne --area oder wenn die Messung scheitert
/// Doku-Server (#2429):
///   --doc-serve &lt;Pfad&gt;    Doku des Ziels (Package, Ordner oder Unit wie bei --check) als Webseiten unter
///                         http://127.0.0.1:&lt;Port&gt;/ bis Strg+C; nach dem Speichern neu aufgebaut
///   --doc-port &lt;Port&gt;     mit --doc-serve fester Port (1 bis 65535); 0 oder ohne: ein freier
/// Statusseite (#1902):
///   --status-port &lt;Port&gt;  Statusseite aller Atlas-Server unter http://127.0.0.1:&lt;Port&gt;/ (1 bis 65535); allein
///                         nur die Seite bis Strg+C, sonst neben dem Modus; Exit-Code 3 bei ungültigem oder belegtem Port
/// Hotspots (#1354):
///   --hotspots &lt;Datei&gt;    Hotspots des Ziels aus --check (Standard: aktueller Ordner) aus
///                         Änderungshäufigkeit und Komplexität samt Methoden und
///                         Änderungskopplung als Markdown (.md), HTML-Seite mit Blasendiagramm
///                         (.html) oder Daten (.json) schreiben; Exit-Code 3 ohne
///                         Versionsverwaltung oder mit hotspots.enabled = false
///
/// SCIP-Export (#3959):
///   --export-scip &lt;Datei&gt; Symbolindex des Ziels aus --check (Standard: aktueller Ordner) als SCIP-Datei für
///                         Sourcegraph (src code-intel upload): je Unit die Vorkommen mit Symbol und Rolle
///                         (Definition, schreibend, lesend), je Symbol Signatur und Doku-Kommentar, Vorfahren als
///                         Implementierung, Bibliothekssymbole extern ohne Quelltext; Exit-Code 3, wenn der Index
///                         nicht fertig wird oder die Datei nicht geschrieben werden kann
///
/// Stückliste (#3613):
///   --sbom &lt;Projekt&gt;      Stückliste (Software Bill of Materials) des Projekts (.dproj) bzw. je Projekt einer
///                         Projektgruppe (.groupproj): Delphi-Installation je Bibliotheksgruppe, Bibliotheken,
///                         Projektgruppen-Packages und Laufzeitdateien mit Version, Lizenz und SHA-256; aus der
///                         uses-Hülle des Projekts, ohne Build. Standard CycloneDX 1.6 JSON nach
///                         &lt;Ausgabeordner&gt;\&lt;Projekt&gt;.cdx.json, mit --output eine Datei (bei einer Gruppe
///                         ein Ordner)
///   --sbom-format &lt;f&gt;     cyclonedx (Standard) oder spdx (SPDX 3.0.1 JSON, &lt;Projekt&gt;.spdx.json)
///   --config &lt;Name&gt;       Konfiguration (Standard Release), --platform &lt;Name&gt; Plattform (Standard Win32)
///   --map &lt;Datei&gt;         detaillierte Map-Datei des Linkers: gelinkte Units abgleichen (Standard:
///   &lt;Projekt&gt;.map
///                         neben der exe, wenn sie jünger ist als die Quellen)
///                         Auf stdout steht die Zusammenfassung (--format text) oder JSON (--format json).
///   --vulnerabilities osv bekannte Sicherheitslücken der Komponenten mit Paketkennung bei OSV.dev abfragen (#3616,
///                         nur --format text); hinaus gehen nur Paketkennung und Version
///
/// Im Hintergrund bauen (#2303):
///   --build &lt;Projekt&gt;     .dproj, .cbproj oder .groupproj mit niedriger Priorität bauen, in einer Gruppe jedes
///                         nach denen, die es braucht; --config und --platform wie bei --sbom, ohne Angabe die
///                         eingestellten. Fortschritt auf stderr, Ergebnis je Projekt mit den Meldungen des
///                         Compilers auf stdout bzw. in --output (--format text oder json). Exit-Code 0, 1, wenn
///                         ein Projekt nicht gebaut wurde, 3 ohne möglichen Weg oder bei einem Abbruch
///   --build-mode &lt;m&gt;     build (Standard, alles neu) oder make (nur Geändertes)
///   --build-way &lt;w&gt;      auto (Standard), compiler (MSBuild mit Kommandozeilen-Compiler) oder ide (zweite
///                         IDE); auto nimmt den Compiler, wenn compiler.backend und die Ausgabe von Delphi ihn erlauben
///   --build-script &lt;Datei&gt; Tools/Build-Ide.ps1 für die zweite IDE; ohne Angabe gibt es diesen Weg nicht
///
/// Anweisungsdateien für KI-Assistenten (#2615), Ordner aus --check (Standard: aktueller Ordner):
///   --write-instructions  Abschnitt aus atlas.json in jede Datei aus assistants.instructions.file schreiben
///   --check-instructions  nur prüfen: Exit-Code 1, wenn ein Abschnitt fehlt oder veraltet ist
///
/// MCP-Modus (#48):
///   --mcp                 Symbolindex über das Model Context Protocol anbieten
///   --root &lt;Ordner&gt;       Projektordner (Standard: aktuelles Verzeichnis)
///
/// Mutanten (#1460):
///   --mutate &lt;Unit&gt;       Mutanten der Unit ausgeben; --routine &lt;Name&gt; nur diese Routine,
///                         --operators &lt;a,b&gt; nur diese Operatoren
///
/// Unterdrückungen und Baseline:
///   --suppression-stats   statt der Treffer die Unterdrückungen je Regel (#147)
///   --suppression-patterns statt der Treffer die Muster in Unterdrückungen und Baseline (#2614), ab
///                         --min-pattern-size Einträgen (Standard 10)
///   --baseline &lt;Datei&gt;    Baseline (#97; Standard atlas-baseline.json neben atlas.json)
///   --update-baseline     Baseline aus den aktuellen Treffern neu schreiben statt zu prüfen
///
/// Übriges:
///   --clear-cache         Index-Caches löschen und beenden (#184)
///   --restricted          nicht vertrauenswürdiger Arbeitsbereich (#186): nichts ausführen, was Code aus dem Projekt
///                         startet
///   --log-names           Server-Log und --timings mit Pfaden und Namen statt anonymisiert (#647, #1478)
///   --base &lt;Adresse&gt;      mit --resolve-address die Ladeadresse des Moduls (hex; Standard Vorzugsbasis)
///
/// Werte können auch mit "=" angegeben werden (--log=server.log). --stdio, das
/// Editoren anhängen, wird ignoriert; --clientProcessId=&lt;PID&gt; nennt den Editor-
/// Prozess, dessen Ende auch den Server beendet (#283).</remarks>
unit Core.CommandLine;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Severity.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Hinweises zur Befehlszeile.</summary>
  TCommandLineWarningKind = (MissingValue, LogLevel, Format, FixRules, Severity, FailOn, ProcessId, Locale,
    UnknownParameter, Threads, DuplicatesMode, VerifySample, FileFormatMode);
{$SCOPEDENUMS OFF}

  /// <summary>Hinweis zu einem ungültigen oder unbekannten Parameter. Der Text entsteht erst bei der Ausgabe, weil
  /// die Sprache (#1458) beim Lesen der Befehlszeile noch nicht feststeht (--locale, settings.json).</summary>
  TCommandLineWarning = record
    Kind: TCommandLineWarningKind;
    /// <summary>Parametername bzw. abgelehnter Wert.</summary>
    Value: string;
    /// <summary>Hinweis in der aktuellen Sprache.</summary>
    function Text: string;
  end;

  TCommandLineOptions = record
  public const
    cDefaultLogLevel = TLogLevel.Info;
    cDefaultChangedBase = 'main';
    /// <summary>Stichprobe von --verify-findings-cache ohne Zahl (#3957).</summary>
    cDefaultVerifySample = 20;
  public
    LogFile: string;
    LogLevel: TLogLevel;
    /// <summary>--log-names: Server-Log und --timings mit Pfaden und Namen statt anonymisiert (#647, #1478).
    /// </summary>
    LogNames: Boolean;
    TraceFile: string;
    /// <summary>--locale (#1458): Sprache der Texte ohne Client, "de" oder "en"; '' = nicht angegeben.</summary>
    Locale: string;
    /// <summary>Ziel des Linter-Modus; '' = Server-Modus.</summary>
    CheckTarget: string;
    CheckFormat: TFindingsFormat;
    /// <summary>Wert von --format wie angegeben ('' = nicht angegeben); --affected-tests kennt auch dunitx.
    /// </summary>
    FormatText: string;
    OutputFile: string;
    RuleFilter: TArray<string>;
    UnitFilter: TArray<string>;
    MinSeverity: TRuleSeverity;
    /// <summary>Ab welchem Schweregrad Exit-Code 1 (#95); Standard Error.</summary>
    FailOn: TFailOn;
    /// <summary>Wert von --fail-on wie angegeben; mit --compare die Abweichungsarten (#1121). '' = nicht angegeben.
    /// </summary>
    FailOnText: string;
    /// <summary>Quellwurzel für SARIF-Pfade (#95); '' = Git-Wurzel, sonst Ordner des Ziels.</summary>
    SourceRoot: string;
    /// <summary>Regelprofil für --check (#146); '' = aus atlas.json.</summary>
    Profile: string;
    /// <summary>Statt der Treffer die Unterdrückungen je Regel ausgeben (#147).</summary>
    SuppressionStats: Boolean;
    /// <summary>Statt der Treffer die Muster in Unterdrückungen und Baseline ausgeben (#2614).</summary>
    SuppressionPatterns: Boolean;
    /// <summary>Statt der Treffer den Bericht über die Baseline ausgeben (#2606).</summary>
    BaselineReport: Boolean;
    /// <summary>Statt der Treffer die Einträge der Baseline ohne Treffer entfernen (#2606).</summary>
    PruneBaseline: Boolean;
    /// <summary>--min-pattern-size: kleinste Gruppe des Musterberichts wie angegeben; '' = Vorgabe (10).</summary>
    MinPatternSizeText: string;
    /// <summary>Statt der Treffer die Code-Metriken ausgeben (#66).</summary>
    Metrics: Boolean;
    /// <summary>Statt der Treffer die offenen TODO-Einträge ausgeben (#68).</summary>
    Todos: Boolean;
    /// <summary>--check ohne Symbolindex (#1112).</summary>
    NoIndex: Boolean;
    /// <summary>Ordner der Index-Caches für --check (#1112); '' = wie der Server.</summary>
    IndexCacheFolder: string;
    /// <summary>--threads (#2952): Arbeitsthreads der Prüfung, 0 = automatisch; gilt nur mit ThreadsGiven, sonst
    /// die Einstellung checkThreads.</summary>
    Threads: Integer;
    ThreadsGiven: Boolean;
    /// <summary>--no-findings-cache (#3957): Befund-Cache für diesen Lauf aus.</summary>
    NoFindingsCache: Boolean;
    /// <summary>--verify-findings-cache (#3957): so viele Dateien aus dem Befund-Cache trotzdem prüfen und
    /// vergleichen; 0 = keine.</summary>
    VerifyFindingsCache: Integer;
    /// <summary>--timings (#1356): Zeitprofil nach dem Lauf; TimingsFile '' = auf stderr.</summary>
    Timings: Boolean;
    TimingsFile: string;
    /// <summary>--index-coverage (#2993): nach der Prüfung die Lücken im Index (fehlende Units aus uses, Grund,
    /// Folgen für die Regeln); IndexCoverageFile '' = auf stderr, Endung .json = JSON.</summary>
    IndexCoverage: Boolean;
    IndexCoverageFile: string;
    /// <summary>--section (#3958): Abschnitt von --index-coverage wie angegeben; '' = gaps, resolution =
    /// Auflösungsgüte je Unit.</summary>
    IndexCoverageSection: string;
    /// <summary>--index-verify (#2996): Ordner mit der XML-Ausgabe von dcc (--doc); nach der Prüfung vergleicht der
    /// Lauf den Index damit; '' = nicht. IndexVerifyFile '' = Bericht auf stderr, Endung .json = JSON.</summary>
    IndexVerifyFolder: string;
    IndexVerifyFile: string;
    /// <summary>--architecture: Zieldatei des Architekturberichts (#1118, .md oder .html); '' = keiner.</summary>
    ArchitectureFile: string;
    /// <summary>--hotspots: Zieldatei des Hotspot-Berichts (#1354, .md, .html oder .json); '' = keiner.</summary>
    HotspotsFile: string;
    /// <summary>--export-scip: Zieldatei des SCIP-Exports (#3959); '' = keiner.</summary>
    ExportScipFile: string;
    /// <summary>--compare: gespeicherter Architekturstand für den Vergleich (#1121); '' = keiner.</summary>
    CompareFile: string;
    /// <summary>--replay: anfrage.json eines Absturzfalls (#1355); '' = kein Nachstellen.</summary>
    ReplayFile: string;
    /// <summary>--query: Code-Abfrage oder @name einer gespeicherten (#1351); '' = keine.</summary>
    QueryText: string;
    /// <summary>--doc-coverage: Ziel der Doku-Abdeckung (#2428); '' = keine.</summary>
    DocCoverageTarget: string;
    /// <summary>--doc-visibility: Sichtbarkeit für --doc-coverage wie angegeben (#4023); '' = public.</summary>
    DocVisibilityText: string;
    /// <summary>--doc-limit: Höchstzahl der Lücken im Bericht von --doc-coverage wie angegeben (#4023);
    /// '' = 20.</summary>
    DocLimitText: string;
    /// <summary>--leak-gaps: Leckbericht des Leck-Rückspiels (#3840); '' = keiner.</summary>
    LeakGapsFile: string;
    /// <summary>--rule-gaps: Compilerausgabe für die Regellücken (#3933); '' = keine.</summary>
    RuleGapsFile: string;
    /// <summary>--rule-gaps-store: Speicher der Regellücken (#3933); '' = keiner.</summary>
    RuleGapsStore: string;
    /// <summary>--run-corpus: Korpusliste für den Korpuslauf (#3857); '' = keiner.</summary>
    RunCorpusFile: string;
    /// <summary>--coverage: Ausgabeordner von Measure-Coverage.sh (#4054); '' = keine Testabdeckung.</summary>
    CoverageFolder: string;
    /// <summary>--area: Bereich für --coverage und --measure-coverage wie angegeben; '' = alle Bereiche.</summary>
    CoverageArea: string;
    /// <summary>--unit: Unit (Name oder Datei) für --coverage wie angegeben; '' = keine.</summary>
    CoverageUnit: string;
    /// <summary>--measure-coverage (#4052): Teilmessung des Bereichs aus --area.</summary>
    MeasureCoverage: Boolean;
    /// <summary>--resolve-address: Meldung oder Adresse eines Absturzes (#3856); '' = keine.</summary>
    ResolveAddress: string;
    /// <summary>--base: Ladeadresse des Moduls für --resolve-address (hex) wie angegeben; '' = Vorzugsbasis.</summary>
    ResolveBase: string;
    /// <summary>--doc-serve: Ziel des Doku-Servers (#2429); '' = keiner.</summary>
    DocServeTarget: string;
    /// <summary>--doc-port: Port des Doku-Servers wie angegeben; '' = frei gewählt.</summary>
    DocPortText: string;
    /// <summary>--status-port: Port der Statusseite aller Server (#1902) wie angegeben; '' = keine.</summary>
    StatusPortText: string;
    /// <summary>--fail-on-match: Exit-Code 1, wenn --query, --leak-gaps oder --rule-gaps etwas findet
    /// (#1351).</summary>
    FailOnMatch: Boolean;
    /// <summary>--sbom: Projekt der Stückliste (#3613); '' = keine.</summary>
    SbomTarget: string;
    /// <summary>--sbom-format: cyclonedx oder spdx wie angegeben; '' = cyclonedx.</summary>
    SbomFormatText: string;
    /// <summary>--config: Konfiguration der Stückliste ('' = Release) und von --build ('' = eingestellte).</summary>
    ProjectConfig: string;
    /// <summary>--platform: Plattform der Stückliste ('' = Win32) und von --build ('' = die eingestellte).</summary>
    ProjectPlatform: string;
    /// <summary>--map: Map-Datei des Linkers für --sbom, --leak-gaps und --resolve-address; '' = neben der
    /// exe.</summary>
    SbomMap: string;
    /// <summary>--vulnerabilities: Abgleich der Stückliste mit einer Schwachstellen-Datenbank (osv, #3616);
    /// '' = keiner.</summary>
    SbomVulnerabilities: string;
    /// <summary>--build: Projekt oder Projektgruppe, die im Hintergrund gebaut wird (#2303); '' = keine.</summary>
    BuildTarget: string;
    /// <summary>--build-mode: build oder make wie angegeben; '' = build.</summary>
    BuildModeText: string;
    /// <summary>--build-way: auto, compiler oder ide wie angegeben; '' = auto.</summary>
    BuildWayText: string;
    /// <summary>--build-script: Tools/Build-Ide.ps1 für die zweite IDE; '' = keine zweite IDE.</summary>
    BuildScript: string;
    /// <summary>--mutate: Unit, deren Mutanten ausgegeben werden (#1460); '' = keine.</summary>
    MutateFile: string;
    /// <summary>--routine: mit --mutate nur diese Routine; '' = alle.</summary>
    MutateRoutine: string;
    /// <summary>--operators: mit --mutate nur diese Operatoren (Kennungen mit Komma); '' = alle.</summary>
    MutateOperators: string;
    /// <summary>Baseline-Datei (#97); '' = atlas-baseline.json neben atlas.json, falls vorhanden.</summary>
    BaselineFile: string;
    /// <summary>Baseline aus den aktuellen Treffern neu schreiben statt zu prüfen.</summary>
    UpdateBaseline: Boolean;
    /// <summary>Git-Ref, gegen den --changed/--diff vergleicht (#157); '' = alle Dateien.</summary>
    ChangedRef: string;
    /// <summary>True bei --changed: Vergleich mit der Merge-Base von ChangedRef und HEAD.</summary>
    ChangedMergeBase: Boolean;
    /// <summary>Index und Arbeitsverzeichnis einbeziehen.</summary>
    IncludeUncommitted: Boolean;
    /// <summary>Nur Treffer in geänderten Zeilen ausgeben.</summary>
    ChangedLines: Boolean;
    /// <summary>--affected-tests (#1353): betroffene Tests statt der Prüfung.</summary>
    AffectedTests: Boolean;
    /// <summary>Basis von --affected-tests; '' = main (Git) bzw. BASE (SVN).</summary>
    AffectedBase: string;
    /// <summary>--merge-risks (#3637): Fehler erst nach dem Zusammenführen statt der Prüfung.</summary>
    MergeRisks: Boolean;
    /// <summary>Ziel von --merge-risks; '' = Hauptbranch des Projekts.</summary>
    MergeTarget: string;
    /// <summary>--branch zu --merge-risks; '' = aktueller Stand.</summary>
    MergeBranch: string;
    /// <summary>Wert von --depth zu --merge-risks wie angegeben; '' = Standard.</summary>
    MergeDepthText: string;
    /// <summary>--format-check (#1358): Formatierung prüfen statt Regeln.</summary>
    FormatCheck: Boolean;
    /// <summary>--format-write (#1358): formatierte Dateien schreiben.</summary>
    FormatWrite: Boolean;
    /// <summary>--check-duplicates: wortgleiche Rümpfe statt Regeln.</summary>
    CheckDuplicates: Boolean;
    /// <summary>--check-duplicates=structure (#3922): auch strukturgleiche Rümpfe.</summary>
    DuplicatesStructure: Boolean;
    /// <summary>--check-file-format (#4055): BOM, Zeilenenden und UTF-8 statt Regeln.</summary>
    CheckFileFormat: Boolean;
    /// <summary>--check-file-format=fix (#4055): BOM und Zeilenenden korrigieren.</summary>
    FixFileFormat: Boolean;
    /// <summary>--check-ci (#3854): CI-Prüfungen der Plugin-Packages lokal.</summary>
    CheckCi: Boolean;
    /// <summary>--since: Vergleichsstand von --check-ci; '' = Abzweig vom Integrationsbranch.</summary>
    CheckCiSince: string;
    /// <summary>--packages: Plugin-Packages von --check-ci; nil = alle geänderten.</summary>
    CheckCiPackages: TArray<string>;
    /// <summary>--write-instructions (#2615): Anweisungsdateien für KI-Assistenten schreiben.</summary>
    WriteInstructions: Boolean;
    /// <summary>--check-instructions (#2615): Anweisungsdateien prüfen.</summary>
    CheckInstructions: Boolean;
    /// <summary>--format diff (#1358): vereinigter Diff; nur mit --format-check/--format-write.</summary>
    FormatDiff: Boolean;
    /// <summary>Index-Caches löschen und beenden (#184).</summary>
    ClearCache: Boolean;
    /// <summary>Nicht vertrauenswürdiger Arbeitsbereich (#186): nichts ausführen, was Code aus dem Projekt
    /// startet.</summary>
    Restricted: Boolean;
    /// <summary>MCP-Modus statt LSP (#48).</summary>
    Mcp: Boolean;
    /// <summary>Projektordner im MCP-Modus; '' = aktuelles Verzeichnis.</summary>
    McpRoot: string;
    /// <summary>Prozess-ID des Editors aus --clientProcessId; 0 = unbekannt.</summary>
    ClientProcessId: Cardinal;
    /// <summary>--fix (#1352): Regeln der Sammelkorrektur, "all" = alle; nil = keine Sammelkorrektur.</summary>
    FixRules: TArray<string>;
    /// <summary>--fix-dry-run: nur den Diff ausgeben.</summary>
    FixDryRun: Boolean;
    /// <summary>Hinweise zu ungültigen oder unbekannten Parametern, für das Log.</summary>
    Warnings: TArray<TCommandLineWarning>;
    /// <summary>Liest die Optionen aus AArgs; ungültige oder unbekannte Parameter stehen als Hinweise in
    /// Warnings.</summary>
    class function Parse(const AArgs: TArray<string>): TCommandLineOptions; static;
    /// <summary>Parameter des laufenden Prozesses.</summary>
    class function FromProcess: TCommandLineOptions; static;
    /// <summary>Protokollstufe aus AText (debug, info, warning, error; ohne Groß-/Kleinschreibung); False bei anderem
    /// Text.</summary>
    class function TryParseLogLevel(const AText: string; out ALevel: TLogLevel): Boolean; static;
    /// <summary>Befehl eines Laufs ohne Editor für die Statusdatei (#1901): check, fix, format-check, format-write,
    /// check-duplicates, check-file-format, metrics, todos, architecture, affected-tests, merge-risks, query,
    /// doc-coverage, leak-gaps, rule-gaps, run-corpus, resolve-address, coverage, measure-coverage, sbom, build,
    /// doc-serve, hotspots, export-scip, mutate, check-ci, check-instructions, write-instructions, status-page; '' für
    /// LSP- und MCP-Server.</summary>
    function RunCommand: string;
    /// <summary>Ziel eines Laufs ohne Editor für die Statusdatei (#1901): das eigene des Befehls aus RunCommand, etwa
    /// das Projekt von --build, sonst das aus --check; '' ohne.</summary>
    function RunTarget: string;
    /// <summary>Alle Schalter, die Parse kennt; AtlasMonitor (#1900) prüft damit, dass er jeden anbietet oder
    /// bewusst auslässt.</summary>
    class function Switches: TArray<string>; static;
  end;

implementation

uses
  Atlas.Common.Configuration.Contract,
  System.SysUtils,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Architecture.Comparison;

const
  cTexts: array[TCommandLineWarningKind] of TAtlasText = (
    (De: 'Parameter %s erwartet einen Wert'; En: 'Parameter %s expects a value'),
    (De: 'Unbekannte Log-Stufe "%s", verwendet wird info'; En: 'Unknown log level "%s", using info'),
    (De: 'Unbekanntes Format "%s", verwendet wird text'; En: 'Unknown format "%s", using text'),
    (De: '--fix erwartet Regeln, z. B. --fix redundant-cast oder --fix all';
    En: '--fix expects rules, e.g. --fix redundant-cast or --fix all'),
    (De: 'Unbekannter Schweregrad "%s", gemeldet wird alles'; En: 'Unknown severity "%s", reporting everything'),
    (De: 'Unbekannter Wert "%s" für --fail-on, verwendet wird error';
    En: 'Unknown value "%s" for --fail-on, using error'),
    (De: 'Ungültige Prozess-ID "%s" wird ignoriert'; En: 'Invalid process ID "%s" is ignored'),
    (De: 'Unbekannte Sprache "%s" für --locale, erlaubt sind de und en';
    En: 'Unknown language "%s" for --locale, allowed are de and en'),
    (De: 'Unbekannter Parameter "%s" wird ignoriert'; En: 'Unknown parameter "%s" is ignored'),
    (De: 'Ungültige Threadzahl "%s" für --threads (erlaubt: 0 bis 64), die Einstellung checkThreads gilt';
    En: 'Invalid thread count "%s" for --threads (allowed: 0 to 64), the checkThreads setting applies'),
    (De: 'Unbekannter Modus "%s" für --check-duplicates (erlaubt: identical, structure), verwendet wird identical';
    En: 'Unknown mode "%s" for --check-duplicates (allowed: identical, structure), using identical'),
    (De: 'Ungültige Stichprobe "%s" für --verify-findings-cache (erlaubt: ganze Zahl ab 1), verwendet wird 20';
    En: 'Invalid sample "%s" for --verify-findings-cache (allowed: whole number from 1), using 20'),
    (De: 'Unbekannter Modus "%s" für --check-file-format (erlaubt: fix), es wird nur geprüft';
    En: 'Unknown mode "%s" for --check-file-format (allowed: fix), only checking'));

{ TCommandLineWarning }

function TCommandLineWarning.Text: string;
begin
  Result := cTexts[Kind].Fmt([Value]);
end;

{ TCommandLineOptions }

class function TCommandLineOptions.FromProcess: TCommandLineOptions;
var
  mArgs: TArray<string>;
  I: Integer;
begin
  SetLength(mArgs, ParamCount);
  for I := 1 to ParamCount do
  begin
    mArgs[I - 1] := ParamStr(I);
  end;
  Result := Parse(mArgs);
end;

/// <summary>"-log" und "–log" (Gedankenstrich, z. B. aus Word oder Chat kopiert) gelten als "--log" (#647).</summary>
function NormalizeDashes(const AArg: string): string;
begin
  Result := AArg;
  if (Result <> '') and ((Result[1] = #$2013) or (Result[1] = #$2014)) then
  begin
    Result := '--' + Result.Substring(1);
  end
  else if (Length(Result) > 1) and (Result[1] = '-') and CharInSet(Result[2], ['A'..'Z', 'a'..'z']) then
  begin
    Result := '-' + Result;
  end;
end;

procedure AddWarning(var AOptions: TCommandLineOptions; AKind: TCommandLineWarningKind; const AValue: string);
var
  mWarning: TCommandLineWarning;
begin
  mWarning.Kind := AKind;
  mWarning.Value := AValue;
  AOptions.Warnings := AOptions.Warnings + [mWarning];
end;

const
  /// <summary>Format, das nur --rule-gaps kennt (#3933).</summary>
  cMarkdownFormat = 'markdown';
  // Befehle aus RunCommand mit eigenem Ziel (RunTarget).
  /// <summary>Befehl zu --doc-coverage.</summary>
  cCommandDocCoverage = 'doc-coverage';
  /// <summary>Befehl zu --run-corpus.</summary>
  cCommandRunCorpus = 'run-corpus';
  /// <summary>Befehl zu --coverage.</summary>
  cCommandCoverage = 'coverage';
  /// <summary>Befehl zu --measure-coverage.</summary>
  cCommandMeasureCoverage = 'measure-coverage';
  /// <summary>Befehl zu --sbom.</summary>
  cCommandSbom = 'sbom';
  /// <summary>Befehl zu --build.</summary>
  cCommandBuild = 'build';
  /// <summary>Befehl zu --doc-serve.</summary>
  cCommandDocServe = 'doc-serve';
  /// <summary>Befehl zu --mutate.</summary>
  cCommandMutate = 'mutate';

type
  /// <summary>Zeiger auf ein string-Feld; eigener Typ, weil PString nicht überall auf string zeigt.</summary>
  PStringField = ^string;

  /// <summary>Parameter mit Textwert, der unverändert in ein Feld geht (Tabelle statt if-Kette).</summary>
  TStringOption = record
    Name: string;
    Target: PStringField;
  end;

  /// <summary>Schalter ohne Wert, der ein Feld auf True setzt.</summary>
  TFlagOption = record
    Name: string;
    Target: PBoolean;
  end;

  /// <summary>Wertet den Wert eines Parameters aus und setzt die Felder dazu.</summary>
  TValueHandler = procedure(var AOptions: TCommandLineOptions; const AValue: string);

  /// <summary>Parameter mit Wert, den ein eigener Handler prüft.</summary>
  TValueOption = record
    Name: string;
    Apply: TValueHandler;
  end;

  /// <summary>Die Tabellen der Parameter eines Aufrufs von Parse.</summary>
  TOptionTables = record
    Strings: TArray<TStringOption>;
    Flags: TArray<TFlagOption>;
    Values: TArray<TValueOption>;
  end;

  /// <summary>Liest die Parameter der Reihe nach; Name und Value gehören zum aktuellen.</summary>
  TArgReader = record
    Args: TArray<string>;
    Index: Integer;
    Arg: string;
    Name: string;
    Value: string;
    HasValue: Boolean;
    /// <summary>Geht zum nächsten Parameter und zerlegt "--name=wert"; False am Ende.</summary>
    function Next: Boolean;
    /// <summary>Wert aus "=" oder dem folgenden Argument; ohne beides eine Warnung in AOptions.</summary>
    function TakeValue(var AOptions: TCommandLineOptions): Boolean;
    /// <summary>Optionaler Wert: aus "=" oder dem folgenden Argument, wenn es nicht mit "-" beginnt.</summary>
    function OptionalValue(out AValue: string): Boolean;
  end;

{ TArgReader }

function TArgReader.Next: Boolean;
var
  mSeparator: Integer;
begin
  Inc(Index);
  Result := Index <= High(Args);
  if not Result then
  begin
    Exit;
  end;
  Arg := NormalizeDashes(Args[Index]);
  mSeparator := Arg.IndexOf('=');
  HasValue := mSeparator > 0;
  Name := Arg.ToLower;
  Value := '';
  if HasValue then
  begin
    Name := Arg.Substring(0, mSeparator).ToLower;
    Value := Arg.Substring(mSeparator + 1);
  end;
end;

function TArgReader.TakeValue(var AOptions: TCommandLineOptions): Boolean;
begin
  Result := True;
  if HasValue then
  begin
    Exit;
  end;
  if Index < High(Args) then
  begin
    Inc(Index);
    Value := Args[Index];
    Exit;
  end;
  AddWarning(AOptions, TCommandLineWarningKind.MissingValue, Name);
  Result := False;
end;

function TArgReader.OptionalValue(out AValue: string): Boolean;
begin
  AValue := Value;
  Result := HasValue;
  if not Result and (Index < High(Args)) and not Args[Index + 1].StartsWith('-') then
  begin
    Inc(Index);
    AValue := Args[Index];
    Result := True;
  end;
end;

function StringOption(const AName: string; ATarget: PStringField): TStringOption;
begin
  Result.Name := AName;
  Result.Target := ATarget;
end;

function FlagOption(const AName: string; ATarget: PBoolean): TFlagOption;
begin
  Result.Name := AName;
  Result.Target := ATarget;
end;

function ValueOption(const AName: string; AApply: TValueHandler): TValueOption;
begin
  Result.Name := AName;
  Result.Apply := AApply;
end;

procedure ApplyLogLevel(var AOptions: TCommandLineOptions; const AValue: string);
var
  mLevel: TLogLevel;
begin
  if TCommandLineOptions.TryParseLogLevel(AValue, mLevel) then
  begin
    AOptions.LogLevel := mLevel;
  end
  else
  begin
    AddWarning(AOptions, TCommandLineWarningKind.LogLevel, AValue);
  end;
end;

procedure ApplyFormat(var AOptions: TCommandLineOptions; const AValue: string);
var
  mFormat: TFindingsFormat;
begin
  AOptions.FormatText := AValue;
  // diff gibt es nur beim Formatieren (#1358); die Prüfung dort lehnt es ohne --format-check ab.
  if SameText(AValue.Trim, 'diff') then
  begin
    AOptions.FormatDiff := True;
  end
  else if TFindingsOutput.TryParseFormat(AValue, mFormat) then
  begin
    AOptions.CheckFormat := mFormat;
    AOptions.FormatDiff := False;
  end
  // dunitx und fpclist gibt es nur für --affected-tests (#1353, #4053), csv nur für --query (#1351); dort wird der
  // Wert geprüft. Über markdown entscheidet CheckMarkdown.
  else if not SameText(AValue, 'dunitx') and not SameText(AValue, 'fpclist') and not SameText(AValue, 'csv') and
    not SameText(AValue, cMarkdownFormat) then
  begin
    AddWarning(AOptions, TCommandLineWarningKind.Format, AValue);
  end;
end;

procedure ApplyRules(var AOptions: TCommandLineOptions; const AValue: string);
begin
  AOptions.RuleFilter := TFindingFilter.SplitList(AValue);
end;

procedure ApplyUnits(var AOptions: TCommandLineOptions; const AValue: string);
begin
  AOptions.UnitFilter := TFindingFilter.SplitList(AValue);
end;

procedure ApplyPackages(var AOptions: TCommandLineOptions; const AValue: string);
begin
  AOptions.CheckCiPackages := TFindingFilter.SplitList(AValue);
end;

procedure ApplyFix(var AOptions: TCommandLineOptions; const AValue: string);
begin
  AOptions.FixRules := TFindingFilter.SplitList(AValue);
  if AOptions.FixRules = nil then
  begin
    AddWarning(AOptions, TCommandLineWarningKind.FixRules, '');
  end;
end;

procedure ApplyMinSeverity(var AOptions: TCommandLineOptions; const AValue: string);
var
  mSeverity: TRuleSeverity;
begin
  if TConfigurationParser.TryParseSeverity(AValue, mSeverity) and (mSeverity <> TRuleSeverity.Off) then
  begin
    AOptions.MinSeverity := mSeverity;
  end
  else
  begin
    AddWarning(AOptions, TCommandLineWarningKind.Severity, AValue);
  end;
end;

/// <summary>Zahl, auch mit % dahinter (Untergrenze von --doc-coverage).</summary>
function IsPercent(const AValue: string): Boolean;
var
  mText: string;
  mValue: Double;
begin
  mText := Trim(AValue);
  if mText.EndsWith('%') then
  begin
    mText := Trim(Copy(mText, 1, Length(mText) - 1));
  end;
  Result := TryStrToFloat(StringReplace(mText, ',', '.', []), mValue, TFormatSettings.Invariant);
end;

procedure ApplyFailOn(var AOptions: TCommandLineOptions; const AValue: string);
var
  mFailOn: TFailOn;
  mKinds: TArchitectureFailKinds;
  mKindError: string;
begin
  AOptions.FailOnText := AValue;
  if TFindingsOutput.TryParseFailOn(AValue, mFailOn) then
  begin
    AOptions.FailOn := mFailOn;
  end
  // Abweichungsarten für --compare (#1121) prüft der Architekturbericht, Prozent für --doc-coverage (#2428)
  // TLinterDocCoverage.
  else if not TArchitectureComparer.ParseKindList(AValue, mKinds, mKindError) and not IsPercent(AValue) then
  begin
    AddWarning(AOptions, TCommandLineWarningKind.FailOn, AValue);
  end;
end;

procedure ApplyDiff(var AOptions: TCommandLineOptions; const AValue: string);
begin
  AOptions.ChangedRef := AValue;
  AOptions.ChangedMergeBase := False;
end;

procedure ApplyClientProcessId(var AOptions: TCommandLineOptions; const AValue: string);
var
  mProcessId: Cardinal;
begin
  if TryStrToUInt(AValue, mProcessId) then
  begin
    AOptions.ClientProcessId := mProcessId;
  end
  else
  begin
    AddWarning(AOptions, TCommandLineWarningKind.ProcessId, AValue);
  end;
end;

procedure ApplyThreads(var AOptions: TCommandLineOptions; const AValue: string);
var
  mThreads: Integer;
begin
  if TryStrToInt(Trim(AValue), mThreads) and (mThreads >= 0) and (mThreads <= cMaxCheckThreads) then
  begin
    AOptions.Threads := mThreads;
    AOptions.ThreadsGiven := True;
  end
  else
  begin
    AddWarning(AOptions, TCommandLineWarningKind.Threads, AValue);
  end;
end;

/// <summary>Tabellen mit Zeigern in AOptions; AOptions muss so lange leben wie die Tabellen.</summary>
function OptionTables(var AOptions: TCommandLineOptions): TOptionTables;
begin
  Result.Strings := [StringOption('--log', @AOptions.LogFile), StringOption('--trace', @AOptions.TraceFile),
    StringOption('--check', @AOptions.CheckTarget), StringOption('--output', @AOptions.OutputFile),
    StringOption('--source-root', @AOptions.SourceRoot), StringOption('--profile', @AOptions.Profile),
    StringOption('--baseline', @AOptions.BaselineFile), StringOption('--root', @AOptions.McpRoot),
    StringOption('--index-cache', @AOptions.IndexCacheFolder),
    StringOption('--index-verify', @AOptions.IndexVerifyFolder),
    StringOption('--index-verify-report', @AOptions.IndexVerifyFile),
    StringOption('--architecture', @AOptions.ArchitectureFile), StringOption('--compare', @AOptions.CompareFile),
    StringOption('--replay', @AOptions.ReplayFile), StringOption('--hotspots', @AOptions.HotspotsFile),
    StringOption('--export-scip', @AOptions.ExportScipFile),
    StringOption('--query', @AOptions.QueryText), StringOption('--locale', @AOptions.Locale),
    StringOption('--doc-coverage', @AOptions.DocCoverageTarget), StringOption('--leak-gaps', @AOptions.LeakGapsFile),
    StringOption('--doc-visibility', @AOptions.DocVisibilityText), StringOption('--doc-limit', @AOptions.DocLimitText),
    StringOption('--rule-gaps', @AOptions.RuleGapsFile), StringOption('--rule-gaps-store', @AOptions.RuleGapsStore),
    StringOption('--run-corpus', @AOptions.RunCorpusFile),
    StringOption('--sbom', @AOptions.SbomTarget), StringOption('--sbom-format', @AOptions.SbomFormatText),
    StringOption('--config', @AOptions.ProjectConfig), StringOption('--platform', @AOptions.ProjectPlatform),
    StringOption('--map', @AOptions.SbomMap), StringOption('--vulnerabilities', @AOptions.SbomVulnerabilities),
    StringOption('--build', @AOptions.BuildTarget), StringOption('--build-mode', @AOptions.BuildModeText),
    StringOption('--build-way', @AOptions.BuildWayText), StringOption('--build-script', @AOptions.BuildScript),
    StringOption('--resolve-address', @AOptions.ResolveAddress),
    StringOption('--coverage', @AOptions.CoverageFolder), StringOption('--area', @AOptions.CoverageArea),
    StringOption('--unit', @AOptions.CoverageUnit),
    StringOption('--base', @AOptions.ResolveBase),
    StringOption('--doc-serve', @AOptions.DocServeTarget), StringOption('--doc-port', @AOptions.DocPortText),
    StringOption('--status-port', @AOptions.StatusPortText),
    StringOption('--min-pattern-size', @AOptions.MinPatternSizeText),
    StringOption('--mutate', @AOptions.MutateFile), StringOption('--routine', @AOptions.MutateRoutine),
    StringOption('--operators', @AOptions.MutateOperators), StringOption('--since', @AOptions.CheckCiSince),
    StringOption('--section', @AOptions.IndexCoverageSection),
    StringOption('--branch', @AOptions.MergeBranch), StringOption('--depth', @AOptions.MergeDepthText)];
  Result.Flags := [FlagOption('--log-names', @AOptions.LogNames), FlagOption('--mcp', @AOptions.Mcp),
    FlagOption('--restricted', @AOptions.Restricted), FlagOption('--clear-cache', @AOptions.ClearCache),
    FlagOption('--include-uncommitted', @AOptions.IncludeUncommitted),
    FlagOption('--changed-lines', @AOptions.ChangedLines), FlagOption('--update-baseline', @AOptions.UpdateBaseline),
    FlagOption('--suppression-stats', @AOptions.SuppressionStats),
    FlagOption('--suppression-patterns', @AOptions.SuppressionPatterns),
    FlagOption('--baseline-report', @AOptions.BaselineReport), FlagOption('--prune-baseline', @AOptions.PruneBaseline),
    FlagOption('--metrics', @AOptions.Metrics),
    FlagOption('--todos', @AOptions.Todos), FlagOption('--no-index', @AOptions.NoIndex),
    FlagOption('--no-findings-cache', @AOptions.NoFindingsCache),
    FlagOption('--fix-dry-run', @AOptions.FixDryRun), FlagOption('--fail-on-match', @AOptions.FailOnMatch),
    FlagOption('--format-check', @AOptions.FormatCheck), FlagOption('--format-write', @AOptions.FormatWrite),
    FlagOption('--check-ci', @AOptions.CheckCi), FlagOption('--measure-coverage', @AOptions.MeasureCoverage),
    FlagOption('--write-instructions', @AOptions.WriteInstructions),
    FlagOption('--check-instructions', @AOptions.CheckInstructions)];
  Result.Values := [ValueOption('--log-level', ApplyLogLevel), ValueOption('--format', ApplyFormat),
    ValueOption('--rules', ApplyRules), ValueOption('--units', ApplyUnits), ValueOption('--fix', ApplyFix),
    ValueOption('--min-severity', ApplyMinSeverity), ValueOption('--fail-on', ApplyFailOn),
    ValueOption('--diff', ApplyDiff), ValueOption('--clientprocessid', ApplyClientProcessId),
    ValueOption('--threads', ApplyThreads), ValueOption('--packages', ApplyPackages)];
end;

/// <summary>Parameter aus den Tabellen; False, wenn AReader.Name in keiner steht.</summary>
function ApplyTabled(var AOptions: TCommandLineOptions; var AReader: TArgReader;
  const ATables: TOptionTables): Boolean;
var
  mString: TStringOption;
  mFlag: TFlagOption;
  mValue: TValueOption;
begin
  Result := True;
  for mString in ATables.Strings do
  begin
    if mString.Name = AReader.Name then
    begin
      if AReader.TakeValue(AOptions) then
      begin
        mString.Target^ := AReader.Value;
      end;
      Exit;
    end;
  end;
  for mFlag in ATables.Flags do
  begin
    if mFlag.Name = AReader.Name then
    begin
      mFlag.Target^ := True;
      Exit;
    end;
  end;
  for mValue in ATables.Values do
  begin
    if mValue.Name = AReader.Name then
    begin
      if AReader.TakeValue(AOptions) then
      begin
        mValue.Apply(AOptions, AReader.Value);
      end;
      Exit;
    end;
  end;
  Result := False;
end;

/// <summary>Parameter mit optionalem Wert (--changed, --affected-tests, --merge-risks, --timings,
/// --index-coverage); False bei anderen.</summary>
function ApplyOptional(var AOptions: TCommandLineOptions; var AReader: TArgReader): Boolean;
var
  mValue: string;
begin
  Result := True;
  if AReader.Name = '--changed' then
  begin
    // Basis optional: --changed, --changed=dev oder --changed dev
    AOptions.ChangedMergeBase := True;
    AOptions.ChangedRef := TCommandLineOptions.cDefaultChangedBase;
    if AReader.OptionalValue(mValue) then
    begin
      AOptions.ChangedRef := mValue;
    end;
  end
  else if AReader.Name = '--affected-tests' then
  begin
    // Basis optional wie bei --changed: --affected-tests, --affected-tests=dev oder --affected-tests dev
    AOptions.AffectedTests := True;
    if AReader.OptionalValue(mValue) then
    begin
      AOptions.AffectedBase := mValue;
    end;
  end
  else if AReader.Name = '--merge-risks' then
  begin
    // Ziel optional: --merge-risks, --merge-risks=dev oder --merge-risks dev
    AOptions.MergeRisks := True;
    if AReader.OptionalValue(mValue) then
    begin
      AOptions.MergeTarget := mValue;
    end;
  end
  else if AReader.Name = '--timings' then
  begin
    // Datei optional: --timings, --timings=profil.md oder --timings profil.md
    AOptions.Timings := True;
    if AReader.OptionalValue(mValue) then
    begin
      AOptions.TimingsFile := mValue;
    end;
  end
  else if AReader.Name = '--index-coverage' then
  begin
    // Datei optional wie bei --timings: --index-coverage, --index-coverage=luecken.json oder mit Leerzeichen
    AOptions.IndexCoverage := True;
    if AReader.OptionalValue(mValue) then
    begin
      AOptions.IndexCoverageFile := mValue;
    end;
  end
  else
  begin
    Result := False;
  end;
end;

/// <summary>--check-duplicates mit optionalem Modus nur hinter "=" (#3922): Das folgende Argument kann das Ziel
/// sein. False bei anderen Parametern.</summary>
function ApplyDuplicates(var AOptions: TCommandLineOptions; const AReader: TArgReader): Boolean;
begin
  Result := AReader.Name = '--check-duplicates';
  if not Result then
  begin
    Exit;
  end;
  AOptions.CheckDuplicates := True;
  AOptions.DuplicatesStructure := SameText(AReader.Value, 'structure');
  if AReader.HasValue and not AOptions.DuplicatesStructure and not SameText(AReader.Value, 'identical') then
  begin
    AddWarning(AOptions, TCommandLineWarningKind.DuplicatesMode, AReader.Value);
  end;
end;

/// <summary>--check-file-format mit optionalem Modus fix nur hinter "=" (#4055) wie --check-duplicates. False bei
/// anderen Parametern.</summary>
function ApplyFileFormat(var AOptions: TCommandLineOptions; const AReader: TArgReader): Boolean;
begin
  Result := AReader.Name = '--check-file-format';
  if not Result then
  begin
    Exit;
  end;
  AOptions.CheckFileFormat := True;
  AOptions.FixFileFormat := SameText(AReader.Value, 'fix');
  if AReader.HasValue and not AOptions.FixFileFormat then
  begin
    AddWarning(AOptions, TCommandLineWarningKind.FileFormatMode, AReader.Value);
  end;
end;

/// <summary>--verify-findings-cache mit optionaler Zahl nur hinter "=" (#3957) wie --check-duplicates. False bei
/// anderen Parametern.</summary>
function ApplyVerifySample(var AOptions: TCommandLineOptions; const AReader: TArgReader): Boolean;
var
  mSample: Integer;
begin
  Result := AReader.Name = '--verify-findings-cache';
  if not Result then
  begin
    Exit;
  end;
  AOptions.VerifyFindingsCache := TCommandLineOptions.cDefaultVerifySample;
  if not AReader.HasValue then
  begin
    Exit;
  end;
  if TryStrToInt(Trim(AReader.Value), mSample) and (mSample > 0) then
  begin
    AOptions.VerifyFindingsCache := mSample;
  end
  else
  begin
    AddWarning(AOptions, TCommandLineWarningKind.VerifySample, AReader.Value);
  end;
end;

/// <summary>Schalter mit optionalem Wert nur hinter "=": --check-duplicates, --check-file-format und
/// --verify-findings-cache.</summary>
function ApplyEqualsOnly(var AOptions: TCommandLineOptions; const AReader: TArgReader): Boolean;
begin
  Result := ApplyDuplicates(AOptions, AReader) or ApplyFileFormat(AOptions, AReader) or
    ApplyVerifySample(AOptions, AReader);
end;

/// <summary>Verwirft eine unbekannte Sprache aus --locale mit Warnung (#1458).</summary>
procedure CheckLocale(var AOptions: TCommandLineOptions);
var
  mLanguage: TTextLanguage;
begin
  if (AOptions.Locale <> '') and not TAtlasLocale.TryParse(AOptions.Locale, mLanguage) then
  begin
    AddWarning(AOptions, TCommandLineWarningKind.Locale, AOptions.Locale);
    AOptions.Locale := '';
  end;
end;

/// <summary>Warnt vor --format markdown ohne --rule-gaps: Andere Befehle geben dann text aus. Erst nach allen
/// Parametern, --rule-gaps darf auch dahinter stehen.</summary>
procedure CheckMarkdown(var AOptions: TCommandLineOptions);
begin
  if SameText(AOptions.FormatText, cMarkdownFormat) and (AOptions.RuleGapsFile = '') then
  begin
    AddWarning(AOptions, TCommandLineWarningKind.Format, AOptions.FormatText);
  end;
end;

class function TCommandLineOptions.Parse(const AArgs: TArray<string>): TCommandLineOptions;
var
  mReader: TArgReader;
  mTables: TOptionTables;
begin
  Result := Default(TCommandLineOptions);
  Result.LogLevel := cDefaultLogLevel;
  Result.FailOn := TFailOn.Error;
  mTables := OptionTables(Result);
  mReader := Default(TArgReader);
  mReader.Args := AArgs;
  mReader.Index := Low(AArgs) - 1;
  while mReader.Next do
  begin
    // --stdio hängen Editoren an; ohne Bedeutung für den Server.
    if not ApplyTabled(Result, mReader, mTables) and not ApplyOptional(Result, mReader)
      and not ApplyEqualsOnly(Result, mReader) and (mReader.Name <> '--stdio') then
    begin
      AddWarning(Result, TCommandLineWarningKind.UnknownParameter, mReader.Arg);
    end;
  end;
  CheckLocale(Result);
  CheckMarkdown(Result);
  // Mit --affected-tests gilt --include-uncommitted für dessen Basis, nicht als --changed.
  if (Result.IncludeUncommitted or Result.ChangedLines) and (Result.ChangedRef = '') and not Result.AffectedTests then
  begin
    // Ohne Ref gilt --changed mit der Standardbasis.
    Result.ChangedRef := cDefaultChangedBase;
    Result.ChangedMergeBase := True;
  end;
end;

/// <summary>Befehl eines Laufs mit --check als Ziel; Vorrang wie in TLinterShell.Run und TLinterCheck.</summary>
function CheckCommandOf(const AOptions: TCommandLineOptions): string;
begin
  if AOptions.FixRules <> nil then
  begin
    Result := 'fix';
  end
  else if AOptions.FormatCheck then
  begin
    Result := 'format-check';
  end
  else if AOptions.FormatWrite then
  begin
    Result := 'format-write';
  end
  else if AOptions.CheckDuplicates then
  begin
    Result := 'check-duplicates';
  end
  else if AOptions.CheckFileFormat then
  begin
    Result := 'check-file-format';
  end
  else if AOptions.Metrics then
  begin
    Result := 'metrics';
  end
  else if AOptions.Todos then
  begin
    Result := 'todos';
  end
  else
  begin
    Result := 'check';
  end;
end;

class function TCommandLineOptions.TryParseLogLevel(const AText: string; out ALevel: TLogLevel): Boolean;
var
  mText: string;
begin
  mText := AText.Trim.ToLower;
  Result := True;
  if mText = 'debug' then
  begin
    ALevel := TLogLevel.Debug;
  end
  else if mText = 'info' then
  begin
    ALevel := TLogLevel.Info;
  end
  else if (mText = 'warning') or (mText = 'warn') then
  begin
    ALevel := TLogLevel.Warning;
  end
  else if mText = 'error' then
  begin
    ALevel := TLogLevel.Error;
  end
  else
  begin
    Result := False;
  end;
end;

// Befehl der Berichtsmodi von RunReportMode in TApplicationShell; leer, wenn keiner gewählt ist.
function ReportCommandOf(const AOptions: TCommandLineOptions): string;
begin
  if AOptions.ArchitectureFile <> '' then
  begin
    Result := 'architecture';
  end
  else if AOptions.AffectedTests then
  begin
    Result := 'affected-tests';
  end
  else if AOptions.MergeRisks then
  begin
    Result := 'merge-risks';
  end
  else if AOptions.QueryText <> '' then
  begin
    Result := 'query';
  end
  else if AOptions.DocCoverageTarget <> '' then
  begin
    Result := cCommandDocCoverage;
  end
  else if AOptions.LeakGapsFile <> '' then
  begin
    Result := 'leak-gaps';
  end
  else if AOptions.RuleGapsFile <> '' then
  begin
    Result := 'rule-gaps';
  end
  else if AOptions.RunCorpusFile <> '' then
  begin
    Result := cCommandRunCorpus;
  end
  else if AOptions.ResolveAddress <> '' then
  begin
    Result := 'resolve-address';
  end
  else if AOptions.CoverageFolder <> '' then
  begin
    Result := cCommandCoverage;
  end
  else if AOptions.MeasureCoverage then
  begin
    Result := cCommandMeasureCoverage;
  end
  else
  begin
    Result := '';
  end;
end;

function TCommandLineOptions.RunCommand: string;
begin
  // Reihenfolge wie die Wahl des Modus in TApplicationShell.
  Result := ReportCommandOf(Self);
  if Result <> '' then
  begin
    Exit;
  end;
  if SbomTarget <> '' then
  begin
    Result := cCommandSbom;
  end
  else if BuildTarget <> '' then
  begin
    Result := cCommandBuild;
  end
  else if DocServeTarget <> '' then
  begin
    Result := cCommandDocServe;
  end
  else if HotspotsFile <> '' then
  begin
    Result := 'hotspots';
  end
  else if ExportScipFile <> '' then
  begin
    Result := 'export-scip';
  end
  else if MutateFile <> '' then
  begin
    Result := cCommandMutate;
  end
  else if CheckCi then
  begin
    Result := 'check-ci';
  end
  else if CheckInstructions then
  begin
    Result := 'check-instructions';
  end
  else if WriteInstructions then
  begin
    Result := 'write-instructions';
  end
  else if CheckTarget <> '' then
  begin
    Result := CheckCommandOf(Self);
  end
  // Statusseite (#1902) ohne anderen Modus; mit --mcp oder dem Sprachserver läuft sie nur daneben.
  else if (StatusPortText <> '') and not Mcp then
  begin
    Result := 'status-page';
  end
  else
  begin
    Result := '';
  end;
end;

function TCommandLineOptions.RunTarget: string;
var
  mCommand: string;
  mOwn: TStringOption;
begin
  Result := CheckTarget;
  mCommand := RunCommand;
  for mOwn in TArray<TStringOption>.Create(StringOption(cCommandDocCoverage, @DocCoverageTarget),
    StringOption(cCommandRunCorpus, @RunCorpusFile), StringOption(cCommandCoverage, @CoverageFolder),
    StringOption(cCommandMeasureCoverage, @CoverageArea), StringOption(cCommandSbom, @SbomTarget),
    StringOption(cCommandBuild, @BuildTarget), StringOption(cCommandDocServe, @DocServeTarget),
    StringOption(cCommandMutate, @MutateFile)) do
  begin
    if mOwn.Name = mCommand then
    begin
      Result := mOwn.Target^;
    end;
  end;
end;

class function TCommandLineOptions.Switches: TArray<string>;
var
  mOptions: TCommandLineOptions;
  mTables: TOptionTables;
  mString: TStringOption;
  mFlag: TFlagOption;
  mValue: TValueOption;
begin
  mOptions := Default(TCommandLineOptions);
  mTables := OptionTables(mOptions);
  // Schalter mit optionalem Wert (ApplyOptional, ApplyEqualsOnly) und --stdio, das Parse übergeht.
  Result := TArray<string>.Create('--changed', '--affected-tests', '--merge-risks', '--timings', '--index-coverage',
    '--check-duplicates', '--check-file-format', '--verify-findings-cache', '--stdio');
  for mString in mTables.Strings do
  begin
    Result := Result + [mString.Name];
  end;
  for mFlag in mTables.Flags do
  begin
    Result := Result + [mFlag.Name];
  end;
  for mValue in mTables.Values do
  begin
    Result := Result + [mValue.Name];
  end;
end;

initialization
  TAtlasTextTables.Add('Core.CommandLine', cTexts);

end.
