### Behoben
- `get_ide_context` liefert nach dem Überschreiben einer Auswahl den neuen Text, auch wenn er gleich lang ist
- Refactorings und MCP-Werkzeuge melden auf Englisch keine deutschen Wörter mehr, die Dauer der Pfadsuche steht dort mit Punkt
- `set_breakpoint` ohne Datei nennt in der Meldung das richtige Werkzeug
- Die Statusdatei nennt bei `--format-write` zusammen mit weiteren Prüfungen den Befehl, der läuft
- Kann der lokale HTTP-Server unter Windows keinen Socket anlegen oder verbinden, nennt die Meldung den richtigen Fehlercode
