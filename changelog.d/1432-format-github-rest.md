### Behoben
- Linter: Die Links der GitHub-Zusammenfassung (`--format github`, `$GITHUB_STEP_SUMMARY`) kodieren den Pfad (Leerzeichen, Klammern) und fehlen bei Dateien außerhalb von `--source-root`, statt ins Leere zu zeigen (#1432)

### Tests
- DUnitX-Test: Die GitHub-Zusammenfassung entsteht nur mit gesetztem `GITHUB_STEP_SUMMARY`, Links nur mit `GITHUB_SERVER_URL`, `GITHUB_REPOSITORY` und `GITHUB_SHA` (#1432)
