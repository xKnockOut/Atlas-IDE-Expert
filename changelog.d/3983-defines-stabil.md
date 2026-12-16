### Behoben
- Symbolindex: Gehört eine Unit zu mehreren Projekten der Gruppe mit verschiedenen Defines (z. B. WIN32 und WIN64), lieferte der Index je nach Reihenfolge der Aufbauten mal die eine, mal die andere Fassung; jetzt gilt immer die mit dem kleinsten Defines-Schlüssel, `{$IFDEF}`-Zweige und Befunde hängen nicht mehr von der Reihenfolge ab (#3983)
