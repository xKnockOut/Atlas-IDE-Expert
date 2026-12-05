### Behoben
- Debug-Hover, Fenster „Auswerten“ und Visualisierer: Gleitkommazahlen mit Dezimalkomma (deutsches Gebietsschema) wurden als zwei Teile gelesen. Ein Record mit `UnitPrice: Currency` zeigte `UnitPrice = 39` und eine zusätzliche Zeile `[3] = 9` statt `UnitPrice = 39,9`; ebenso `TPointF` mit `1,5` (#3571).
