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
