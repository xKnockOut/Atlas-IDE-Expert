### Neu
- Action `atlas-review`: prüft im Pull Request die geänderten Zeilen und legt neue Befunde (gegen die Baseline) als Review-Kommentare an diese Zeilen, über die REST-API und ohne Code Scanning (kein GitHub Advanced Security nötig); bereits kommentierte Befunde kommen nicht doppelt, ohne Schreibrecht nur eine Warnung, Zusammenfassung im Job. Beispiel `docs/Beispiele/github-action-review.yml` (#107)

### Tests
- Python-Tests für Diff-Zeilen, neue Treffer gegen die Baseline, Auswahl der Kommentare, Fehlerfälle der API und Exit-Code der Action `atlas-review`; Selbsttest-Workflow `atlas-review-test.yml` (#107)
