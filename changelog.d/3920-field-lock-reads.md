### Experimentell
- `field-lock-inconsistent` (#3920): meldet bei Feldern mit Referenztyp (String, dynamisches Array, Interface, Klasse der Unit, gängige RTL-Klassen wie `TList` oder `TDictionary<K, V>`) auch ungeschützte Lesestellen; weitere Sperrklassen und Hilfsroutinen über die Option `lockPairs` (`[["Sperren", "Freigeben"]]`, wie bei `lock-without-finally`), die der Konfigurationsparser jetzt für beide Regeln prüft.

### Tests
- Tests für `lockPairs` (Methode und Routine, ungültige Werte) und für ungeschützte Lesestellen (Referenz- und Werttypen, Lesen in ungeschützter Schreibstelle, `lock-free:`).
