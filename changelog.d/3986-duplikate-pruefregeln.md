### Geändert
- Strukturgleiche Kopien in den Prüfregeln zusammengelegt (#3986): Dateiname aus `{$R …}` für Formulardateien und Palettensymbole über `TResourceNames.DirectiveFile`, „Anweisung allein auf ihren Zeilen“ für die Korrekturen von Besitz-, Datenmengen- und Ausnahmeregeln in `Rules.Builtin.Fixes.Shared`; Routinen sammeln, `X`/`Self.X`, Direktive im Routinenkopf und Bezeichner im Teilbaum nutzen die vorhandenen Hilfen aus `TSyntaxNodes`. Verhalten unverändert.

### Tests
- DUnitX-Tests für `TResourceNames.DirectiveFile` und `StatementOnOwnLines` (#3986).
