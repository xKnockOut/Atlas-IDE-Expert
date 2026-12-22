### Behoben
- Formatieren mit `.editorconfig`: Ein Abschnitt mit Pfad (`[vendor/**.pas]`) galt für alle Dateien dieser Endung. Er gilt jetzt nur noch für die Dateien unter diesem Pfad, gezählt ab dem Ordner der `.editorconfig`.
- `--format-write`, `--fix` und die schreibenden MCP-Werkzeuge erhalten jetzt Rechte, Schreibschutz und weitere Namen (Hardlinks) der geänderten Dateien. Bisher tat das nur der Server der IDE; eine schreibgeschützte Datei wird nun gemeldet statt überschrieben.
