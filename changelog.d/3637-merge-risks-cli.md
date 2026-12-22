### Neu
- `AtlasServer --merge-risks [<Ziel>]` meldet auf der Kommandozeile und in der CI dieselben Fehler wie `get_merge_risks`: was erst beim Zusammenführen des Branches mit dem Ziel nicht mehr passt. `--branch` und `--depth` wie beim Werkzeug, `--format text` oder `json`; Exit-Code 1 bei neuen Fehlern oder Textkonflikten, 3, wenn die Prüfung nicht oder nicht für alle Units möglich ist (#3637).

### Geändert
- `get_merge_risks` nimmt ohne `target` den Hauptbranch des Projekts aus `vcs.projects`, sonst wie bisher `origin/HEAD`, `main` oder `master`; findet es kein Ziel, nennt es die versuchten Namen (#3637).
- `get_merge_risks` nennt die Zahl der Units über der Grenze von 200 je Lauf (`omitted`), statt sie still auszulassen, und meldet einen Fehler, wenn eine Unit nicht lesbar ist oder die Suche nach Nutzern scheitert (#3637).

### Behoben
- `get_merge_risks` liest Quelltexte in Windows-1252 und Units mit Umlauten im Dateinamen und löst kurze Unit-Namen mit den Namespaces des Projekts auf (#3637).
- `vcs.projects`: Ein doppelter Trenner im Pfad (`C:\\Kasse`) gilt beim Prüfen der Einstellungen wie im Plugin als derselbe Ordner, die zweite Zuordnung wird gemeldet; Umlaute zählen dabei ohne Groß- und Kleinschreibung (#3637).
