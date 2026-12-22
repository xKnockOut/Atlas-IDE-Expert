### Neu
- Nach einem Punkt bietet die Vervollständigung auch Mitglieder von Class und Record Helpern an, deren Unit nur im leichten Namensindex der Bibliothek steht, für den Typ und seine Vorfahren und mit automatischem `uses`-Eintrag (#4020)
- `get_index_coverage` und „Ganze Liste“ in der Einrichtung nennen den leichten Namensindex der Bibliothek als eigene Stufe: aus, noch nicht aufgebaut oder Zahl der Units und Namen (#4020)

### Geändert
- Namensindex der Bibliothek: Bedingte Zweige gelten nach den Symbolen von Plattform und Delphi-Version des Projekts samt eingebundenen `{$I}`-Dateien, nicht mehr immer der erste. Namen, die es nur unter einer anderen Plattform gibt, erscheinen nicht mehr als Vorschlag; der Cache liegt deshalb je Delphi-Version und Plattform, auch Win64 und Win64x getrennt (#4020)

### Behoben
- „Index löschen“ und `--clear-cache` entfernen auch den Namensindex der Bibliothek; er wird danach neu gelesen, auch wenn gerade ein Aufbau läuft (#4020)
- Namensindex der Bibliothek: Eine generische Methode mit der Einschränkung `record` und ein Mitglied namens `Helper` lassen keine folgenden Namen der Unit mehr weg (#4020)

### Tests
- DUnitX-Tests für bedingte Zweige (Symbole, verschachtelt, unbekannte Bedingung, Include-Datei), Helfer mit Zieltyp und Mitgliedern, den Cache je Plattform, den Wechsel der Plattform, Helfer der Bibliothek in der Vervollständigung, das Löschen des Namensindex und seinen Stand im Bericht (#4020)
