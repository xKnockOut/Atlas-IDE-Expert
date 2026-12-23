### Behoben
- `--rule-gaps` nannte Meldungen in Dateien, die der Lauf gar nicht prüft, als Regellücken: fremde Dateien, Dateien unter `exclude` und nicht lesbare. Sie zählen nicht mehr als Lücke, ihre Zahl steht auf stderr (#3933).
- `--rule-gaps` meldete bei leerer oder nicht erkannter Compilerausgabe, zu jeder Meldung gebe es einen Befund. Jetzt steht dort, dass nichts verglichen ist (#3933).
- `--rule-gaps` erkennt Dateien aus einem Bau auf einem anderen Rechner am Dateinamen, wenn er im Ziel nur einmal vorkommt (#3933).
