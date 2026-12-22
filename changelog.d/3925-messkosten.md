### Geändert
- Die Messung der Hauptthread-Zeit je Modul kostet je Eintrag etwa ein Achtel weniger: Der Besitzer eines Eintrags wird nicht mehr zweimal kopiert (#3925)

### Tests
- Kosten der Hauptthread-Messung (weiter unter 1 µs je Eintrag) über viele kurze Läufe gemessen, der schnellste zählt: Der Test scheitert nicht mehr an einem ausgelasteten Rechner (#3925)
