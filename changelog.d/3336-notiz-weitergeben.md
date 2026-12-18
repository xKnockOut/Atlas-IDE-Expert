### Neu
- Kern für das Weitergeben persönlicher Notizen (#3336, Teil 1): `Atlas.Text.Notes.Handoff` macht aus einer Notiz einen TODO-Kommentar im Stil der Datei (`// TODO: `, `// TODO ` oder `{ TODO : … }`), eingerückt wie die Zeile der Notiz, mehrzeilig als mehrere Kommentarzeilen und in mehrzeiligen Kommentaren über deren Anfang, außerdem einen Issue-Entwurf (Titel aus der ersten Zeile, Text, Stelle, Branch und Commit) und einen Kommentarentwurf an ein Issue (Text und Stelle `Datei:Zeile` mit Methode). Die Befehle an der Notiz in der IDE folgen.

### Tests
- DUnitX-Tests für TODO-Text (ein- und mehrzeilig, Einrückung, Form nach der Datei, über Blockkommentaren), Stelle, Issue- und Kommentarentwurf deutsch und englisch (#3336)
