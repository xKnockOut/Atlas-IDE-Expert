### Behoben
- Projektprüfung: Wird die IDE während der Prüfung geschlossen, landen keine falschen Befunde mehr im Befund-Cache und nach dem Neustart in der Liste
- Projektprüfung: Startet ein Lauf neu, während der vorige noch seinen Stand bildet, nutzt der neue den Befund-Cache wieder
- MCP-Server: `server.statusPort` und `server.statusFile` aus der `atlas.json` gelten; bisher startete die Statusseite nie, und die Statusdatei ließ sich nicht abschalten
- Statusseite: mit Port 80 erreichbar (bisher 403)
- Auflösungsgüte: Beenden des Servers während der Zählung hinterlässt keine falschen Zahlen im Gedächtnis
- Auflösungsgüte: Eine Tipp-Pause zählt nur noch die getippte Unit neu statt aller Units des Projekts
- MCP `get_index_coverage`: Ein Abbruch beendet die Zählung der Auflösung, statt sie bis zum Ende laufen zu lassen
- MCP `get_index_coverage` mit `format: json`: Zähler mit dem Wert 0 fehlen nicht mehr
- Index-Cache: Projekte einer Gruppe mit verschiedenen Defines behalten ihre eigene Fassung gemeinsamer Units; der nächste Start liest sie nicht mehr neu

### Tests
- Tests, die `RandSeed` festsetzen, stellen es danach wieder her; gleichzeitige Testläufe teilen sich so keine Arbeitsordner mehr
