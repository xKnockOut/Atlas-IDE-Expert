### Behoben
- Bau-Zwilling: Ein Testprogramm mit über 64 MB Konsolenausgabe läuft zu Ende und liefert seinen Bericht
- Schaltet die Sicherung den Bau-Zwilling während der Kopie oder der Tests ab, bleibt er danach nicht auf „läuft“ stehen
- Scheitert ein Start des Bau-Zwillings von Hand, weil eine andere IDE dieselbe Kopie baut, holen die Auslöser `commit` und `idle` den Stand nach
- `--check-ci`, `check_ci` und `get_generated_files` vergleichen bei mehreren `Prepare/v*` mit dem nächsten Abzweig statt mit der höchsten Version
- Stückliste: `pkg:julia` mit `uuid` findet Schwachstellen bei OSV.dev; ohne `uuid` und bei `pkg:apk/alpine` steht „nicht geprüft“ statt „keine Treffer“
