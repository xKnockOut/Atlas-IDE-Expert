### Behoben
- `--affected-tests --units` und `get_affected_tests` mit `units`: Units, die ein Testframework einbinden, zählen auch dann als Testunit, wenn ihr Name nicht zu `testUnits.pattern` passt. Vorher meldete der Befehl dort „keine Testunit“.
- Die Regeln zu Stückliste und Schwachstellen bilden die Stückliste eines Programms je Prüfung nur noch einmal statt je Regel.
