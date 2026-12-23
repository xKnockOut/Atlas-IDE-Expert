### Geändert
- `--check` endet mit Exit-Code 3, wenn eine Datei nicht lesbar war, auch ohne Treffer oder mit `--metrics` und `--todos`. Bisher stand sie nur auf stderr, und der Lauf galt mit 0 als vollständig. `--format json` nennt sie mit `error`.

### Behoben
- Formatieren mit `.editorconfig`: Ein Abschnitt mit Pfad (`[vendor/**.pas]`) galt für alle Dateien dieser Endung. Er gilt jetzt nur noch für die Dateien unter diesem Pfad, gezählt ab dem Ordner der `.editorconfig`.
- `--format-write`, `--fix` und die schreibenden MCP-Werkzeuge erhalten jetzt Rechte, Schreibschutz und weitere Namen (Hardlinks) der geänderten Dateien. Bisher tat das nur der Server der IDE; eine schreibgeschützte Datei wird nun gemeldet statt überschrieben.
