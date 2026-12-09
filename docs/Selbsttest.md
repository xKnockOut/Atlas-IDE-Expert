# Selbsttest der IDE (#3638)

Der Selbsttest prüft Atlas in der laufenden IDE: Er öffnet eine Datei eines Demo-Projekts, setzt den Cursor, führt Schritte aus (Atlas-Befehl, Taste, Warten) und liest, was Atlas anzeigt. Der Testplan steht in Szenariodateien, nicht im Code. Das Modul `Atlas.IDE.SelfTest` ist nur im Testprofil der IDE installiert und gehört nicht ins Release-Paket (`Tools/New-ReleasePackage.ps1` nimmt es aus, `Tools/Test-ReleasePackage.ps1` prüft das).

## Aufbau

- **Szenariodateien** (`Tests/Ide/Scenarios/*.json`): je Datei ein Satz von Szenarien. Aufbau und Regeln: [schemas/selftest-scenario.schema.json](../schemas/selftest-scenario.schema.json).
- **Prüfpunkte** (`Atlas.IDE.Base.Foundation.SelfTest`, Tabelle unter „Prüfpunkte“): Ein Modul stellt über seinen Scope eine `IAtlasSelfTestSource` bereit, die lesende Prüfpunkte nennt, etwa `completion.items` (Einträge der Vervollständigung), `hover.text` oder `problems.forFile`. Ein Prüfpunkt liefert einen Text oder eine Liste, verändert nichts und meldet „noch nicht bereit“ (`Ready = False`), statt zu raten. Ohne das Modul `Atlas.IDE.SelfTest` kostet die Anmeldung einen Eintrag in der Registry und sonst nichts; zieht ein Modul sich zurück, fallen seine Prüfpunkte weg.
- **Lesen und Abgleichen** (`Atlas.IDE.SelfTest.Scenarios`, ohne VCL, unter FPC getestet): `Reader` liest die Dateien, `Conditions` gleicht Werte mit Bedingungen ab, `Places` findet die Stelle im Text.

Der Selbsttest wartet nie auf feste Pausen, sondern auf Bedingungen: Ein Schritt `waitFor` und jede Erwartung fragen den Prüfpunkt immer wieder, bis die Bedingung gilt oder die Zeitgrenze erreicht ist.

## Eine Szenariodatei

```json
{
  "$schema": "https://raw.githubusercontent.com/xKnockOut/Atlas-IDE-Expert/main/schemas/selftest-scenario.schema.json",
  "set": "smoke",
  "title": "Smoke tests",
  "project": "..\\Demo\\AtlasDemo.dproj",
  "timeoutMs": 5000,
  "scenarios": [
    {
      "id": "completion.class-members",
      "title": "Completion offers Create after a class name",
      "area": "Completion",
      "file": "Source\\Demo.Main.pas",
      "place": { "afterText": "TStringList.", "occurrence": 1 },
      "steps": [
        { "key": "Ctrl+Space" },
        { "waitFor": "completion.items", "notEmpty": true }
      ],
      "expect": [
        { "probe": "completion.items", "item": "Create", "maxMs": 3000 }
      ]
    }
  ]
}
```

| Ebene | Schlüssel |
|---|---|
| Datei | `set` (Kennung für `ATLAS_SELFTEST`, sonst der Dateiname), `title`, `project` (relativ zum Ordner der Datei), `timeoutMs` (Vorgabe 5000), `scenarios` |
| Szenario | `id`, `title`, `area` (Gruppe im Baum), `file` (relativ zum Projektordner), `place`, `steps`, `expect`, `project`, `timeoutMs`, `noLogException` (Vorgabe `true`), `manual`, `manualText` |
| `place` | entweder `line` mit `column` (ab 1) oder `afterText` mit `occurrence` (ab 1) |
| Schritt | genau einer von `command` (Atlas-Befehl), `key` (Tastenkürzel als Text), `waitFor` (Prüfpunkt; dazu `argument`, `timeoutMs` und ein Vergleich) |
| Erwartung | `probe`, `argument`, `maxMs` und genau ein Vergleich |
| Vergleich | `contains` (Teiltext, bei Listen je Eintrag), `equals` (Text oder Liste), `item` (ganzer Eintrag), `count`, `countAtLeast`, `empty`, `notEmpty` |

