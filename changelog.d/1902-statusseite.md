### Neu
- Statusseite aller laufenden Atlas-Server im Browser, auch ohne Bildschirm und unter Linux: `AtlasServer --status-port <Port>` bzw. Einstellung `server.statusPort` (Vorgabe 0 = aus) zeigt unter `http://127.0.0.1:<Port>/` Zahl der Server, Speicher gesamt und je Server Art, Ziel, Zustand und Stand; die Seite lädt sich selbst neu, die Daten gibt es auch als `/status.json`. Nur an 127.0.0.1 gebunden, nur lesend, deutsch oder englisch nach `--locale`; ein belegter Port wird klar gemeldet (#1902)

### Tests
- Tests für Seite und JSON der Statusseite, Sprache, Maskierung, veraltete Statusdateien, `--status-port`, Seite über einen echten Socket an 127.0.0.1 und belegten Port (#1902)
