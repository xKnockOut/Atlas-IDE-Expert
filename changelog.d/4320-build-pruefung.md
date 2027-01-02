### Behoben
- Prüfung vor dem Compile: Fehlende Begleitänderungen haben ein eigenes Zeitlimit von 3 s je Build bzw. Gruppenlauf statt nur der Restzeit von `build.gateTimeoutMs`; in großen Arbeitskopien fiel die Prüfung sonst aus (#4320).
- Prüfung vor dem Compile: Im Editor geänderte, noch nicht gespeicherte Dateien zählen bei den Begleitänderungen mit (#4320).
- Prüfung vor dem Compile: Der Hinweis, dass Begleitänderungen nicht geprüft wurden, erscheint ohne Antwort des Servers nur noch bei Projekten, die Regeln in `coChange` haben (#4320).
- Release-Wächter und Abschnitt „Build-Ereignisse“: Die Optionen `ignore`, `cases` und `configurations` der Prüfregel `release-build-events` aus `atlas.json` gelten jetzt auch dort (#4320).
