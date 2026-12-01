### Neu

- Einrückung beim Tippen: Neue Einstellung `smartIndent.afterThenDo` (Seite Eingabehilfen) für die Zeile nach Enter hinter `then`, `else` und `do`: `indent` (eine Ebene tiefer), `keep` (Spalte von `if`, `else` bzw. `for`/`while`/`with`) oder `auto` (Vorgabe, wie die Datei es meist hält: überwiegt `begin` auf der Spalte der Anweisung, bleibt die Schreibmarke dort) (#3317, #3320).

### Geändert

- Einrückung beim Tippen: Nach einer unfertigen Bedingung (`if () then`, `while do`) rückt Atlas nicht mehr ein (#3328).