Ein Szenario mit `"manual": true` ist ein Handschritt: Es braucht `manualText` statt `file` und `expect`; das Fenster zeigt die Anweisung und wartet auf das Urteil des Menschen.

## Fehler in Dateien

Ein Fehler in einem Szenario hält den Lauf nicht an. Das Szenario kommt als *ungültig* mit Grund und Zeile der Kennung, die übrigen laufen. Eine unlesbare Datei (kein JSON, unbekannter Schlüssel im Kopf, `scenarios` fehlt) ergibt ein einziges ungültiges Szenario im Bereich „Scenario files“ mit dem Dateinamen als Kennung. Unbekannte Schlüssel sind immer ein Fehler, damit sich ein Tippfehler (`contain`) nicht still als „keine Erwartung“ auswirkt; das Schema und der Leser nennen dieselben Schlüssel (ein Test hält sie gleich).

## Das Fenster „Atlas-Selbsttest“

Aufruf: *Atlas › Selbsttest* oder Befehlspalette. Aufbau wie das Fenster „Atlas-Tests“: oben *Alle ausführen*, *Fehlgeschlagene ausführen*, *Ausgewählte ausführen* (Strg+R), *Bericht speichern …* und *Anhalten*, darunter die Auswahlliste *Szenariensatz*, *Nur fehlgeschlagene* und das Suchfeld, dann der Baum Bereich › Szenario mit der Dauer in Millisekunden, unten die Einzelheiten zum gewählten Szenario, die Statuszeile und die Tastenzeile (Enter zur Stelle, F4 öffnet die Szenariodatei). Die Anordnung rechnet `TAtlasSelfTestLayout` (ohne VCL, getestet); die Einzelheiten behalten mindestens 60 Pixel Höhe.

- Der Baum zeigt je Szenario einen Punkt: grün bestanden, rot fehlgeschlagen, gelb ungültig, grau nicht gelaufen, Hand für ein Handszenario. Nach einem Lauf stehen in der Statuszeile die Zahlen („12 bestanden · 1 fehlgeschlagen · 2 ungültig“), Atlas-Version und Zeitpunkt.
- Ist Atlas noch nicht bereit (Server startet oder ist ausgefallen, der Index wird aufgebaut), wartet der Lauf; die Meldungszeile oben nennt den Grund und wird von selbst weggenommen. Bereit ist Atlas, wenn der Server läuft und die Indizierung fertig ist.
- *Anhalten* beendet den Lauf nach dem laufenden Schritt; die übrigen Szenarien bleiben „nicht gelaufen“.
- Das Fenster liest die Szenarien neu ein, wenn es geöffnet wird und nicht sichtbar war. Ergebnisse bleiben erhalten, solange die IDE läuft, auch wenn das Fenster geschlossen und wieder geöffnet wird.

### Wo die Szenarien liegen

Vom Ordner der Projektgruppe aus sucht der Selbsttest `Tests\Ide\Scenarios` im Ordner selbst und bis zu drei Ebenen darüber; der erste Treffer gilt. `ATLAS_SELFTEST_FOLDER` (Umgebungsvariable) nennt den Ordner ausdrücklich und geht vor. Ohne Treffer sagt der Leertext im Fenster, wo die Szenarien erwartet werden.

### Wann ein Szenario scheitert

Ein Szenario ist fehlgeschlagen, wenn

