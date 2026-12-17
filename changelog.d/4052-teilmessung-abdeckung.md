### Neu
- `Tools/Linux/Measure-Coverage.sh --area <Bereich>` und `--list <Datei>`: Teilmessung der Testabdeckung nur mit den Testunits eines Bereichs (über `Tests-For.py`) bzw. einer Liste, in `Output/Linux64/Coverage-Teil`; die Untergrenze wird nur für die genannten Bereiche geprüft. `--timeout <Dauer>` begrenzt den Lauf unter Callgrind, `--background` startet ihn abgelöst (Protokoll, Prozess und Exit-Code im Ausgabeordner); gleichzeitige Messungen schließen sich über eine Sperrdatei aus. Ohne Schalter misst das Skript wie bisher alles (#4052)
- MCP-Werkzeug `measure_test_coverage` (nur Linux mit FPC und Valgrind): startet die Teilmessung eines Bereichs oder einer Liste von Testunits im Hintergrund mit Zeitgrenze und kehrt sofort zurück; weitere Aufrufe nennen den Stand und nach dem Ende Exit-Code und Abdeckung des Bereichs wie `get_test_coverage`. Kommandozeile im Vordergrund: `AtlasServer --measure-coverage --area <Bereich>` (#4052)
- `Tools/Linux/Check-Coverage.py --area <Bereich>` ohne `--update` prüft nur die genannten Bereiche, etwa nach einer Teilmessung (#4052)

### Tests
- Python-Tests für `Measure-Coverage.sh` mit Attrappen von FPC und Valgrind (Bereich, Liste, Sperre, Zeitgrenze, Hintergrund) und für `Check-Coverage.py --area`; Tests für Start, Stand und Abdeckung der Teilmessung, den Adapter, das Werkzeug und `--measure-coverage` (#4052)
