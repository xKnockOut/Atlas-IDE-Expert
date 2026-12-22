### Neu
- `AtlasServer --merge-risks [<Ziel>]` meldet auf der Kommandozeile und in der CI dieselben Fehler wie `get_merge_risks`: was erst beim Zusammenführen des Branches mit dem Ziel nicht mehr passt. `--branch` und `--depth` wie beim Werkzeug, `--format text` oder `json`; Exit-Code 1 bei neuen Fehlern oder Textkonflikten, 3, wenn die Prüfung nicht möglich ist (#3637).

### Geändert
- `get_merge_risks` nimmt ohne `target` den Hauptbranch des Projekts aus `vcs.projects`, sonst wie bisher `origin/HEAD`, `main` oder `master`; findet es kein Ziel, nennt es die versuchten Namen (#3637).

### Behoben
- `vcs.projects`: Ein doppelter Trenner im Pfad (`C:\\Kasse`) gilt beim Prüfen der Einstellungen wie im Plugin als derselbe Ordner, die zweite Zuordnung wird gemeldet (#3637).
