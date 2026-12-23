### Neu
- Issue-Tracker: Für jedes YouTrack-Projekt lässt sich das Versionsfeld wählen (Einstellungen, Seite „Issue-Tracker“, Projekte, Feld „Versionsfeld“; `issues.projects[].versionField`). Leer nimmt Atlas „Fix versions“, sonst das einzige Versionsfeld des Projekts. Grundlage für die Anzeige von Versionen und Meilensteinen (#2453)

### Tests
- DUnitX-Tests für Versionen aus YouTrack und Meilensteine aus GitHub: Versionsfeld wählen und lesen, zählen (offen, erledigt, blockiert) mit übersetzten Feldnamen, abgelehnten Abfragen und Zeitgrenze, Reihenfolge und Balkenbreiten, Befehl zum Verschieben, Markieren als veröffentlicht; Einstellung `versionField` in Schema, Parser und Einstellungsseite (#2453)