- die Datei des Szenarios oder die Stelle (`place`) nicht gefunden wird, der Cursor nicht dorthin kommt oder der Befehl unbekannt ist,
- ein Schritt `key` scheitert (siehe unten) oder ein Schritt `waitFor` die Zeitgrenze erreicht,
- eine Erwartung einen anderen Wert liefert, der Prüfpunkt nicht rechtzeitig bereit ist oder `maxMs` überschritten wird,
- im `atlas.log` während des Szenarios eine Ausnahme steht (`noLogException`, Vorgabe an). Als Ausnahme gelten Zeilen mit `Exception:`, ` · Fehler in ` (so schreibt Atlas abgefangene Fehler), `EAccessViolation`, `EInvalidPointer`, `EOutOfMemory` und `EStackOverflow`. Der Auszug steht in den Einzelheiten.

Eine Ausnahme in einem Szenario bricht nur dieses ab; das nächste beginnt mit offener Datei und Cursor an seiner Stelle.

### Tasten

Ein Schritt `key` (`Ctrl+Space`, `F12`, `Alt+Shift+Left` …) sendet echte Tastatureingaben (`SendInput`) an das Editorfenster, damit auch das Verhalten sichtbar wird, das von Tastenbelegungen und der IDE abhängt. Das setzt voraus:

- Die IDE ist das Vordergrundfenster dieses Prozesses; sonst scheitert der Schritt mit „Die IDE ist nicht das vorderste Fenster; Tasten kämen dort nicht an.“ Wer den Selbsttest laufen lässt, fasst Tastatur und Fenster in dieser Zeit nicht an.
- Ein Editorfenster ist offen (der Lauf öffnet die Datei des Szenarios).

Ein unbekanntes Kürzel macht nur das Szenario ungültig, schon beim Einlesen.

### Bericht

*Bericht speichern …* fragt nach dem Ort (Vorgabe `%LOCALAPPDATA%\Atlas\selftest`). Der Bericht gilt für einen Satz und ist JSON: `format`, `set`, `setTitle`, `atlasVersion`, `startedAt`, `finishedAt` (UTC, ISO 8601), `durationMs`, `summary` (`total`, `passed`, `failed`, `invalid`, `manual`, `notRun`) und `scenarios`. Je Szenario stehen `id`, `title`, `area`, `outcome` (`passed`, `failed`, `invalid`, `manual`, `notRun`), `durationMs`, Datei und Zeile der Kennung sowie bei einem Fehlschlag `step` (Nummer, Anzahl, Text), `failure` (`kind`, `probe`, `compare`, `expected`, `actual`, `elapsedMs`, `maxMs`, `message`, `stepNumber`) und `log` (Auszug aus `atlas.log`). Geschrieben wird atomar (`TAtlasDataFile.Write`); der Dateiname ist `<jjjjmmtt-hhmmss>.json`. Gelesen und geschrieben wird der Bericht von `TSelfTestFiles` (`Atlas.Text.SelfTestFile`, ohne VCL, getestet).

## Prüfpunkte

Prüfpunkte sind lesend und ändern nichts. Das Fenster fragt sie über die Registry ab; ein Modul, das fehlt oder sich abgemeldet hat, liefert „nicht bereit“, der Schritt wartet bis zur Zeitgrenze und meldet dann den Prüfpunkt als nicht bereit.

| Prüfpunkt | Modul | Art | Wert |
|---|---|---|---|
| `completion.items` | Editor | Liste | die Namen der Einträge der offenen Vervollständigung in Anzeigereihenfolge; offen ohne Treffer ist eine bereite, leere Liste, ohne offene Liste „nicht bereit“ |
| `hover.text` | Editor | Text | der Text des offenen Hover-Tooltips, Zeilen durch `#10` getrennt: Deklaration, Dokumentation als Klartext, Wert im angehaltenen Debugger, dann die Befunde an der Stelle als „Regel: Meldung“ (Fehler zuerst); ohne Tooltip „nicht bereit“ |
| `signature.text` | Editor | Text | die ganze Signatur des offenen Parameter-Hints; ohne Hint „nicht bereit“ |
| `signature.parameter` | Editor | Text | der aktive Parameter des offenen Hints, wie er in der Signatur steht |
| `problems.forFile` | Base | Liste | die Befunde der Datei, je Eintrag `Zeile:Spalte Schweregrad Regel: Meldung` (ab 1, Schweregrad `error`, `warning`, `information`, `hint`) |

