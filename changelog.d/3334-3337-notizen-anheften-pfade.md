### Neu
- Notizen neu verankern: „Zeile bestätigen“ nimmt nach „Zeile geändert“ die jetzige Zeile, „An Cursorzeile heften“ setzt eine verwaiste Notiz neu, „Nach … umziehen“ bringt sie in die Datei, in der ihre Methode jetzt steht (Suche über den Atlas-Server). Im Kontextmenü der Notizliste, in der Befehlspalette und im Atlas-Menü (#3334) <!-- whatsnew title="Notizen neu verankern" titleEn="Re-anchor notes" text="Notizen, deren Zeile oder Methode sich geändert hat, lassen sich bestätigen, an die Cursorzeile heften oder in die neue Unit umziehen." textEn="Notes whose line or method changed can be confirmed, pinned to the cursor line or moved to the new unit." setting="Notes" command="Atlas.NoteList" -->

### Geändert
- Notizliste und Tooltip in der Rinne zeigen „Zeile geändert“; die Tooltips von Notizen und Lesezeichen nennen Datei, Zeile und Methode (#3334, #3337)
- Lesezeichen und Notizen in Bibliotheken speichern ihren Pfad mit der Variable, mit der ihr Ordner im Bibliothekspfad der IDE beginnt, etwa `$(DEVLIBS)`; eine unbekannte Variable nennt der Tooltip als Grund für „nicht gefunden“ (#3337)
- Lange Pfade stehen in Notizliste, Lesezeichen-Fenster, Tooltips und „Gehe zu Lesezeichen“ in der Mitte gekürzt, gleichnamige Dateien mit dem Ordner, der sie unterscheidet; das Lesezeichen-Fenster zeigt den Ort des gewählten Eintrags in der Statuszeile (#3337)

### Tests
- DUnitX-Tests für Bestätigen, Heften und Umziehen, die Antwort der Symbolsuche, Texte der Tooltips, Unterscheiden gleichnamiger Dateien und Wurzeln aus dem Bibliothekspfad (#3334, #3337)
