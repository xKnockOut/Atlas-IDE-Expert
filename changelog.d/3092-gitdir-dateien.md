### Geändert

- Die Dateien `atlas-commit-prefix` und `atlas-current-issue.json` im Git-Verzeichnis haben ihr Format jetzt an einer Stelle, die Plugin und Server gemeinsam übersetzen (#3092). Der Server bindet keine Units des Tracker-Moduls mehr ein. Das Plugin liest den Commit-Präfix dabei wie der Server: Ein BOM am Anfang, etwa von einem Editor, gehört nicht mehr zum Präfix.
