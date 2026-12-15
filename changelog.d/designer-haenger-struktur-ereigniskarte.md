### Behoben
- Atlas-Struktur: Neufüllen klappt die Zeilen mit einer Nachricht je offener Elternzeile auf statt mit Rückfragen und Meldungen des Baums je Knoten, und das Markieren der gewählten Komponente geht ohne Gang durch den ganzen Baum. Jede Nachricht im Hauptthread läuft durch die Hooks aller geladenen Module; in großen Formularen fror die IDE dabei mehrere Sekunden ein („Atlas-Struktur: Aufklappen“ 5,4 s).
- Ereignis-Karte: Die Liste behält ihre Einträge, wenn sich ihr Aufbau nicht ändert, und setzt nur geänderte Spalten neu; die Auswahl der Ereignisse wird nur bei anderen Ereignissen neu gefüllt. Tippen im Code eines großen Formulars ließ die IDE vorher jeweils über eine Sekunde hängen.

### Tests
- `TAtlasStructureFrameTests`: Füllen ohne `TVM_EXPAND`, Markieren ohne Gang durch den Baum (auch nach neuem Fenster); `TAtlasEventFrameTests`: gleiche Zeilen ohne Änderung an der Liste, geänderte Zeile an ihrem Platz; `TAtlasStructureTests`: Zeilen mit Kindern, Zeile nach Namen.