`problems.forFile` nimmt als Argument den Pfad der Datei; ohne Argument gilt die Datei des oberen Editors, so dass ein Szenario sie nicht mit vollem Pfad nennen muss. Der Wert ist erst bereit, wenn Atlas die Datei geprüft hat: Eine Datei ohne Befunde ist eine bereite, leere Liste, eine noch ungeprüfte Datei „nicht bereit“. Ein Szenario kann so `empty` erwarten, ohne dass ein zu früher Blick es besteht.

Die Ansichten der Vervollständigung, des Tooltips und des Parameter-Hints melden ihren Stand beim Zeigen, Ändern und Schließen; die Quelle des Moduls Editor hält je Prüfpunkt den letzten Wert. Ohne das Modul Selbsttest kostet das einen Eintrag in der Registry und je Anzeige einen Wertetausch. Meldet sich das Modul Editor ab, nimmt es die Meldewege zurück, stellt die ursprüngliche Fabrik des Parameter-Hints wieder her und seine Prüfpunkte fallen aus der Registry (Modulregel 3).

Der Hover lässt sich nicht per Tastatur auslösen; sein Szenario ist ein Handschritt.

## Demo-Projekt und Rauchtests

Das Demo-Projekt liegt in `Tests/Ide/Demo` (`AtlasDemo.dproj`, eine Konsolenanwendung mit drei Units unter `Source`) und ist in `atlas.json` von der Prüfung des Repositorys ausgenommen. Es hat eine eigene `atlas.json`, damit die Befunde der IDE und der Befehlszeile (`AtlasServer --check Tests/Ide/Demo`) dieselben sind:

| Unit | Zweck |
|---|---|
| `Demo.Main.pas` | Ziele der Vervollständigung (Klasse, Objekt, Record, Aufzählung, statische Klassenfunktionen) und eine Routine mit drei Parametern für den Parameter-Hint; ohne Befund |
| `Demo.Findings.pas` | zwei gewollte Befunde (`unused-parameter`, `unused-local`) |
| `Demo.Clean.pas` | eine Unit ohne Befund |

Die Szenarien setzen den Cursor mit `afterText` hinter Texte in `Demo.Main.pas`; wer dort etwas ändert, zieht den Satz nach. Die Schritte `key` nehmen die Standardtasten der IDE (Strg+Leer für die Vervollständigung, Strg+Umschalt+Leer für den Parameter-Hint); wer sie in der IDE oder in Atlas umbelegt hat, passt die Schritte an. Der Test `Atlas.IDE.SelfTest.Scenarios.Smoke.Tests` hält beides zusammen: Der Satz liest ohne Fehler, hat mindestens zehn Szenarien, jede Stelle liegt im Text ihrer Datei, jeder Prüfpunkt gehört einem Modul, und das Demo-Projekt nennt alle Units seines Ordners.

Der Satz `smoke` (`Tests/Ide/Scenarios/smoke.json`) hat 14 Szenarien:

| Bereich | Szenarien |
|---|---|
| Completion | `completion.class-members` (`Create` hinter `TStringList.`), `completion.instance-members` (`Add`, `Text` hinter `mList.`), `completion.record-members` (`X`, `Y`, `Distance`), `completion.enum-values` (`Red`, `Green`, `Blue`), `completion.static-functions` (`Reverse`, `Shout`) |
| Parameter hint | `signature.first-parameter`, `signature.second-parameter`, `signature.third-parameter` (Strg+Umschalt+Leer hinter der Klammer bzw. dem Komma; der aktive Parameter wechselt von `AValue` über `AFactor` zu `ARound`) |
| Findings | `problems.unused-parameter`, `problems.unused-local` (gewollte Befunde), `problems.clean-unit`, `problems.clean-main` (leere Liste) |
| Hover, Parameter hint | `hover.manual-declaration`, `signature.manual-typing` als Handschritte (Maus bzw. Tippen) |

