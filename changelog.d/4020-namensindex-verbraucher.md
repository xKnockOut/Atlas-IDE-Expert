### Neu
- „Unit einbinden“ (am unbekannten Bezeichner und bei E2003) schlägt auch Units vor, die nur im leichten Namensindex der Bibliothek stehen: höchstens zehn, RTL und VCL zuerst, passend zum Framework des Projekts. Kennt der Index den Namen, auch als Mitglied, bleibt es bei dessen Units (#4020)
- Symbolsuche: Namen aus nicht eingebundenen Bibliotheks-Units als eigene Gruppe hinter den Symbolen des Index, höchstens 50, im Plugin mit dem Zusatz „Bibliothek, nicht eingebunden“ (#4020)

### Geändert
- Vervollständigung: Unter den Namen aus nicht eingebundenen Bibliotheks-Units stehen die aus RTL, VCL und FMX vor denen fremder Komponenten; unscharfe Treffer verdrängen über die Höchstzahl keinen Namen mehr, der so beginnt, wie getippt wurde (#4020)

### Tests
- DUnitX-Tests für Suche nach der deklarierenden Unit, Herkunft, Höchstzahl, Symbolsuche und die Anzeige im Plugin, dazu ein Wächtertest: Regeln, Referenzen und Umbenennen verwenden den Namensindex nicht (#4020)
