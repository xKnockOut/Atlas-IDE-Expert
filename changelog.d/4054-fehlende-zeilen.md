### Neu
- `get_test_coverage` und `AtlasServer --coverage <Ausgabeordner> [--area <Bereich>] [--unit <Unit>]`: Testabdeckung aus einem Bericht von `Tools/Linux/Measure-Coverage.sh` – je Bereich gemessen, Untergrenze aus `CoverageBaseline.json` und Abstand, die Units eines Bereichs (schwächste zuerst) und die fehlenden Zeilen einer Unit je Routine; ohne Bericht ein Hinweis, wie er entsteht (#4054)
- `Tools/Linux/Coverage-Report.py` legt die Zeilen je Unit dauerhaft in `coverage-lines.json` ab; `--missing <Unit|Bereich>` nennt die nicht ausgeführten Zeilen als Spannen, mit `--source` samt Quelltext, mit `--format json` als Daten (#4054)
- `Tools/Linux/Check-Coverage.py --update --area <Bereich>` hebt nur die genannten Bereiche an, nie senken; alle anderen Einträge bleiben Byte für Byte (#4054)

### Tests
- Python-Tests für `--missing`, `coverage-lines.json` und `--update --area`; FPC-Tests für Bereiche, Units, Routinen, `get_test_coverage` und `--coverage` (#4054)
