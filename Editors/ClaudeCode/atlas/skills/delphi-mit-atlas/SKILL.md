---
name: delphi-mit-atlas
description: Delphi/Object Pascal mit den Atlas-Werkzeugen bearbeiten. Verwenden, sobald es um .pas-, .dpr-, .dpk-, .dfm- oder .fmx-Dateien, Delphi-Typen, Units, Formulare oder Prüfregeln geht.
---

# Delphi mit Atlas

Atlas kennt das Projekt über seinen Symbolindex. Die Werkzeuge des MCP-Servers `atlas`
sind schneller und genauer als Textsuche und das Lesen ganzer Dateien.

## Vor dem Schreiben

1. Die Ressource `atlas://conventions` lesen: Regelprofil, Formatstil, Benennungsregeln
   und aktive Prüfregeln des Projekts. Neuen Code danach ausrichten.
2. Typen und Aufrufe nachschlagen statt zu suchen:
   - `find_symbol` statt Textsuche nach einem Namen
   - `get_declaration` für die Deklaration, auch aus RTL/VCL, samt Begründungen (`// WHY:`, `// HACK:` …)
   - `get_rationale` vor einem Umbau: warum eine Unit oder ein Symbol so gebaut ist (Begründungskommentare mit Zeile)
   - `get_type_hierarchy` für Vorfahren und Nachfahren
   - `find_references` bzw. `get_call_hierarchy` für Verwendungen und Aufrufe
   - `get_impact` vor einer Änderung an einer Methode oder einem Typ: betroffene Stellen über mehrere Ebenen und die Tests, die danach mit `run_tests` laufen sollten
   - `get_unit_outline` statt eine ganze Unit zu lesen
   - `get_dfm_info` bzw. `get_component_info` für Formulare und Komponenten
   - `get_notes` für Notizen und Lesezeichen, die der Benutzer an einer Unit oder Routine hinterlassen hat
   - `search_history` bei „Wann kam das dazu?“ oder „Seit wann fehlt das?“: die Commits, in denen ein Text dazukam oder
     verschwand; `path` grenzt auf eine Datei ein und folgt Umbenennungen

## Nach dem Schreiben

- Geplanten Code mit `check_code` prüfen, bevor er in die Datei geht
  (Syntax, Prüfregeln, nicht auflösbare Bezeichner).
- `check_changes` statt mehrerer `check_code`, wenn die Änderung mehrere Dateien betrifft: prüft die geplanten Texte
  zusammen, ohne zu schreiben, und nennt nicht geänderte Verwender, die danach nicht mehr passen.
- `check_file_format` nach dem Anlegen oder Schreiben von Dateien ohne Atlas: BOM, Zeilenenden und ungültiges UTF-8;
  `fix: true` korrigiert.