## Lauf ohne Bedienung

Für Nächte, Build-Rechner und KI-Assistenten spielt der Selbsttest einen Satz ab, ohne dass jemand das Fenster bedient:

```powershell
pwsh Tools/Invoke-IdeSelfTest.ps1 -Set smoke
```

Das Skript startet die IDE im Profil der Bau-IDE (`Tools/Build-Ide.ps1 -Setup` richtet es ein; das Modul gehört zum Testprofil) mit der Umgebungsvariable `ATLAS_SELFTEST=smoke`. Wer die IDE anders startet, setzt die Variablen selbst:

| Variable | Bedeutung |
|---|---|
| `ATLAS_SELFTEST` | Kennung des Satzes (`set` der Szenariodatei); ohne sie läuft nichts von selbst |
| `ATLAS_SELFTEST_DELAY` | Wartezeit in Sekunden nach dem Hauptfenster der IDE (Vorgabe 10) |
| `ATLAS_SELFTEST_LIMIT` | Zeitgrenze des ganzen Laufs in Minuten (Vorgabe 30, mindestens 1) |
| `ATLAS_SELFTEST_FOLDER` | Ordner der Szenariodateien (sonst `Tests\Ide\Scenarios` neben der Projektgruppe) |

Der Ablauf:

1. Das Modul wartet, bis die IDE ihr Hauptfenster zeigt und die Wartezeit vorbei ist; dann liest es die Szenarien und wählt den Satz.
2. Es spielt alle Szenarien des Satzes ab. Das erste öffnet das Demoprojekt (Schlüssel `project`); danach wartet jedes Szenario, bis Atlas bereit ist (Server läuft, Index fertig). Eine Ausnahme in einem Szenario bricht nur dieses ab.
3. Es schreibt den Bericht nach `%LOCALAPPDATA%\Atlas\selftest\<jjjjmmtt-hhmmss>.json`, trägt eine Zeile mit der Zählung in das Protokoll (`atlas.log`) ein und beendet die IDE regulär (wie ein Klick auf das Kreuz).

Was schiefgehen kann, ergibt trotzdem einen Bericht, damit niemand eine leere Nacht auswerten muss:

- Der Satz fehlt oder ist leer: ein ungültiges Szenario mit der Satzkennung und dem Grund.
- Die IDE wird nicht bereit: nach der Zeitgrenze derselbe Bericht mit „nicht bereit“.
- Der Lauf hängt (etwa weil Atlas nie bereit wird): Nach der Zeitgrenze hält das Modul ihn an; das laufende Szenario steht als abgebrochen mit der Zeitgrenze als Grund im Bericht, die übrigen als nicht gelaufen.
- Das Schreiben scheitert: Der Grund steht im Protokoll; die IDE wird trotzdem beendet.

Das Skript beendet die IDE hart, wenn sie drei Minuten nach der Zeitgrenze noch läuft (etwa wegen eines Dialogs „Änderungen speichern?“; Szenarien sollen deshalb nichts verändern). Rückgabewert: 0 alles bestanden, 1 Szenarien fehlgeschlagen oder ungültig, 2 kein Bericht. Mit `-Json` gibt es den Bericht aus. Während des Laufs gehören Tastatur und Vordergrund der IDE, Schritte `key` brauchen sie.

## Ergebnis lesen: `get_last_selftest`

Das MCP-Werkzeug `get_last_selftest` (lesend, über `mcp.disabledTools` abschaltbar, [docs/MCP.md](MCP.md)) liefert den neuesten Bericht (oder den eines Satzes, `set`), ohne etwas auszuführen: Zählung, je fehlgeschlagenem Szenario Datei und Zeile, Schritt, Prüfpunkt mit erwartetem und erhaltenem Wert und Auszug aus dem Protokoll; `only` wählt `failed` (Vorgabe, mit ungültigen), `passed`, `manual`, `notRun` oder `all`. Gelesen werden die 30 neuesten Berichte; ältere bleiben liegen und lassen sich löschen.
