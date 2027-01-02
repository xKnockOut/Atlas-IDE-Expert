### Behoben
- `--check-ci` und `check_ci` lesen die alten Fassungen geänderter Quelldateien mit einem Aufruf von Git statt mit einem je Datei; große Branches sind dadurch viel schneller vorbereitet (#4322).
- `measure_test_coverage`: Nach einem harten Abbruch sperrt eine wieder vergebene Prozessnummer keine neue Messung mehr (#4322).
