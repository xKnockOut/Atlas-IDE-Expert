### Neu
- Reiter „Verlauf“ im Fenster „Atlas-Issue“: wer wann was am Issue geändert hat, das Neueste oben, je Zeile Zeit, Person und „alt → neu“ mit durchgestrichenem altem Wert, für YouTrack und GitHub. Neben den Feldern stehen Verknüpfungen, Anhänge, Sprints, Titel, Beschreibung und Kommentare darin; „Nur Felder“ blendet alles andere aus, „Ältere …“ lädt weiter zurück. Gefragt wird erst, wenn der Reiter offen ist. Abschaltbar mit `issues.preview.history` (#2451)

### Tests
- DUnitX-Tests für den Verlauf: Seiten von YouTrack und die Timeline von GitHub mit gefälschtem Transport, Texte und Filter der Zeilen, Laden erst beim Anzeigen, Nachladen älterer Einträge, Fehler auf der ersten und einer weiteren Seite, verspätete Antworten, Liste und Umschalter im Reiter (#2451)
