### Behoben
- Korpuslauf: Vorhandene Zeilen in `bewertungen.csv` schreibt der Lauf nie mehr neu, er hängt nur die neue Stichprobe an. Mit Semikolon gespeicherte Bewertungen (Excel mit deutschem Gebietsschema) zählen, weitere Spalten und die Kodierung der Datei bleiben. Lassen sich Zeilen nicht deuten, nennt der Bericht ihre Nummern, und die Datei bleibt unverändert.
- `Tools/Get-RuleQuality.ps1` liest auch Bewertungsdateien mit Semikolon.
