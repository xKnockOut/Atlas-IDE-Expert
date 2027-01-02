### Behoben
- Änderungen prüfen (#4346): Ein Projektwechsel in derselben Arbeitskopie beendet die Prüfung nicht mehr still, und eine neue Prüfung verwirft ihr eigenes Ergebnis nicht mehr als veraltet.
- Änderungen prüfen (#4346): Lässt sich der letzte Stand einer Datei nicht lesen, meldet die Prüfung den Fehler, statt alle alten Befunde zu zeigen oder die Datei auszulassen.
- Änderungen prüfen (#4346): Ein abgebrochener Lauf wird im Server sofort freigegeben.
- Lokaler Verlauf (#4346): Kann die Marke „vor Rücknahme“ den jetzigen Inhalt einer Datei nicht festhalten, nimmt Atlas nichts zurück und nennt die Datei.
- Lokaler Verlauf (#4346): Ein gespeicherter Stand, der sich nicht festhalten ließ, wird im nächsten Takt erneut aufgezeichnet; ein beschädigter Index wird nicht mehr jede Sekunde gelesen.
- Lokaler Verlauf (#4346): Auch die Wahl einer Datei hält den gezeigten Stand fest.
- Lokaler Verlauf (#4346): Steckt unter demselben Laufwerksbuchstaben gerade ein anderer Datenträger, gilt das Projekt nicht mehr als gelöscht.
