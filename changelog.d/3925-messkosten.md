### Geändert
- Die Messung der Hauptthread-Zeit je Modul kostet je Eintrag etwa ein Drittel weniger: Ein laufender Eintrag verweist auf seinen Besitzer, statt dessen Namen zu kopieren (#3925)

### Tests
- Kosten der Hauptthread-Messung (weiter unter 1 µs je Eintrag) über viele kurze Läufe gemessen, der schnellste zählt: Der Test scheitert nicht mehr an einem langsamen oder ausgelasteten Rechner (#3925)
