### Neu
- `get_affected_tests` nimmt `units` (Unit-Namen oder Pfade) statt `base`: die Testunits, die diese Units direkt oder über `uses` einbinden, über den Uses-Graphen und ohne Versionsverwaltung; neues Format `fpclist` mit Zeilen für `Tools/Linux/FpcTests.txt` (Einträge aus `FpcTestsOffen.txt` und Testunits ohne Eintrag dort als Kommentar). Dasselbe auf der Kommandozeile mit `--affected-tests --units <A,B> --format fpclist` (#4053)
- `Tools/Linux/Tests-For.py <Unit|Bereich|Pfad> … [--direct] [--out <Liste>]`: Testunits aus `FpcTests.txt`, die Units oder einen Abdeckungsbereich (wie `Coverage-Report.py`) einbinden, als Liste für `Test-Fpc.sh`; `Mutate-Fpc.py` braucht damit keine Testliste mehr (#4053)

### Tests
- Python-Tests für `Tests-For.py` mit kleinem Beispielbaum; Tests für Testunits zu Units, das Format `fpclist`, den Adapter und das Werkzeug mit `units` (#4053)
