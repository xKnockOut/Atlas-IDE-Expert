### Behoben
- `run_tests`, `find_breaking_commit`, `run_corpus` und `--build` warten nicht mehr auf Prozesse, die das gestartete Programm zurückgelassen hat. Hielt etwa ein Testprogramm über ein vergessenes Hilfsprogramm die Ausgabe offen, lief `run_tests` bis zum Zeitlimit und verwarf den fertigen Testbericht. Jetzt endet der Lauf mit dem Programm, alles von ihm Gestartete wird beendet, und seine Ausgabe kommt vollständig an.

### Tests
- Prozessläufer unter Linux und Windows: zurückgelassene, abgekoppelte und ununterbrochen schreibende Kindprozesse, vollständige Ausgabe, Ausnahme beim Lesen.