- `get_diagnostics` für den Stand einer Datei oder des Projekts.
- `get_affected_tests` nach den Änderungen: nur die DUnitX-Tests, die die geänderten Routinen erreichen (gegenüber `main` bzw. `BASE`, mit nicht eingecheckten Änderungen); `format: "json"` liefert `run` direkt für `run_tests.tests`, bei `all: true` alle Tests laufen lassen.
- `get_mutants` bei „Sichern die Tests diese Methode wirklich ab?“: Mutanten (kleine Fehler) einer Routine oder Unit; je Mutant ändern, bauen, `run_tests`, zurücksetzen. Bleibt ein Mutant grün, fehlt dort ein Test.
- `suggest_test_cases` beim Schreiben von Tests für eine Routine: Grenzfälle aus ihren Bedingungen (`>= 100` gibt 99, 100, 101; case-Marken, Textvergleiche, Länge) als Werte für `[TestCase]`; den erwarteten Wert selbst bestimmen.
- `analyze_report` bei eingefügtem Absturz- oder Leckbericht (madExcept, EurekaLog, JclDebug, FastMM, Meldung „Access violation at address …“): nennt Exception, betroffene Stelle im Projekt und Aufrufstapel bzw. Lecks je Erzeugungsstelle; `resolve_address` für einzelne Adressen. Ohne Debug-Informationen im Bericht `exe`, `project` oder `map` mitgeben (Map-Datei „Detailliert“), sonst bleiben Adressen offen. Dasselbe Werkzeug wertet das Diagnosepaket von „Problem melden“ (ZIP) oder `atlas.log` aus: Hänger nach Ursache gruppiert, je Gruppe neu, bekannt (Issue), behoben in Version x oder nicht Atlas.
- `find_unused_code` vor dem Aufräumen: ungenutzte Member, Deklarationen und Units des Projekts; `get_unit_dependencies` für uses, Nutzer und Zyklen einer Unit, bevor sie verschoben oder aufgeteilt wird.
- `get_metrics` vor und nach einem Umbau: welche Methoden zu lang, zu tief verschachtelt oder zu komplex sind (Grenzwerte aus `atlas.json`).
- `get_todos` vor einer Aufgabe oder einem Release: offene `TODO`/`FIXME` des Projekts, gefiltert nach Kategorie (`category`), Person (`owner`), Unit oder Marke; `includeDone` zeigt erledigte.
- `get_doc_coverage` vor dem Nachtragen von Doku: Abdeckung des Projekts, eines Packages (`scope`) oder Ordners und die undokumentierten Mitglieder nach Verwendungen; mit `format: "json"` je Lücke Datei, Zeile und Signatur, dann das Gerüst wie nach `///` einsetzen und füllen.
- `get_architecture` vor Umbauten oder in fremdem Code: Teilsysteme, zentrale Units, Zyklen und Querverbindungen des Projekts; mit `unit` der Steckbrief einer Unit (wovon sie abhängt, wer sie braucht, ob sie ins Teilsystem passt); mit `compareWith` (gespeicherter Stand, etwa `architektur.json`) nach einem Umbau prüfen, ob neue Zyklen oder Querverbindungen entstanden sind.
- `get_hotspots` vor Aufräumarbeiten oder Reviews: welche Units und Methoden oft geändert werden und zugleich komplex sind (dort lohnt Umbau am meisten), mit `section` = `coupling` Dateien, die fast immer gemeinsam geändert werden, ohne sich über uses zu kennen (versteckte Abhängigkeit). Braucht Git oder SVN.
- `find_path` bei „Wie hängt X mit Y zusammen?“ oder „Warum zieht diese Unit jene herein?“: ein Aufruf liefert die kürzeste Kette mit Kantenart und Datei:Zeile je Schritt, statt sich über `find_references` und `get_call_hierarchy` zu hangeln. „Kein Weg“ ist verlässlich; `[erschlossen]` heißt: über eine von mehreren Umsetzungen.
- Befunde mit `explain_finding` erklären lassen (Regel, Ausschnitt, Vorher/Nachher).
- `search_atlas_docs` bei Fragen zu Atlas selbst (Regel, Einstellung, Fenster, Tastenkürzel), statt zu raten oder
  `docs/` zu durchsuchen: eine Kennung wie `method-order` liefert den ganzen Abschnitt samt Schweregrad im Projekt,
  eine Frage („Brotkrumen abschalten“) die passenden Einstellungen mit aktuellem Wert.
- `get_last_build` zeigt den letzten Build aus der IDE samt Compilermeldungen.
- `get_current_issue` zu Beginn einer Aufgabe auf einem Issue-Branch: das in der IDE begonnene Tracker-Issue mit Checkliste, Codeverweisen und (mit `section` = `body` bzw. `comments`) Beschreibung und letzten Kommentaren. Die Checkliste dort ist der Auftrag; Codeverweise sind die ersten Stellen zum Lesen.
- `explain_compiler_message` bei Compilermeldungen, bevor du rätst und neu baust: Ursache an der Stelle, bekannte
  Delphi-Falle (Delphi 12 gegen 13, Methodenreferenzen, Units, die FPC nicht verlangt) und eine sichere Korrektur als
  Diff; die Meldungen aus `get_last_build`/`build_project` direkt als `messages` übergeben.
