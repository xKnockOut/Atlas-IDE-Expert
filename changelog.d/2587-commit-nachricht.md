### Neu
- MCP-Werkzeug `suggest_commit_message` schlägt ohne KI eine Commit-Nachricht aus den nicht übertragenen Änderungen laut Git oder SVN vor: erste Zeile der übergebene Titel (etwa des aktuellen Issues), darunter je Unit die neuen, geänderten und entfernten Klassen, Methoden und Routinen (Felder und Konstanten gezählt; Leerzeilen, Kommentare und Einrückung zählen nicht; `.dfm`/`.fmx` als Formularklasse), dazu eigene Zeilen für neue Einstellungen, neue Tests und Changelog-Fragmente. Gelöschte Dateien zählen als entfernte Units, umbenannte nennen den alten Namen (#2587).
- „Commit-Nachricht vorschlagen“ in Atlas-Menü und Befehlspalette: derselbe Vorschlag für das aktive Projekt, erste Zeile mit Präfix und Titel des aktuellen Issues. Er kommt in den offenen Commit-Dialog der IDE, wenn dessen Feld leer ist oder nur das Präfix enthält, sonst in die Zwischenablage; mit `vcs.commitMessage.fillDialog` (ab Werk aus) füllt Atlas das Feld schon beim Öffnen (#2587).
- „Commit-Nachricht mit KI-Assistent verfeinern …“ schickt den Vorschlag erst auf Klick an den eingerichteten KI-Anbieter und ersetzt ihn erst mit „Übernehmen“; passt eine geänderte Datei zu `assistants.exclude`, geht nichts hinaus (#2587).

### Behoben
- Hotspots blieben mit SVN immer leer: Atlas fand in der Ausgabe von `svn log` keine geänderten Dateien, weil svn nach dem Elementnamen eine neue Zeile beginnt (#2587).
