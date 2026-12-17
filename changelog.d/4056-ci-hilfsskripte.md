### Neu
- CI-Hilfsskripte (#4056): `Tools/CI/Get-CiFailures.py` fasst die roten CI-Läufe eines Pull Requests oder Commits zusammen (`::error`-Meldungen, gescheiterte Tests, Meldungen der Duplikatprüfung mit Fundstellen, letzte Ausgabe) und kennzeichnet Sammeljobs wie `bauen` und `check` als Folgefehler; `Tools/CI/Get-CoverageRun.py` liest aus dem Job-Log des Nachtlaufs `coverage.yml` die Bereiche unter ihrer Untergrenze; `Tools/CI/Merge-WhenGreen.py` prüft Check-Runs und `mergeable_state` und mergt nur mit `--merge` per Squash mit festem Commit. Ablauf „Mergen, wenn grün“ in `docs/Zusammenfuehren.md`.
### Tests
- Tests der drei Skripte mit aufgezeichneten API-Antworten, ohne Netz (#4056).
