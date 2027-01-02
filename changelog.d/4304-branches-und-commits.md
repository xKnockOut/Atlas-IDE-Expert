### Behoben
- Branch-Übersicht (#4304): Ein Branch, dessen Commits sich gegenseitig aufheben (Commit und sein Revert), gilt nicht mehr als „gleichwertig enthalten“ und steht nicht mehr unter „Gemergte löschen“.
- Branch-Übersicht (#4304): Heißt der Hauptbranch weder `main` noch `master`, nimmt Atlas den Standardbranch des Servers. Ist auch der unbekannt, bittet die Statuszeile darum, eine Basis zu wählen.
- Issue-Fenster (#4304): Wer den Branch im Reiter „Entwicklung“ wechselt, wird wie in der Branch-Übersicht auf ungespeicherte Dateien hingewiesen.
- Commit-Nachricht (#4304): Ein in SVN nur verschobener Ordner steht als eigene Zeile im Vorschlag.
- Commits aufteilen (#4304): Abhängigkeiten über Bezeichner mit Umlauten werden erkannt.
