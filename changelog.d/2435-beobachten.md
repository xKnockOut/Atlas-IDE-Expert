### Neu
- Issues beobachten (YouTrack): Knopf „★ Beobachten“ bzw. „★ Beobachtet“ im Issue-Fenster und „Beobachten“ bzw. „Nicht mehr beobachten“ im Kontextmenü von „Meine Issues“ setzen und entfernen den Stern in YouTrack. Der neue Stand gilt gleich in Fenster und Liste; „Aktualisieren“ holt einen Stern, der in YouTrack gesetzt wurde. Wer im Tracker nur lesen darf, sieht beides gesperrt mit Grund. GitHub hat nichts Vergleichbares, dort fehlen Knopf und Menüpunkt (#2435)
- Vorlage „Beobachtet“ für Abfragen von „Meine Issues“ (YouTrack `has: star` bzw. `hat: Stern`) (#2435)

### Geändert
- Was gemeldet wird (`issues.notify.scope`), ist jetzt je Art wählbar: zugewiesen, von mir erstellt, beobachtet, erwähnt, als vier Kontrollkästchen und als Liste (`assigned,created,mentioned`). Die bisherigen Werte `assignedOrCreated` und `watched` gelten weiter (#2435)

### Tests
- DUnitX-Tests für Stern lesen und setzen, Stand nach dem Umschalten gegen ältere und jüngere Abfragen, Sperre ohne Rechte, Menüpunkt und Knopf, Umfang der Meldungen samt früherer Werte, Vorlagen je Sprache (#2435)
