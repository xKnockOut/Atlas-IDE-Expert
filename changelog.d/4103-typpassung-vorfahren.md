### Behoben
- Vervollständigung: Bei einem breiten erwarteten Typ wie `TPersistent` (`L := `) sammelte die Typ-Passung vorab alle Nachfahren aus dem Index ein (im Test über 30.000), obwohl die Liste nur einige hundert Einträge prüft; jetzt folgt sie je Eintrag dessen Vorfahren, die Liste ist unter FPC etwa doppelt so schnell (#4103)

### Tests
- `BroadExpectedTypeReadsFewIndexSymbols` zählt die gelesenen Indexsymbole statt die Zeit zu messen und hängt nicht mehr von der Last des Rechners ab (ersetzt `BroadExpectedTypeStaysFast`, #4103)
