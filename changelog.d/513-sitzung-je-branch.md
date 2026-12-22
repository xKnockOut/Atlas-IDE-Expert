### Neu
- Versionsverwaltung: Atlas merkt sich je Projektgruppe und Branch die offenen Dateien mit Reihenfolge, Cursor, sichtbarer Stelle und eingeklappten Bereichen. Nach einem Wechsel des Branchs, unter Git und mit `svn switch`, bietet ein Hinweis an, sie wiederherzustellen; auf Wunsch geschieht das ohne Frage. Das gilt auch, wenn die Projektgruppe beim Öffnen auf einem anderen Branch steht als zuletzt. Dateien, die es im neuen Branch nicht gibt, überspringt Atlas und nennt ihre Zahl. „Sitzung des Branchs speichern“ und „Sitzung des Branchs wiederherstellen“ stehen in der Befehlspalette und im Atlas-Menü. Einstellung `vcs.sessionPerBranch` auf der Seite „Allgemein“: fragen (Vorgabe), automatisch oder aus (#513).

### Tests
- DUnitX-Tests für Ablauf, Plan, Ablage, Beobachtung des Branchs, eingeklappte Bereiche, gespeicherte Dateien und Hinweis der Sitzung je Branch (#513).
