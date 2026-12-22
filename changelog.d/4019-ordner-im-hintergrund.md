### Geändert
- uses-Vervollständigung: Die Ordner der Projekt-, Such-, Bibliotheks- und Browsing-Pfade liest der Server im Hintergrund, schon nach dem Aufbau des Index. Ein Netzlaufwerk, das langsam oder gar nicht antwortet, hält weder die Vervollständigung (höchstens 200 ms beim ersten Mal, bis dahin nur die Units aus dem Index) noch die Unit-Suche von `uses-unit-not-found` in anderen Ordnern auf. Im Protokoll steht je Projekt `index stage=unitFiles units=… ms=…` (#4019)
- Namensindex der Bibliothek: Der Aufbau beginnt gleich nach dem Index statt erst mit der ersten Vervollständigung (#4020)

### Tests
- DUnitX-Tests für das Lesen des Unit-Dateikatalogs im Hintergrund (langsames Laufwerk, Abbruch, Fehler, einmal gelesen), Ordnerlisten ohne gegenseitiges Warten und den Aufbau des Namensindex nach dem Index (#4019, #4020)
