### Neu
- Formular vergleichen (#2583): „Formular vergleichen …“ zeigt im andockbaren Fenster „Atlas-Formularvergleich“, was sich am aktuellen Formular gegenüber HEAD bzw. BASE, einem Branch oder einer Revision geändert hat (Git und SVN), je Komponente statt je DFM-Zeile. Reine Positionsänderungen stehen zusammengefasst in einer Zeile, Binärdaten mit ihrer Größe; ein Doppelklick wählt die Komponente im Designer, „Textvergleich …“ zeigt dieselben Fassungen als Text.

### Tests
- DUnitX-Tests für den Serverbefehl `atlas.server.compareForms`, die Ansichtslogik, die Texte und das Fenster des Formularvergleichs sowie für die gemeinsamen Bausteine `TAtlasFrameDock` (andockbares Fenster) und `TAtlasListDetailsFrame` (Liste mit Einzelheiten) (#2583).
