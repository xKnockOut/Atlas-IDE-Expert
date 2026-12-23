### Behoben
- Korpuslauf: Vorhandene Zeilen in `bewertungen.csv` schreibt der Lauf nie mehr neu, er hängt nur die neue Stichprobe an. Mit Semikolon gespeicherte Bewertungen (Excel mit deutschem Gebietsschema) zählen, weitere Spalten und die Kodierung der Datei bleiben. Lassen sich Zeilen nicht deuten, nennt der Bericht ihre Nummern, und die Datei bleibt unverändert.
- Korpuslauf: Scheitert ein Projekt oder ändert sich die Liste, meldet der Bericht dessen Regeln nicht mehr als weggefallen und beim nächsten Lauf nicht als neu. Verglichen werden nur Projekte, die in beiden Läufen geprüft wurden, die übrigen nennt er; für ein gescheitertes Projekt bleibt der letzte gute Stand in der Ablage.
- `Tools/Get-RuleQuality.ps1` liest auch Bewertungsdateien mit Semikolon.
