### Neu
- `check_ci` und `AtlasServer --check-ci` melden geänderte erzeugte Dateien samt erzeugendem Skript (Liste `Tools/CI/generated-files.json`, dieselbe wie `Tools/Check-GeneratedUntouched.ps1` und `get_generated_files`); Exit-Code 1, weil die CI daran scheitert (#3855).

### Tests
- `Core.CheckCi.Tests` und `Core.CheckCi.Plan.Tests`: geänderte erzeugte Dateien in Text, JSON und Exit-Code, Lesen und Abgleich der Liste, Liste im Repository gültig (#3855).
