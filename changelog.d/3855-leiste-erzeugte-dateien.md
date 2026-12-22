### Neu
- Leiste über erzeugten Dateien im Editor: Steht die Datei in `Tools/CI/generated-files.json` ihres Repositorys, nennt die Leiste das erzeugende Skript und bietet „Befehl kopieren“, „Änderungen verwerfen“ (lädt nach einer Rückfrage den Stand des Hauptbranches in den Editor, Strg+Z nimmt es zurück) und „Quelle öffnen“. Abschaltbar mit `vcs.generatedFiles` (Optionen, Seite Versionsverwaltung; Vorgabe an) (#3855).

### Tests
- `Atlas.Plugin.Editor.GeneratedNotice.Tests` (Datei finden, Befehl, Zurücksetzen), `Atlas.Plugin.Editor.NoticeBar.Tests` (Lage, Treffer, Tooltips) und unter Windows `Atlas.Vcl.Controls.NoticeBar.Tests` (#3855).
