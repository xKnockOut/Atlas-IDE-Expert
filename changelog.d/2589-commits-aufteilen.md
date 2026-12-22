### Experimentell
- `suggest_commit_message` mit `split: true`: Vorschlag, die nicht übertragenen Änderungen auf mehrere Commits aufzuteilen, ohne etwas zu übernehmen – Umbenennungen über Dateien, gekoppelte Änderungen samt Tests der geänderten Unit, Doku und Changelog, reine Formatierung; je Commit Grund, Blöcke und Nachricht (Teil von #2589)

### Tests
- Gruppierung (Umbenennung über Dateien, einzelne Ersetzung, nur Leerraum, Test zur Unit, Block in zwei Symbolen, Changelog), Nachricht auf dem Stand nach den Commits davor, Text des Vorschlags, Aufteilen mit echtem git und das Argument `split` (#2589)
