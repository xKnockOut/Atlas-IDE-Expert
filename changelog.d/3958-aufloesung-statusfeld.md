### Neu
- Statusfeld zeigt „Auflösung: 96 % der Verwendungen eindeutig“, solange der Index nicht jede Verwendung im Projekt eindeutig auflöst; ein Klick öffnet den Bericht je Unit mit den häufigsten Gründen im Editor (`atlas.server.indexCoverage` mit `section=resolution`, abschaltbar mit `index.coverage`) (#3958)

### Geändert
- Auflösungsgüte im Status des Servers: gezählt werden nur noch geänderte Units und solche, deren eingebundene Units sich geändert haben; das Ergebnis je Unit liegt neben dem Index-Cache und gilt auch nach einem Neustart (#3958)

### Tests
- Gedächtnis der Auflösungszählung (Laden, Schreiben, fremdes Format, Schlüssel, Aufräumen), Bericht nach Stand, Zählung nur geänderter Units, Statuszeile nur bei Bedarf und Klick auf den Bericht (#3958)
