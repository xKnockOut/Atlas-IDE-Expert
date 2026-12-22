### Geändert
- Die Messung der Hauptthread-Zeit je Modul kostet je Eintrag etwa ein Drittel weniger: Ein laufender Eintrag verweist auf seinen Besitzer, statt dessen Namen zu kopieren (#3925)

### Tests
- Kosten der Hauptthread-Messung: Der Test misst den eigenen Anteil je Eintrag (höchstens 0,5 µs) getrennt von der Uhr des Systems und scheitert damit nicht mehr an Rechnern, auf denen FPC die Uhr langsam liest; ein weiterer prüft, dass ein Eintrag die Uhr nur zweimal liest (#3925)
