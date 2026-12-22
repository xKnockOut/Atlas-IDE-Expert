### Neu
- Unterschiede nach Struktur (#3954): Der Betrachter „Atlas (Struktur)“ steht im Verlauf der IDE zur Auswahl und zeigt im andockbaren Fenster „Atlas-Strukturvergleich“ je Klasse und Methode, was geändert, neu, entfernt, verschoben oder nur umbenannt ist, darunter den Zeilenunterschied nur des gewählten Elements. „Verschoben nach …“ nennt er beim Vergleich der Arbeitskopie mit HEAD bzw. BASE. Bei einem Syntaxfehler zeigt er den Zeilenvergleich. Abschaltbar mit `vcs.structureView` (Seite Versionsverwaltung).

### Tests
- DUnitX-Tests für den Serverbefehl `atlas.server.compareUnits`, Ansichtslogik, Texte, Fenster, die Units derselben Änderung und die Anmeldung des Betrachters, dazu ein Benchmark mit einer Unit von 10 000 Zeilen (#3954).
