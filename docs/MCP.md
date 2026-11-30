# MCP-Modus

*English version: [MCP.md](en/MCP.md)*

Mit `--mcp` bietet Atlas den Symbolindex eines Projektordners über das
Model Context Protocol an (stdio, eine JSON-Nachricht je Zeile). Ein KI-Assistent
kann damit Fragen zum Projekt beantworten, ohne Quelldateien vollständig zu lesen.

```
claude mcp add delphi -- AtlasServer.exe --mcp --root C:\Projekte\App
```

`--root` ist der Ordner mit `atlas.json` bzw. der .dproj; ohne Angabe das
aktuelle Verzeichnis. `--log <Datei>` schreibt ein Protokoll, stdout gehört allein
dem Protokoll.

Sprache (#1458): Die Beschreibungen der Werkzeuge und ihrer Parameter, Hinweise und Fehlermeldungen
folgen `--locale de|en`, sonst `language` aus der globalen `settings.json`, sonst Englisch.

Liegt in `--root` genau eine `.groupproj`, indiziert der Server zusätzlich alle
übrigen Projekte der Gruppe in denselben Index (`index.projectGroup`, Standard an).
So findet er auch Units, die nur ein anderes Projekt der Gruppe enthält, wenn
`project` in `atlas.json` auf ein einzelnes Projekt zeigt.

Pfadparameter (#99): relativ zu `--root` oder absolut; sie werden normalisiert
(`..`, Junctions, Symlinks, subst-Laufwerke aufgelöst) und nur im Arbeitsordner
sowie in den Such- und Bibliothekspfaden des Projekts angenommen. Alles andere
ergibt einen Werkzeugfehler mit Begründung. Geschrieben wird nur im Arbeitsordner.

## Sicherheit (#99)

- Jedes Werkzeug ist lesend, schreibend oder startet einen Prozess.
- `mcp.disabledTools` in `atlas.json` schaltet Werkzeuge einzeln ab, z. B.
  `"mcp": { "disabledTools": ["rename_symbol", "apply_code_action"] }`. Abgeschaltete
  Werkzeuge fehlen in `tools/list`; ein Aufruf ergibt einen Werkzeugfehler mit Begründung.
- Mit `--restricted` (#186) sind nur lesende Werkzeuge verfügbar.
- Wie der LSP-Server liest der MCP-Server auch die globale Datei `%APPDATA%\Atlas\settings.json`
  (dort steht `mcp.disabledTools` normalerweise, ebenso Index- und Hint-Einstellungen). Mit
  `"mcp": { "globalSettings": false }` in `atlas.json` gilt nur die Projektdatei.
- Schreibende Werkzeuge haben `dryRun` mit Vorgabe `true`: Sie liefern dann nur den Diff.
  Mit `dryRun: false` schreiben sie atomar: Hat sich eine Datei seit dem Lesen geändert
  oder ist sie in der IDE ungespeichert geändert (das IDE-Plugin meldet das in
  `%LOCALAPPDATA%\Atlas\editor-dirty-<pid>.json`), wird nichts geschrieben; scheitert das Schreiben
  einer Datei, werden die schon geschriebenen zurückgesetzt. Kodierung und Zeilenenden
  bleiben erhalten (#121).
- Ist eine Datei in einer IDE mit Atlas-Plugin offen, schreibt der MCP-Server sie nicht selbst (#397):
  Er legt die Änderung in den Eingang des Plugins (`%LOCALAPPDATA%\Atlas\ide-edits\<pid>\`), das sie
  als einen Rückgängig-Schritt in den Puffer übernimmt und die Datei speichert. Die Änderung erscheint
  sofort im Editor. Nimmt das Plugin den Auftrag nicht binnen 3 s an, schreibt der MCP-Server wie bisher
  selbst; das Neuladen der IDE holt die Datei dann nach.
- Ist eine solche offene Datei ungespeichert geändert, lehnen die schreibenden Werkzeuge die Änderung nicht mehr ab
  (#2605): Der MCP-Server bittet das Plugin, sie zurückzuhalten. Mit `assistants.editHoldModified` (Vorgabe an)
  zeigt die IDE einen Hinweis „KI möchte … ändern“ mit „Speichern und übernehmen“, „Als Vergleich öffnen“ und
  „Verwerfen“; das Atlas-Statusfeld zählt wartende Änderungen. Das Werkzeug meldet die Datei als „wartet auf den
  Benutzer“ und schreibt die übrigen Dateien; über die Entscheidung erfährt der Assistent nichts mehr. Überschneidet
  sich die Änderung mit den Änderungen des Menschen, öffnet „Speichern und übernehmen“ den Vergleich statt zu
  überschreiben. Ist die Einstellung aus, wird wie bisher abgelehnt.
- Jeder Auftrag an die IDE (Änderung, Build, Frage, Debuggen) trägt den Assistenten (#2616): `client` ist der Name
  aus `initialize` (`clientInfo.name`), `session` eine kurze Kennung des MCP-Prozesses (4 Zeichen, aus Prozessnummer
  und Startzeit). So unterscheidet die IDE zwei Prozesse desselben Clients. Ältere Server ohne die Felder zeigt die
  IDE als „unbekannter Assistent“. Lehnt die IDE einen Build ab, weil sie gerade baut, nennt `build_project` den
  Assistenten, für den sie baut.
- Jeder schreibende Aufruf steht mit Werkzeug, Parametern und geänderten Dateien im Log
  (`--log`).
- Befunde nach der Änderung (#2603): Mit `dryRun: false` prüfen `apply_code_action`, `fix_findings`,
  `format_code`, `extract_method` und `rename_symbol` jede geänderte Datei vor und nach dem Schreiben wie
  `get_diagnostics` und hängen „Befunde nach der Änderung“ an die Antwort: neue Befunde mit Datei:Zeile, Regel
  und Text (höchstens 50, der Rest gezählt), die Zahl der behobenen (die ersten zehn mit Regel und Zeile) und der
  unveränderten; ohne neue Befunde eine Zeile. Befunde, die nur durch eingefügte oder gelöschte Zeilen wandern,
  gelten nicht als neu (Zeilenversatz aus dem Diff); ein gleicher Befund in einer geänderten Zeile bleibt derselbe.
  Nach dem Schreiben zählt der Text, der wirklich in der Datei bzw. im Editorpuffer steht. Lehnt das IDE-Plugin
  die Änderung ab, scheitert der Aufruf wie bisher ohne Abschnitt. Projektweite Regeln sehen dabei den Index vor
  dem Nachladen. Abschalten: `"mcp": { "reportFindingsAfterEdit": false }`. Die letzte Auswertung liefert
  `delphi://edits/last`.
- Rückfragen vor dem Schreiben (#2620): Findet `rename_symbol` mit `dryRun: false` erschlossene Stellen, fragt
  Atlas, ob auch sie umbenannt werden sollen („Alle umbenennen“ / „Nur sichere Stellen“); `fix_findings` fragt
  vor dem Schreiben in 5 oder mehr Dateien („Schreiben“ / „Nur Vorschau“). Hat der Client bei `initialize`
  `capabilities.elicitation` gemeldet, geht die Frage als `elicitation/create` an ihn (ein Pflichtfeld `answer`
  mit den Antworten als `enum`); sonst erscheint sie in der laufenden IDE wie bei `ask_user`. Ohne beide Wege
  verhalten sich die Werkzeuge wie bisher (nur sichere Stellen bzw. ohne Halt schreiben). Lehnt der Mensch ab oder
  läuft die Zeit ab, gilt der vorsichtige Ausgang. Abschalten: `"mcp": { "confirm": false }`.
- Geschützte Dateien (#2608): `assistants.protected` in `atlas.json` listet Dateien, die KI-Assistenten nicht
  ändern dürfen, je Eintrag mit Muster (`path`, wie `architecture.exclude`: `*`, `**`, `?`, `/` oder `\`, ohne
  Groß-/Kleinschreibung, relativ zum Ordner von `atlas.json`), Grund (`reason`) und richtigem Weg (`use`):
  ```json
  "assistants": { "protected": [
    { "path": "CHANGELOG.md", "reason": "Wird beim Release aus Fragmenten erzeugt",
      "use": "Fragment changelog.d/<Issue>-<Stichwort>.md anlegen" },
    { "path": "**/*SchemaData.pas", "reason": "Erzeugt von Tools/Update-ConfigDoc.ps1" }
  ]}
  ```
  Trifft eine Änderung von `apply_code_action`, `fix_findings`, `format_code`, `extract_method` oder
  `rename_symbol` eine geschützte Datei, schreibt der Aufruf nichts, auch keine andere Datei, und nennt alle
  betroffenen geschützten Dateien mit Grund und Weg; `dryRun: true` nennt sie schon in der Vorschau.
  `hook_check` meldet die Bearbeitung einer geschützten Datei mit den eigenen Werkzeugen des Assistenten als
  Fehler (`"decision":"block"`) und lehnt sie mit `mode: "pre"` als PreToolUse-Hook vorher ab
  (`"permissionDecision":"deny"`); das Plugin `atlas` hat beide Einträge. `delphi://conventions` listet die
  Dateien. Änderungen, die ein Assistent ohne Atlas und ohne Hooks macht, erreicht der Schutz nicht.

## Ressourcen

| URI | Inhalt |
|---|---|
| `delphi://conventions` | Projektkonventionen als Markdown (#272): Regelprofil, Formatstil, Benennungsregeln und jede aktive Prüfregel mit Schweregrad und Kurztext aus dem Regelkatalog, dazu die geschützten Dateien aus `assistants.protected` (#2608). Vor dem Schreiben lesen, danach mit `check_code` prüfen |
| `delphi://build/last` | Ergebnis und Compilermeldungen des letzten Builds in der IDE wie `get_last_build` (#1357, mit `mcp.prompts`) |
| `delphi://stats` | Aufrufstatistik dieser Sitzung (#2611): je Werkzeug, Ressource und Prompt Aufrufe, Fehler, Dauer (Median, längste) und Antwortgröße (Median, größte), auffällige Fehlerquoten mit dem letzten fehlgeschlagenen Aufruf und der Verlauf der letzten 30 Tage (nie aufgerufene, häufig fehlgeschlagene Werkzeuge). Siehe [Aufrufstatistik](#aufrufstatistik-2611) |
| `delphi://edits/last` | Befunde nach der letzten Änderung eines schreibenden Werkzeugs dieses MCP-Prozesses (#2603): Werkzeug, Uhrzeit, Dateien und derselbe Abschnitt wie in der Antwort; vor der ersten Änderung ein Hinweis |

Ressourcen mit Vorlage (#1357, `resources/templates/list`) hängt man in Claude Code mit `@` an eine Frage, z. B. `@delphi:delphi://unit/UI.Auftrag`. Der Wert in `{…}` darf %-kodiert sein (`Source%2FA.pas`). Units und Pfade gelten wie Pfadparameter (#99): außerhalb des Arbeitsordners und seiner Such- und Bibliothekspfade ergibt das Lesen einen Fehler mit Begründung. Der Inhalt ist Markdown, höchstens 64 KB; darüber gekürzt mit Hinweis auf das Werkzeug für alles.

| Vorlage | Inhalt |
|---|---|
| `delphi://unit/{name}` | Gliederung (`get_unit_outline`) und interface-Teil einer Unit; `name` ist ein Unit-Name oder ein Pfad |
| `delphi://form/{file}` | Komponentenbaum eines Formulars (`get_dfm_info`); `file` ist die .dfm/.fmx oder die .pas dazu |
| `delphi://findings/{file}` | Syntaxfehler und Befunde der Prüfregeln einer Datei (`get_diagnostics`) |

Dieselben Regeln als Kurzfassung für die Anweisungsdatei, die ein KI-Assistent beim Start liest, schreibt `AtlasServer --write-instructions` (#2615, [Anweisungen für KI-Assistenten](features/de/Claude-Code.md#anweisungen-für-ki-assistenten-2615)).

## Prompts

Prompts (#1357) sind fertige Arbeitsabläufe. Claude Code zeigt sie nach `/` als Befehle `/mcp__delphi__<name>` mit Beschreibung und Argumenten. `prompts/get` liefert eine Nachricht mit Anleitung und den Ergebnissen der nötigen Werkzeuge; Claude muss nicht erst einzeln nachfragen, und jeder Ablauf ist jedes Mal gleich gründlich. Die Werkzeuge laufen dabei mit denselben Regeln wie `tools/call`: Abgeschaltete (`mcp.disabledTools`) fehlen im Text mit Begründung, mit `--restricted` bieten die Anleitungen keine schreibenden Schritte an (keine Korrekturen, kein `run_tests`, kein Commit; Vorschläge als Diff).

| Prompt | Argumente | Was die Nachricht enthält |
|---|---|---|
| `unit_review` | `unit` | Gliederung, Befunde (`get_diagnostics`), Metriken über Grenzwert (`get_metrics`), ungenutzter Code (`find_unused_code`), `delphi://conventions`; Anleitung für ein Review nach Schweregrad mit Vorschlägen und `check_code` vor jeder Änderung |
| `explain_form` | `file` | Komponentenbaum (`get_dfm_info`), Ereignis-Handler mit Rümpfen aus der Unit (gemeinsame Handler einmal mit allen Komponenten), Datenbindungen (`DataSource`, `DataField`, `Connection`, LiveBindings …); Anleitung für eine Erklärung des Formulars |
| `write_tests` | `name` | Deklaration (`get_declaration`), Aufrufer (`get_call_hierarchy`), Auswirkungen mit den vorhandenen Tests (`get_impact`), DUnitX-Konventionen des Projekts (`testUnits.pattern`, `.folder`, `.project`); Anleitung für neue Testmethoden in der passenden Testunit und Lauf mit `run_tests` |
| `fix_finding` | `file`, `line`, optional `rule` | Erklärung (`explain_finding`), Codeausschnitt ±8 Zeilen mit markierter Zeile, verfügbare Korrekturen (`apply_code_action` ohne `title`); Anleitung: erst die Ursache, dann die Korrektur, dann `check_code` |
| `prepare_commit` | optional `base` | geänderte Dateien laut Git oder SVN (ohne `base` die nicht eingecheckten gegenüber HEAD, sonst seit der Abzweigung von `base`), neue Befunde nur in geänderten Zeilen (wie `--changed-lines`), betroffene Tests (mit `get_affected_tests` aus #1353, sonst der Hinweis auf `get_impact`), Commit-Präfix des aktuellen Issues (`issues.commitPattern`, vom Plugin in `<gitdir>/atlas-commit-prefix`); Anleitung für Prüfung und Commit-Nachricht |

Beispiele in Claude Code:

```
/mcp__delphi__unit_review UI.Auftrag
/mcp__delphi__explain_form Source\UI.Auftrag.dfm
/mcp__delphi__write_tests TAuftrag.Speichern
/mcp__delphi__fix_finding Source\UI.Auftrag.pas 42 empty-except
/mcp__delphi__prepare_commit main
@delphi:delphi://unit/UI.Auftrag Wo wird hier die Mehrwertsteuer berechnet?
```

Die Anleitungen sind deutsch, mit `"mcp": { "promptLanguage": "en" }` englisch. `"mcp": { "prompts": false }` schaltet Prompts und Vorlagen ab: `prompts/list` und `resources/templates/list` sind dann leer, `delphi://build/last` fehlt; die Werkzeuge bleiben. Beide Schlüssel stehen in der globalen `settings.json` (Seite *MCP*).

Eigene Prompts des Projekts stehen in `atlas.json` unter `mcp.customPrompts`. Platzhalter `{argument}` im Text werden ersetzt (unbekannte bleiben stehen), `include` hängt Ergebnisse an: `outline`, `diagnostics`, `metrics`, `unused`, `todos`, `form`, `impact`, `dependencies`, `conventions`, `lastBuild`. Die Inhalte nehmen das Argument `file`, `unit` oder (bei `impact`) `name`; eine Unit wird für Datei-Inhalte wie bei `unit_review` aufgelöst. Die Namen der eingebauten Prompts sind vergeben: Ein eigener mit gleichem Namen fehlt in der Liste.

```json
{
  "mcp": {
    "customPrompts": [
      {
        "name": "check_unit",
        "description": "Unit vor dem Review prüfen",
        "arguments": [{ "name": "unit", "description": "Unit-Name", "required": true }],
        "text": "Prüfe {unit}: Befunde zuerst, dann Methoden über den Grenzwerten.",
        "include": ["diagnostics", "metrics"]
      }
    ]
  }
}
```

Prompts gegenüber den Befehlen des Claude-Code-Plugins (`/atlas:bauen`): Die Plugin-Befehle sind Abläufe mit Hooks und Werkzeugen auf dem Rechner (bauen, Tests laufen lassen); Prompts sind alles, was die Daten vom Server bekommt, und funktionieren in jedem MCP-Programm. Im IDE-Plugin wirken sie nicht.

## Werkzeuge

| Werkzeug | Parameter | Ergebnis |
|---|---|---|
| `batch` | `calls` (Liste aus `{tool, args}`, höchstens 10), `format` (`markdown` oder `json`) | Mehrere lesende Werkzeugaufrufe in einem Aufruf (#2638): Der Abgleich der Dateien mit dem Index läuft einmal vor allen Teilaufrufen, alle sehen denselben Stand. Kopfzeile „Indexstand hh:mm:ss · n Aufrufe · x ms“, dann je Aufruf „## n werkzeug“ mit der unveränderten Antwort des Werkzeugs bzw. „Fehler: …“. Schreibende und Prozess-Werkzeuge, `batch` selbst und abgeschaltete Werkzeuge (`mcp.disabledTools`, eingeschränkter Modus) werden je Abschnitt abgelehnt; ein Fehler betrifft nur seinen Abschnitt. Die Teilaufrufe laufen nacheinander; Zeitlimit (`requestTimeoutMs`) und Abbruch (`notifications/cancelled`) gelten für das Ganze, fertige Abschnitte bleiben, der Rest heißt „nicht ausgeführt“. Mehr als 10 Aufrufe sind ein Werkzeugfehler. Über etwa 200 KB werden zu lange Abschnitte gekürzt und gekennzeichnet. `json`: `format`, `indexTime`, `elapsedMs`, `calls` mit `tool`, `ok`, `result` bzw. `error`, `skipped`, `truncatedFrom` |
| `find_symbol` | `name` oder `signature`, `order` | Fundstellen mit Art, Typ, Unit, Datei:Zeile; ohne exakten Treffer Teilstring-Suche. Mit `signature` statt `name` Routinen und Methoden nach Signatur (#2610): `fn(string, *, ...): Boolean` (`*` beliebiger Typ, `...` weitere Parameter, ohne `: Typ` auch Prozeduren), passend genau, über Alias oder Typparameter, über Vorfahr; Zeile je Treffer mit Kopf, Unit, Datei:Zeile und Nähe, höchstens 50. `order: "any"` = Reihenfolge der Parameter egal. Ungültiges Muster: Meldung mit Spalte |
| `get_declaration` | `name` | Quelltext der Deklaration, auch aus RTL/VCL; dazu der Abschnitt „Begründungen:“ (#1123) mit `// WHY:`, `// HACK:`, `// NOTE:` … über der Deklaration und im Rumpf der Implementierung, je Eintrag Marke, Zeile und Text (aus mit `hints.rationale`) |
| `get_type_hierarchy` | `name` | Vorfahren bis zur Wurzel, Nachfahren rekursiv |
| `get_component_info` | `name` | published-Properties mit Typ und Default (ausdrücklich, implizit, `nodefault`, `stored`), Ereignisse mit Signatur, Vorfahrenkette, Palettenseite aus `RegisterComponents`, Package aus `contains` der .dpk; ohne Quellen ein Hinweis statt leerer Liste |
| `get_unit_outline` | `unit` | uses-Listen und Symbole einer Unit mit Zeilennummern |
| `find_references` | `name`, `access`, `unit`, `format` | Verwendungen im Projekt mit Datei:Zeile und Quelltextzeile, gruppiert nach Art (#2994): „Schreibend“ (linke Seite einer Zuweisung, Laufvariable, `Inc`/`Dec`/`Include`/`Exclude`, `write` einer Property), „Adresse oder Übergabe an var/out“ (`@X`; `var`/`out` nur bei aufgelöster Signatur, sonst „Art unbekannt“), „Aufrufe“, „Lesend“, „Typverweise“; höchstens 200 je Gruppe. `access` (`read`, `write`, `call`, `address`, `type`, `unknown`, mehrere mit Komma, Vorgabe `all`) zeigt nur diese Arten und nennt die übrigen als Zahl („Weitere: 8 mit access "read"“), `unit` nur Units, deren Dateiname den Text enthält, `format: "json"` liefert `counts` und je Treffer `file`, `line`, `column`, `access`, `certain`, `reason`, `text`. In jeder Gruppe zuerst die sicheren, dann „Erschlossen, vor dem Umbenennen prüfen:“ mit Grund und Erklärung (Interface, überschriebene Methode, unklare Überladung, unbekannter Typ, inaktiver Zweig, Text), Kopfzeile „n Verwendungen …, a sicher, b erschlossen“ (#1119, `references` in atlas.json) |
| `get_call_hierarchy` | `name`, `direction` | Aufrufer (`incoming`) und Aufgerufene (`outgoing`), Standard beides; erschlossene Aufrufer stehen nach den sicheren mit Grund (#1119); Aufrufe über ein Interface oder eine virtuelle Methode tragen „[über Interface, n Umsetzungen]“ bzw. „[virtuell, n Umsetzungen]“ (#1122) |
| `find_implementations` | `name` oder `file`, `line`, `column`; `includeBody` (Vorgabe `false`), `format` (`markdown` oder `json`) | Umsetzungen einer Interface- oder virtuellen Methode (#2635): je Umsetzung Klasse.Methode, Datei:Zeile des Rumpfs und die Art (umgesetzt, überschrieben, abstrakt, reintroduce, verdeckt, Zuordnung `procedure IFoo.Bar = MyBar`, geerbt aus einem Klassenvorfahren, delegiert über `property … implements IFoo` an die Klasse des Feldes bzw. bei einem Interface-Feld nur die Property), Testunits mit „(Test)“ (`testUnits.pattern`, Units des Testprogramms). Dieselben Ziele wie „Gehe zu Implementierung“ im Editor und dieselbe Zahl wie in `get_call_hierarchy`. Bei Klassen und Interfaces die Nachfahren bzw. umsetzenden Klassen. `includeBody` liefert höchstens 20 Zeilen je Rumpf, länger gekürzt mit Hinweis. `json`: `format`, `symbol`, `kind` (`interface`, `virtual`, `static`, `type`), `count` und `implementations` mit `type`, `method`, `declaringType`, `kind`, `via`, `unit`, `file`, `line` (ab 1), `hasBody`, `test`, mit `includeBody` auch `body`. Mehrdeutiger Name: Trefferliste mit Fundstellen; unbekannter Name: Hinweis |
| `get_impact` | `name`, `depth` (1–5, optional), `format` (`text` oder `json`) | Auswirkungsanalyse (#1120): was betroffen ist, wenn sich das Symbol ändert. Aufrufer und Verweise, Overrides, überschriebene Basismethode, Interface-Methode und Umsetzungen, Formularbindungen; als Baum nach Ebenen und Ursache, erschlossene Treffer mit Grund. Danach die betroffenen DUnitX-Tests und eine Zeile `run_tests tests: …` mit den Namen für `run_tests`, am Ende erreichte Grenzen (Tiefe, 1000 Stellen, 60 s). Ohne `depth` gilt `navigation.impactDepth`; `json` liefert dasselbe wie `atlas/impact` |
| `search_meaning` | `query` (Frage oder Stichwörter, deutsch oder englisch), `limit` (1–100, Vorgabe 20), `format` (`text` oder `json`) | Suche nach Bedeutung ohne KI (#2294): Welche Routinen und Typen der Projekt-Units passen zu einer Frage in Worten („Wo wird der Rabatt berechnet?“)? Je Routine mit Rumpf und je Typ ein Dokument aus Name (zerlegt nach CamelCase, Ziffern und Großbuchstabenfolgen, Gewicht 3), XMLDoc (2), Kommentaren, String-Literalen und Zusammenhang (Klasse, Unit; je 1), Umlaute angeglichen, einfache Wortstämme deutsch und englisch, Füllwörter weg. Rangfolge nach BM25; Synonyme (eingebaute Liste deutscher und englischer Fachwörter, eigene in `navigation.meaningSynonyms`) zählen je Wort einmal und mit 0,8; Gleichstand nach Name, Datei, Zeile. Antwort: Kopfzeile mit Treffern, Dokumenten und Units, die Wörter mit ihren Synonymen, je Treffer Rang, Name, Art, Datei:Zeile und Grund („Name: nachlass ≈ rabatt; Kommentar: preis“). Der Index wird beim ersten Aufruf aufgebaut und danach je geänderter Unit nachgezogen; Bibliotheks-Units zählen nicht |
| `get_affected_tests` | `base` (Git-Ref bzw. SVN-Revision; leer = `main` bzw. `BASE`), `includeUncommitted` (Vorgabe `true`), `depth` (1–5), `format` (`text`, `json` oder `dunitx`; alle optional) | Startet einen Prozess (git bzw. svn, #1353): betroffene Tests einer Änderung. Aus dem Unterschied zur Basis (wie `--changed`, nach `vcs.provider`) die geänderten Routinen, Typen und Konstanten; Änderungen im interface zählen für das Symbol, außerhalb von Routinen (uses, initialization) für die ganze Unit, `.dfm`/`.fmx` für die Formularklasse, `.inc` für die einbindenden Units; Leerzeilen und Kommentare zählen nicht. Ihre Auswirkungen verfolgt es wie `get_impact` bis zur Tiefe (Vorgabe `tests.affectedDepth`, 3) und nennt die DUnitX-Tests als `Unit.Fixture.Methode` mit Grund (geänderte Stelle → Weg, erschlossene Schritte gekennzeichnet); sind mehr als 80 % einer Fixture betroffen, die ganze Fixture. `json`: `run` passt direkt in `run_tests.tests`, `all: true` mit `reason`, wenn alle Tests nötig sind (Testprogramm geändert, Analyse unvollständig). `dunitx`: nur das Argument `--run:…` für die Test-EXE. Fehlt mit `tests.affected = false` |
| `qualified_name` | `file`, `line`, `column`, `withParameters` (optional) | Voll qualifizierter Name des Symbols an der Stelle, z. B. `Vcl.Controls.TControl.Paint`; mit `withParameters` bei Routinen samt Parametertypen |
| `get_diagnostics` | `file` (optional) | Syntaxfehler und Regelbefunde einer Datei oder aller Projektdateien |
| `hook_check` | `file`, `severity` (`error`, `warning`, `information`, `hint`; Vorgabe `warning`), `mode` (`post`, Vorgabe, oder `pre`) | Für Hooks von Claude Code: Befunde ab `severity` einer gerade bearbeiteten Datei als Ausgabe eines PostToolUse-Hooks (`{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"…"}}`), damit Claude sie gleich nach Edit/Write sieht. Leer (kein Hinweis) bei Dateien ohne Endung `.pas`, `.dpr`, `.dpk`, `.inc`, außerhalb des Arbeitsbereichs oder ohne Befunde. Geschützte Dateien (`assistants.protected`, #2608, jede Endung) meldet es als Fehler (`"decision":"block"`); mit `mode: "pre"` (PreToolUse) lehnt es ihre Bearbeitung ab und prüft sonst nichts. Das Plugin `atlas` ruft es über `hooks/hooks.json` auf; abschalten mit `"mcp": {"disabledTools": ["hook_check"]}` |
| `get_metrics` | `file` (optional), `format` (`markdown` oder `json`) | Code-Metriken je Methode (#66): Länge in Codezeilen, Verschachtelungstiefe, zyklomatische und kognitive Komplexität, Parameteranzahl; Bericht mit den Methoden über einem Grenzwert aus `atlas.json` (Regeln `metric-*`, Option `max`) oder die Metrikdaten als JSON |
| `get_todos` | `file`, `unit`, `category`, `owner`, `keyword`, `includeDone` (alle optional), `format` (`markdown` oder `json`) | TODO-Übersicht (#68) aller Dateien, die das Projektmodell dem Projekt zuordnet: `// TODO`, `// FIXME` und das Format der IDE-To-Do-Liste `{ TODO 1 -oPerson -cKategorie : Text }` mit Priorität, Person und Kategorie, gefiltert nach Unit, Kategorie, Person oder Marke; erledigte Einträge (`{ DONE … }`) nur mit `includeDone`. Weitere Marken über die Option `keywords` der Regel `todo-comment`. Markdown mit Zählung nach Kategorie und Person und je Unit einer Tabelle, oder JSON (`format` 1, Zeilen ab 1) |
| `get_rationale` | `unit` oder `name` | Begründungen (#1123) einer Unit (Kommentare im interface vor dem ersten Typ und alle Symbole mit Fundstelle) oder eines Symbols (über der Deklaration und im Rumpf der Implementierung), je Eintrag Marke, Zeile ab 1 und Text. Marken aus `hints.rationaleMarkers` (Vorgabe `NOTE`, `WHY`, `HACK`, `IMPORTANT`, `RATIONALE`); Marken der TODO-Übersicht erscheinen nie. Gilt auch bei `hints.rationale` aus; abschaltbar über `mcp.disabledTools` |
| `get_architecture` | `section` (`overview`, `central`, `subsystems`, `cycles`, `crossLinks`; Vorgabe `overview`), `unit` (optional), `compareWith` (optional, Pfad relativ zum Projekt), `resolution` (optional, 0,2 bis 5,0; Feinheit der Teilsysteme für diesen Aufruf, sonst `architecture.grouping.resolution`, #1366) | Architekturübersicht (#1118) aus dem uses-Graphen: Teilsysteme (Louvain-Gruppen eng verbundener Units, übergroße und lose nachgeteilt und als „Teil von …“ gekennzeichnet, #1364; übergreifende Fundament-Units im Teilsystem „Fundament“ mit Regel, #1365) mit Namen, zentrale Units, Zyklen und Querverbindungen zwischen Teilsystemen, je mit Datei:Zeile der uses-Einträge; mit `unit` der Steckbrief einer Unit, mit `architecture.explainAssignment` (Vorgabe an, #1368) samt Block „Zuordnung“: Kanten je Teilsystem (interface, impl., gewichtete Summe; Kanten zum Fundament „zählt nicht“) und bei knapper Zuordnung, wie viele Kanten zum Wechsel fehlen; mit `compareWith` (gespeicherter Stand aus `AtlasServer --architecture <Datei.json>` oder „Stand speichern …“, #1121) die Abschnitte des Vergleichs: neue und entfernte Zyklen, Querverbindungen und uses-Kanten zwischen Teilsystemen, Teilsystemwechsel, gewachsene zentrale Units, neue und entfernte Units und welche Arten aus `architecture.failOn` vorkommen. Farben und Namen der Teilsysteme sind wie im Fenster an den vorigen Stand angeglichen (#1367, `architecture.grouping.keepPrevious`; Zeile „Teilsysteme an Stand vom … angeglichen“). Umfang (`architecture.scope`), Bibliotheks-Units und Ausschlüsse aus `atlas.json`; dieselben Zahlen wie das Fenster „Atlas-Architektur“ und `--architecture`. Mit `architecture.enabled` = false nicht angeboten |
| `query_code` | `query` (Abfrage oder `@name`; leer = Kurzhilfe mit allen Mengen, Feldern und Prädikaten), `format` (`markdown` oder `json`), `limit` (Vorgabe 200) | Code-Abfragen über den Index (#1351): `<Menge> where <Bedingung> [order by <Feld> [asc\|desc]] [limit n]` über `units`, `classes`, `records`, `interfaces`, `methods`, `routines`, `fields`, `properties`, `forms`; Felder wie `name`, `unit`, `visibility`, `methods`, `lines`, `complexity`, `cognitive`, `nesting`, `params`, `callers`, `callees`, `overrides`, `uses`, `usedBy`, `ancestor`, `components`; Prädikate `inherits` (transitiv), `implements`, `uses`, `calls`, `has attribute`, `signature matches 'fn(…)'` (Routinen und Methoden nach Signatur wie `find_symbol`, #2610), Vergleiche, `like` mit `*`/`?`, `and`, `or`, `not`, Klammern. Zahlen wie `get_metrics` und `find_unused_code`; erschlossene Aufrufe (#1119) zählen mit und sind markiert. Ein Fehler kommt deutsch mit Spalte und Vorschlag. Gespeicherte Abfragen aus `queries` in `atlas.json` über `@name`. Lesend; fehlt mit `query.enabled` aus |
| `get_hotspots` | `level` (`unit` oder `method`; Vorgabe `unit`), `limit` (Vorgabe 20), `months` (1–60; Vorgabe `hotspots.months`), `section` (`hotspots` oder `coupling`; Vorgabe `hotspots`), `format` (`text`, `markdown`, `json`; Vorgabe `text`) | Hotspots (#1354): Units bzw. Methoden, die im Zeitraum oft geändert wurden und zugleich komplex sind (Wert = normierte Änderungen × normierte kognitive Komplexität), mit Änderungen, Autoren, Zeilen, Trend der Komplexität gegenüber dem Stand vor drei Monaten und letzter Änderung aus Git bzw. SVN (`vcs.provider`, Umbenennungen verfolgt); mit `section` = `coupling` die Änderungskopplung: Paare mit mindestens `hotspots.coupling.minCommits` gemeinsamen Commits und einem Anteil von mindestens 70 %, ohne uses-Kante zwischen ihnen (ohne .pas/.dfm-Paare, ohne Commits mit mehr als 50 Dateien). Ohne Versionsverwaltung ein Hinweis statt Daten; dieselben Zahlen wie das Fenster „Atlas-Hotspots“ und `--hotspots`. Mit `hotspots.enabled` = false nicht angeboten |
| `get_symbol_history` | `name` (Routine, Methode oder Typ, z. B. `TFoo.Bar`, `Bar` oder `Unit.TFoo`), `limit` (1–200; Vorgabe 20), `followMoves` (Vorgabe `true`), `format` (`markdown` oder `json`; Vorgabe `markdown`) | Geschichte eines Symbols (#2641): die Commits, die seine Zeilen geändert haben (`git log -L` bzw. `svn log --diff` über den Bereich im übernommenen Stand), je mit Datum, Kennung, Autor, Zeilen `+n −m`, erster Zeile der Nachricht und Issue-Kennungen (`#123`, `owner/repo#123`, `ABC-123` am Anfang der Nachricht). Mit Git folgt die Suche Umbenennungen und Verschiebungen in andere Units: Legt ein Commit eine Routine an, sucht Atlas im Stand davor unter den Dateien desselben Commits eine Routine, die danach dort fehlt und deren Rumpf bis auf Namen gleich ist (gleicher Kurzname ab 80 %, anderer Name ab 95 % Ähnlichkeit), markiert den Commit als „umbenannt aus …“ bzw. „verschoben aus …“ und geht beim Vorgänger weiter (höchstens 10 Mal). Grenzen: `limit`, `requestTimeoutMs` und Abbruch; die Antwort nennt eine erreichte Grenze. Ergebnis je Stand (HEAD) gemerkt. Ohne Versionsverwaltung ein Hinweis statt eines Fehlers; mit SVN nur die Zeilengeschichte |
| `get_server_status` | `format` (`markdown` oder `json`; Vorgabe `markdown`) | Status des Atlas-Servers (#1356) mit denselben Zahlen wie das Fenster „Atlas-Server“ der IDE: Prozess, Version, Laufzeit, Zustand (lädt, bereit, prüft), Speicher je Bereich (Symbole, Verwendungen, Bibliotheks-Units, Syntaxbäume, offene Dokumente, Rest) gegen das Budget, letzter Prüflauf mit den 10 langsamsten Units und Regeln, Warteschlange, Cache-Treffer und die langsamsten Anfragen. Der MCP-Prozess liest den letzten Status des Servers der IDE für den Projektordner aus `%LOCALAPPDATA%\Atlas\Status\server-<pid>.json` (vom Server bei jeder Statusabfrage geschrieben, höchstens 60 s alt); läuft keiner, kommt der Status dieses MCP-Prozesses. Die erste Zeile bzw. `source` nennt die Quelle. Nur lesend; abschaltbar über `mcp.disabledTools` |
| `find_unused_code` | `file` (optional), `format` (`markdown` oder `json`) | Ungenutzter Code (#64) einer Datei oder aller Projektdateien mit dem Index aller Projekte der Gruppe wie im Editor: die Befunde von `unused-private-member`, `unused-public-member`, `unused-declaration` und `unused-unit` mit Zeile, Spalte, Regel und Konfidenz, je Datei ein Abschnitt (höchstens 200 Befunde). Schweregrad, `off`, Optionen und `deadCode.keepAttributes`/`keepPatterns` aus `atlas.json` gelten. Solange Projekte laden oder der Index läuft, schweigen die projektweiten Regeln; der Bericht sagt das (JSON: `incomplete`) |
| `get_unit_dependencies` | `unit` (Name oder Pfad), `direction` (`uses`, `usedBy`, `both`; Vorgabe `both`), `transitive` (optional), `format` (`markdown` oder `json`) | Abhängigkeiten einer Unit aus dem Uses-Graphen (#64, #268): direkte uses und die Units, die sie verwenden, je mit Abschnitt (`interface`/`implementation`), mit `transitive` die Hüllen in beide Richtungen, dazu die Zyklen durch die Unit mit vollständigem Pfad (reine interface-Zyklen als Compilerfehler wie F2047). Nur Units der Projekte, ohne RTL/VCL |
| `find_path` | `from`, `to` (wie bei `find_symbol`: Typ, `TFoo.Bar`, Routine, Feld, Property oder Unit), `via` (optional: `uses`, `inherits`, `implements`, `hasField`, `parameter`, `result`, `calls`, `contains`, `library`; Vorgabe alle Kantenarten, Bibliotheks-Units kein Durchgang), `maxSteps` (1–16, Vorgabe 8), `all` (alle gleich kurzen Wege, höchstens 5) | Kürzester Weg zwischen zwei Symbolen oder Units (#1117) in einem Aufruf: „Kürzester Weg (N Schritte):“, je Knoten Symbol und Datei:Zeile, je Schritt Kantenart (verwendet, erbt von, setzt um / umgesetzt von, hat Feld / vom Typ, Parameter vom Typ, Ergebnis vom Typ, ruft auf, enthält) mit Fundstelle; nur erschlossene Kanten (mehrere Umsetzungen) tragen `[erschlossen]`. Zweistufig: erst über die Kanten des Index (bidirektionale Breitensuche), Aufrufkanten nur für Routinen auf Kandidatenwegen. Gleich lange Wege eindeutig sortiert (Rangfolge der Kantenarten, dann Name). „Kein Weg in höchstens N Schritten.“ ist verlässlich; bei Zeitlimit (`requestTimeoutMs`), Abbruch (`notifications/cancelled`) oder 20 000 Knoten „Kein Weg gefunden in N Schritten (Suche nach X Knoten abgebrochen: Grund).“; mehrdeutiger Name: Trefferliste mit Fundstellen. Mit `via: ["uses"]` dasselbe Ergebnis wie der kürzeste Weg der Architekturkarte. Mit `navigation.symbolPath` = false nicht angeboten |
| `split_unit` | `unit` (Name oder Pfad), `maxLines` (optional; Vorgabe die Grenze `unitLength` der Metriken), `format` (`markdown` oder `json`) | Vorschlag, eine zu große Unit aufzuteilen (#2154, Stufe 1 ohne Änderung): Deklarationen (Typen, Routinen samt Rumpf, Konstanten, Variablen) werden Knoten, Verweise zwischen ihnen Kanten (Vererbung dreifach); Louvain-Gruppen eng verbundener Deklarationen, kleine Gruppen an die meistverbundene angehängt, Gruppen mit gegenseitigen Verweisen im interface zusammengelegt (kein Zyklus im interface). Was viele Gruppen brauchen, kommt in eine Gruppe `<Unit>.Internals`. Je neue Unit Name, Zeilen und Mitglieder, nötige uses (interface oder implementation), Mitglieder, die von private/protected sichtbarer werden müssten, und Hinweise (zusammengelegt, Rückverweise im implementation-Teil, über der Grenze); Folgeschritte über `refactor` (`moveClass`, `moveMember`) |
| `check_code` | `file`, `text`, `startLine`/`endLine` (optional) | Prüft geplanten Code ohne zu schreiben: Syntaxfehler, Regelbefunde, nicht auflösbare Bezeichner. Ohne Bereich ist `text` die ganze Unit, sonst der Ersatz für die Zeilen `startLine`..`endLine` |
| `get_dfm_info` | `file` | Komponentenbaum eines Text-Formulars mit Eigenschaften und Ereignissen |
| `get_last_build` | `project` (optional) | Letzter Build, den der Benutzer in der IDE gestartet hat (über das IDE-Plugin, #556): Ergebnis, Art, Zeitpunkt, Dauer, Projekt, Konfiguration, Plattform, Zahl der Fehler/Warnungen/Hinweise und alle Meldungen mit Datei, Zeile, Spalte (1-basiert), Code und Text; Meldungen außerhalb von `--root` bleiben weg. Ohne Build: „Noch kein Build …“. Austausch über `%LOCALAPPDATA%\Atlas\build-*.json`, die der LSP-Server schreibt |
| `get_current_issue` | `section` (`summary`, `checklist`, `body`, `comments`, `all`; Vorgabe `summary`), `format` (`text` oder `json`; Vorgabe `text`) | Lesend (#2051): das begonnene Tracker-Issue der Arbeitskopie, wie es das IDE-Plugin nach „Beginnen“ in `<gitdir>/atlas-current-issue.json` ablegt (neben `atlas-commit-prefix`, bei Worktrees im Ordner des Worktrees). `summary`: Kennung, Titel, Tracker und Projekt, Zustand, Meilenstein, Branch, begonnen und Stand der Abfrage, Checkliste mit Erledigt-Stand, Codeverweise aus der Beschreibung (Datei, Zeile, Symbol) und nur die Länge der Beschreibung; `body` die Beschreibung als Markdown, `comments` die letzten fünf Kommentare. Die Datei folgt dem Zwischenspeicher der Issue-Vorschau: Hakt jemand im Tracker etwas ab, steht es nach der nächsten Auffrischung der IDE hier. Ohne begonnenes Issue oder mit `issues.shareWithAssistants` aus fehlt die Datei, das Werkzeug sagt warum. Nie ein Token oder Anhangsadressen; abhaken und kommentieren geht nicht |
| `get_last_tests` | `project`, `only` (`failed` (Vorgabe), `flaky`, `slow`, `leaks`, `stale`, `all`), `max` (Vorgabe 20, höchstens 500), `format` (`text`, `json`) (alle optional) | Lesend (#2409): Ergebnis des letzten Testlaufs in der IDE ohne neuen Lauf. Testprojekt, Plattform, Konfiguration, Zeitpunkt, Dauer und Zahlen; je Test Meldung, Datei und Zeile (an der fehlgeschlagenen Anweisung, wenn bekannt), erwartet und erhalten, Auszug aus dem Protokoll je Test und die Marken neu rot und wieder grün (gegenüber dem Lauf davor), wackelig (rote von den gemerkten Läufen), Leck und veraltet (Testunit seit dem Lauf gespeichert oder in der IDE ungespeichert geändert). Ohne `project` der neueste Lauf, bevorzugt eines Testprojekts unter `--root`; ohne laufende IDE die zuletzt abgelegte Fassung mit Zeitstempel. Über `max` hinaus nur die Zahl. Ablage: `%LOCALAPPDATA%\Atlas\last-tests\<Projekt>.json`, die das Plugin nach jedem Lauf schreibt (auch Teilläufe und Serien; abschaltbar mit `tests.lastRun`). Danach gezielt `run_tests` mit `tests` |
| `get_ide_context` | `include` (Liste aus `editor`, `selection`, `project`, `build`, `tabs`; Vorgabe alle), `ide` (Prozess-ID, wenn mehrere IDEs laufen; Vorgabe jüngster Stand), `format` (`text`, `json`) (alle optional) | Lesend (#2050): wo der Entwickler in der IDE gerade ist. Das Modul KI-Assistenten legt den Zustand unter `%LOCALAPPDATA%\Atlas\ide-context-<pid>.json` ab, geschrieben verzögert (500 ms Ruhe) nur nach einem Wechsel von Reiter, Methode am Cursor, Auswahl, aktivem Projekt oder Build, nicht beim Tippen in derselben Methode. Inhalt: offene Datei mit Zeile und Spalte (ab 1), ungespeichert ja/nein, Methode aus der Gliederung; Auswahl mit Bereich und Text (gekürzt auf `assistants.context.selectionMax`, ohne Text mit `assistants.context.selection` aus); aktive `.dproj` mit Konfiguration, Plattform und Projektgruppe; letzter Build mit Art, Zahlen und Fehlern/Warnungen; Reiter in ihrer Reihenfolge; Zeitpunkt und Alter des Stands. Ohne IDE „Keine IDE mit Atlas-Plugin gefunden“; läuft eine IDE ohne Modul oder mit `assistants.context` aus, nennt das Werkzeug den Grund. Code lesen und prüfen bleibt bei den übrigen Werkzeugen |
| `ask_user` | `question`, `options` (höchstens 10; optional), `allowText` (Vorgabe `false`), `timeoutSeconds` (10–3600, Vorgabe 300) | Wartet auf den Menschen (#2620): Die Frage erscheint in der laufenden IDE als Fenster „KI-Assistent fragt“ mit den Antworten zur Auswahl, einem Feld für eine eigene Antwort (mit `allowText` oder ohne `options`) und „Antworten“, „Später“, „Abbrechen“. „Später“ schließt das Fenster, die Frage bleibt im Atlas-Statusfeld („KI: 1 Frage offen“) und kommt mit einem Klick zurück; weitere Fragen warten der Reihe nach. Ergebnis: die Antwort, abgelehnt (Abbrechen, Pause für KI, IDE beendet) oder Zeit abgelaufen. Nimmt binnen 3 s keine IDE die Frage an (keine IDE mit Atlas, Modul KI-Assistenten nicht geladen oder `assistants.questionsInIde` aus), sagt das Werkzeug, dass der Assistent im Client fragen soll. Austausch über `%LOCALAPPDATA%\Atlas\ide-questions\<pid>\` |
| `build_project` | `project`, `mode` (`make`, `build`, `check`; Vorgabe `make`), `configuration`, `platform` (alle optional) | Startet einen Prozess (#261): baut ein Projekt in der laufenden RAD-Studio-IDE über das Atlas-Plugin (IOTAProjectBuilder), auch ohne Kommandozeilen-Compiler (Starter Edition), und liefert das Ergebnis wie `get_last_build`. Das gebaute Projekt wird das aktive der Projektgruppe (#2895); ist es in keiner IDE mit Atlas-Plugin offen, liegt aber unter `--root`, öffnet die IDE mit dem aktiven Projekt unter `--root` es nach `mcp.openProjects` (Vorgabe `ask`: Rückfrage über den Client oder im Fenster „KI-Assistent fragt“; `always`, `never`); ohne `project` das aktive Projekt, wenn es unter `--root` liegt. Konfiguration und Plattform gelten nur für diesen Build. Austausch über `%LOCALAPPDATA%\Atlas\ide-builds\<pid>\`; nimmt das Plugin den Auftrag nicht binnen 5 s an (abgeschaltet über „Builds für Claude Code“, Debugger oder anderer Build aktiv), meldet das Werkzeug den Grund |
| `run_tests` | `project`, `tests` (Liste aus `Unit.Fixture` oder `Unit.Fixture.Methode`), `build` (Vorgabe `false`), `configuration`, `platform`, `timeoutSeconds` (Vorgabe 600, höchstens 3600; alle optional) | Startet einen Prozess (#69): führt die DUnitX-Tests eines Testprojekts aus. Testprojekt ist ein `.dproj` unter `--root`, dessen Hauptdatei `DUnitX.TestFramework` verwendet; ohne `project` das einzige solche. Die Plattform kommt aus dem Projekt (Vorgabe der Datei, sonst die erste aktivierte; ein Projekt nur für Win64 läuft als Win64), die Test-EXE aus `DCC_ExeOutput` und der Hauptdatei. Eine vorhandene EXE läuft ohne Compiler; mit `build: true` baut es vorher in der laufenden IDE wie `build_project` (ohne IDE mit Atlas-Plugin meldet es den Grund, schlägt der Build fehl, laufen keine Tests). Aufruf mit `--exitbehavior:Continue --xmlfile:<temp> [--run:…]`; das Testprogramm braucht den XML-Logger von DUnitX (`TDUnitXXMLNUnitFileLogger`, wie in der Vorlage von RAD Studio), sonst `result: noReport` mit den letzten Zeilen der Ausgabe. Ergebnis als JSON: `result` (`passed`, `failed`, `noTests`, `noReport`), Projekt, Konfiguration, Plattform, EXE, Exit-Code, Zahlen (`total`, `passed`, `failed`, `errors`, `skipped`, `durationMs`) und je fehlgeschlagenem Test (höchstens 100) Name, Meldung, `expected`/`actual` (aus „Expected … but got …“), Datei und Zeile (1-basiert) des Methodenkopfs. Läufe über MCP stehen nicht in der Projekt-Zusammenfassung der Willkommensseite; das tun nur Läufe aus der IDE |
| `debug_start` | `project`, `configuration`, `platform`, `test` (`Unit.Fixture.Methode`), `arguments`, `waitSeconds` (Vorgabe 10, 0 bis 300; alle optional) | Startet einen Prozess (#1874): startet ein Projekt im Debugger der laufenden RAD-Studio-IDE über das Atlas-Plugin und wartet bis zum ersten Halt, zum Ende oder bis `waitSeconds`. Wählt die IDE wie `build_project`, macht das Projekt zum aktiven der Projektgruppe und öffnet es nach `mcp.openProjects`, wenn keine IDE es offen hat (#2895); mit `test` läuft nur dieser DUnitX-Test (`Unit.Fixture.Methode`, `Fixture.Methode` oder `Fixture`), ohne `project` im Testprojekt unter `--root`, das die Fixture enthält. Haltepunkte, die nicht greifen werden (#577), meldet die IDE bei diesem Start nicht im Dialog, sondern einmal unter `breakpointWarnings` (`file`, `line`, `reason`: `noCode`, `inactive`, `noDebugInfo`, `notInProject`, `unreadable`; `text`, `nextLine`); die IDE startet trotzdem. Ergebnis wie `debug_state` mit Sitzungskennung `session` und Zustand `running`, `stopped` oder `terminated`. Austausch über `%LOCALAPPDATA%\Atlas\ide-debug\<pid>\`; nimmt das Plugin den Auftrag nicht binnen 5 s an („Debuggen durch KI-Assistenten (MCP)“ aus, „Pause für KI“, Benutzer debuggt selbst), meldet das Werkzeug den Grund; liegt dort noch ein früherer Auftrag ohne Antwort, sagt es das. Jeder angenommene Auftrag bekommt eine Antwort, auch wenn er in der IDE scheitert oder der Start abgebrochen wird |
| `debug_stop` | – | Startet einen Prozess (#1874): beendet das vom KI-Assistenten gestartete Programm und entfernt seine Haltepunkte (Gruppe `Atlas-KI`); Haltepunkte des Benutzers bleiben |
| `set_breakpoint` | `file`, `line` (ab 1), `condition`, `passCount` (Vorgabe 0) | Startet einen Prozess (#1874): setzt einen Haltepunkt in der Gruppe `Atlas-KI` und liefert `id`, `valid` (Zeile mit Code, #577), Datei und Zeile |
| `remove_breakpoint` | `id` oder `all: true` | Startet einen Prozess (#1874): entfernt einen oder alle Haltepunkte des KI-Assistenten; liefert die Zahl der entfernten |
| `debug_continue` | `waitSeconds` (Vorgabe 10, 0 bis 300) | Startet einen Prozess (#1874): lässt das angehaltene Programm weiterlaufen und wartet bis zum nächsten Halt, zum Ende oder bis `waitSeconds`; Ergebnis wie `debug_state` |
| `debug_step` | `kind` (`into`, `over`, `out`, `toLine`; Vorgabe `over`), `file` und `line` (bei `toLine`), `waitSeconds` | Startet einen Prozess (#1874): ein Schritt im angehaltenen Programm über die Aktionen der IDE, danach wie `debug_continue` |
| `debug_state` | `frames` (Vorgabe 20, 1 bis 200), `locals` (Vorgabe `true`) | Startet einen Prozess (#1874): Zustand der Sitzung (`state`: `none`, `running`, `stopped`, `terminated`); angehalten mit `stop` (`reason`: `breakpoint`, `step`, `exception`, `pause`, `other`; bei Exceptions `exceptionClass` und `exceptionMessage`), `location` (Datei, Zeile ab 1), `frames` (je Rahmen `file`, `line`, `header`, `own` für eigenen Code), `locals` (`name`, `type`, `value`) und `threads` (`id`, `name`, `current`); nach einem Start einmal `breakpointWarnings` wie bei `debug_start` |
| `debug_evaluate` | `expression`, `sideEffects` (Vorgabe `false`) | Startet einen Prozess (#1874): wertet einen Ausdruck im aktuellen Rahmen aus und liefert `value` und `type`. Ohne `sideEffects` nur Felder und Variablen; Aufrufe und Zuweisungen lehnt das Plugin mit Begründung ab, solange die Einstellungen `debug.mcp.sideEffects` bzw. `debug.mcp.modify` aus sind; bei fehlendem Zugriff ein Hinweis (#840) |
| `get_profile` | `top` (Vorgabe 10, höchstens 100), `unit`, `run`, `compareWith`, `format` (`text`, `json`), `ownCode` (Vorgabe `true`) (alle optional) | Lesend (#2057): Profil eines Laufs aus „Mit Profil ausführen“ in der IDE. Die teuersten Methoden nach Eigenanteil (Proben, in denen sie gerade rechnete) und Gesamtanteil (irgendwo im Aufrufstapel), je mit Datei und heißester Zeile; mit `ownCode` zählen Folgen von RTL-, VCL- und anderen Bibliotheksrahmen als die Bibliotheksroutine, die der eigene Code aufgerufen hat. `unit` filtert nach Unit- oder Dateiname (Teil), `run` wählt den Lauf (leer = neuester, `2` = zweitneuester oder Dateiname), `compareWith` vergleicht mit einem zweiten Lauf (Eigenanteil vorher → nachher, größte Änderung zuerst). Ablage: `%LOCALAPPDATA%\Atlas\profiles\profile-<Zeit>.json`, die letzten fünf Läufe bleiben |
| `get_mutants` | `file`, `routine` (`TFoo.Bar` oder `Bar`), `operators` (Liste aus `boundary`, `equality`, `logical`, `not`, `arithmetic`, `increment`, `boolean`, `number`, `statement`, `exit`), `firstLine`, `lastLine` (ab 1), `format` (`markdown`, `json`, `diff`; Vorgabe `markdown`) | Mutanten einer Unit für Mutationstests (#1460): je Stelle eine kleine Veränderung aus dem Syntaxbaum (`<` ↔ `<=`, `=` ↔ `<>`, `and` ↔ `or`, `not` entfernen, `+` ↔ `-`, `+ 1` entfernen, `True` ↔ `False`, `0` ↔ `1`, Prozeduraufruf oder Zuweisung entfernen, `Exit(x)` → `Exit(Default(Typ))`). Nur aktive Zweige (Symbole des Projekts), ohne `Assert`, Protokollaufrufe, case-Marken und Zeilen mit `// atlas-ignore: mutation`. Baut und testet nicht: je Mutant die Datei ändern, mit `build_project` bauen und mit `run_tests` prüfen; `json` liefert dafür die Offsets, `diff` je Mutant einen Patch. Dieselben Mutanten wie `--mutate` |
| `suggest_test_cases` | `file`, `routine` (`TFoo.Bar` oder `Bar`) oder `line` (ab 1, irgendwo in der Routine), `maxCases` (Vorgabe 20, 1 bis 200), `format` (`markdown`, `json`; Vorgabe `markdown`) | Lesend (#2173): Grenzfälle einer Routine als Testfälle. Aus den Bedingungen über ihre Parameter (Vergleich mit einer Konstanten, `case`-Marken, `in [...]`, `SameText`/`StartsText`/`EndsText`/`ContainsText`/`Pos`, `Length`, `nil`, Boolean) je Bedingung Werte knapp davor, darauf und dahinter (`>= 100` gibt 99, 100, 101; ein `case` mit drei von fünf Aufzählungswerten die drei und einen nicht genannten), mit Grund und Zeile. Je Fall weicht ein Parameter ab, die übrigen stehen auf einem neutralen Wert; `json` liefert je Fall die Werte aller Parameter. Werte in der Schreibweise von DUnitX-`[TestCase]`; `nil`-Fälle passen in kein `[TestCase]` und sind markiert. Felder und Funktionsaufrufe als Grenze liefern nichts |
| `explain_compiler_message` | `code` (z. B. `E2010`; leer = aus `message`), `message`, `file`, `line` (ab 1), `column`, oder `messages` (Liste solcher Meldungen, etwa aus `get_last_build`), `delphiVersion` (Vorgabe aus `atlas.json`, nur für die DocWiki-Links), `format` (`text`, `json`; Vorgabe `text`) | Lesend (#2621): erklärt Compilermeldungen an ihrer Stelle. Je Meldung die allgemeine Erklärung (Name, Ursache, Beispiel falsch/richtig), die passende bekannte Delphi-Falle mit ihrem Merkmal im Code zuerst (etwa zwei gleich gebaute Methodenreferenztypen unter Delphi 12, `TMonitor` aus `Vcl.Forms`, `Exit([...])`, Units, die Free Pascal nicht verlangt), die übrigen Fallen der Nummer als weitere Ursachen, die Atlas-Regeln, die die Meldung schon beim Tippen bringen, und eine Korrektur: als vereinigter Diff, wenn Atlas sie sicher kennt (Schnellkorrekturen der Compilermeldungen, `System.` vor `TMonitor`, fehlende Unit in `uses`, `Exit([...])`), sonst als Text. Folgefehler (`E2250` nach `E2003`/`E2010`, `F2063`) sind markiert. Hat sich die Datei seit dem Build verschoben, sucht das Werkzeug den Namen aus der Meldung in der Nähe und nennt die neue Zeile. Ohne `file` und `line` nur die allgemeine Erklärung; eine unbekannte Nummer gibt den DocWiki-Link. `get_last_build` und `build_project` tragen bei jeder Meldung, zu der Atlas etwas weiß, `"explain": "explain_compiler_message"` |
| `resolve_address` | `addresses` (Pflicht: Hexzahlen wie `0045A1B2`, `$0045A1B2`, `0x…` oder `Modul+$Offset`, durch Leerzeichen oder Komma getrennt), `map`, `exe`, `project`, `base` (alle optional, eins von `map`, `exe`, `project` nötig) | Lesend (#74): löst Adressen aus Absturzberichten über die detaillierte Map-Datei des Linkers (`DCC_MapFile=3`) in Unit, Routine, Zeile und Datei im Projekt auf. Absolute Adressen über die Basisadresse des Moduls (`base`, sonst Vorzugsbasis aus der EXE, sonst aus der Map), `Modul+$Offset` über den Offset; Adressen anderer Module und hinter dem Code bleiben offen. Mit `exe` oder `project` (EXE aus dem Ausgabeordner, Map daneben) prüft es über den Einsprungpunkt, ob Map und EXE zum selben Build gehören, und meldet es sonst deutlich |
| `analyze_report` | `text` oder `file` (Bericht), `map`, `exe`, `project`, `base` (optional, wie bei `resolve_address`) | Lesend (#74): wertet einen Leckbericht (FastMM4/5-Log, Meldung von `ReportMemoryLeaksOnShutdown`) oder einen Absturzbericht (madExcept, EurekaLog 6/7, JclDebug, Meldung einer Exception allein) aus. Lecks: Zahl je Art, mit Aufrufstapeln Gruppen gleicher Stapel mit Erzeugungsstelle und Datei im Projekt. Absturz: Exception, Absturzadresse, betroffene Stelle (erste Zeile mit Datei im Projekt, sonst die erste außerhalb von RTL und VCL), Aufrufstapel des Threads der Exception und die übrigen Threads; Zeilen ohne Debug-Informationen löst es mit Map über die Basisadressen aus der Modulliste des Berichts auf |
| `explain_finding` | `file`, `line`, `rule` (optional) | Befunde einer Zeile als Markdown (#158): Regel mit Beschreibung, Codeausschnitt mit markierter Zeile, Vorher/Nachher-Beispiel aus dem Regelkatalog. |
| `search_atlas_docs` | `query` (Frage, Stichwort oder Kennung wie `method-order`, `editor.breadcrumbs`), `kind` (`rule`, `setting`, `window`, `feature`, `command`, `all`; Vorgabe `all`), `language` (`de`, `en`; Vorgabe `de`), `limit` (1–20, Vorgabe 5), `format` (`text`, `json`; Vorgabe `text`) | Lesend (#2376): durchsucht die Doku von Atlas, auch ohne Repository (der Index ist eingebettet). Prüfregeln mit Name, Kategorie, Schweregrad und dem wirksamen Schweregrad im Projekt samt Herkunft (`rules`, Gruppe, `metrics`, Profil); Einstellungen beider Schemata mit Typ, Vorgabe, erlaubten Werten, Seite im Optionsdialog und bei Einstellungen des Servers dem aktuellen Wert samt Herkunft (atlas.json, settings.json, Vorgabe); Tastenkürzel (`command`) mit Vorgabe; Fenster und Abschnitte der Funktionsseiten mit Weg, Anker und den genannten Einstellungen. Die Suche gewichtet Kennung, Name und Überschrift vor dem Fließtext, ignoriert Groß-/Kleinschreibung, Umlautschreibung und Füllwörter und findet deutsche wie englische Namen. Eine genaue Kennung kommt zuerst und mit dem ganzen Abschnitt (Optionen, Beispiele, Abschnitte, die eine Einstellung erklären); ohne Treffer nennt das Werkzeug ähnliche Kennungen. Werte von Plugin-Einstellungen stehen in der IDE; das Werkzeug nennt deren Vorgabe und eine Überdeckung aus atlas.json |
| `rename_symbol` | `file`, `line`, `column`, `newName`, `dryRun` (Vorgabe `true`) | Schreibend (#61): benennt das Symbol an der Stelle projektweit um, samt `.dfm`/`.fmx` und automatisch benannter Ereignis-Handler; liefert den Diff aller Dateien. Erschlossene Stellen (über Interface, überschrieben, unbekannter Typ, Text) bleiben unverändert und stehen unter „Nicht geändert, bitte prüfen“ (#1119) |
| `apply_code_action` | `file`, `line`, `title` (optional), `dryRun` (Vorgabe `true`) | Schreibend (#61): ohne `title` die Korrekturen der Zeile auflisten, mit `title` (Titel oder Regelkennung) die Korrektur anwenden; liefert den Diff |
| `fix_findings` | `rules` (Regelkennungen oder `all`), `file` (optional, sonst alle Projektdateien), `minConfidence` (`high`, `medium`; optional, nie unter `fix.minConfidence`), `dryRun` (Vorgabe `true`) | Schreibend (#1352): wendet alle sicheren Korrekturen der Regeln an, wie `AtlasServer --check --fix`. Nur Befunde ab der Konfidenz, deren Korrektur eindeutig und als sicher markiert ist (Katalogfeld `safeFix`); überlappende Korrekturen von hinten nach vorn in bis zu 3 Durchgängen, Dateien mit neuen Syntaxfehlern bleiben unverändert. Liefert Zusammenfassung (Korrekturen je Regel, Übersprungenes) und den Diff; schreibt wie `apply_code_action` (offene Dateien über das Plugin, ein Rückgängig-Schritt je Datei; ungespeichert geänderte Dateien bleiben unberührt und werden genannt) |
| `format_code` | `file`, `text` (optional), `startLine`/`endLine` (optional, ab 1), `dryRun` (Vorgabe `true`) | Schreibend (#1358): formatiert die Unit nach den Formatregeln des Projekts (`format.*` in `atlas.json`, `.editorconfig`) wie *Dokument formatieren* in der IDE, ganz oder nur `startLine`..`endLine` (ohne `endLine` eine Zeile). Mit `text` (geplanter Inhalt der ganzen Unit, wie bei `check_code`) liefert es die Abweichungen und den formatierten Text und schreibt nie; sonst zeigt es die Abweichungen (Zeile und Art) und den Diff, mit `dryRun: false` schreibt es wie `apply_code_action` (in der IDE offene Dateien über das Plugin als ein Rückgängig-Schritt, #397). Dateien mit Syntaxfehlern formatiert es nicht (Werkzeugfehler mit Zeile); `// atlas-format: off` … `on` bleibt unverändert. Die Zeilenenden der Datei bleiben; `format.endOfLine` setzt `AtlasServer --check <Datei> --format-write` um |
| `extract_method` | `file`, `startLine`, `endLine` (Vorgabe `startLine`), `name` (Vorgabe `ExtractedMethod`), `replaceDuplicates` (Vorgabe `refactoring.extractMethodDuplicates`), `dryRun` (Vorgabe `true`) | Schreibend (#2054): *Methode extrahieren* für die ganzen Anweisungen der Zeilen; Parameter nach Datenfluss. Mit `replaceDuplicates` ersetzt derselbe Aufruf auch textgleiche Stellen der Unit, an denen dieselbe Methode entstünde (gleiche Klasse, gleiche Bedeutung der Namen, gleiche Parameterliste); der Bericht nennt sie. Sind es keine vollständigen Anweisungen oder geht das Extrahieren nicht (Exit, `with`, Result …), meldet es den Grund als Werkzeugfehler. Schreibt wie `apply_code_action` |
| `refactor` | `file`, `line`, `column` (ab 1), `endLine`/`endColumn` (optional, Auswahl), `kind`, `title`, `args` (Objekt), `dryRun` (Vorgabe `true`), `format` (`markdown`, `json`) | Schreibend (#2150): die Refactorings des Kontextmenüs im Editor. Ohne `kind` listet es die Umbauten der Stelle mit Schlüssel, Titel und erwarteten Argumenten samt Vorgabe, gesperrte mit Grund. Mit `kind` (Schlüssel wie `changeSignature`, `extractInterface`, `safeDelete`, `moveMember`, `typeAlias`, `createOverload` … oder der Titel) führt es den Umbau aus; `title` wählt unter gleichartigen, `args` ersetzt die Rückfragen des Plugins (z. B. `name`, `scope`, `members` als Nummern oder Namen, `parameters` als `[{origin?, name, type, modifier?, value?}]`); Fehlendes kommt aus der Vorbereitung des Servers. Unbekannte oder falsch getypte Argumente sind ein Werkzeugfehler mit der erwarteten Form, ebenso Fehler des Umbaus. Aktionen mit abwählbaren Teilen nehmen `args.choices` (Nummern ab 1). Liefert den Diff aller Dateien samt neuer und gelöschter Units und die Hinweise des Umbaus; `format: json` liefert Liste bzw. Änderungen als JSON. Schreibt wie `apply_code_action`; neue Units legt es als UTF-8 mit BOM an und trägt sie wie im Editor ins Projekt ein. Nicht dabei: Warnung abschalten (braucht Compilermeldungen) und Umbauten, die Dateien umbenennen |

## Aufrufstatistik (#2611)

Ob ein KI-Assistent die Atlas-Werkzeuge nutzt und wie gut sie ihm helfen, zählt der MCP-Server je Sitzung mit (`mcp.statistics`, Vorgabe an). Gezählt wird jeder Aufruf von `tools/call`, `resources/read` und `prompts/get`:

- Aufrufe und Fehler: `isError` (fachlicher Fehler, abgeschaltetes Werkzeug) und Ausnahmen (unbekannte Ressource, fehlendes Argument eines Prompts).
- Dauer und Antwortgröße (Bytes der JSON-Antwort), jeweils Median über die letzten 1000 Aufrufe und Höchstwert.
- Der letzte fehlgeschlagene Aufruf je Name mit seinen Argumenten (je Argument höchstens 500 Zeichen), damit man ihn im MCP Inspector nachstellen kann. Pfade und Text sind wie im Protokoll gekennzeichnet; das anonyme Diagnosepaket ersetzt sie.
- Ressourcenvorlagen zählen unter ihrem Muster (`delphi://unit/{name}`), nicht je Unit. Angebotene Werkzeuge stehen auch ohne Aufruf in der Liste.
- Auffällig ist eine Fehlerquote über 20 % bei mindestens 5 Aufrufen.

Wo die Zahlen stehen:

| Ort | Inhalt |
|---|---|
| `delphi://stats` | Tabellen der Sitzung, auffällige Werkzeuge, Verlauf |
| `get_server_status` | Abschnitt der Sitzung (Markdown) bzw. Schlüssel `mcp` (JSON) |
| `%LOCALAPPDATA%\Atlas\Status\server-<pid>.json` | Abschnitt `mcp` der Statusdatei des MCP-Prozesses, alle 5 s neu (für AtlasMonitor und das Fenster „Atlas-Server“) |
| `%LOCALAPPDATA%\Atlas\Status\mcp-stats.jsonl` | Verlauf: beim Beenden eine Zeile je Werkzeug (auch ohne Aufruf) und je aufgerufener Ressource bzw. aufgerufenem Prompt mit Zeitpunkt, Client, Projektordner und Zahlen, ohne Argumente; Zeilen älter als 30 Tage fallen beim nächsten Anhängen weg |
| AtlasMonitor, Reiter „KI-Assistenten“ | Alle laufenden MCP-Prozesse: oben je Sitzung Client, Prozess, Beginn, Projekt, Aufrufe und Fehler, darunter eine Tabelle aller Werkzeuge, Ressourcen und Prompts mit denselben Spalten wie `delphi://stats` und dem letzten fehlgeschlagenen Aufruf; auffällige Fehlerquoten rot, rechts die Einzelheiten der gewählten Zeile mit Argumenten und Meldung im Klartext. Neu alle 2 s |
| IDE-Fenster „Atlas-Server“, Reiter „KI-Assistenten“ | Dieselbe Tabelle in der IDE (abschaltbar mit `server.statusWindow`), neu alle 5 s, solange das Fenster zu sehen ist; unten der letzte fehlgeschlagene Aufruf der gewählten Zeile ganz. Gelesen werden nur die Statusdateien, der IDE-Server muss dafür nicht laufen |
| Diagnosepaket des Servers | `server/mcp-<n>.json` je MCP-Prozess am selben Ordner; anonym ohne Pfade, Namen und Argumente |

Nichts davon geht ins Netz. Was der Assistent außerhalb von Atlas tut (eigene Dateisuche), sieht der Server nicht. Mit `"mcp": {"statistics": false}` in `atlas.json` wird nichts gezählt und nichts geschrieben; die Einstellung gilt ab dem nächsten Start des MCP-Prozesses. Die Reiter „KI-Assistenten“ nennen einen solchen Prozess dann nur mit „zählt keine Aufrufe“.

## Werkzeuge entwickeln und prüfen

Neue oder geänderte Werkzeuge erst ohne Claude prüfen (#1125). Zwei Skripte, beide unter `pwsh` (Windows, Linux) und Windows PowerShell 5.1:

| Skript | Wofür |
|---|---|
| `Tools/Start-McpInspector.ps1` | [MCP Inspector](https://modelcontextprotocol.io/docs/tools/inspector) gegen AtlasServer: Werkzeuge, Ressourcen und Eingabeschemas so, wie ein Client sie sieht, Aufrufe mit eigenen Argumenten und die rohen JSON-RPC-Nachrichten |
| `Tools/Test-McpTools.ps1` | Probelauf: jedes Werkzeug einmal mit Beispielargumenten in einer Serversitzung, Schema- und Antwortprüfung, roher Mitschnitt als JSON Lines |

Das trennt Fehler im Server von Fehlern in Beschreibung oder Schema, die nur dazu führen, dass Claude ein Werkzeug falsch aufruft. Server ist ohne `-Server` `Output\Win64\Debug\Bin\AtlasServer.exe`, unter Linux `Output/Linux64/Bin/AtlasServer`, sonst `AtlasServer` aus dem PATH. Der Inspector braucht Node.js ab 22.19 und wird beim ersten Aufruf in fester Version geladen.

### MCP Inspector

```powershell
# Oberfläche im Browser: links Server verbinden, oben "Tools", rechts "Messages" mit jedem Aufruf roh
pwsh Tools/Start-McpInspector.ps1 -ProjectRoot Tests/Referenzprojekt

# Oberfläche im Terminal (SSH, Cloud-Sitzung)
pwsh Tools/Start-McpInspector.ps1 -Tui

# Kommandozeile, ein Aufruf, Ergebnis als JSON
pwsh Tools/Start-McpInspector.ps1 -Method tools/list -Strict
pwsh Tools/Start-McpInspector.ps1 -Method tools/call -Tool qualified_name -Arguments @{ file = 'Application/AtlasServer.dpr'; line = 1; column = 9; withParameters = $true }
pwsh Tools/Start-McpInspector.ps1 -Method resources/read -Uri delphi://conventions -Output konventionen.json
pwsh Tools/Start-McpInspector.ps1 -Method prompts/get -Prompt unit_review -Arguments @{ unit = 'Shell.Mcp' }
pwsh Tools/Start-McpInspector.ps1 -Method resources/read -Uri delphi://unit/Shell.Mcp

# Aus bash oder cmd: Argumente als JSON (eine Hashtable kommt dort nicht an)
pwsh Tools/Start-McpInspector.ps1 -ProjectRoot Tests/Referenzprojekt -Method tools/call -Tool get_impact -ArgumentsJson '{"name":"TKundenSuche.Suchen","depth":2}'
```

- `-Strict` gibt bei `tools/list` die Schema-Prüfung des Inspectors aus (Pfad, Problem, Vorschlag) und endet mit Exit-Code 6, wenn ein Schema bei Clients nicht portabel ist.
- `-Arguments @{…}` geht nur aus PowerShell heraus; aus bash oder cmd `-ArgumentsJson '{…}'`. Zahlen, Wahrheitswerte, Listen und Objekte kommen in beiden Fällen typgetreu an (der Inspector wandelt nach dem Eingabeschema).
- `-Restricted` startet den Server mit `--restricted` (nur lesende Werkzeuge), `-Log` mit `--log`.
- Der Server startet über eine erzeugte Sitzungskonfiguration (`--config`); Schalter wie `--mcp` landen so beim Server, nicht beim Inspector. Geheimnisse hält der Inspector nur im Speicher (`MCP_INSPECTOR_SECRET_STORE=memory`), Atlas braucht keine.

Ohne PowerShell, z. B. in einer Cloud-Sitzung mit dem Linux-Server:

```bash
npx -y @modelcontextprotocol/inspector@2.12.0 --cli AtlasServer --mcp --root . --method tools/call \
  --tool-name hook_check --tool-arg file=Application/Source/Shell/Shell.Mcp.pas
```

### Probelauf aller Werkzeuge

```powershell
pwsh Tools/Test-McpTools.ps1                       # alle Werkzeuge, Ordner Tests/Referenzprojekt
pwsh Tools/Test-McpTools.ps1 -Tool find_symbol -Arguments @{ name = 'TKundenSuche' }
pwsh Tools/Test-McpTools.ps1 -Tool run_tests -WithProcessTools -Arguments @{ tests = @('Unit.Fixture') }
pwsh Tools/Test-McpTools.ps1 -Tool batch -ArgumentsJson '{"calls":[{"tool":"find_symbol","args":{"name":"TKundenSuche"}}]}'
```

Das Skript spricht den Server direkt über stdio an. Der Index entsteht nur einmal, der ganze Lauf dauert wenige Sekunden (der Inspector startet den Server je Kommandozeilenaufruf neu). Geprüft wird:

- `initialize`, `tools/list`, `resources/list`, `resources/templates/list` und `prompts/list` antworten ohne Fehler.
- Jedes Werkzeug hat eine Beschreibung, `inputSchema` vom Typ `object`, jeder Pflichtparameter steht in `properties`, jeder Parameter hat eine Beschreibung.
- Jedes Werkzeug antwortet auf sein Beispiel ohne JSON-RPC-Fehler, ohne `isError` und nicht leer, und die Antwort enthält den erwarteten Text.
- Jede Ressource lässt sich lesen.
- Jeder Prompt hat eine Beschreibung, jedes Argument eine Beschreibung, und `prompts/get` liefert mit dem Beispiel unter `prompts` eine nicht leere Nachricht mit dem erwarteten Text; jede Vorlage liest sich mit der Beispiel-URI unter `templates` (#1357). Ein Prompt oder eine Vorlage ohne Beispiel lässt den Lauf scheitern.

Die Beispiele stehen in `Tools/Mcp/Werkzeug-Beispiele.json` und beziehen sich auf das Referenzprojekt (`Tests/Referenzprojekt`). Zeilen und Spalten stehen dort als Platzhalter (`{{zeile:procedure TRefAnzeige.SetStil}}`, `{{spalte:SetStil}}`), damit verschobene Zeilen die Beispiele nicht brechen. Werkzeuge mit `"process": true` (`build_project`, `run_tests`) brauchen die IDE oder ein Testprojekt und laufen nur mit `-WithProcessTools`. Mit `-Tool` und `-Arguments` (oder `-ArgumentsJson`) ruft das Skript ein Werkzeug mit eigenen Argumenten auf, auch mit Listen und Objekten, und gibt die Antwort aus. Das Referenzprojekt hat eine eigene `atlas.json` (`"project": "RefApp.dproj"`), damit der Server dort ein Projekt lädt und nicht die `atlas.json` des Repositorys übernimmt.

Der Mitschnitt (`Output/Mcp/probe-<Zeit>.jsonl`) enthält jede Nachricht roh, eine je Zeile: `{"zeit":"…","richtung":"an Server"|"vom Server","nachricht":{…}}`. Exit-Code 0: alles in Ordnung, 1: Befunde, 3: Server fehlt oder antwortet nicht.

### Ablauf für ein neues Werkzeug

1. Werkzeug in `Shell.Mcp.pas` registrieren, Logik in `Atlas.Common.Mcp.*` mit DUnitX-Tests.
2. Zeile in der Tabelle oben ergänzen; `TMcpShellTests.ToolsListMatchesDocumentation` prüft das.
3. Beispiel in `Tools/Mcp/Werkzeug-Beispiele.json` eintragen; ohne Eintrag scheitert der Probelauf.
4. Bauen, dann `pwsh Tools/Start-McpInspector.ps1 -Method tools/list -Strict` und `pwsh Tools/Test-McpTools.ps1`.
5. Grenzfälle im Inspector von Hand: fehlende Pflichtparameter, falsche Typen, unbekannte Dateien, große Ergebnisse.

Worauf achten:

- Beschreibung und Parameterbeschreibungen sagen, wann das Werkzeug hilft und was es liefert; Claude wählt nur danach aus.
- Pflichtparameter stehen in `required`; ein fehlender Pflichtparameter liefert eine verständliche Fehlermeldung (`EMcpToolError`), keine Ausnahme mit Stapel.
- Große Ergebnisse sind begrenzt (z. B. `MaxFindings`) und sagen, wie viel weggelassen wurde.
