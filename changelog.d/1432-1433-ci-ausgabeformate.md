### Neu
- Linter: `--format github` schreibt je Befund einen Workflow-Befehl (`::error`, `::warning`, `::notice`) als Anmerkung an der Zeile im Pull Request; mit gesetztem `GITHUB_STEP_SUMMARY` hängt der Lauf eine Zusammenfassung an (Anzahl je Regel und Schweregrad, die ersten 100 Befunde mit Link). Beispiel `docs/Beispiele/github-action-annotations.yml` (#1432)
- Linter: `--format gitlab` (GitLab Code Quality mit stabilem Fingerabdruck wie `atlasBaseline/v1`), `--format checkstyle` (Checkstyle-XML) und `--format junit` (JUnit-XML, je Regel eine Testsuite); Beispiele für GitLab, Jenkins (SARIF mit Warnings NG) und Azure Pipelines unter `docs/Beispiele` (#1433)

### Tests
- DUnitX-Tests für Kodierung, Schweregrade, Pfade und Zusammenfassung von `--format github` (#1432) sowie für `gitlab`, `checkstyle` und `junit` (#1433)