- `get_last_tests` bei „Warum ist der Test rot?“: der letzte Testlauf aus der IDE ohne neuen Lauf, je rotem Test
  Meldung, Datei:Zeile, erwartet/erhalten, Protokollauszug und Marken (neu rot, wackelig, Leck, veraltet);
  `only` wählt `failed`, `flaky`, `slow`, `leaks`, `stale` oder `all`. Erst hier lesen, dann gezielt `run_tests`.
- `get_last_selftest` nach einem Selbsttest der IDE (Fenster „Atlas-Selbsttest“ oder `Tools/Invoke-IdeSelfTest.ps1`):
  Stand je Szenario, gescheiterter Schritt, Prüfpunkt mit erwartet/erhalten, Auszug aus `atlas.log`; `set` wählt den
  Satz, `only` `failed`, `passed`, `manual`, `notRun` oder `all`. Erst hier lesen, dann die Szenariodatei an der
  genannten Zeile.
- `get_ide_context` bei „diese Methode“, „die Auswahl“, „hier“: offene Datei mit Cursor und Methode, markierter
  Text, aktives Projekt mit Konfiguration und Plattform, letzter Build, Reiter. Danach mit den übrigen Werkzeugen
  lesen und prüfen.
- `find_breaking_change`, wenn ein Test durch die eigenen, noch nicht eingecheckten Änderungen rot wurde: sucht die
  kleinste Menge von Änderungen, die ihn rot macht. Liegt die Ursache in einem Commit, `find_breaking_commit`. Beide
  bauen und testen mehrfach und dauern entsprechend; erst mit `dryRun: true` den Umfang ansehen.
- `find_rule_gaps` nach einem Build mit Meldungen: welche davon keine Prüfregel von Atlas vorher gemeldet hat.
- `build_project` baut das Projekt in der laufenden IDE (auch in der Starter Edition ohne
  Kommandozeilen-Compiler) und liefert die Compilermeldungen; das Projekt muss dort offen sein.
- `run_tests` führt die DUnitX-Tests aus (vorhandene Test-EXE, mit `build: true` vorher in der IDE
  bauen) und liefert fehlgeschlagene Tests mit erwartetem und tatsächlichem Wert, Datei und Zeile;
  `tests` schränkt auf `Unit.Fixture` oder `Unit.Fixture.Methode` ein. Nach einer Änderung erst die
  betroffenen Tests, dann alle.

## Vor Commit und Zusammenführen

- `suggest_commit_message` für den Entwurf der Commit-Nachricht: je Unit die neuen, geänderten und entfernten Klassen,
  Methoden und Routinen, für Git und SVN; `split: true` schlägt eine Aufteilung auf mehrere Commits vor. Es committet nicht.
- `get_merge_risks` vor dem Zusammenführen zweier Branches (Git ab 2.38): Fehler, die ohne Textkonflikt entstehen, etwa
  wenn das Ziel einen Namen ändert, den der eigene Branch neu verwendet. Arbeitskopie und Branches bleiben unberührt.

## Ändern

- Symbole nie per Suchen und Ersetzen umbenennen, sondern mit `rename_symbol`:
  Es ändert auch .dfm/.fmx und automatisch benannte Ereignis-Handler.
  Erst mit `dryRun: true` (Vorgabe) den Diff ansehen, dann mit `dryRun: false` schreiben.
- Korrekturen von Prüfregeln mit `apply_code_action`: ohne `title` auflisten, dann anwenden.
- Umbauten wie Signatur ändern, Interface oder Basisklasse herauslösen, sicher löschen, Mitglied
  verschieben oder Typ-Alias mit `refactor`: erst ohne `kind` an der Stelle auflisten (zeigt die
  erwarteten `args`), dann mit `kind` und `args` als Vorschau, zuletzt mit `dryRun: false` schreiben.
  Hand-Edits für solche Umbauten vermeiden: `refactor` findet auch die Aufrufer im Projekt.
- Viele gleiche Befunde auf einmal mit `fix_findings` (z. B. `rules: ["unused-uses"]`):
  nur sichere Korrekturen, erst mit `dryRun: true` (Vorgabe) den Diff ansehen.
- Ist eine Datei in der IDE ungespeichert geändert, schreibt Atlas nicht; erst speichern lassen.
