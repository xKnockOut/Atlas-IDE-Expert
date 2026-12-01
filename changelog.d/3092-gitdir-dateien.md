### Geändert

- Die Dateien `atlas-commit-prefix` und `atlas-current-issue.json` im Git-Verzeichnis haben ihr Format jetzt an einer Stelle, die Plugin und Server gemeinsam übersetzen (#3092). Der Server bindet keine Units des Tracker-Moduls mehr ein. `get_current_issue` und `prepare_commit` brechen bei einer Datei, die kein gültiges UTF-8 ist, nicht mehr ab, sondern behandeln sie wie eine fehlende.
