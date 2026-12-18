### Geändert
- Lesezeichen in den Quellen von Delphi oder unter einem anderen Ordner der IDE speichern ihren Pfad mit `$(BDS)`, `$(BDSCOMMONDIR)` bzw. `$(BDSUSERDIR)` davor statt relativ über viele `../`; sie gelten so nach einem Delphi-Update und bei Kollegen mit anderem Installationsort. Dateien im Projektordner bleiben relativ, gespeicherte Lesezeichen lesen sich unverändert, eine unbekannte Variable macht ein Lesezeichen nur „nicht gefunden“ (#3337)
- Die Willkommensseite kürzt lange Projektpfade mit der gemeinsamen Routine `Atlas.Text.PortablePaths`: Laufwerk und erster Ordner vorn, so viele Ordner vor dem Dateinamen wie passen (#3337)

### Tests
- DUnitX-Tests für Einsetzen und Auflösen der Variablen (längste Wurzel, Groß- und Kleinschreibung, `/` und `\`), für das Kürzen (kurze Pfade, sehr lange Dateinamen, UNC- und POSIX-Pfade) und für Lesezeichen mit `$(BDS)`, alten absoluten Pfaden und unbekannter Variable (#3337)
