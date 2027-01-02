### Geändert
- MCP (`get_current_issue`) und KI-Zusammenfassung: Kommentare, die nicht alle sehen dürfen, tragen jetzt die Angabe, für wen sie sichtbar sind
### Behoben
- Feldleiste: Ohne das Recht zum Kommentieren bietet ein Übergang „Mit Kommentar …“ nicht mehr an
- Statusfeld (GitHub): Mit `issues.github.stateTarget` = „project“ zeigt das Menü die Werte des Projekts und schreibt den Zustand dorthin statt als Label
- GitHub: Übergeht der Server Labels oder Zuständige wegen fehlender Rechte still, meldet Atlas das statt eines Erfolgs
- „Meine Issues“: Eine Erwähnung bekommt ihren Punkt auch, wenn mehr als zehn neuere Meldungen eingegangen sind
- „Meine Issues“: „Nach Stimmen sortieren“ an- und abzuwählen verwirft die für „Alle zusammen“ gewählte Sortierung nicht mehr
- „Issue anlegen“: Das Mausrad rollt die Beschreibung, solange die Schreibmarke darin steht, statt des Dialogs
