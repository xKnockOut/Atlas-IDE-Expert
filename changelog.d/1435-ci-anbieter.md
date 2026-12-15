### Experimentell
- Testergebnisse: CI-Anbieter GitHub Actions (letzter abgeschlossener Workflow-Lauf, Ergebnis aus `conclusion`, ohne Testbericht), GitLab CI (letzte Pipeline mit `test_report`, auch selbst gehostet) und TeamCity (letzter Build der Konfiguration mit `testOccurrences` und den Namen der Fehlschläge); Bezeichnung des Anbieters in der Kachel. In `.atlas` noch nicht wählbar (#1435)

### Tests
- DUnitX-Tests mit festen Antworten je Anbieter (Erfolg, Fehlschlag, laufend, nicht gefunden, ungültige Antwort, Netzfehler) und für die gemeinsamen Bausteine der CI-Anbieter (#1435)
