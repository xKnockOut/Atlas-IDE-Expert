### Neu
- `search_history`: `firstParent` sucht nur in der ersten Elternlinie, ein Merge zählt dann mit seinem Unterschied zum Hauptzweig („seit welchem Pull Request“) (#2289)

### Geändert
- `search_history` sucht in Stücken und gibt am Zeitlimit, an `limit` und nach einem Abbruch das bisherige Ergebnis mit der Zahl der geprüften Commits statt eines Fehlers; ein flacher Klon wird genannt (#2289)

### Behoben
- Verlauf und Hotspots: Ausgaben von `git` mit Zeilen aus ANSI-Units brachen in Delphi mit einer Kodierungsausnahme ab; solche Zeilen werden jetzt als Windows-1252 gelesen (#2289)

### Tests
- Suche im Verlauf: Stücke, Grenzen, Fortsetzen ohne Lücke, Abbruch, flacher Klon und erste Elternlinie mit echtem git, gemischte Kodierungen (#2289)
