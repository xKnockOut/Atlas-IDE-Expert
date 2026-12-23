### Neu
- Ein Befehl ändert mehrere Issues: „Auswählen“ in „Meine Issues“ zeigt Kästchen, „Befehl …“ öffnet den Dialog mit Vorschlägen beim Tippen. Atlas prüft den Befehl vorher, zeigt die betroffenen Issues und fragt nach. Hinter jedem Issue steht danach das Ergebnis; abgelehnte bleiben mit Grund ausgewählt. YouTrack nimmt seine eigenen Befehle, bei GitHub gehen `label:`, `assignee:` und `milestone:`. Höchstens 50 Issues je Lauf, anhalten geht jederzeit. Abschaltbar mit `issues.bulkCommands` (#3804)

### Tests
- DUnitX-Tests für Auswahl, Leiste, Dialog, Rückfrage, Fortschritt, Anhalten, Ergebnisse je Issue und die ausgeschaltete Einstellung (#3804)
