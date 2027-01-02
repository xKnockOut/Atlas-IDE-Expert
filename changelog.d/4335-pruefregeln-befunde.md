### Behoben
- `field-lock-inconsistent`: Ein Parameter mit dem Namen eines Felds löst keine Meldung mehr aus, eigene Sperrmethoden (`Lock` ruft `FLock.Enter`) zählen als Sperre, und verschachtelte Klassen und überladene Methoden werden richtig ausgewertet (#4335)
- `field-lock-inconsistent`: Nachrichtenmethoden, Umsetzungen eines Interfaces und `override`-Methoden gelten nicht mehr als nur vom Konstruktor aufgerufen oder durch ihre Aufrufer geschützt (#4354)
- `ota-entry-without-guard` und `windows-hook-unsafe`: Methoden wie `TFile.Copy` gelten nicht mehr als die gleichnamige eingebaute Routine, und das Ergebnis hängt nicht mehr von der Reihenfolge der Routinen ab (#4335)
- `windows-hook-unsafe`: Komponenten aus einem Basisformular brauchen kein Zurücksetzen mehr (#4335)
- `modal-in-ide-callback`: Eine anonyme Methode, die über eine lokale Variable eingereiht wird, löst keine Meldung mehr aus (#4335)
- `--check-duplicates=structure` meldet auch wortgleiche Kopien, die für den wortgleichen Teil zu kurz sind (#4335)
