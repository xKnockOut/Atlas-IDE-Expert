### Neu
- Stimmen und Reaktionen im Fenster „Atlas-Issue“, für YouTrack und GitHub: im Kopf die Zahl der Stimmen, unter jedem Kommentar die Reaktionen mit Anzahl und den Personen im Tooltip. Ein Klick stimmt ab bzw. reagiert, ein zweiter nimmt es zurück, „＋“ öffnet die Auswahl. Lehnt der Tracker ab, gilt wieder der alte Stand, und der Grund steht in der Fehlerzeile. Ohne Token oder ohne das Recht zu kommentieren ist das Reagieren gesperrt und nennt den Grund. Abschaltbar mit `issues.reactions` (#2457)
- „Meine Issues“ zeigt die Stimmen je Zeile und sortiert mit „Nach Stimmen sortieren“ im Kontextmenü danach, auch bei „Alle zusammen“; nach dem Abstimmen im Fenster „Atlas-Issue“ steht dort gleich die neue Zahl (#2457)

### Tests
- DUnitX-Tests für Stimmen und Reaktionen: Lesen und Schreiben bei YouTrack und GitHub mit gefälschtem Transport, eigene Stimme, eigenes Issue und Duplikat, sofort gezeigter Klick, Ablehnung, fehlende Antwort und Wechsel des Issues, Sperren mangels Token und Recht, Abzeichen und Auswahl im Fenster, Sortierung in „Meine Issues“, Ablauf in der Vorschau vom Laden bis zum Neulesen (#2457)
