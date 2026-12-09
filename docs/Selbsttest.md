# Selbsttest der IDE (#3638)

Der Selbsttest prüft Atlas in der laufenden IDE: Er öffnet eine Datei eines Demo-Projekts, setzt den Cursor, führt Schritte aus (Atlas-Befehl, Taste, Warten) und liest, was Atlas anzeigt. Der Testplan steht in Szenariodateien, nicht im Code. Das Modul `Atlas.IDE.SelfTest` ist nur im Testprofil der IDE installiert und gehört nicht ins Release-Paket (`Tools/New-ReleasePackage.ps1` nimmt es aus, `Tools/Test-ReleasePackage.ps1` prüft das).

## Aufbau

- **Szenariodateien** (`Tests/Ide/Scenarios/*.json`): je Datei ein Satz von Szenarien. Aufbau und Regeln: [schemas/selftest-scenario.schema.json](../schemas/selftest-scenario.schema.json).
- **Prüfpunkte** (`Atlas.IDE.Base.Foundation.SelfTest`): Ein Modul stellt über seinen Scope eine `IAtlasSelfTestSource` bereit, die lesende Prüfpunkte nennt, etwa `completion.items` (Einträge der Vervollständigung), `hover.text` oder `problems.forFile`. Ein Prüfpunkt liefert einen Text oder eine Liste, verändert nichts und meldet „noch nicht bereit“ (`Ready = False`), statt zu raten. Ohne das Modul `Atlas.IDE.SelfTest` kostet die Anmeldung einen Eintrag in der Registry und sonst nichts; zieht ein Modul sich zurück, fallen seine Prüfpunkte weg.
- **Lesen und Abgleichen** (`Atlas.IDE.SelfTest.Scenarios`, ohne VCL, unter FPC getestet): `Reader` liest die Dateien, `Conditions` gleicht Werte mit Bedingungen ab, `Places` findet die Stelle im Text.

Der Selbsttest wartet nie auf feste Pausen, sondern auf Bedingungen: Ein Schritt `waitFor` und jede Erwartung fragen den Prüfpunkt immer wieder, bis die Bedingung gilt oder die Zeitgrenze erreicht ist.

## Eine Szenariodatei

```json
{
  "$schema": "https://raw.githubusercontent.com/xKnockOut/Atlas-IDE-Expert/main/schemas/selftest-scenario.schema.json",
  "set": "smoke",
  "title": "Rauchtests",
  "project": "..\\Demo\\AtlasDemo.dproj",
  "timeoutMs": 5000,
  "scenarios": [
    {
      "id": "completion.create",
      "title": "Vervollständigung bietet Create an",
      "area": "Completion",
      "file": "Main.pas",
      "place": { "afterText": "TStringList.", "occurrence": 1 },
      "steps": [
        { "key": "Ctrl+Space" },
        { "waitFor": "completion.items", "notEmpty": true }
      ],
      "expect": [
        { "probe": "completion.items", "item": "Create", "maxMs": 1500 }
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

### Prüfpunkte der Module

Prüfpunkte anderer Module sind lesend und ändern nichts (siehe oben). Das Fenster fragt sie über die Registry ab; ein Modul, das fehlt oder sich abgemeldet hat, liefert „nicht bereit“, der Schritt wartet bis zur Zeitgrenze und meldet dann den Prüfpunkt als nicht bereit.
