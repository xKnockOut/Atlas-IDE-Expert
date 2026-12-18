### Neu
- Tracker, Vorbereitung für „Meine Issues · Alle zusammen“ (#2645): Kern ohne IDE, der die Issues mehrerer Tracker-Verbindungen zu einer Liste zusammenführt – mit Quelle (Name bzw. Kürzel der Verbindung, Projekt der Zeile für „Beginnen“ und Vorschau), ohne Dubletten (dasselbe Tracker-Projekt über zwei Verbindungen), gemeinsamer Sortierung nach „zuletzt geändert“, Zustand (offen vor erledigt) oder Quelle und den Filtern offen, mir zugewiesen und Label; eine nicht erreichbare Verbindung wird eine Hinweiszeile, die übrigen bleiben. Die Liste von GitHub und YouTrack liest dafür „zuletzt geändert“ mit (`updated_at` bzw. Feld `updated`). Die Ansicht in der IDE folgt.

### Tests
- DUnitX-Tests für Zusammenführen, Sortieren, Dubletten, Filter und Hinweise fehlgeschlagener Verbindungen mit gefälschten Anbieter-Ergebnissen ohne Netz; „zuletzt geändert“ in den Listen von GitHub und YouTrack (#2645)
