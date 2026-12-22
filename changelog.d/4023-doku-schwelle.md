### Neu
- Doku-Abdeckung: `AtlasServer --doc-coverage` nimmt `--doc-limit <Zahl>` für die Zahl der Lücken im Bericht (Vorgabe 20, `0` nennt alle, #4023)

### Geändert
- XMLDoc-Abdeckung bei 100 % gehalten (#4023): Die letzten sechs Lücken in Packages, Application und Setup sind geschlossen; der Linux-Lauf der CI prüft mit `Tools/Linux/Check-DocCoverage.sh` jedes Mitglied im interface-Teil und jede Unit und nennt jede Lücke mit Datei, Zeile und Name

### Tests
- `--doc-limit` (Vorgabe, alle, Grenze, ungültige Werte) und `Check-DocCoverage.sh` mit falschem Server (#4023)
