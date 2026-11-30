### Behoben

- Schnellbefehle wie `/sortuses` gingen nach Enter oft verloren: Änderte sich der Text, bevor die Antwort des Servers kam (etwa durch die Einrückung der neuen Zeile), verwarf Atlas sie still und fragte an derselben Stelle nicht mehr. Jetzt fragt Atlas mit dem neuen Stand erneut, holt einen Auslöser während einer laufenden Anfrage nach und meldet eine ausbleibende Antwort im Meldungsfenster; Enter hinter dem Befehl versucht es dann wieder.
