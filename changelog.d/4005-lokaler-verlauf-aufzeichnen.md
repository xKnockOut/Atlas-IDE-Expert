### Neu
- Versionsverwaltung: Der lokale Verlauf hält jeden in der IDE gespeicherten Stand auf diesem Rechner fest, unabhängig von Git und SVN, dazu den Stand vor der ersten Änderung einer Datei. Marken entstehen nach einem Build und einem Testlauf, vor Umbauten durch Atlas und vor `git pull`, `checkout`, `merge`, `stash` und `svn update`, `switch`, `merge` über Atlas; „Marke setzen …“ in der Befehlspalette und im Atlas-Menü setzt eine eigene. Festgehalten wird im Hintergrund, auch ungespeicherte Änderungen gehören zu einer Marke. Einstellungen auf der Seite „Versionsverwaltung“: `vcs.localHistory` (Vorgabe an), Tage (`vcs.localHistory.days`, 7), Platz je Ordner (`vcs.localHistory.maxMB`, 500) und auszulassende Dateien (`vcs.localHistory.exclude`) (#4005).

### Tests
- DUnitX-Tests für Aufzeichner, Warteschlange, Marken, erkannte Befehle, Ordner, Ereignisse und Einstellungen des lokalen Verlaufs (#4005).
