### Neu
- Sichtbarkeit von Kommentaren (YouTrack): Ein Kommentar, den nicht alle sehen, trägt im Issue-Fenster ein Schloss, die Namen der Gruppen bzw. Benutzer und einen farbigen Rand. Beim Schreiben wählt eine Klappliste „Für alle“ oder eine Gruppe, am Kommentarfeld des Issue-Fensters, in „Beenden …“, „Prüfen …“, „Mit Kommentar …“ in der Statusleiste, beim Verschieben im Board und bei „An Issue anhängen …“. Die Wahl gilt, bis das Fenster geschlossen wird. Gibt es die Gruppe nicht mehr, sendet Atlas nichts und sagt es, statt den Kommentar für alle zu zeigen. GitHub kennt keine Sichtbarkeit, dort fehlt die Liste (#2436)
- Vorgabe der Sichtbarkeit je Tracker-Projekt (`issues.projects`, Feld `commentVisibility`) (#2436)

### Tests
- DUnitX-Tests für Lesen (ohne, Gruppe, Benutzer, beides), JSON beim Schreiben, fehlende oder verborgene Gruppen, Vorgabe je Projekt, Auswahl samt Gruppen im Hintergrund, Klappliste, Schloss und Gruppe im Issue-Fenster (#2436)
