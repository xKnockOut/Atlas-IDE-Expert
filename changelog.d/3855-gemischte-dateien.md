### Neu
- `check_ci` und `AtlasServer --check-ci` melden auch von Hand gepflegte Dateien, in denen sich nur erzeugte Zahlen geändert haben (Regelzahlen in `README.md`, `README_DE.md` und den Seiten Code-Analyse; JSON-Feld `numbersOnly`). Die Dateien und ihre Kennzeichen stehen im Abschnitt `mixed` von `Tools/CI/generated-files.json`, den auch `Tools/Check-GeneratedUntouched.ps1` liest (#3855).

### Behoben
- `Tools/Check-GeneratedUntouched.ps1` meldete geänderte Regelzahlen in den gemischten Dateien nie, weil beim Vergleich ein Zeilenumbruch am Dateiende fehlte (#3855).

### Tests
- `Atlas.Text.GeneratedFiles.Tests` (Liste lesen, Pfad zuordnen, nur Zahlen geändert) und `Core.CheckCi.Tests` (gemischte Dateien in Text, JSON und Exit-Code) (#3855).
