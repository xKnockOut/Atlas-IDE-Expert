### Behoben

- Ereignis-Karte, Atlas-Struktur und Datenbindungsleiste lesen das Formular nur noch nach einer Änderungsmeldung des Designers (oder spätestens nach 5 bzw. 3 s), statt jede Sekunde den ganzen Formulartext zu schreiben bzw. alle 300 ms (Datenbindung: 400 ms, alle geöffneten Formulare) alle Komponenten zu lesen. Bei großen Formularen ruckelt der Designer dadurch nicht mehr, solange die Fenster offen sind.
