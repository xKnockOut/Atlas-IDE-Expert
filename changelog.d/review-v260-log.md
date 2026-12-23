### Behoben
- Ereignisprotokoll: Der gewählte Eintrag bleibt gewählt, wenn am Limit vorn alte Einträge wegfallen; bisher war danach ein anderer gewählt, und Kopieren und Springen trafen ihn. Neue Zeilen rollen die Liste nicht mehr zur Auswahl zurück
- Ereignisprotokoll: Lag das Fenster während der Debugsitzung hinter einem anderen Reiter, zeigt es nach dem Wechsel den aktuellen Stand statt des Stands von vorher; auch ein mit dem Desktop wiederhergestelltes Fenster bleibt nicht mehr leer
- Ereignisprotokoll: Beim Tippen im Filterfeld bleiben Schreibmarke und Auswahl stehen, wenn laufend Zeilen dazukommen; bisher sprang die Schreibmarke an den Anfang
- Etiketten der Haltepunkte und Zeiterfassung: Fehlt die Umgebungsvariable `LOCALAPPDATA`, liegen `breakpoint-tags.json` und `time.json` im lokalen Anwendungsdatenordner des Benutzers statt in einem Ordner `Atlas` des Arbeitsverzeichnisses
